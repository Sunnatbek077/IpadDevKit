#import "TGManagement53126.h"
#import "TGChatManagement53119.h"
#import "TGSharedConnection.h"
#import "TGReadState.h"
#import "TGUpdateService.h"
#import "TGNetworkQueue.h"
#import "TGReadRPC53153.h"
#import "TGAnimatedSticker53145.h"
#import "TGSchemaDecoder.h"
#import "TGLocalCache.h"
#import "TGAdvancedMessage.h"
#import <UIKit/UIKit.h>
#include <unistd.h>
#include <float.h>
#include <stdlib.h>
#include "auth_store.h"
#include "rpc.h"
#include "tcp.h"
#include "tl.h"
#include "updates_generated.h"
#include "TGChannelSync53116.h"
#include "TGUpdateRecovery53117.h"
NSString * const TGUpdateNotification = @"TGUpdateNotification";
@interface TGUpdateReply : NSObject
@property(nonatomic,strong) NSDictionary *value;
@property(nonatomic,copy) NSString *type;
@end
@implementation TGUpdateReply
@end
static NSDictionary *state;
static BOOL busy;
static BOOL syncReady,syncLoading,rebaseGlobal;
static void RestoreChannels(NSDictionary *cursors);
static void SeedChannels(void);
static void LoadState(void);
static uint64_t ChannelEventID(NSDictionary *e);
static BOOL paused;
// iOS 8 Background Fetch is opt-in and opportunistic; it is not APNS.
static void (^TG100FetchDone)(UIBackgroundFetchResult);
static NSUInteger TG100FetchEpoch;
static NSString *TG100FetchSlot;
static BOOL TG100FetchChanged,TG100FetchFinishing;
static NSDictionary *TG100Candidate;
static NSString *TG100BackgroundKey(NSString *slot){return [@"tg100.background.fetch." stringByAppendingString:slot?:@""];}
BOOL TG100BackgroundEnabled(NSString *slot){return TGCMSlotValid(slot)&&[[NSUserDefaults standardUserDefaults] boolForKey:TG100BackgroundKey(slot)];}
void TG100ConfigureBackground(void){
    UIApplication *app=[UIApplication sharedApplication];
    [app setMinimumBackgroundFetchInterval:TG100BackgroundEnabled(TGCMCurrentSlot())?UIApplicationBackgroundFetchIntervalMinimum:UIApplicationBackgroundFetchIntervalNever];
}
void TG100SetBackgroundEnabled(NSString *slot,BOOL enabled){
    if(!TGCMSlotValid(slot))return;
    [[NSUserDefaults standardUserDefaults] setBool:enabled forKey:TG100BackgroundKey(slot)];TG100ConfigureBackground();
    if(enabled){UIApplication *app=[UIApplication sharedApplication];[app registerUserNotificationSettings:[UIUserNotificationSettings settingsForTypes:UIUserNotificationTypeAlert categories:nil]];}
}
static void TG100CompleteBackground(UIBackgroundFetchResult result){
    void (^done)(UIBackgroundFetchResult)=TG100FetchDone;
    TG100FetchDone=nil;TG100FetchSlot=nil;TG100Candidate=nil;TG100FetchChanged=NO;TG100FetchFinishing=NO;TG100FetchEpoch++;
    if(done)done(result);
}
static BOOL TG100FetchValid(NSUInteger epoch){
    return TG100FetchDone&&epoch==TG100FetchEpoch&&TG100BackgroundEnabled(TG100FetchSlot)&&[UIApplication sharedApplication].applicationState!=UIApplicationStateActive;
}
static void TG100FinishBackground(BOOL ok){
    if(!TG100FetchDone||TG100FetchFinishing)return;
    TG100FetchFinishing=YES;
    UIBackgroundFetchResult result=ok?(TG100FetchChanged?UIBackgroundFetchResultNewData:UIBackgroundFetchResultNoData):UIBackgroundFetchResultFailed;
    NSUInteger epoch=TG100FetchEpoch;NSDictionary *candidate=TG100Candidate;TG100Candidate=nil;
    if(!ok||!candidate||!TG100FetchValid(epoch)){TG100CompleteBackground(result);return;}
    NSString *key=TGAdvancedPeerKey(candidate[@"peer_id"]);NSString *slot=TG100FetchSlot;
    TGCacheRead(@"dialogs:known",^(NSArray *rows){
        if(!TG100FetchDone||epoch!=TG100FetchEpoch)return;
        if(!TG100FetchValid(epoch)){TG100CompleteBackground(result);return;}
        NSDictionary *input=nil;for(NSDictionary *row in rows)if([row[@"peerKey"] isEqual:key]){input=TG26Peer(row);break;}
        if(!input||[input[@"_"] isEqual:@"inputPeerSelf"]){TG100CompleteBackground(result);return;}
        // Resolve current server policy; never alert when a chat is muted or policy cannot be verified.
        TG26RPC(@"account.getNotifySettings",@{@"peer":@{@"_":@"inputNotifyPeer",@"peer":input}},slot,NO,^(NSDictionary *settings,NSString *err){
            if(!TG100FetchDone||epoch!=TG100FetchEpoch)return;
            if(err||![settings[@"_"] isEqual:@"peerNotifySettings"]||!TG100FetchValid(epoch)){TG100CompleteBackground(result);return;}
            void (^apply)(NSDictionary *)=^(NSDictionary *global){
                if(!TG100FetchDone||epoch!=TG100FetchEpoch)return;
                NSNumber *mute=settings[@"mute_until"]?:global[@"mute_until"];
                NSNumber *silent=settings[@"silent"]?:global[@"silent"];
                UIApplication *app=[UIApplication sharedApplication];
                if(TG100FetchValid(epoch)&&[mute isKindOfClass:[NSNumber class]]&&mute.doubleValue<=[[NSDate date] timeIntervalSince1970]&&![silent boolValue]&&([app currentUserNotificationSettings].types&UIUserNotificationTypeAlert)){
                    UILocalNotification *notice=[UILocalNotification new];notice.alertBody=@"New Telegram message";[app presentLocalNotificationNow:notice];
                }
                TG100CompleteBackground(result);
            };
            if(settings[@"mute_until"]&&settings[@"silent"]){apply(@{});return;}
            NSString *kind=[key hasPrefix:@"user:"]?@"inputNotifyUsers":@"inputNotifyChats";
            TG26RPC(@"account.getNotifySettings",@{@"peer":@{@"_":kind}},slot,NO,^(NSDictionary *global,NSString *e){if(!TG100FetchDone||epoch!=TG100FetchEpoch)return;if(e||![global[@"_"] isEqual:@"peerNotifySettings"]){TG100CompleteBackground(result);return;}apply(global);});
        });
    });
}
static void TG100RecordBackground(NSDictionary *delivery){
    if(!TG100FetchValid(TG100FetchEpoch)||!delivery)return;
    TG100FetchChanged=YES;NSTimeInterval now=[[NSDate date] timeIntervalSince1970];
    for(NSDictionary *event in delivery[@"events"]){if(![event[@"_"] isEqual:@"updateNewMessage"])continue;NSDictionary *m=event[@"message"];
        NSString *kind=m[@"peer_id"][@"_"];double date=[m[@"date"] doubleValue];if([m[@"_"] isEqual:@"message"]&&![m[@"out"] boolValue]&&![m[@"silent"] boolValue]&&([kind isEqual:@"peerUser"]||[kind isEqual:@"peerChat"])&&date>0&&date<=now+60&&now-date<600){TG100Candidate=m;break;}
    }
}

