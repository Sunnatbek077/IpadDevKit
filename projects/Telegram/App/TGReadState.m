#import "TGReadState.h"
#include "TG29ReadPolicy.h"
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#import "TGInputPeer.h"
#import "TGSchemaDecoder.h"
#import "TGUpdateService.h"
#import <UIKit/UIKit.h>
#include "auth_store.h"
#include "rpc.h"
#include "tl.h"
#include <unistd.h>
extern void TGUpdatesWake(void);
NSString * const TGReadStateNotification=@"TGReadStateNotification";
static NSMutableDictionary *inbox,*outbox,*counts,*typing,*pending,*manualPending,*manualCleared;
static NSString *readSlot;
static void Init(void){
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    if(readSlot&&[readSlot isEqual:slot])return;
    readSlot=[slot copy];inbox=[NSMutableDictionary new];outbox=[NSMutableDictionary new];counts=[NSMutableDictionary new];typing=[NSMutableDictionary new];pending=[NSMutableDictionary new];manualPending=[NSMutableDictionary new];manualCleared=[NSMutableDictionary new];
}
static NSString *PeerKey(NSDictionary *p){if([p[@"_"] isEqual:@"peerUser"])return [NSString stringWithFormat:@"user:%@",p[@"user_id"]];if([p[@"_"] isEqual:@"peerChat"])return [NSString stringWithFormat:@"chat:%@",p[@"chat_id"]];if([p[@"_"] isEqual:@"peerChannel"])return [NSString stringWithFormat:@"channel:%@",p[@"channel_id"]];return nil;}
NSString * const TGVoiceReceiptNotification=@"TGVoiceReceiptNotification";
static NSMutableOrderedSet *voiceRead;
static NSMutableSet *voicePending;
static NSString *voiceSlot;
static NSString *VoiceSlot(void){return [NSString stringWithUTF8String:tg_auth_store_slot()];}
static void VoiceInit(void){NSString *slot=VoiceSlot();if(![voiceSlot isEqual:slot]){voiceSlot=[slot copy];voiceRead=[NSMutableOrderedSet new];voicePending=[NSMutableSet new];}}
static NSString *VoiceKey(NSString *peer,uint32_t mid){if(!mid||!peer.length)return nil;return [NSString stringWithFormat:@"%@:%u",[peer hasPrefix:@"channel:"]?peer:@"common",mid];}
static BOOL VoiceRemember(NSString *key){if(!key||[voiceRead containsObject:key])return NO;[voiceRead addObject:key];if(voiceRead.count>4096)[voiceRead removeObjectAtIndex:0];return YES;}
static void VoiceNotify(void){[[NSNotificationCenter defaultCenter] postNotificationName:TGVoiceReceiptNotification object:nil];}
BOOL TGVoiceUnread(NSDictionary *row,NSDictionary *dialog){
    if((![row[@"document"][@"tgVoice"] boolValue]&&![row[@"document"][@"tgRoundVideo"] boolValue])||![row[@"tgMediaUnread"] boolValue]||[dialog[@"peer"][@"self"] boolValue]||row[@"tgUploadToken"])return NO;
    VoiceInit();NSString *key=VoiceKey(dialog[@"peerKey"],[row[@"id"] unsignedIntValue]);return key&&![voiceRead containsObject:key];
}
static void VoiceEvents(NSArray *events){VoiceInit();BOOL changed=NO;for(NSDictionary *e in events){if(![e isKindOfClass:[NSDictionary class]])continue;NSString *kind=e[@"_"];BOOL channel=[kind isEqual:@"updateChannelReadMessagesContents"];if(!channel&&![kind isEqual:@"updateReadMessagesContents"])continue;if(channel&&!e[@"channel_id"])continue;NSString *peer=channel?[NSString stringWithFormat:@"channel:%@",e[@"channel_id"]]:@"common";if(![e[@"messages"] isKindOfClass:[NSArray class]])continue;for(NSNumber *mid in e[@"messages"])if([mid isKindOfClass:[NSNumber class]])changed=VoiceRemember(VoiceKey(peer,mid.unsignedIntValue))||changed;}if(changed)VoiceNotify();}
static void Notify(NSString *key){if(key)[[NSNotificationCenter defaultCenter] postNotificationName:TGReadStateNotification object:key];}
static void Advance(NSMutableDictionary *map,NSString *key,uint32_t mid){if(key&&mid>[map[key] unsignedIntValue])map[key]=@(mid);}
void TGReadSeed(NSDictionary *row){Init();NSString *key=row[@"peerKey"];if(!key)return;NSString *slot=[readSlot copy];uint32_t oldIn=[inbox[key] unsignedIntValue],oldOut=[outbox[key] unsignedIntValue];Advance(inbox,key,[row[@"readInbox"] unsignedIntValue]);Advance(outbox,key,[row[@"readOutbox"] unsignedIntValue]);if(oldIn<[inbox[key] unsignedIntValue]||oldOut<[outbox[key] unsignedIntValue])dispatch_async(dispatch_get_main_queue(),^{if(tg_auth_store_matches(slot.UTF8String))Notify(key);});}
uint32_t TGReadOutbox(NSDictionary *row){TGReadSeed(row);return [outbox[row[@"peerKey"]?:@""] unsignedIntValue];}
NSString *TGTypingText(NSString *key){Init();return [typing[key?:@""] doubleValue]>[NSDate timeIntervalSinceReferenceDate]?@"typing…":nil;}
NSDictionary *TGReadMerge(NSDictionary *row){
    TGReadSeed(row);NSString *key=row[@"peerKey"];if(!key)return row;
    uint32_t top=[row[@"topMessage"] unsignedIntValue],read=[inbox[key] unsignedIntValue];
    NSNumber *unread=row[@"unread"];NSString *unreadText=row[@"unreadText"];NSNumber *mark=row[@"tgFolderUnreadMark"];
    if(top&&read>=top){unread=@0;unreadText=@"";}
    else if(counts[key]&&[counts[key][@"max"] unsignedIntValue]>[row[@"readInbox"] unsignedIntValue]){
        NSUInteger n=[counts[key][@"count"] unsignedIntegerValue];unread=@(n);
        unreadText=n?[NSString stringWithFormat:@"%lu",(unsigned long)n]:@"";
    }
    if(manualCleared[key]&&top<=[manualCleared[key] unsignedIntValue])mark=@NO;
    NSNumber *inValue=@(read),*outValue=@([outbox[key] unsignedIntValue]);
    if([row[@"readInbox"] isEqual:inValue]&&[row[@"readOutbox"] isEqual:outValue]&&
       (unread==row[@"unread"]||[unread isEqual:row[@"unread"]])&&
       (unreadText==row[@"unreadText"]||[unreadText isEqual:row[@"unreadText"]])&&
       (mark==row[@"tgFolderUnreadMark"]||[mark isEqual:row[@"tgFolderUnreadMark"]]))return row;
    NSMutableDictionary *r=[row mutableCopy];r[@"readInbox"]=inValue;r[@"readOutbox"]=outValue;
    if(unread)r[@"unread"]=unread;if(unreadText)r[@"unreadText"]=unreadText;if(mark)r[@"tgFolderUnreadMark"]=mark;
    return r;
}
NSDictionary *TGReadDecorate(NSDictionary *row){NSDictionary *base=TGReadMerge(row);NSNumber *optimistic=manualPending[row[@"peerKey"]?:@""];
    NSNumber *bulk=row[@"tg49ReadThrough"];
    if(TG29VisualReadCovers(optimistic!=nil,optimistic.unsignedIntValue,[row[@"topMessage"] unsignedIntValue])||TG29VisualReadCovers(bulk!=nil,bulk.unsignedIntValue,[row[@"topMessage"] unsignedIntValue])){NSMutableDictionary *visual=[base mutableCopy];visual[@"unread"]=@0;visual[@"unreadText"]=@"";visual[@"tgFolderUnreadMark"]=@NO;base=visual;}
    NSString *t=TGTypingText(row[@"peerKey"]);if(!t)return base;NSMutableDictionary *r=[base mutableCopy];r[@"displayPreview"]=t;return r;}