static NSUInteger failures;
static NSTimer *timer;
static void ChannelStop(void);
static void ChannelSchedule(void);
static NSArray *ChannelGlobalEvents(NSArray *events);
static bool Decode(const uint8_t *data,size_t size,void *context) {
    TGUpdateReply *reply=(__bridge TGUpdateReply *)context;
    TGSchemaDecoder *decoder=[TGSchemaDecoder new];
    id obj=[decoder decodeData:[NSData dataWithBytes:data length:size] type:reply.type];
    if(![obj isKindOfClass:[NSDictionary class]])return false;
    reply.value=obj;return true;
}
static TGSyncCursor StateValue(NSDictionary *s){
    return (TGSyncCursor){[s[@"pts"] unsignedIntValue],[s[@"qts"] unsignedIntValue],[s[@"date"] unsignedIntValue],[s[@"seq"] unsignedIntValue],0};
}
static BOOL Valid(NSDictionary *s){
    if(![s isKindOfClass:[NSDictionary class]])return NO;
    for(NSString *k in @[@"pts",@"qts",@"date",@"seq"])if(![s[k] isKindOfClass:[NSNumber class]])return NO;
    return TGSyncCursorValid(StateValue(s),false);
}
static bool TG52PollContinue(void *unused){(void)unused;return !TGNetworkUrgentPending();}
static NSDictionary *Fetch(NSDictionary *previous,BOOL *timestampInvalid){
    TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t offset=0;
    NSDictionary *result=nil;TGUpdateReply *reply=[TGUpdateReply new];
    BOOL difference=Valid(previous);uint8_t body[32];TLWriter w;
    if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK)goto cleanup;
    fd=TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
    if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset))goto cleanup;
    tg_auth_clear(&auth);tl_writer_init(&w,body,sizeof(body));
    reply.type=difference?@"updates.Difference":@"updates.State";
    if(difference){if(!TGSyncDifferenceWrite(&w,StateValue(previous),100))goto cleanup;}
    else if(!tl_write_u32(&w,TG_GET_STATE))goto cleanup;
    if(TGNetworkUrgentPending())goto cleanup;
    tg_tcp_set_continue(TG52PollContinue,NULL);
    BOOL received=tg_rpc_call(&client,body,w.offset,Decode,(__bridge void *)reply);
    tg_tcp_set_continue(NULL,NULL);
    if(received)result=reply.value;
    else {if(difference&&timestampInvalid&&(!strcmp(client.last_error,"PERSISTENT_TIMESTAMP_INVALID")||!strcmp(client.last_error,"PERSISTENT_TIMESTAMP_EMPTY"))) *timestampInvalid=YES;NSLog(@"[Updates] RPC failed (%d)",client.last_error_code);}
cleanup:
    if(client.usable)tg_rpc_persist(&client);
    TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);return result;
}
static void Schedule(NSTimeInterval delay);
static BOOL pushPending;
// Cursor-based replay gate. Preserve zero-count updates and unknown namespaces.
static NSArray *FreshEvents(NSArray *events,uint32_t pts,BOOL channel,uint64_t channelID){
    NSMutableArray *out=[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];
    for(id obj in events){
        if(![obj isKindOfClass:[NSDictionary class]])continue;
        NSDictionary *e=obj;uint64_t cid=ChannelEventID(e);
        BOOL sameStream=channel?cid==channelID:cid==0;
        BOOL seq=sameStream&&[e[@"pts_count"] unsignedIntValue]>0&&e[@"pts"];
        if(seq&&(TGSyncOldEvent(pts,[e[@"pts"] unsignedIntValue],[e[@"pts_count"] unsignedIntValue])||[seen containsObject:e]))continue;
        if(seq)[seen addObject:e];
        [out addObject:e];
    }
    return out;
}
// Delivery receipt is distinct from a read receipt. Only committed global
// incoming messages participate; channel message IDs are a different namespace.
static void TG91AcknowledgeReceived(NSArray *events,NSString *slot){
    static NSString *account;static uint32_t confirmed,pending;static BOOL scheduled;
    if(!TGCMSlotValid(slot)||[[UIApplication sharedApplication] applicationState]!=UIApplicationStateActive)return;
    if(![account isEqual:slot]){account=[slot copy];confirmed=0;pending=0;scheduled=NO;}
    for(NSDictionary *event in events){
        if(![event[@"_"] isEqual:@"updateNewMessage"])continue;
        NSDictionary *m=event[@"message"];NSString *kind=m[@"peer_id"][@"_"];
        if([m[@"out"] boolValue]||(![kind isEqual:@"peerUser"]&&![kind isEqual:@"peerChat"]))continue;
        uint32_t mid=[m[@"id"] unsignedIntValue];if(mid<=INT32_MAX)pending=MAX(pending,mid);
    }
    if(scheduled||pending<=confirmed)return;scheduled=YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,750*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if(![account isEqual:slot])return;
        if(!TGCMSlotValid(slot)||[[UIApplication sharedApplication] applicationState]!=UIApplicationStateActive){scheduled=NO;return;}
        uint32_t target=pending;
        TG26RPC(@"messages.receivedMessages",@{@"max_id":@(target)},slot,YES,^(id result,NSString *error){
            if(![account isEqual:slot]||!TGCMSlotValid(slot))return;scheduled=NO;
            if(!error&&[result isKindOfClass:[NSArray class]]){confirmed=MAX(confirmed,target);if(pending>confirmed)TG91AcknowledgeReceived(@[],slot);}
        });
    });
}
static void Deliver(NSDictionary *delivery,NSNumber *journalID){
    if(!delivery)return;
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    NSArray *events=delivery[@"events"]?:@[];
    NSString *channelKey=delivery[@"channelKey"];
    TGUpdatesChannelPeers(delivery[@"peers"]);
    if(!channelKey){
        TGUpdatesChannelHints(events);TGUpdatesChannelPeers(delivery[@"peers"]);
        events=ChannelGlobalEvents(events);
    }
    TGReadEvents(events);
    NSMutableDictionary *note=[delivery mutableCopy];[note removeObjectForKey:@"peers"];note[@"events"]=events;
    [[NSNotificationCenter defaultCenter] postNotificationName:TGUpdateNotification object:nil userInfo:note];
    // The cursor+journal+tombstones commit precedes UI notification. A crash before
    // this ack causes at-least-once replay, while cold history is always revalidated.
    TGSyncAcknowledge(journalID,slot);
    if(!channelKey&&journalID)TG91AcknowledgeReceived(events,slot);
}
static void LoadState(void){
    if(paused||syncReady||syncLoading)return;
    syncLoading=YES;NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    TGSyncLoad(^(NSDictionary *snapshot){
        if(paused||!tg_auth_store_matches(slot.UTF8String))return;syncLoading=NO;
        if(!snapshot){NSLog(@"[Sync53117] Storage unavailable; retrying without cursor reset");Schedule(5);return;}
        NSDictionary *cursors=snapshot[@"cursors"];
        state=cursors[@"global"];syncReady=YES;
        RestoreChannels(cursors);SeedChannels();
        for(NSDictionary *entry in snapshot[@"pending"]){
            NSMutableDictionary *delivery=[entry[@"delivery"] mutableCopy];NSMutableArray *events=[NSMutableArray new];
            for(NSDictionary *e in delivery[@"events"])if(![e[@"_"] hasSuffix:@"Typing"])[events addObject:e];
            delivery[@"events"]=events;Deliver(delivery,entry[@"id"]);
        }
        NSLog(@"[Sync53117] Restored global=%d channels=%lu pending=%lu",state!=nil,(unsigned long)(cursors.count-(state?1:0)),(unsigned long)[snapshot[@"pending"] count]);
        Schedule(0.25);ChannelSchedule();
    });
}
static void FinishGlobal(BOOL ok,BOOL slice,BOOL pushed){
    busy=NO;if(TG100FetchDone)TG100FinishBackground(ok);if(paused)return;failures=ok?0:MIN(failures+1,4u);
    BOOL pending=pushPending;if(!ok&&pushed)pushPending=YES;
    Schedule(ok?(slice||pending?0.25:30):(double)(5u<<failures));
}
static void Tick(void){
    if(paused)return;
    if(!syncReady){LoadState();return;}
    if(busy||([UIApplication sharedApplication].applicationState!=UIApplicationStateActive&&(!TG100FetchValid(TG100FetchEpoch)||TG100FetchFinishing))){Schedule(5);return;}
    busy=YES;BOOL pushed=pushPending;pushPending=NO;
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    NSDictionary *previous=state;BOOL rebase=rebaseGlobal;
    TGNetworkBackground( ^{ @autoreleasepool {
        BOOL invalidTimestamp=NO;NSDictionary *reply=tg_auth_store_matches(slot.UTF8String)?Fetch(rebase?nil:previous,&invalidTimestamp):nil;
        NSDictionary *next=nil;BOOL slice=NO,resync=NO,changed=NO;
        NSString *kind=reply[@"_"];
        if([kind isEqual:@"updates.state"]&&(!previous||rebase)&&Valid(reply)){next=reply;resync=YES;changed=YES;}
        else if([kind isEqual:@"updates.differenceEmpty"]&&Valid(previous)&&[reply[@"date"] isKindOfClass:[NSNumber class]]&&[reply[@"seq"] isKindOfClass:[NSNumber class]]){
            NSMutableDictionary *n=[previous mutableCopy];n[@"date"]=reply[@"date"];n[@"seq"]=reply[@"seq"];next=n;
        }else if([kind isEqual:@"updates.differenceTooLong"]&&Valid(previous)){
            // The server supplies the replacement PTS; keep independent qts/date/seq.
            // Revalidate visible histories and immediately request the remaining difference.
            NSNumber *pts=reply[@"pts"];
            if([pts isKindOfClass:[NSNumber class]]&&[pts unsignedIntValue]>[previous[@"pts"] unsignedIntValue]){
                NSMutableDictionary *n=[previous mutableCopy];n[@"pts"]=pts;next=n;resync=YES;changed=YES;slice=YES;
            }
        }else if([kind isEqual:@"updates.difference"]||[kind isEqual:@"updates.differenceSlice"]){
            slice=[kind isEqual:@"updates.differenceSlice"];next=reply[slice?@"intermediate_state":@"state"];
            if(slice&&Valid(next)&&![next[@"seq"] unsignedIntValue]&&[previous[@"seq"] unsignedIntValue]){
                NSMutableDictionary *n=[next mutableCopy];n[@"seq"]=previous[@"seq"];next=n;
            }
            changed=Valid(next)&&(!previous||!TGSyncSame(StateValue(previous),StateValue(next)));
        }
        BOOL ok=Valid(next)&&(!previous||TGSyncForward(StateValue(previous),StateValue(next),false));
        if(ok&&slice&&previous&&TGSyncSame(StateValue(previous),StateValue(next)))ok=NO;
        NSMutableArray *events=[NSMutableArray arrayWithArray:FreshEvents(reply[@"other_updates"],[previous[@"pts"] unsignedIntValue],NO,0)];
        if(ok)for(NSDictionary *m in reply[@"new_messages"]?:@[]){
            if(m[@"peer_id"]&&![m[@"peer_id"][@"_"] isEqual:@"peerChannel"])
                [events addObject:@{@"_":@"updateNewMessage",@"message":m}];
        }
        NSDictionary *delivery=ok&&(changed||events.count)?@{@"changed":@YES,@"events":events,@"peers":reply[@"chats"]?:@[],@"globalResync":@(resync)}:nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            if(paused||!tg_auth_store_matches(slot.UTF8String))return;
            if(!ok){if(invalidTimestamp){rebaseGlobal=YES;busy=NO;Schedule(0.25);return;}FinishGlobal(NO,NO,pushed);return;}
            if(previous&&TGSyncSame(StateValue(previous),StateValue(next))&&!delivery){[[NSNotificationCenter defaultCenter] postNotificationName:TGUpdateNotification object:nil userInfo:@{@"changed":@NO,@"events":@[]}];FinishGlobal(YES,NO,pushed);return;}
            TGSyncStore(@"global",previous,next,delivery,^(BOOL committed,NSNumber *jid){
                if(paused||!tg_auth_store_matches(slot.UTF8String))return;
                if(committed){state=next;rebaseGlobal=NO;if(delivery){TG100RecordBackground(delivery);Deliver(delivery,jid);}else [[NSNotificationCenter defaultCenter] postNotificationName:TGUpdateNotification object:nil userInfo:@{@"changed":@NO,@"events":@[]}];NSLog(@"[Sync53117] Global committed pts=%u",[next[@"pts"] unsignedIntValue]);}
                else NSLog(@"[Sync53117] Global transaction failed; cursor retained");
                FinishGlobal(committed,slice,pushed);
            });
        });
    }});
}
@interface TGUpdateClock : NSObject
- (void)fire:(NSTimer *)t;
@end
@implementation TGUpdateClock
- (void)fire:(NSTimer *)t{(void)t;timer=nil;Tick();}
@end
static TGUpdateClock *clockTarget;
static void Schedule(NSTimeInterval delay){[timer invalidate];if(paused||!clockTarget){timer=nil;return;}timer=[NSTimer scheduledTimerWithTimeInterval:delay target:clockTarget selector:@selector(fire:) userInfo:nil repeats:NO];}
void TGUpdatesWake(void){ if(paused)return;BOOL already=pushPending;pushPending=YES;if(!already&&!busy&&!syncLoading)Schedule(0.5);ChannelSchedule(); }
void TGUpdatesStart(void){
    static dispatch_once_t once;static BOOL started;
    dispatch_once(&once, ^{clockTarget=[TGUpdateClock new];TGSharedStartMonitoring();});
    if(started&&!paused)return;started=YES;paused=NO;busy=NO;syncLoading=NO;syncReady=NO;rebaseGlobal=NO;failures=0;state=nil;
    NSString *slot=TGCMCurrentSlot();LoadState();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,250*NSEC_PER_MSEC),dispatch_get_main_queue(),^{if(TGCMSlotValid(slot))TG53WarmEmoji();});
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(TGCMSlotValid(slot))TG66WarmReactionCatalog();});
}