static void VisualNotify(NSString *key){if(key)[[NSNotificationCenter defaultCenter] postNotificationName:TGReadStateNotification object:key userInfo:@{@"visualOnly":@YES}];}
void TG29ReadBegin(NSDictionary *row){Init();NSString *key=row[@"peerKey"];if(!key)return;manualPending[key]=row[@"topMessage"]?:@0;VisualNotify(key);}
void TG29ReadFinish(NSDictionary *row,BOOL historyOK,BOOL markOK){Init();NSString *key=row[@"peerKey"];if(!key)return;uint32_t mid=[row[@"topMessage"] unsignedIntValue];[manualPending removeObjectForKey:key];if(historyOK){Advance(inbox,key,mid);if([counts[key][@"max"] unsignedIntValue]<=mid)[counts removeObjectForKey:key];}if(markOK)manualCleared[key]=@(mid);Notify(key);}
void TG29UnreadReset(NSDictionary *row){Init();NSString *key=row[@"peerKey"];if(key){[manualCleared removeObjectForKey:key];Notify(key);}}
void TGReadEvents(NSArray *events){Init();VoiceEvents(events);for(NSDictionary *e in events){if(![e isKindOfClass:[NSDictionary class]])continue;NSString *k=e[@"_"];NSString *key=PeerKey(e[@"peer"]);if(!key&&[e[@"peer"] isKindOfClass:[NSDictionary class]])key=PeerKey(e[@"peer"][@"peer"]);if(e[@"channel_id"])key=[NSString stringWithFormat:@"channel:%@",e[@"channel_id"]];else if([k isEqual:@"updateUserTyping"])key=[NSString stringWithFormat:@"user:%@",e[@"user_id"]];else if([k isEqual:@"updateChatUserTyping"])key=[NSString stringWithFormat:@"chat:%@",e[@"chat_id"]];if(!key)continue;if([k isEqual:@"updateDialogUnreadMark"]){if([e[@"unread"] boolValue])[manualCleared removeObjectForKey:key];Notify(key);continue;}uint32_t mid=[e[@"max_id"] unsignedIntValue];if([k isEqual:@"updateReadHistoryOutbox"]||[k isEqual:@"updateReadChannelOutbox"]){Advance(outbox,key,mid);Notify(key);}else if([k isEqual:@"updateReadHistoryInbox"]||[k isEqual:@"updateReadChannelInbox"]){if(mid>=[inbox[key] unsignedIntValue]&&e[@"still_unread_count"])counts[key]=@{@"max":@(mid),@"count":e[@"still_unread_count"]};Advance(inbox,key,mid);Notify(key);}else if([k isEqual:@"updateUserTyping"]||[k isEqual:@"updateChatUserTyping"]||[k isEqual:@"updateChannelUserTyping"]){NSString *a=e[@"action"][@"_"];if([a isEqual:@"sendMessageCancelAction"]){[typing removeObjectForKey:key];Notify(key);}else if([a isEqual:@"sendMessageTypingAction"]){double expiry=[NSDate timeIntervalSinceReferenceDate]+6;typing[key]=@(expiry);Notify(key);NSString *slot=[readSlot copy];dispatch_after(dispatch_time(DISPATCH_TIME_NOW,6*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(tg_auth_store_matches(slot.UTF8String)&&[typing[key] doubleValue]<=expiry){[typing removeObjectForKey:key];Notify(key);}});}}}}
// Called only for already authenticated unsolicited update envelopes. No session mutation.
void TGReadRawUpdate(const uint8_t *data,size_t size){@autoreleasepool{if(size>262144)return;TGSchemaDecoder *d=[TGSchemaDecoder new];NSDictionary *obj=[d decodeData:[NSData dataWithBytes:data length:size] type:@"Updates"];if(![obj isKindOfClass:[NSDictionary class]])return;NSArray *events=obj[@"updates"];if(!events&&obj[@"update"])events=@[obj[@"update"]];NSString *slot=VoiceSlot();if(events.count)dispatch_async(dispatch_get_main_queue(),^{if(tg_auth_store_matches(slot.UTF8String)){TGUpdatesChannelHints(events);TGUpdatesChannelPeers(obj[@"chats"]);NSMutableArray *immediate=[NSMutableArray new];for(NSDictionary *e in events)if(![e[@"pts_count"] unsignedIntValue]) [immediate addObject:e];TGReadEvents(immediate);TGUpdatesWake();}});}}
static bool Decode(const uint8_t *data,size_t size,void *context){TLReader r;tl_reader_init(&r,data,size);uint32_t kind,a,b;if(!tl_read_u32(&r,&kind))return false;BOOL affected=*(BOOL *)context;if(affected)return kind==0x84d19185u&&tl_read_u32(&r,&a)&&tl_read_u32(&r,&b)&&!tl_reader_remaining(&r);return kind==0x997275b5u&&!tl_reader_remaining(&r);}
static void Request(NSDictionary *row,uint32_t mid,BOOL isTyping,BOOL action,void (^completion)(BOOL)){NSString *slot=VoiceSlot();NSTimeInterval queued=[NSDate timeIntervalSinceReferenceDate];TGNetworkBackground(^{@autoreleasepool{if(isTyping&&[NSDate timeIntervalSinceReferenceDate]-queued>4)return;TGAuthKey auth={0};TGRPCClient c={0};int fd=-1;int64_t clock=0;BOOL ok=NO;BOOL channel=[row[@"peerKey"] hasPrefix:@"channel:"];BOOL affected=!channel&&!isTyping;uint8_t body[128];TLWriter w;tl_writer_init(&w,body,sizeof(body));if(!tg_auth_store_matches(slot.UTF8String))goto cleanup;if(isTyping){if(!tl_write_u32(&w,0x58943ee2u)||!tl_write_u32(&w,0)||!TGWriteInputPeer(&w,row)||!tl_write_u32(&w,action?0x16bf744eu:0xfd5ec8f5u))goto cleanup;}else if(channel){NSDictionary *p=row[@"peer"];if(!p[@"id"]||!p[@"access_hash"]||!tl_write_u32(&w,0xcc104937u)||!tl_write_u32(&w,0xf35aec28u)||!tl_write_u64(&w,[p[@"id"] unsignedLongLongValue])||!tl_write_u64(&w,[p[@"access_hash"] unsignedLongLongValue])||!tl_write_u32(&w,mid))goto cleanup;}else if(!tl_write_u32(&w,0x0e306d3au)||!TGWriteInputPeer(&w,row)||!tl_write_u32(&w,mid))goto cleanup;if(tg_auth_store_load(&auth,&clock)!=TG_STORE_OK)goto cleanup;fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&c,fd,&auth,clock)||!tg_auth_store_matches(slot.UTF8String))goto cleanup;ok=tg_rpc_call(&c,body,w.offset,Decode,&affected);if(!ok&&!isTyping)NSLog(@"[ReadState] readHistory failed: %s",c.last_error);if(c.usable&&tg_auth_store_matches(slot.UTF8String))tg_rpc_persist(&c);cleanup: if(fd>=0)TGSharedClear(&c);tg_auth_clear(&auth);if(fd>=0)close(fd);dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(ok);});}});}
void TGReadVisible(NSDictionary *row,uint32_t mid){
    Init();TGReadSeed(row);NSString *key=row[@"peerKey"],*slot=[readSlot copy];if(!key||!mid||mid<=[inbox[key] unsignedIntValue])return;
    if(pending[key]){pending[key]=@(TG29ReadWatermark([pending[key] unsignedIntValue],mid));return;}
    pending[key]=@(mid);Request(row,mid,NO,NO,^(BOOL ok){
        if(!tg_auth_store_matches(slot.UTF8String))return;Init();
        uint32_t next=[pending[key] unsignedIntValue];[pending removeObjectForKey:key];
        if(ok){Advance(inbox,key,mid);if([counts[key][@"max"] unsignedIntValue]<=mid)[counts removeObjectForKey:key];Notify(key);TGUpdatesWake();if(next>mid)TGReadVisible(row,next);}
    });
}
void TGTypingSend(NSDictionary *row,BOOL action){if(!row[@"peerKey"]||[row[@"peer"][@"self"] boolValue]||[row[@"peer"][@"broadcast"] boolValue])return;Request(row,0,YES,action,nil);}