void TG100PerformBackgroundFetch(void (^done)(UIBackgroundFetchResult)){
    NSString *slot=TGCMCurrentSlot();if(!done)return;if(paused||!TG100BackgroundEnabled(slot)||TG100FetchDone){done(UIBackgroundFetchResultNoData);return;}
    TG100FetchDone=[done copy];TG100FetchSlot=[slot copy];TG100FetchChanged=NO;TG100FetchFinishing=NO;TG100Candidate=nil;NSUInteger epoch=++TG100FetchEpoch;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,20*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(TG100FetchDone&&epoch==TG100FetchEpoch)TG100CompleteBackground(TG100FetchChanged?UIBackgroundFetchResultNewData:UIBackgroundFetchResultFailed);});
    if(!busy)Tick();
}
void TGUpdatesPause(void){if(TG100FetchDone)TG100CompleteBackground(UIBackgroundFetchResultFailed);paused=YES;[timer invalidate];timer=nil;pushPending=NO;syncReady=NO;syncLoading=NO;busy=NO;rebaseGlobal=NO;state=nil;ChannelStop();}

// Main-queue channel cursors; durable commit precedes publication.
@interface TGChannelCursor : NSObject
@property(nonatomic,copy) NSString *key;
@property(nonatomic) uint64_t channelID,accessHash,storedHash;
@property(nonatomic) uint32_t pts;
@property(nonatomic) NSTimeInterval due,touched;
@property(nonatomic) NSUInteger failures;
@property(nonatomic) BOOL dirty,persisted,seedQueued,checked;
@end
@implementation TGChannelCursor
@end
static NSMutableDictionary *channelCursors;
static NSString *channelSlot,*visibleChannel,*inflightChannel;
static NSTimer *channelTimer;
static BOOL channelBusy;
static NSTimeInterval backgroundNextAt;
static NSTimeInterval ChannelNow(void){return [[NSProcessInfo processInfo] systemUptime];}
static BOOL ChannelScope(void){
    if(paused||tg_auth_store_disabled())return NO;
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    if(![slot isEqual:channelSlot]){
        channelSlot=slot;channelCursors=[NSMutableDictionary new];visibleChannel=nil;
    }
    return YES;
}
static TGChannelCursor *ChannelCursor(uint64_t channelID,BOOL create){
    if(!channelID||!ChannelScope())return nil;
    NSString *key=[NSString stringWithFormat:@"channel:%llu",(unsigned long long)channelID];
    TGChannelCursor *c=channelCursors[key];
    if(!c&&create){
        if(channelCursors.count>=256){
            TGChannelCursor *victim=nil;
            for(TGChannelCursor *r in channelCursors.allValues)
                if(![r.key isEqual:visibleChannel]&&![r.key isEqual:inflightChannel]&&(!r.dirty||!r.pts||!r.accessHash)&&(!victim||r.touched<victim.touched))victim=r;
            if(!victim)return nil;
            [channelCursors removeObjectForKey:victim.key];
        }
        c=[TGChannelCursor new];c.key=key;c.channelID=channelID;c.due=ChannelNow();
        channelCursors[key]=c;
    }
    c.touched=ChannelNow();return c;
}
static NSDictionary *ChannelState(TGChannelCursor *c){
    return @{@"pts":@(c.pts),@"hash":@(c.accessHash)};
}
static void RestoreChannels(NSDictionary *cursors){
    if(!ChannelScope())return;
    NSUInteger index=0;
    for(NSString *key in cursors){
        if(![key hasPrefix:@"channel:"])continue;
        NSDictionary *stored=cursors[key];uint64_t cid=strtoull([[key substringFromIndex:8] UTF8String],NULL,10);
        TGChannelCursor *c=ChannelCursor(cid,YES);
        if(!c)continue;
        c.pts=[stored[@"pts"] unsignedIntValue];if(!c.accessHash)c.accessHash=[stored[@"hash"] unsignedLongLongValue];
        c.storedHash=[stored[@"hash"] unsignedLongLongValue];c.persisted=YES;c.seedQueued=YES;c.checked=YES;c.dirty=YES;
        // Revisit restored channels once after reconnect, stagger background requests.
        c.due=ChannelNow()+([c.key isEqual:visibleChannel]?0:1+(index++)*1.0);
    }
}
static void SeedChannels(void){
    if(!syncReady)return;
    NSMutableDictionary *seeds=[NSMutableDictionary new];
    for(TGChannelCursor *c in channelCursors.allValues)if(c.pts&&c.accessHash&&!c.seedQueued){
        c.seedQueued=YES;seeds[c.key]=ChannelState(c);
    }
    TGSyncSeedMany(seeds);
}
static TGChannelCursor *ChannelFromDialog(NSDictionary *row){
    if(![row[@"peerKey"] hasPrefix:@"channel:"])return nil;
    NSDictionary *peer=row[@"peer"];
    if(![peer[@"_"] isEqual:@"channel"]||[peer[@"min"] boolValue])return nil;
    uint64_t channelID=[peer[@"id"] unsignedLongLongValue],hash=[peer[@"access_hash"] unsignedLongLongValue];
    if(!channelID||!hash)return nil;
    TGChannelCursor *c=ChannelCursor(channelID,YES);
    if(![row[@"peerKey"] isEqual:c.key])return nil;
    c.accessHash=hash;return c;
}
void TGUpdatesObserveChannel(NSDictionary *dialog,NSNumber *pts){
    if(!ChannelScope())return;
    TGChannelCursor *c=ChannelFromDialog(dialog);
    uint32_t candidate=[pts unsignedIntValue];
    if(c&&!c.pts&&[pts isKindOfClass:[NSNumber class]]&&candidate>0&&candidate<=INT32_MAX){
        c.pts=candidate;c.due=ChannelNow();
    }else if(c&&candidate>c.pts&&candidate<=INT32_MAX){if(!c.dirty&&!c.failures)c.due=MIN(c.due,ChannelNow()+0.5);c.dirty=YES;}
    SeedChannels();ChannelSchedule();
}
void TGUpdatesObserveDialogs(NSArray *rows){
    if(!ChannelScope())return;
    for(NSDictionary *row in rows){
        if(![row[@"peerKey"] hasPrefix:@"channel:"])continue;
        TGChannelCursor *c=ChannelFromDialog(row);
        uint32_t pts=[row[@"tgChannelPTS"] unsignedIntValue];
        if(c&&!c.pts&&pts>0&&pts<=INT32_MAX){c.pts=pts;c.due=ChannelNow();}
        else if(c&&pts>c.pts&&pts<=INT32_MAX){if(!c.dirty&&!c.failures)c.due=MIN(c.due,ChannelNow()+0.5);c.dirty=YES;}
    }
    SeedChannels();ChannelSchedule();
}
void TGUpdatesWatchChannel(NSDictionary *dialog,BOOL visible){
    if(!ChannelScope())return;
    NSString *key=dialog[@"peerKey"];
    if(visible){
        TGChannelCursor *c=ChannelFromDialog(dialog);
        BOOL changed=![visibleChannel isEqual:c.key];
        visibleChannel=c.key;
        if(c&&changed&&!c.failures)c.due=ChannelNow();
        SeedChannels();
    }else if([visibleChannel isEqual:key])visibleChannel=nil;
    ChannelSchedule();
}
static uint64_t ChannelEventID(NSDictionary *e){
    uint64_t cid=[e[@"channel_id"] unsignedLongLongValue];if(cid)return cid;
    id m=e[@"message"];NSDictionary *p=[m isKindOfClass:[NSDictionary class]]?m[@"peer_id"]:nil;
    if(!p)p=e[@"peer"];
    if([p isKindOfClass:[NSDictionary class]]&&[p[@"_"] isEqual:@"peerChannel"])
        return [p[@"channel_id"] unsignedLongLongValue];
    return 0;
}
void TGUpdatesChannelHints(NSArray *events){
    if(!ChannelScope())return;
    for(id obj in events){
        if(![obj isKindOfClass:[NSDictionary class]])continue;
        NSDictionary *e=obj;BOOL tooLong=[e[@"_"] isEqual:@"updateChannelTooLong"];
        if(!tooLong&&(!e[@"pts"]||!e[@"pts_count"]))continue;
        uint64_t channelID=ChannelEventID(e);if(!channelID)continue;
        TGChannelCursor *c=ChannelCursor(channelID,YES);
        uint32_t remote=[e[@"pts"] unsignedIntValue];
        // For a newly encountered channel, Telegram explicitly supplies a starting PTS in updateChannelTooLong.
        if(c&&tooLong&&!c.pts&&remote>0&&remote<=INT32_MAX)c.pts=remote;
        if(c&&(!remote||remote>c.pts||tooLong)){
            if(!c.dirty&&!c.failures)c.due=MIN(c.due,ChannelNow()+0.5);
            c.dirty=YES;
        }
    }
    ChannelSchedule();
}
// Known channel PTS events belong to the channel's independent stream.
 // Do not deliver a global-difference copy ahead of getChannelDifference.
static NSArray *ChannelGlobalEvents(NSArray *events){
    NSMutableArray *pass=[NSMutableArray new];
    for(NSDictionary *e in events){
        BOOL sequenced=(e[@"pts"]&&e[@"pts_count"])||[e[@"_"] isEqual:@"updateChannelTooLong"];
        TGChannelCursor *c=sequenced?ChannelCursor(ChannelEventID(e),NO):nil;
        if(c.pts&&c.accessHash)continue;
        [pass addObject:e];
    }
    return pass;
}
void TGUpdatesChannelPeers(NSArray *peers){
    if(!ChannelScope())return;
    for(NSDictionary *p in peers){
        if(![p[@"_"] isEqual:@"channel"]||[p[@"min"] boolValue])continue;
        TGChannelCursor *c=ChannelCursor([p[@"id"] unsignedLongLongValue],NO);
        uint64_t hash=[p[@"access_hash"] unsignedLongLongValue];
        if(c&&hash)c.accessHash=hash;
    }
    SeedChannels();ChannelSchedule();
}
static NSDictionary *FetchChannel(uint64_t channelID,uint64_t hash,uint32_t pts,int *rpcError){
    TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t offset=0;
    NSDictionary *result=nil;TGUpdateReply *reply=[TGUpdateReply new];reply.type=@"updates.ChannelDifference";
    uint8_t body[40];TLWriter w;tl_writer_init(&w,body,sizeof(body));
    if(!TGChannelDifferenceWrite(&w,channelID,hash,pts,50))goto cleanup;
    if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK)goto cleanup;
    fd=TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
    if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset))goto cleanup;
    tg_auth_clear(&auth);
    if(TGNetworkUrgentPending())goto cleanup;
    tg_tcp_set_continue(TG52PollContinue,NULL);
    BOOL received=tg_rpc_call(&client,body,w.offset,Decode,(__bridge void *)reply);
    tg_tcp_set_continue(NULL,NULL);
    if(received)result=reply.value;
    else *rpcError=client.last_error_code;