// Only actual successful playback initiates content receipts; download/prefetch do not.
void TGVoicePlaybackStarted(NSDictionary *doc){
    NSString *slot=doc[@"tgVoiceReceiptSlot"];NSDictionary *dialog=doc[@"tgOriginDialog"];
    if((![doc[@"tgVoice"] boolValue]&&![doc[@"tgRoundVideo"] boolValue])||![doc[@"tgVoiceReceiptEligible"] boolValue]||!slot.length||!tg_auth_store_matches(slot.UTF8String))return;
    VoiceInit();uint32_t mid=[doc[@"tgOriginMessage"] unsignedIntValue];NSString *peer=dialog[@"peerKey"],*key=VoiceKey(peer,mid);
    if(!key||[voiceRead containsObject:key]||[voicePending containsObject:key]||voicePending.count>=64)return;
    [voicePending addObject:key];BOOL channel=[peer hasPrefix:@"channel:"];NSDictionary *p=dialog[@"peer"];
    dispatch_async(TGNetworkQueue(),^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient c={0};int fd=-1;int64_t clock=0;BOOL ok=NO,affected=!channel;uint8_t body[64];TLWriter w;tl_writer_init(&w,body,sizeof(body));
        if(!tg_auth_store_matches(slot.UTF8String))goto finish;
        if(!tl_write_u32(&w,channel?0xeab5dc38u:0x36a73f77u))goto finish;
        if(channel&&(!p[@"id"]||!p[@"access_hash"]||!tl_write_u32(&w,0xf35aec28u)||!tl_write_u64(&w,[p[@"id"] unsignedLongLongValue])||!tl_write_u64(&w,[p[@"access_hash"] unsignedLongLongValue])))goto finish;
        if(!tl_write_u32(&w,0x1cb5c415u)||!tl_write_u32(&w,1)||!tl_write_u32(&w,mid))goto finish;
        if(tg_auth_store_load(&auth,&clock)!=TG_STORE_OK)goto finish;
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&c,fd,&auth,clock)||!tg_auth_store_matches(slot.UTF8String))goto finish;
        ok=tg_rpc_call(&c,body,w.offset,Decode,&affected);
        if(c.usable&&tg_auth_store_matches(slot.UTF8String))tg_rpc_persist(&c);
    finish: if(fd>=0){TGSharedClear(&c);close(fd);}tg_auth_clear(&auth);
        dispatch_async(dispatch_get_main_queue(),^{if(!tg_auth_store_matches(slot.UTF8String))return;VoiceInit();[voicePending removeObject:key];if(ok){VoiceRemember(key);VoiceNotify();TGUpdatesWake();}});
    }});
}