cleanup:
    if(client.usable)tg_rpc_persist(&client);
    TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);return result;
}
static BOOL ChannelEligible(TGChannelCursor *c){
    return c.pts&&c.accessHash&&(c.dirty||[c.key isEqual:visibleChannel]);
}
static void ChannelTick(void){
    if(!syncReady||!ChannelScope()||channelBusy)return;
    if([UIApplication sharedApplication].applicationState!=UIApplicationStateActive){ChannelSchedule();return;}
    TGChannelCursor *c=nil;NSTimeInterval now=ChannelNow();
    for(TGChannelCursor *r in channelCursors.allValues)
        if(ChannelEligible(r)&&r.due<=now&&([r.key isEqual:visibleChannel]||now>=backgroundNextAt)&&(!c||[r.key isEqual:visibleChannel]||(![c.key isEqual:visibleChannel]&&r.due<c.due)))c=r;
    if(!c){ChannelSchedule();return;}
    channelBusy=YES;inflightChannel=c.key;
    if(!c.checked){
        TGChannelCursor *requested=c;NSString *slot=[channelSlot copy];
        TGSyncReadCursor(c.key,^(BOOL ok,NSDictionary *saved){
            channelBusy=NO;inflightChannel=nil;
            if(!ChannelScope()||!tg_auth_store_matches(slot.UTF8String)||channelCursors[requested.key]!=requested){ChannelSchedule();return;}
            if(ok){
                requested.checked=YES;
                if(saved){requested.pts=[saved[@"pts"] unsignedIntValue];requested.storedHash=[saved[@"hash"] unsignedLongLongValue];requested.persisted=YES;}
                requested.due=ChannelNow();
            }else requested.due=ChannelNow()+10;
            ChannelSchedule();
        });return;
    }
    if(![c.key isEqual:visibleChannel])backgroundNextAt=ChannelNow()+1;
    // Snapshot only scalar values on the network queue.
    TGChannelCursor *requested=c;NSString *slot=[channelSlot copy];
    uint64_t channelID=c.channelID,hash=c.accessHash;uint32_t pts=c.pts;NSDictionary *before=ChannelState(c);
    c.dirty=NO;
    TGNetworkBackground( ^{@autoreleasepool{
        int rpcError=0;NSDictionary *reply=tg_auth_store_matches(slot.UTF8String)?FetchChannel(channelID,hash,pts,&rpcError):nil;
        NSString *kind=reply[@"_"];BOOL empty=[kind isEqual:@"updates.channelDifferenceEmpty"];
        BOOL normal=[kind isEqual:@"updates.channelDifference"],tooLong=[kind isEqual:@"updates.channelDifferenceTooLong"];
        BOOL final=[reply[@"final"] boolValue];
        NSNumber *next=tooLong?reply[@"dialog"][@"pts"]:reply[@"pts"];
        uint32_t nextPTS=[next unsignedIntValue];
        BOOL valid=(empty||normal||tooLong)&&[next isKindOfClass:[NSNumber class]]&&TGChannelPTSValid(pts,nextPTS,final);
        if(tooLong){NSDictionary *peer=reply[@"dialog"][@"peer"];valid=valid&&[peer[@"_"] isEqual:@"peerChannel"]&&[peer[@"channel_id"] unsignedLongLongValue]==channelID;}
        NSMutableArray *events=[NSMutableArray new];
        if(valid&&normal){
            [events addObjectsFromArray:FreshEvents(reply[@"other_updates"],pts,YES,channelID)];
            for(NSDictionary *m in reply[@"new_messages"]?:@[])
                if([m[@"peer_id"][@"channel_id"] unsignedLongLongValue]==channelID)
                    [events addObject:@{@"_":@"updateNewChannelMessage",@"message":m}];
        }
        unsigned timeout=[reply[@"timeout"] unsignedIntValue];
        dispatch_async(dispatch_get_main_queue(), ^{
            if(!tg_auth_store_matches(slot.UTF8String))return;if(!ChannelScope()||channelCursors[requested.key]!=requested){channelBusy=NO;inflightChannel=nil;ChannelSchedule();return;}
            void (^finish)(BOOL,NSNumber *)=^(BOOL committed,NSNumber *jid){
                channelBusy=NO;inflightChannel=nil;
                if(!ChannelScope()||!tg_auth_store_matches(slot.UTF8String)||channelCursors[requested.key]!=requested){ChannelSchedule();return;}
                if(committed){
                    requested.pts=nextPTS;requested.storedHash=hash;requested.persisted=YES;requested.failures=0;
                    if(!final)requested.dirty=YES;
                    requested.due=ChannelNow()+(requested.dirty?0.25:MAX(0.25,(double)TGChannelDelay(final,timeout)));
                    TGUpdatesChannelPeers(reply[@"chats"]);
                    if(events.count||tooLong)Deliver(@{@"changed":@YES,@"events":events,@"channelKey":requested.key,@"channelResync":@(tooLong)},jid);
                    NSLog(@"[ChannelSync] %@ pts=%u final=%d events=%lu",kind,nextPTS,final,(unsigned long)events.count);
                }else{
                    requested.dirty=YES;requested.failures=MIN(requested.failures+1,6u);
                    requested.due=ChannelNow()+MIN(300.0,5.0*(1u<<requested.failures));
                    NSLog(@"[ChannelSync] RPC/PTS/storage retry (%d)",rpcError);
                }
                ChannelSchedule();
            };
            if(!valid){finish(NO,nil);return;}
            NSDictionary *delivery=(events.count||tooLong)?@{@"changed":@YES,@"events":events,@"peers":reply[@"chats"]?:@[],@"channelKey":requested.key,@"channelResync":@(tooLong)}:nil;
            if(requested.persisted&&requested.storedHash==hash&&nextPTS==pts&&!delivery){finish(YES,nil);return;}
            TGSyncStore(requested.key,before,@{@"pts":@(nextPTS),@"hash":@(hash)},delivery,^(BOOL ok,NSNumber *jid){if(!ok)requested.checked=NO;finish(ok,jid);});
        });
    }});
}
@interface TGChannelClock : NSObject
- (void)fire:(NSTimer *)t;
@end
@implementation TGChannelClock
- (void)fire:(NSTimer *)t{(void)t;channelTimer=nil;ChannelTick();}
@end
static TGChannelClock *channelClock;
static void ChannelSchedule(void){
    if(!syncReady||!ChannelScope()||channelBusy){[channelTimer invalidate];channelTimer=nil;return;}
    NSTimeInterval due=DBL_MAX,now=ChannelNow();
    for(TGChannelCursor *c in channelCursors.allValues)if(ChannelEligible(c))due=MIN(due,[c.key isEqual:visibleChannel]?c.due:MAX(c.due,backgroundNextAt));
    if(due==DBL_MAX){[channelTimer invalidate];channelTimer=nil;return;}
    if(!channelClock)channelClock=[TGChannelClock new];
    NSTimeInterval delay=MAX(0.25,due-now);
    if([UIApplication sharedApplication].applicationState!=UIApplicationStateActive)delay=MAX(5,delay);
    if(channelTimer&&[channelTimer.fireDate timeIntervalSinceNow]<=delay+0.05)return;
    [channelTimer invalidate];
    channelTimer=[NSTimer scheduledTimerWithTimeInterval:delay target:channelClock selector:@selector(fire:) userInfo:nil repeats:NO];
}
static void ChannelStop(void){
    [channelTimer invalidate];channelTimer=nil;[channelCursors removeAllObjects];visibleChannel=nil;inflightChannel=nil;channelSlot=nil;
}
