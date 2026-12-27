#import "TGManagement53126.h"
#import <objc/runtime.h>
#import "TGContextMenu.h"
#import "TGPerf5316.h"
#import "TGChatManagement53119.h"
#import "TGChatManagementWire53119.h"
#import "TGCallHistoryWire53122.h"
#import "TGSearch53123.h"
#import "TGSearch53123Wire.h"
#import "TGConversationController.h"
#import "TGPeerProfile.h"
#import "TGForum.h"
#import "TGAdvancedMessage.h"
#import "TGAppearance.h"
#import "TGChatAvatarService.h"
#import "TGAvatarRenderer.h"
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#import "TGInputPeer.h"
#import "TGNetworkQueue.h"
#import "TGReadRPC53153.h"
#import "TGSharedConnection.h"
#import "TGSchemaDecoder.h"
#import "TGLocalCache.h"
#import "TGUpdateService.h"
#import "TGReadState.h"
#include "TG29ReadPolicy.h"
#include "TG48ReadPolicy.h"
#import "TGBotService.h"
#include "auth_store.h"
#include "rpc.h"
#include <unistd.h>

extern void TGUpdatesWake(void);
NSString *const TGCMHistoryCleared=@"TGCMHistoryCleared";
NSString *const TG24DialogChanged=@"TG24DialogChanged";
NSString *const TGCMContactsChanged=@"TGCMContactsChanged";
NSString *TGCMCurrentSlot(void){const char *s=tg_auth_store_slot();return s?[NSString stringWithUTF8String:s]:nil;}
BOOL TGCMSlotValid(NSString *s){return s.length&&!tg_auth_store_disabled()&&tg_auth_store_matches(s.UTF8String);}
void TGCMShowError(UIViewController *c,NSString *error){if(!c.view.window||c.presentedViewController)return;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Telegram" message:error preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[c presentViewController:a animated:YES completion:nil];}
@interface TGCMResult : NSObject
@property(nonatomic,strong) id value;
@property(nonatomic,copy) NSString *type;
@end
// Tab roots may be nested in a UISplitViewController; compare the actual tab child.
static BOOL TG93SelectedBranch(UIViewController *owner) {
    UITabBarController *tab=owner.tabBarController;
    if(!tab)return NO;
    UIViewController *branch=owner;
    while(branch.parentViewController&&branch.parentViewController!=tab)branch=branch.parentViewController;
    return branch.parentViewController==tab&&tab.selectedViewController==branch;
}

@implementation TGCMResult
@end
static bool Decode(const uint8_t *p,size_t n,void *ctx){TGCMResult *r=(__bridge TGCMResult *)ctx;TGSchemaDecoder *decoder=[TGSchemaDecoder new];r.value=[decoder decodeData:[NSData dataWithBytes:p length:n] type:r.type];if([r.type isEqual:@"messages.AvailableReactions"]){TGPerfMetric(@"reaction66_rpc_bytes",n);TGPerfMetric(@"reaction66_rpc_decode_ok",r.value?1:0);}if(!r.value)NSLog(@"[ChatManagement] %@ decode failed: %@",r.type,decoder.error);return r.value!=nil;}
typedef void (^RPCDone)(id,NSString *);
static NSData *Body(TLWriter *w,BOOL ok){return ok&&!w->error?[NSData dataWithBytes:w->data length:w->offset]:nil;}
static void RPC(NSData *body,NSString *type,NSString *slot,BOOL mutation,RPCDone done){
    dispatch_block_t work=^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient c={0};int fd=-1;int64_t clock=0;BOOL sent=NO;
        NSString *error=mutation?@"Request unconfirmed. Refresh before retrying.":@"Request failed.";TGCMResult *r=[TGCMResult new];r.type=type;
        if(!body.length||!TGCMSlotValid(slot)||!TGAdvancedLayerSupported()){error=@"Invalid request or account changed";goto end;}
        if(tg_auth_store_load(&auth,&clock)!=TG_STORE_OK)goto end;
        if(!TGCMSlotValid(slot))goto end;
        fd=mutation?TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10):TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&c,fd,&auth,clock)||!TGCMSlotValid(slot))goto end;
        tg_auth_clear(&auth);sent=YES;
        if((mutation?tg_rpc_call:TG53ReadRPC)(&c,body.bytes,body.length,Decode,(__bridge void *)r)){
            if([type isEqual:@"Bool"]&&(![r.value isKindOfClass:[NSNumber class]]||![r.value boolValue]))error=@"Server rejected the request";else error=nil;
        }else if(c.last_error[0])error=[NSString stringWithUTF8String:c.last_error];
    end:
        if(c.usable&&TGCMSlotValid(slot))tg_rpc_persist(&c);
        if(fd>=0){TGSharedClear(&c);close(fd);}tg_auth_clear(&auth);
        dispatch_async(dispatch_get_main_queue(),^{BOOL valid=TGCMSlotValid(slot);if(valid&&sent&&mutation)TGUpdatesWake();if(done)done(valid?r.value:nil,valid?error:@"Account changed");});
    }};
    if(mutation)TGNetworkUrgent(work);else TGNetworkBackground(work);
}
void TG26RawRPC(NSData *body,NSString *type,NSString *slot,BOOL mutation,void (^done)(id,NSString *)){RPC(body,type,slot,mutation,done);}
static BOOL IsUser(NSDictionary *row){NSDictionary *p=row[@"peer"];return [row[@"peerKey"] hasPrefix:@"user:"]&&[p[@"_"] isEqual:@"user"]&&[p[@"id"] unsignedLongLongValue]&&p[@"access_hash"]&&![p[@"min"] boolValue]&&![p[@"self"] boolValue]&&![p[@"deleted"] boolValue];}
static BOOL InputUser(TLWriter *w,NSDictionary *row){return IsUser(row)&&TGCMInputUser(w,[row[@"peer"][@"id"] unsignedLongLongValue],[row[@"peer"][@"access_hash"] unsignedLongLongValue]);}
static BOOL InputChannel(TLWriter *w,NSDictionary *row){NSDictionary *p=row[@"peer"];return [row[@"peerKey"] hasPrefix:@"channel:"]&&p[@"access_hash"]&&TGCMInputChannel(w,[p[@"id"] unsignedLongLongValue],[p[@"access_hash"] unsignedLongLongValue]);}
static BOOL DialogPeer(TLWriter *w,NSDictionary *row){return tl_write_u32(w,TGCM_DIALOG_PEER)&&TGWriteInputPeer(w,row);}
static NSDictionary *PeerRow(NSDictionary *p){
    if(![p isKindOfClass:[NSDictionary class]])return nil;
    NSString *t=p[@"_"],*prefix=[t isEqual:@"user"]?@"user":[t isEqual:@"channel"]?@"channel":[t isEqual:@"chat"]?@"chat":nil;
    if(!prefix||![p[@"id"] unsignedLongLongValue]||[p[@"min"] boolValue]||[p[@"deleted"] boolValue]||[p[@"kicked"] boolValue])return nil;
    if(![prefix isEqual:@"chat"]&&!p[@"access_hash"]&&![p[@"self"] boolValue])return nil;
    NSString *key=[NSString stringWithFormat:@"%@:%@",prefix,p[@"id"]];
    NSString *name=[prefix isEqual:@"user"]?[[NSString stringWithFormat:@"%@ %@",p[@"first_name"]?:@"",p[@"last_name"]?:@""] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]:p[@"title"];
    if(!name.length)name=p[@"username"];if(!name.length)name=@"Unknown";
    NSString *detail=[p[@"username"] length]?[NSString stringWithFormat:@"@%@",p[@"username"]]:p[@"phone"]?:@"";
    return @{@"peerKey":key,@"peer":p,@"name":name,@"displayName":name,@"kind":[prefix isEqual:@"user"]?@"Private chat":@"Group",@"preview":detail,@"displayPreview":detail,@"initial":[name substringWithRange:[name rangeOfComposedCharacterSequenceAtIndex:0]],@"date":@0,@"topMessage":@0,@"unread":@0};
}
static NSDictionary *PeerMap(id result){NSMutableDictionary *m=[NSMutableDictionary new];if(![result isKindOfClass:[NSDictionary class]])return m;for(NSString *list in @[@"users",@"chats"])for(id p in result[list]){NSDictionary *r=PeerRow(p);if(r)m[r[@"peerKey"]]=r;}return m;}
static void ClearInvalidate(NSDictionary *row,NSString *slot,uint32_t maxID,TGCMCompletion done){
    if(!TGCMSlotValid(slot)){done(@"Account changed");return;}NSString *key=row[@"peerKey"];
    TGCacheClearThrough(key,maxID,slot,^(BOOL saved){
        if(!TGCMSlotValid(slot)){done(@"Account changed");return;}
        [[NSNotificationCenter defaultCenter] postNotificationName:TGCMHistoryCleared object:key userInfo:@{@"slot":slot,@"maxID":@(maxID)}];
        if(!saved){TGCacheWrite([@"history:v5198:" stringByAppendingString:key],@[]);TGCacheWrite([@"pins:v5191:" stringByAppendingString:key],@[]);}
        done(saved?nil:@"Server cleared history, but local cache verification failed. Refresh before reopening.");
    });
}
static void ClearLoop(NSDictionary *row,NSString *slot,uint32_t maxID,NSUInteger attempt,BOOL deleteDialog,BOOL revoke,TGCMCompletion done){
    if(!TGCMSlotValid(slot)||!maxID||attempt>=32){
        if(attempt&&TGCMSlotValid(slot)){NSString *key=row[@"peerKey"];TGCacheWrite([@"history:v5198:" stringByAppendingString:key],@[]);TGCacheWrite([@"pins:v5191:" stringByAppendingString:key],@[]);[[NSNotificationCenter defaultCenter] postNotificationName:TGUpdateNotification object:nil userInfo:@{@"channelKey":key,@"globalResync":@YES,@"changed":@YES}];}
        done(@"History clear incomplete; refresh before retrying.");return;
    }
    uint8_t b[128];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL channel=[row[@"peerKey"] hasPrefix:@"channel:"];
    BOOL ok=(deleteDialog?TG24DeleteHead(&w,revoke):TGCMClearHead(&w,channel))&&(channel?InputChannel(&w,row):TGWriteInputPeer(&w,row))&&tl_write_u32(&w,maxID);
    RPC(Body(&w,ok),channel?@"Updates":@"messages.AffectedHistory",slot,YES,^(id value,NSString *error){
        if(error){if(attempt&&TGCMSlotValid(slot)){NSString *key=row[@"peerKey"];TGCacheWrite([@"history:v5198:" stringByAppendingString:key],@[]);TGCacheWrite([@"pins:v5191:" stringByAppendingString:key],@[]);[[NSNotificationCenter defaultCenter] postNotificationName:TGUpdateNotification object:nil userInfo:@{@"channelKey":key,@"globalResync":@YES,@"changed":@YES}];}done(error);return;}
        if(!channel&&[value[@"offset"] intValue]>0){ClearLoop(row,slot,maxID,attempt+1,deleteDialog,revoke,done);return;}
        ClearInvalidate(row,slot,maxID,done);
    });
}
static void Clear(NSDictionary *row,NSString *slot,BOOL deleteDialog,BOOL revoke,TGCMCompletion done){
    // Limit deletion to the selected snapshot, never include newer incoming messages.
    uint32_t maxID=[row[@"topMessage"] unsignedIntValue];if(!maxID||maxID>INT32_MAX){done(@"No valid loaded history to clear");return;}
    uint8_t b[128];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=tl_write_u32(&w,TGCM_PEER_DIALOGS)&&tl_write_vector(&w,1)&&DialogPeer(&w,row);
    RPC(Body(&w,ok),@"messages.PeerDialogs",slot,NO,^(id value,NSString *error){
        if(error){done(error);return;}
        BOOL found=NO;for(NSDictionary *d in value[@"dialogs"])if([TGAdvancedPeerKey(d[@"peer"]) isEqual:row[@"peerKey"]]){found=YES;break;}
        if(!found){done(@"Dialog no longer available");return;}ClearLoop(row,slot,maxID,0,deleteDialog,revoke,done);
    });
}
static void MoveTop(NSDictionary *row,NSString *slot,TGCMCompletion done){
    uint32_t folder=[row[@"tgFolderArchive"] boolValue]?1:0;uint8_t b[8];TLWriter w;tl_writer_init(&w,b,sizeof(b));
    BOOL ok=tl_write_u32(&w,TGCM_GET_PINNED)&&tl_write_u32(&w,folder);
    RPC(Body(&w,ok),@"messages.PeerDialogs",slot,NO,^(id value,NSString *error){
        if(error){done(error);return;}NSDictionary *map=PeerMap(value);NSMutableArray *order=[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];BOOL found=NO;
        for(NSDictionary *d in value[@"dialogs"]){if(![d[@"_"] isEqual:@"dialog"]||![d[@"pinned"] boolValue])continue;NSString *key=TGAdvancedPeerKey(d[@"peer"]);NSDictionary *r=key?map[key]:nil;if(!r||[seen containsObject:key]){done(@"Pinned list contains an unavailable peer; no reorder performed");return;}[seen addObject:key];if([key isEqual:row[@"peerKey"]]){found=YES;[order insertObject:r atIndex:0];}else [order addObject:r];}
        if(!found||order.count>256){done(@"Pinned list changed; refresh first");return;}
        uint8_t req[16384];TLWriter out;tl_writer_init(&out,req,sizeof(req));BOOL valid=TGCMReorderHead(&out,folder,(uint32_t)order.count);for(NSDictionary *r in order)valid=valid&&DialogPeer(&out,r);
        RPC(Body(&out,valid),@"Bool",slot,YES,^(id result,NSString *err){(void)result;done(err);});
    });
}
static void Mark(NSDictionary *row,NSString *slot,BOOL unread,TGCMCompletion done){
    uint8_t b[128];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=TGCMDialogHead(&w,TGCM_UNREAD,unread)&&TGWriteInputPeer(&w,row);
    RPC(Body(&w,ok),@"Bool",slot,YES,^(id result,NSString *error){(void)result;if(error){done(error);return;}
        uint8_t q[8];TLWriter check;tl_writer_init(&check,q,sizeof(q));BOOL valid=tl_write_u32(&check,TGCM_GET_UNREAD)&&tl_write_u32(&check,0);
        RPC(Body(&check,valid),@"Vector<DialogPeer>",slot,NO,^(id marks,NSString *err){
            if(err){done(@"Unread change accepted; verification unavailable. Refresh.");return;}BOOL present=NO;for(NSDictionary *d in marks)if([TGAdvancedPeerKey(d[@"peer"]) isEqual:row[@"peerKey"]]){present=YES;break;}
            done(present==unread?nil:@"Unread state changed on server; refresh.");
        });
    });
}
static BOOL TG24RegularPeer(NSDictionary *row){
    NSDictionary *p=row[@"peer"];NSString *key=row[@"peerKey"];
    if(![key isKindOfClass:[NSString class]]||![p isKindOfClass:[NSDictionary class]]||![p[@"id"] unsignedLongLongValue]||[p[@"min"] boolValue]||[p[@"deleted"] boolValue])return NO;
    NSString *prefix=[key componentsSeparatedByString:@":"].firstObject;if(![key isEqual:[NSString stringWithFormat:@"%@:%@",prefix,p[@"id"]]])return NO;
    if([key hasPrefix:@"user:"])return [p[@"_"] isEqual:@"user"]&&([p[@"self"] boolValue]||p[@"access_hash"]!=nil);
    if([key hasPrefix:@"chat:"])return [p[@"_"] isEqual:@"chat"]&&![p[@"deactivated"] boolValue];
    return [key hasPrefix:@"channel:"]&&[p[@"_"] isEqual:@"channel"]&&p[@"access_hash"]!=nil;
}
static void TG24Changed(NSDictionary *row,NSString *slot,BOOL removed){
    if(!TGCMSlotValid(slot))return;
    [[NSNotificationCenter defaultCenter] postNotificationName:TG24DialogChanged object:row[@"peerKey"] userInfo:@{@"slot":slot,@"row":row,@"removed":@(removed)}];
}
static void TG24RemoveCache(NSDictionary *row,NSString *slot,BOOL purgeHistory,TGCMCompletion done){
    TGCacheRemoveDialog(row[@"peerKey"],slot,purgeHistory,^(BOOL ok){
        if(!TGCMSlotValid(slot)){done(@"Account changed");return;}
        TG24Changed(row,slot,YES);
        // A second queue-ordered sweep follows invalidation of in-memory views,
        // covering cache writes already queued before the confirmed mutation.
        TGCacheRemoveDialog(row[@"peerKey"],slot,purgeHistory,^(BOOL swept){
            done((ok&&swept)?nil:@"Server confirmed the change, but local cache cleanup failed. Refresh before reopening.");
        });
    });
}
static BOOL TG24ContactWire(TLWriter *w,NSDictionary *row){
    return tl_write_u32(w,TGCM_DELETE)&&tl_write_vector(w,1)&&InputUser(w,row);
}
void TGCMPerform(TGCMAction action,NSDictionary *row,NSString *slot,TGCMCompletion done){
    if(!TGCMSlotValid(slot)||!TG24RegularPeer(row)||[row[@"tgGlobalResult"] boolValue]){done(@"Chat or account unavailable");return;}
    if(action==TGCMClear){if([row[@"peerKey"] hasPrefix:@"channel:"]&&(![row[@"peer"][@"megagroup"] boolValue]||[row[@"peer"][@"forum"] boolValue])){done(@"Only ordinary chats and non-forum supergroups supported");return;}Clear(row,slot,NO,NO,done);return;}
    NSDictionary *peer=row[@"peer"];NSString *key=row[@"peerKey"];BOOL user=[key hasPrefix:@"user:"],channel=[key hasPrefix:@"channel:"],selfPeer=[peer[@"self"] boolValue];
    if(action==TGCMDeleteChat||action==TGCMDeleteBoth){
        if(!user||selfPeer||(action==TGCMDeleteBoth&&[peer[@"bot"] boolValue])){done(@"Deletion is not available for this peer");return;}
        Clear(row,slot,YES,action==TGCMDeleteBoth,^(NSString *error){
            if(error){done(error);return;}
            // Only remove cached dialog rows. Confirmed history floor keeps newer messages intact.
            TG24RemoveCache(row,slot,NO,done);
        });return;
    }
    if(action==TGCMRemoveContact||action==TGCMReportSpam||action==TGCMLeave||action==TGCMDeleteGroup){
        uint8_t req[128];TLWriter w;tl_writer_init(&w,req,sizeof(req));BOOL ok=NO;NSString *type=@"Updates";
        if(action==TGCMRemoveContact){ok=IsUser(row)&&[peer[@"contact"] boolValue]&&TG24ContactWire(&w,row);}
        else if(action==TGCMReportSpam){type=@"Bool";ok=[row[@"tg24PolicyVerified"] boolValue]&&[row[@"tg24Full"][@"settings"][@"report_spam"] boolValue]&&!selfPeer&&tl_write_u32(&w,TG24_REPORT_SPAM)&&TGWriteInputPeer(&w,row);}
        else {
            BOOL creator=[peer[@"creator"] boolValue],left=[peer[@"left"] boolValue],destroy=action==TGCMDeleteGroup;
            // Never implicitly transfer ownership. Owner leave requires a separate transfer workflow.
            if(TG24GroupAllowed(user,[row[@"tg24PolicyVerified"] boolValue],creator,left,destroy)){
                if(channel)ok=TG24ChannelAction(&w,destroy,[peer[@"id"] unsignedLongLongValue],[peer[@"access_hash"] unsignedLongLongValue]);
                else {ok=destroy?TG24BasicDelete(&w,[peer[@"id"] unsignedLongLongValue]):TG24BasicLeave(&w,[peer[@"id"] unsignedLongLongValue]);if(destroy)type=@"Bool";}
            }
        }
        RPC(Body(&w,ok),type,slot,YES,^(id result,NSString *error){
            (void)result;if(error){done(error);return;}
            if(action==TGCMLeave||action==TGCMDeleteGroup){TG24RemoveCache(row,slot,YES,done);return;}
            if(action==TGCMRemoveContact)[[NSNotificationCenter defaultCenter] postNotificationName:TGCMContactsChanged object:slot];
            TG24Changed(row,slot,NO);done(nil);
        });return;
    }
    if(action==TGCMBlock||action==TGCMUnblock||action==TGCMMute||action==TGCMUnmute){
        if(selfPeer||((action==TGCMBlock||action==TGCMUnblock)&&(!IsUser(row)||![row[@"tg24PolicyVerified"] boolValue]))){done(@"Action unavailable");return;}
        TGCMCompletion finish=^(NSString *error){if(!TGCMSlotValid(slot)){done(@"Account changed");return;}if(!error){TGUpdatesWake();TG24Changed(row,slot,NO);}done(error);};
        if(action==TGCMBlock||action==TGCMUnblock)TGSetPeerBlocked(row,slot,action==TGCMBlock,finish);else TGSetChatMute(row,slot,action==TGCMMute,finish);
        return;
    }
    if(action==TGCMTop){MoveTop(row,slot,done);return;}
    if(action==TGCMUnread){Mark(row,slot,YES,done);return;}
    if(action==TGCMRead){
        uint32_t mid=[row[@"topMessage"] unsignedIntValue];BOOL marked=[row[@"tgFolderUnreadMark"] boolValue];
        void (^finishMark)(BOOL)=^(BOOL historyOK){
            if(!TGCMSlotValid(slot)){done(@"Account changed");return;}
            if(!marked){TG29ReadFinish(row,historyOK,NO);done(nil);return;}
            uint8_t b[128];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=TGCMDialogHead(&w,TGCM_UNREAD,NO)&&TGWriteInputPeer(&w,row);
            RPC(Body(&w,ok),@"Bool",slot,YES,^(id value,NSString *error){(void)value;if(TGCMSlotValid(slot))TG29ReadFinish(row,historyOK,!error);done(error);});
        };
        if(!TG29ReadNeedsHistory(mid,[row[@"unread"] unsignedIntValue])){if([row[@"unread"] unsignedIntValue]&&!mid){TG29ReadFinish(row,NO,NO);done(@"Missing message watermark");return;}finishMark(NO);return;}
        uint8_t req[128];TLWriter r;tl_writer_init(&r,req,sizeof(req));BOOL channel=[row[@"peerKey"] hasPrefix:@"channel:"];
        BOOL good=tl_write_u32(&r,channel?0xcc104937u:0x0e306d3au)&&(channel?InputChannel(&r,row):TGWriteInputPeer(&r,row))&&tl_write_u32(&r,mid);
        RPC(Body(&r,good),channel?@"Bool":@"messages.AffectedMessages",slot,YES,^(id result,NSString *err){(void)result;if(err){if(TGCMSlotValid(slot))TG29ReadFinish(row,NO,NO);done(err);return;}finishMark(YES);});return;
    }
    if(action!=TGCMArchive&&action!=TGCMUnarchive&&action!=TGCMPin&&action!=TGCMUnpin){done(@"Unknown management action");return;}
    uint8_t b[128];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL archive=action==TGCMArchive||action==TGCMUnarchive;BOOL ok=archive?(TGCMFolderHead(&w)&&TGWriteInputPeer(&w,row)&&tl_write_u32(&w,action==TGCMArchive?1:0)):(TGCMDialogHead(&w,TGCM_PIN,action==TGCMPin)&&TGWriteInputPeer(&w,row));
    RPC(Body(&w,ok),archive?@"Updates":@"Bool",slot,YES,^(id result,NSString *error){(void)result;done(error);});
}

static NSString *Trim(NSString *s){return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]?:@"";}
static BOOL PhoneOK(NSString *s){if(s.length<7||s.length>16||![s hasPrefix:@"+"])return NO;return [[s substringFromIndex:1] rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location==NSNotFound;}
static BOOL NameOK(NSString *s){return s.length&&[s lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=128;}
// UIKit contact form. No address-book access; only explicit submitted fields are sent.
static NSString *TG28Phone(NSString *raw){
    NSMutableString *out=[NSMutableString new];
    NSCharacterSet *separators=[NSCharacterSet characterSetWithCharactersInString:@" -().\u00a0"];
    for(NSUInteger i=0;i<raw.length;i++){unichar c=[raw characterAtIndex:i];if(c>='0'&&c<='9')[out appendFormat:@"%C",c];else if(c=='+'&&!out.length)[out appendString:@"+"];else if(![separators characterIsMember:c])return nil;}
    return PhoneOK(out)?out:nil;
}
@interface TG28ContactForm : UITableViewController <UITextFieldDelegate>
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) NSDictionary *row;
@property(nonatomic,strong) UITextField *first,*last,*phone;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic) BOOL busy;
@end
@implementation TG28ContactForm
- (UITextField *)field:(NSString *)hint text:(NSString *)text phone:(BOOL)phone{
    UITextField *f=[UITextField new];f.placeholder=hint;f.text=text;f.font=[UIFont systemFontOfSize:17];f.clearButtonMode=UITextFieldViewModeWhileEditing;f.delegate=self;f.autocapitalizationType=phone?UITextAutocapitalizationTypeNone:UITextAutocapitalizationTypeWords;f.autocorrectionType=UITextAutocorrectionTypeNo;f.keyboardType=phone?UIKeyboardTypePhonePad:UIKeyboardTypeDefault;f.returnKeyType=UIReturnKeyNext;TGThemeField(f);return f;
}
- (void)viewDidLoad{[super viewDidLoad];self.title=self.row?@"Edit Contact":@"New Contact";TGThemeTable(self.tableView);TGThemeApplyChrome(self);self.tableView.rowHeight=52;
    NSDictionary *peer=self.row[@"peer"];self.first=[self field:@"First name" text:peer[@"first_name"] phone:NO];self.last=[self field:@"Last name (optional)" text:peer[@"last_name"] phone:NO];self.phone=[self field:@"+998 90 123 45 67" text:nil phone:YES];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Save" style:UIBarButtonItemStyleDone target:self action:@selector(save)];
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Cancel" style:UIBarButtonItemStylePlain target:self action:@selector(cancel)];
    self.status=[[UILabel alloc]initWithFrame:CGRectMake(0,0,320,70)];self.status.autoresizingMask=UIViewAutoresizingFlexibleWidth;self.status.numberOfLines=0;self.status.textAlignment=NSTextAlignmentCenter;self.status.font=[UIFont systemFontOfSize:13];self.status.textColor=TGThemeColor(@"secondary");self.tableView.tableFooterView=self.status;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t{(void)t;return self.row?1:2;}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{(void)t;return s?1:2;}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s{(void)t;return s?@"Phone number":@"Name";}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s{(void)t;return s?@"Enter a complete international number, including country code. Only these details are sent to Telegram.":nil;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{(void)t;UITableViewCell *c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];TGThemeCell(c);c.selectionStyle=UITableViewCellSelectionStyleNone;UITextField *f=p.section?self.phone:(p.row?self.last:self.first);f.frame=CGRectInset(c.contentView.bounds,16,0);f.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[c.contentView addSubview:f];return c;}
- (BOOL)textFieldShouldReturn:(UITextField *)f{if(f==self.first)[self.last becomeFirstResponder];else if(f==self.last&&!self.row)[self.phone becomeFirstResponder];else [f resignFirstResponder];return YES;}
- (void)cancel{if(!self.busy)[self.navigationController popViewControllerAnimated:TGThemeMotion()];}
- (void)save{
    if(self.busy||!TGCMSlotValid(self.slot)||self.navigationController.topViewController!=self)return;
    NSString *first=Trim(self.first.text),*last=Trim(self.last.text),*phone=self.row?nil:TG28Phone(Trim(self.phone.text));
    if(!NameOK(first)||[last lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>128||(!self.row&&!phone)){self.status.text=@"Enter a valid name and international phone number.";return;}
    uint8_t bytes[1024];TLWriter w;tl_writer_init(&w,bytes,sizeof(bytes));
    BOOL ok=self.row?(tl_write_u32(&w,TGCM_ADD)&&tl_write_u32(&w,0)&&InputUser(&w,self.row)&&tl_write_string(&w,first.UTF8String)&&tl_write_string(&w,last.UTF8String)&&tl_write_string(&w,"")):TGCMImport(&w,phone.UTF8String,first.UTF8String,last.UTF8String);
    if(!ok||w.error){self.status.text=@"Invalid contact request.";return;}
    [self.view endEditing:YES];self.busy=YES;self.navigationItem.rightBarButtonItem.enabled=NO;self.navigationItem.leftBarButtonItem.enabled=NO;self.first.enabled=self.last.enabled=self.phone.enabled=NO;self.status.text=@"Saving…";
    NSString *slot=self.slot;NSDictionary *row=self.row;__weak TG28ContactForm *weak=self;
    RPC(Body(&w,ok),row?@"Updates":@"contacts.ImportedContacts",slot,YES,^(id result,NSString *error){
        if(!error&&!row&&![result[@"imported"] count])error=[result[@"retry_contacts"] count]?@"Telegram requested retry later.":@"No contact imported. Check the number.";
        if(!error&&TGCMSlotValid(slot)){[[NSNotificationCenter defaultCenter] postNotificationName:TGCMContactsChanged object:slot];if(row)TG24Changed(row,slot,NO);}
        TG28ContactForm *c=weak;if(!c)return;c.busy=NO;c.navigationItem.rightBarButtonItem.enabled=c.navigationItem.leftBarButtonItem.enabled=YES;c.first.enabled=c.last.enabled=c.phone.enabled=YES;c.status.text=error;
        if(!error&&c.navigationController.topViewController==c)[c.navigationController popViewControllerAnimated:TGThemeMotion()];
    });
}
@end
static void TG28OpenContactForm(UIViewController *owner,NSString *slot,NSDictionary *row){
    if(!TGCMSlotValid(slot)||!owner.view.window||owner.navigationController.topViewController!=owner)return;
    [owner.view endEditing:YES];TG28ContactForm *c=[[TG28ContactForm alloc]initWithStyle:UITableViewStyleGrouped];c.slot=slot;c.row=row;[owner.navigationController pushViewController:c animated:TGThemeMotion()];
}
static NSArray *ContactRows(id value){
    if(![value isKindOfClass:[NSDictionary class]]||![value[@"_"] isEqual:@"contacts.contacts"])return nil;
    NSDictionary *map=PeerMap(value);NSMutableArray *a=[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];
    for(NSDictionary *contact in value[@"contacts"]){NSString *key=[NSString stringWithFormat:@"user:%@",contact[@"user_id"]];NSDictionary *r=map[key];if(!r||!IsUser(r)||[seen containsObject:key])continue;[seen addObject:key];[a addObject:r];}
    [a sortUsingComparator:^NSComparisonResult(NSDictionary *x,NSDictionary *y){NSComparisonResult cmp=[x[@"name"] localizedCaseInsensitiveCompare:y[@"name"]];return cmp==NSOrderedSame?[x[@"peerKey"] compare:y[@"peerKey"]]:cmp;}];return a;
}
// Contacts uses the same palette and avatar pipeline as the chat sidebar.
@interface TGCMSearchField : UITextField
@end
@implementation TGCMSearchField
- (CGRect)textRectForBounds:(CGRect)b{return CGRectMake(30,0,MAX(0,CGRectGetWidth(b)-58),CGRectGetHeight(b));}
- (CGRect)editingRectForBounds:(CGRect)b{return [self textRectForBounds:b];}
- (CGRect)placeholderRectForBounds:(CGRect)b{return [self textRectForBounds:b];}
@end

@interface TGCMContactCell : UITableViewCell
@property(nonatomic,strong) UIImageView *avatar;
@property(nonatomic,strong) UILabel *nameLabel;
@property(nonatomic,strong) UILabel *subtitleLabel;
@property(nonatomic,strong) UIButton *addButton;
@property(nonatomic,copy) NSString *avatarKey;
@property(nonatomic,copy) NSString *peerKey;
@property(nonatomic,copy) void (^addAction)(void);
- (void)configure:(NSDictionary *)row saved:(BOOL)saved;
@end
@implementation TGCMContactCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier{
    self=[super initWithStyle:style reuseIdentifier:identifier];if(!self)return nil;
    self.avatar=[UIImageView new];self.avatar.clipsToBounds=YES;self.avatar.contentMode=UIViewContentModeScaleAspectFill;
    self.nameLabel=[UILabel new];self.nameLabel.lineBreakMode=NSLineBreakByTruncatingTail;
    self.subtitleLabel=[UILabel new];self.subtitleLabel.lineBreakMode=NSLineBreakByTruncatingTail;
    self.addButton=[UIButton buttonWithType:UIButtonTypeSystem];[self.addButton setTitle:@"Add" forState:UIControlStateNormal];[self.addButton addTarget:self action:@selector(addTapped) forControlEvents:UIControlEventTouchUpInside];self.addButton.accessibilityLabel=@"Add contact";
    for(UIView *v in @[self.avatar,self.nameLabel,self.subtitleLabel,self.addButton])[self.contentView addSubview:v];
    self.selectedBackgroundView=[UIView new];self.selectionStyle=UITableViewCellSelectionStyleDefault;
    self.separatorInset=UIEdgeInsetsMake(0,68,0,0);self.layoutMargins=UIEdgeInsetsZero;self.preservesSuperviewLayoutMargins=NO;
    return self;
}
- (void)prepareForReuse{[super prepareForReuse];self.avatarKey=nil;self.peerKey=nil;self.avatar.image=nil;self.addAction=nil;}
- (void)addTapped{if(self.addAction)self.addAction();}
- (void)configure:(NSDictionary *)row saved:(BOOL)saved{
    self.peerKey=row[@"peerKey"];self.avatarKey=[TGChatAvatarService keyForRow:row];
    self.avatar.image=[TGChatAvatarService cachedAvatarForRow:row]?:TGAvatarImage(row[@"initial"],self.peerKey);
    self.avatar.layer.cornerRadius=TGThemeSquareAvatar()?10:23;
    self.backgroundColor=TGThemeColor(@"surface");self.selectedBackgroundView.backgroundColor=TGThemeColor(@"pressed");
    self.nameLabel.textColor=TGThemeColor(@"text");self.subtitleLabel.textColor=TGThemeColor(@"secondary");
    self.nameLabel.font=[UIFont boldSystemFontOfSize:16*TGThemeInterfaceScale()];self.subtitleLabel.font=[UIFont systemFontOfSize:13*TGThemeInterfaceScale()];
    self.nameLabel.text=row[@"name"];
    NSDictionary *peer=row[@"peer"];NSString *username=peer[@"username"],*phone=peer[@"phone"];
    // Keep search results compact: username first, international phone if known.
    NSString *detail=username.length?[NSString stringWithFormat:@"@%@",username]:phone.length?([phone hasPrefix:@"+"]?phone:[@"+" stringByAppendingString:phone]):@"";
    self.subtitleLabel.text=detail;self.addButton.hidden=saved;self.addButton.tintColor=TGThemeColor(@"accent");self.addButton.titleLabel.font=[UIFont systemFontOfSize:14*TGThemeInterfaceScale()];
    self.accessibilityLabel=detail.length?[NSString stringWithFormat:@"%@, %@",self.nameLabel.text,detail]:self.nameLabel.text;
    [self setNeedsLayout];
}
- (void)layoutSubviews{
    [super layoutSubviews];CGFloat w=CGRectGetWidth(self.contentView.bounds),h=CGRectGetHeight(self.contentView.bounds);
    self.avatar.frame=CGRectMake(11,floor((h-46)/2),46,46);
    CGFloat right=self.addButton.hidden?20:66, width=MAX(0,w-68-right);BOOL subtitle=self.subtitleLabel.text.length>0;
    CGFloat titleH=ceil(self.nameLabel.font.lineHeight)+2, detailH=ceil(self.subtitleLabel.font.lineHeight)+1;
    CGFloat y=floor((h-titleH-(subtitle?detailH+2:0))/2);
    self.nameLabel.frame=CGRectMake(68,y,width,titleH);
    self.subtitleLabel.frame=CGRectMake(68,y+titleH+2,width,detailH);self.subtitleLabel.hidden=!subtitle;
    self.addButton.frame=CGRectMake(MAX(68,w-64),floor((h-44)/2),56,44);
}
@end

@interface TGCMContactsController : UITableViewController <UITextFieldDelegate>
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,copy) TGCMRoute route;
@property(nonatomic,strong) NSArray *contacts;
@property(nonatomic,strong) NSArray *rows;
@property(nonatomic,strong) NSArray *sectionTitles;
@property(nonatomic,strong) NSArray *sectionRows;
@property(nonatomic,strong) NSSet *savedKeys;
@property(nonatomic,strong) UIView *searchHeader;
@property(nonatomic,strong) TGCMSearchField *search;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,strong) UIBarButtonItem *addItem;
@property(nonatomic,strong) UIActivityIndicatorView *busyIndicator;
@property(nonatomic,strong) NSMutableSet *pendingAvatars;
@property(nonatomic,strong) NSMutableSet *failedAvatars;
@property(nonatomic) BOOL avatarPumpQueued;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL modalFallback;
@property(nonatomic) BOOL tabRoot;
@property(nonatomic) BOOL contactsNeedRefresh;
@property(nonatomic) NSTimeInterval lastContactsLoad;
@property(nonatomic) NSUInteger generation;
- (void)reloadPresentation;
- (void)queueAvatarPump;
- (void)performSearch;
- (void)updateStatus:(NSString *)status;
- (void)invalidateContactScreen;
- (void)setWorking:(BOOL)busy status:(NSString *)status;
- (void)pumpAvatars;
- (void)tgApplyAppearance;
- (void)reload;
- (void)addRow:(NSDictionary *)row;
- (void)deleteRow:(NSDictionary *)row;
@end

@implementation TGCMContactsController
- (void)viewDidLoad{
    [super viewDidLoad];self.title=@"Contacts";self.pendingAvatars=[NSMutableSet new];self.failedAvatars=[NSMutableSet new];
    self.tableView.rowHeight=MAX(62,TGThemeDensity()-12);self.tableView.estimatedRowHeight=0;self.tableView.separatorInset=UIEdgeInsetsMake(0,68,0,0);
    self.tableView.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    UILongPressGestureRecognizer *manage=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(tg24ContactPress:)];manage.minimumPressDuration=.32;manage.allowableMovement=8;manage.delaysTouchesBegan=NO;manage.delaysTouchesEnded=NO;[self.tableView addGestureRecognizer:manage];
    [self.tableView registerClass:[TGCMContactCell class] forCellReuseIdentifier:@"Contact"];
    if(self.modalFallback)self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(close)];
    self.addItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(importContact)];self.navigationItem.rightBarButtonItem=self.addItem;
    self.busyIndicator=[[UIActivityIndicatorView alloc]initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];self.busyIndicator.hidesWhenStopped=YES;
    self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(reload) forControlEvents:UIControlEventValueChanged];
    CGFloat width=MAX(1,CGRectGetWidth(self.tableView.bounds));
    self.searchHeader=[[UIView alloc]initWithFrame:CGRectMake(0,0,width,44)];
    self.search=[[TGCMSearchField alloc]initWithFrame:CGRectMake(8,6,MAX(1,width-16),32)];
    self.search.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    self.search.placeholder=@"Name, username or phone";self.search.accessibilityLabel=@"Search name, username or phone";self.search.delegate=self;
    self.search.font=[UIFont systemFontOfSize:15];self.search.autocapitalizationType=UITextAutocapitalizationTypeNone;self.search.autocorrectionType=UITextAutocorrectionTypeNo;
    self.search.returnKeyType=UIReturnKeySearch;self.search.clearButtonMode=UITextFieldViewModeWhileEditing;self.search.layer.cornerRadius=6;self.search.clipsToBounds=YES;
    UIImageView *icon=[[UIImageView alloc]initWithFrame:CGRectMake(0,0,28,26)];icon.contentMode=UIViewContentModeCenter;icon.userInteractionEnabled=NO;
    self.search.leftView=icon;self.search.leftViewMode=UITextFieldViewModeAlways;
    [self.search addTarget:self action:@selector(searchChanged:) forControlEvents:UIControlEventEditingChanged];
    [self.searchHeader addSubview:self.search];self.tableView.tableHeaderView=self.searchHeader;
    self.status=[[UILabel alloc]initWithFrame:CGRectMake(0,0,width,52)];self.status.autoresizingMask=UIViewAutoresizingFlexibleWidth;self.status.textAlignment=NSTextAlignmentCenter;self.status.numberOfLines=0;self.status.font=[UIFont systemFontOfSize:13];
    self.tableView.tableFooterView=[UIView new];
    [self tgApplyAppearance];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(contactsChanged:) name:TGCMContactsChanged object:nil];
    if(self.tabRoot)self.contactsNeedRefresh=YES;else [self reload];
}
- (void)dealloc{[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)contactsChanged:(NSNotification *)note{
    if([note.object isEqual:self.slot]){self.contactsNeedRefresh=YES;if(!self.busy&&[self valid])[self reload];}
}
- (void)tgApplyAppearance{
    TGThemeApplyChrome(self);TGThemeTable(self.tableView);
    self.tableView.rowHeight=MAX(62,TGThemeDensity()-12);self.tableView.sectionIndexColor=TGThemeColor(@"accent");self.tableView.sectionIndexBackgroundColor=[UIColor clearColor];
    self.searchHeader.backgroundColor=TGThemeColor(@"group");TGThemeField(self.search);self.status.textColor=TGThemeColor(@"secondary");self.refreshControl.tintColor=TGThemeColor(@"accent");self.busyIndicator.color=TGThemeColor(@"accent");
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(18,18),NO,0);[TGThemeColor(@"secondary") setStroke];
    UIBezierPath *path=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(2,2,10,10)];path.lineWidth=1.4;[path stroke];path=[UIBezierPath bezierPath];[path moveToPoint:CGPointMake(11,11)];[path addLineToPoint:CGPointMake(16,16)];path.lineWidth=1.4;[path stroke];
    UIImage *glyph=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();((UIImageView *)self.search.leftView).image=glyph;
    [self.tableView reloadData];[self queueAvatarPump];
}
- (void)viewWillAppear:(BOOL)animated{
    [super viewWillAppear:animated];
    if(!TGCMSlotValid(self.slot)){[self invalidateContactScreen];return;}
    if(!self.busy&&(self.contactsNeedRefresh||(self.tabRoot&&
        (!Trim(self.search.text).length&&[NSDate timeIntervalSinceReferenceDate]-self.lastContactsLoad>=60.0))))[self reload];
}
- (void)viewWillDisappear:(BOOL)animated{TG24CancelPendingManagement(self);[super viewWillDisappear:animated];if(self.tabRoot)[self.search resignFirstResponder];}
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];[self queueAvatarPump];}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];CGFloat w=CGRectGetWidth(self.tableView.bounds);if(w>0&&fabs(CGRectGetWidth(self.searchHeader.frame)-w)>.5){CGRect f=self.searchHeader.frame;f.size.width=w;self.searchHeader.frame=f;self.tableView.tableHeaderView=self.searchHeader;}}
- (void)close{++self.generation;if(self.modalFallback)[self dismissViewControllerAnimated:TGThemeMotion() completion:nil];else [self.navigationController popViewControllerAnimated:TGThemeMotion()];}
- (BOOL)valid{return TGCMSlotValid(self.slot)&&self.isViewLoaded&&self.view.window!=nil&&self.navigationController.topViewController==self&&(!self.tabRoot||TG93SelectedBranch(self));}
- (void)invalidateContactScreen{
    self.contacts=nil;self.rows=nil;[self reloadPresentation];[self setWorking:NO status:@"Account changed. Return to Chats."];
    self.busy=YES;self.search.enabled=NO;self.addItem.enabled=NO;
}
- (void)updateStatus:(NSString *)status{self.status.text=status?:@"";UIView *footer=status.length?self.status:[UIView new];if(self.tableView.tableFooterView!=footer)self.tableView.tableFooterView=footer;}
- (void)setWorking:(BOOL)busy status:(NSString *)status{self.busy=busy;[self updateStatus:status];self.search.enabled=!busy;if(busy){[self.busyIndicator startAnimating];self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithCustomView:self.busyIndicator];}else{[self.busyIndicator stopAnimating];self.navigationItem.rightBarButtonItem=self.addItem;[self.refreshControl endRefreshing];[self queueAvatarPump];}}
- (void)filterLocal{
    NSString *q=Trim(self.search.text),*digits=[q hasPrefix:@"+"]?[q substringFromIndex:1]:q;
    NSMutableArray *matches=[NSMutableArray new];
    for(NSDictionary *r in self.contacts){
        NSString *name=r[@"name"]?:@"",*detail=r[@"displayPreview"]?:@"",*phone=r[@"peer"][@"phone"]?:@"";
        BOOL match=!q.length||[name rangeOfString:q options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound||[detail rangeOfString:q options:NSCaseInsensitiveSearch].location!=NSNotFound;
        if(!match&&digits.length&&phone.length)match=[phone rangeOfString:digits].location!=NSNotFound;
        if(match)[matches addObject:r];
    }
    self.rows=matches;[self reloadPresentation];
}
- (void)reloadPresentation{
    NSMutableSet *keys=[NSMutableSet new];for(NSDictionary *r in self.contacts)if(r[@"peerKey"])[keys addObject:r[@"peerKey"]];self.savedKeys=keys;
    NSMutableArray *titles=[NSMutableArray new],*groups=[NSMutableArray new];
    if(Trim(self.search.text).length){
        NSMutableArray *local=[NSMutableArray new],*remote=[NSMutableArray new];for(NSDictionary *r in self.rows){if([keys containsObject:r[@"peerKey"]])[local addObject:r];else [remote addObject:r];}
        if(local.count){[titles addObject:@"Contacts"];[groups addObject:local];}if(remote.count){[titles addObject:@"Global results"];[groups addObject:remote];}
    }else{
        NSMutableDictionary *buckets=[NSMutableDictionary new];
        for(NSDictionary *r in self.rows){NSString *name=Trim(r[@"name"]);NSString *letter=name.length?[[name substringWithRange:[name rangeOfComposedCharacterSequenceAtIndex:0]] uppercaseString]:@"#";if([letter rangeOfCharacterFromSet:[NSCharacterSet letterCharacterSet]].location==NSNotFound)letter=@"#";
            if(!buckets[letter])buckets[letter]=[NSMutableArray new];[buckets[letter] addObject:r];}
        NSArray *sorted=[[buckets allKeys] sortedArrayUsingComparator:^NSComparisonResult(NSString *a,NSString *b){if([a isEqual:b])return NSOrderedSame;if([a isEqual:@"#"])return NSOrderedDescending;if([b isEqual:@"#"])return NSOrderedAscending;return [a localizedCaseInsensitiveCompare:b];}];
        for(NSString *letter in sorted){[titles addObject:letter];[groups addObject:buckets[letter]];}
    }
    self.sectionTitles=titles;self.sectionRows=groups;[self.tableView reloadData];[self queueAvatarPump];
}
- (void)reload{if(self.busy||!TGCMSlotValid(self.slot)){[self.refreshControl endRefreshing];return;}self.contactsNeedRefresh=NO;[self.failedAvatars removeAllObjects];NSUInteger gen=++self.generation;[self setWorking:YES status:@"Loading contacts…"];uint8_t b[12];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=tl_write_u32(&w,TGCM_CONTACTS)&&tl_write_u64(&w,0);__weak TGCMContactsController *weak=self;
    RPC(Body(&w,ok),@"contacts.Contacts",self.slot,NO,^(id result,NSString *error){TGCMContactsController *c=weak;if(!c||gen!=c.generation)return;if(!TGCMSlotValid(c.slot)){[c invalidateContactScreen];return;}NSArray *rows=error?nil:ContactRows(result);if(!error&&[result[@"_"] isEqual:@"contacts.contactsNotModified"])rows=@[];if(rows){c.contacts=rows;c.lastContactsLoad=[NSDate timeIntervalSinceReferenceDate];}else c.contactsNeedRefresh=YES;[c filterLocal];[c setWorking:NO status:error?:(!rows?@"Contacts response unavailable":(rows.count?nil:@"No contacts"))];});
}
- (void)searchChanged:(UITextField *)field{(void)field;if(self.busy)return;++self.generation;[self filterLocal];[self updateStatus:(!self.rows.count&&Trim(self.search.text).length)?@"Press Search to find Telegram users.":nil];}
- (BOOL)textFieldShouldClear:(UITextField *)field{field.text=@"";[self searchChanged:field];return NO;}
- (BOOL)textFieldShouldReturn:(UITextField *)field{(void)field;[self performSearch];return YES;}
- (void)performSearch{if(self.busy||![self valid])return;[self.search resignFirstResponder];NSString *q=Trim(self.search.text);if(!q.length){[self reload];return;}if(q.length>80){[self updateStatus:@"Search text too long"];return;}NSUInteger gen=++self.generation;[self setWorking:YES status:@"Searching…"];__weak TGCMContactsController *weak=self;
    void (^complete)(NSArray *,NSString *)=^(NSArray *results,NSString *error){TGCMContactsController *c=weak;if(!c||gen!=c.generation)return;if(!TGCMSlotValid(c.slot)){[c invalidateContactScreen];return;}NSMutableArray *all=[c.rows mutableCopy]?:[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];for(NSDictionary *r in all)[seen addObject:r[@"peerKey"]];for(NSDictionary *r in results)if(IsUser(r)&&![seen containsObject:r[@"peerKey"]]){[all addObject:r];[seen addObject:r[@"peerKey"]];}c.rows=all;[c reloadPresentation];[c setWorking:NO status:error?:(all.count?nil:@"No matching contacts")];};
    if([q hasPrefix:@"+"]){if(!PhoneOK(q)){complete(nil,@"Use international phone format, e.g. +998…");return;}uint8_t b[128];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=tl_write_u32(&w,TGCM_RESOLVE_PHONE)&&tl_write_string(&w,q.UTF8String);RPC(Body(&w,ok),@"contacts.ResolvedPeer",self.slot,NO,^(id result,NSString *error){NSDictionary *map=PeerMap(result);NSString *key=error?nil:TGAdvancedPeerKey(result[@"peer"]);NSDictionary *r=key?map[key]:nil;complete(r?@[r]:@[],error?: (r?nil:@"No accessible Telegram user"));});}
    else {if([q hasPrefix:@"@"])q=[q substringFromIndex:1];if(q.length<3){complete(nil,@"Enter at least 3 characters");return;}TGDiscoverySearch(q,self.slot,complete);}
}
- (void)mutationFinished:(NSString *)error{[self setWorking:NO status:error];if(!error&&TGCMSlotValid(self.slot))[[NSNotificationCenter defaultCenter] postNotificationName:TGCMContactsChanged object:self.slot];if(![self valid])return;if(error){TGCMShowError(self,error);return;}self.search.text=@"";[self reload];}
- (void)importContact{if(!self.busy&&[self valid])TG28OpenContactForm(self,self.slot,nil);}
- (void)addRow:(NSDictionary *)r{if(![self valid]||self.busy||!IsUser(r))return;NSDictionary *p=r[@"peer"];NSString *first=Trim(p[@"first_name"]?:@""),*last=Trim(p[@"last_name"]?:@"");if(!first.length)first=r[@"name"];if(!NameOK(first)||[last lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>128){[self updateStatus:@"Contact name unavailable"];return;}
    uint8_t b[1024];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=tl_write_u32(&w,TGCM_ADD)&&tl_write_u32(&w,0)&&InputUser(&w,r)&&tl_write_string(&w,first.UTF8String)&&tl_write_string(&w,last.UTF8String)&&tl_write_string(&w,"");
    [self setWorking:YES status:@"Saving contact…"];__weak TGCMContactsController *weak=self;RPC(Body(&w,ok),@"Updates",self.slot,YES,^(id result,NSString *error){(void)result;[weak mutationFinished:error];});
}
- (void)deleteRow:(NSDictionary *)r{if(![self valid]||self.busy||!IsUser(r))return;NSMutableDictionary *target=[r mutableCopy];NSMutableDictionary *p=[r[@"peer"] mutableCopy];p[@"contact"]=@YES;target[@"peer"]=p;[self setWorking:YES status:@"Removing contact…"];__weak TGCMContactsController *weak=self;TGCMPerform(TGCMRemoveContact,target,self.slot,^(NSString *error){TGCMContactsController *c=weak;if(!c)return;[c setWorking:NO status:error];if(![c valid])return;if(error)TGCMShowError(c,error);else{c.search.text=@"";[c reload];}});}
- (NSDictionary *)rowAt:(NSIndexPath *)p{
    if(p.section<0||p.section>=(NSInteger)self.sectionRows.count)return nil;
    NSArray *a=self.sectionRows[p.section];return p.row>=0&&p.row<(NSInteger)a.count?a[p.row]:nil;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t{(void)t;return self.sectionRows.count;}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{(void)t;return s>=0&&s<(NSInteger)self.sectionRows.count?[self.sectionRows[s] count]:0;}
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)s{(void)t;(void)s;return 25;}
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)s{
    UIView *v=[[UIView alloc]initWithFrame:CGRectMake(0,0,CGRectGetWidth(t.bounds),25)];v.backgroundColor=TGThemeColor(@"group");
    UILabel *l=[[UILabel alloc]initWithFrame:CGRectMake(12,0,MAX(0,CGRectGetWidth(t.bounds)-38),25)];l.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    l.font=[UIFont boldSystemFontOfSize:13*TGThemeInterfaceScale()];l.textColor=TGThemeColor(@"secondary");l.text=self.sectionTitles[s];[v addSubview:l];return v;
}
- (NSArray *)sectionIndexTitlesForTableView:(UITableView *)t{(void)t;return !Trim(self.search.text).length&&self.sectionTitles.count>=6?self.sectionTitles:nil;}
- (NSInteger)tableView:(UITableView *)t sectionForSectionIndexTitle:(NSString *)title atIndex:(NSInteger)index{(void)t;(void)title;return MAX(0,MIN(index,(NSInteger)self.sectionTitles.count-1));}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{
    TGCMContactCell *cell=[t dequeueReusableCellWithIdentifier:@"Contact" forIndexPath:p];NSDictionary *r=[self rowAt:p];
    BOOL saved=[self.savedKeys containsObject:r[@"peerKey"]];[cell configure:r saved:saved];
    __weak TGCMContactsController *weak=self;if(saved)cell.addAction=nil;else cell.addAction=^{TGCMContactsController *c=weak;if([c valid]&&!c.busy)[c addRow:r];};
    return cell;
}
- (void)tableView:(UITableView *)t willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)p{(void)t;(void)cell;(void)p;[self queueAvatarPump];}
- (void)queueAvatarPump{
    if(self.avatarPumpQueued)return;self.avatarPumpQueued=YES;__weak TGCMContactsController *weak=self;
    dispatch_async(dispatch_get_main_queue(),^{TGCMContactsController *c=weak;if(!c)return;c.avatarPumpQueued=NO;[c pumpAvatars];});
}
- (void)pumpAvatars{
    if(![self valid]||self.busy||self.tableView.dragging||self.tableView.decelerating||self.tableView.tracking||self.tableView.editing||self.failedAvatars.count>=512)return;
    for(NSIndexPath *p in self.tableView.indexPathsForVisibleRows){
        if(self.pendingAvatars.count>=2)break;NSDictionary *r=[self rowAt:p];if(!r)continue;
        TGCMContactCell *cell=(TGCMContactCell *)[self.tableView cellForRowAtIndexPath:p];NSString *key=[TGChatAvatarService keyForRow:r];
        if(!key.length||![cell.avatarKey isEqual:key]||[self.pendingAvatars containsObject:key]||[self.failedAvatars containsObject:key])continue;
        UIImage *image=[TGChatAvatarService cachedAvatarForRow:r];if(image){cell.avatar.image=image;continue;}
        [self.pendingAvatars addObject:key];__weak TGCMContactsController *weak=self;
        [TGChatAvatarService fetchAvatarForRow:r completion:^(UIImage *photo){
            TGCMContactsController *c=weak;if(!c)return;[c.pendingAvatars removeObject:key];if(![c valid])return;
            if(!photo){if(c.failedAvatars.count<512)[c.failedAvatars addObject:key];else return;}
            else for(TGCMContactCell *visible in c.tableView.visibleCells)if([visible isKindOfClass:[TGCMContactCell class]]&&[visible.avatarKey isEqual:key])visible.avatar.image=photo;
            [c queueAvatarPump];
        }];
    }
}
- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d{(void)s;if(!d)[self queueAvatarPump];}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)s{(void)s;[self queueAvatarPump];}
- (void)scrollViewDidEndScrollingAnimation:(UIScrollView *)s{(void)s;[self queueAvatarPump];}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{
    if(self.busy||![self valid]){[t deselectRowAtIndexPath:p animated:NO];return;}
    NSDictionary *r=[self rowAt:p];if(!IsUser(r)){[t deselectRowAtIndexPath:p animated:NO];return;}
    [self.search resignFirstResponder];NSMutableDictionary *target=[r mutableCopy];[target removeObjectForKey:@"tgGlobalResult"];
    TGCMRoute route=self.route;NSString *slot=self.slot;
    if(self.tabRoot){[t deselectRowAtIndexPath:p animated:NO];if(TGCMSlotValid(slot)&&route)route(target);return;}
    if(self.modalFallback){++self.generation;[self dismissViewControllerAnimated:TGThemeMotion() completion:^{if(TGCMSlotValid(slot)&&route)route(target);}];return;}
    if(self.splitViewController&&!self.splitViewController.collapsed){if(TGCMSlotValid(slot)&&route)route(target);return;}
    ++self.generation;[self.navigationController popViewControllerAnimated:NO];if(TGCMSlotValid(slot)&&route)route(target);
}
- (void)tg24ContactPress:(UILongPressGestureRecognizer *)g{
    if(g.state!=UIGestureRecognizerStateBegan||self.busy||![self valid])return;
    NSIndexPath *p=[self.tableView indexPathForRowAtPoint:[g locationInView:self.tableView]];if(!p)return;NSDictionary *r=[self rowAt:p];if(IsUser(r))TG25PresentAnchoredManagement(self,r,self.slot,[self.tableView cellForRowAtIndexPath:p],nil,nil);
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)p{(void)t;return !self.busy&&[self valid]&&IsUser([self rowAt:p]);}
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)p{(void)t;(void)style;(void)p;}
- (NSArray *)tableView:(UITableView *)t editActionsForRowAtIndexPath:(NSIndexPath *)p{
    (void)t;if(![self tableView:t canEditRowAtIndexPath:p])return @[];NSDictionary *r=[self rowAt:p];BOOL saved=[self.savedKeys containsObject:r[@"peerKey"]];__weak TGCMContactsController *weak=self;
    UITableViewRowAction *a=[UITableViewRowAction rowActionWithStyle:saved?UITableViewRowActionStyleDestructive:UITableViewRowActionStyleNormal title:saved?@"Remove":@"Add" handler:^(UITableViewRowAction *action,NSIndexPath *path){
        (void)action;(void)path;TGCMContactsController *c=weak;if(![c valid]||c.busy)return;[c.tableView setEditing:NO animated:YES];if(!saved){[c addRow:r];return;}
        UIAlertController *confirm=[UIAlertController alertControllerWithTitle:@"Remove contact?" message:@"The chat and messages will not be deleted." preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"Remove" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *ac){(void)ac;[weak deleteRow:r];}]];
        if(!c.presentedViewController)[c presentViewController:confirm animated:YES completion:nil];
    }];if(!saved)a.backgroundColor=TGThemeColor(@"accent");
    UITableViewRowAction *manage=[UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:@"Manage" handler:^(UITableViewRowAction *item,NSIndexPath *path){(void)item;(void)path;TGCMContactsController *c=weak;if(![c valid])return;UIView *anchor=[c.tableView cellForRowAtIndexPath:path];[c.tableView setEditing:NO animated:YES];TG25PresentAnchoredManagement(c,r,c.slot,anchor,nil,nil);}];
    return @[a,manage];
}
@end

UIViewController *TGCMContactsTabRoot(NSString *slot,TGCMRoute route){
    TGCMContactsController *c=[[TGCMContactsController alloc]initWithStyle:UITableViewStylePlain];
    c.slot=slot;c.route=route;c.tabRoot=YES;c.title=@"Contacts";
    return c;
}

void TGCMOpenContacts(UIViewController *owner,NSString *slot,TGCMRoute route){
    if(!TGCMSlotValid(slot)||owner.presentedViewController)return;[owner.view endEditing:YES];
    TGCMContactsController *c=[[TGCMContactsController alloc]initWithStyle:UITableViewStylePlain];c.slot=slot;c.route=route;
    UINavigationController *nav=owner.navigationController;
    if(nav){if(nav.topViewController!=owner)return;[nav pushViewController:c animated:TGThemeMotion()];return;}
    c.modalFallback=YES;nav=[[UINavigationController alloc]initWithRootViewController:c];nav.modalPresentationStyle=UIModalPresentationFullScreen;TGThemeApplyChrome(nav);[owner presentViewController:nav animated:TGThemeMotion() completion:nil];
}

// Read-only, account-scoped call history, using the existing RPC and tab routing.
@interface TGCMCallsController : UITableViewController
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,copy) TGCMRoute route;
@property(nonatomic,strong) NSMutableArray *rows;
@property(nonatomic,strong) NSMutableSet *seen;
@property(nonatomic,strong) UISegmentedControl *filter;
@property(nonatomic,strong) NSDateFormatter *dateFormat;
@property(nonatomic,strong) NSMutableSet *pendingAvatars;
@property(nonatomic,strong) NSMutableSet *failedAvatars;
@property(nonatomic) BOOL avatarPumpQueued;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL loaded;
@property(nonatomic) BOOL retryReset;
@property(nonatomic) BOOL hasMore;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) uint32_t offset;
@property(nonatomic) uint32_t rawLoaded;
@property(nonatomic) NSTimeInterval lastRefresh;
@property(nonatomic,copy) NSString *failure;
- (void)loadPage:(BOOL)reset;
- (void)updateFooter;
- (void)queueAvatarPump;
- (void)pumpAvatars;
@end

@implementation TGCMCallsController
- (void)viewDidLoad {
    [super viewDidLoad];self.title=@"Calls";
    self.rows=[NSMutableArray new];self.seen=[NSMutableSet new];
    self.pendingAvatars=[NSMutableSet new];self.failedAvatars=[NSMutableSet new];
    self.dateFormat=[NSDateFormatter new];self.dateFormat.dateStyle=NSDateFormatterMediumStyle;self.dateFormat.timeStyle=NSDateFormatterShortStyle;
    self.filter=[[UISegmentedControl alloc] initWithItems:@[@"All",@"Missed"]];
    self.filter.selectedSegmentIndex=0;self.filter.frame=CGRectMake(0,0,180,30);
    [self.filter addTarget:self action:@selector(filterChanged) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView=self.filter;
    self.tableView.rowHeight=MAX(62,TGThemeDensity()-12);self.tableView.estimatedRowHeight=0;
    self.tableView.separatorInset=UIEdgeInsetsMake(0,68,0,0);
    [self.tableView registerClass:[TGCMContactCell class] forCellReuseIdentifier:@"Call"];
    self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    [self tgApplyAppearance];
}
- (BOOL)valid {
    return TGCMSlotValid(self.slot)&&self.isViewLoaded&&self.view.window&&
        TG93SelectedBranch(self)&&self.navigationController.topViewController==self;
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if(!TGCMSlotValid(self.slot)){[self invalidate];return;}
    if(!self.busy&&(!self.loaded||(!self.rows.count&&self.failure)||
        [NSDate timeIntervalSinceReferenceDate]-self.lastRefresh>=60.0))[self loadPage:YES];
}
- (void)viewDidAppear:(BOOL)animated {[super viewDidAppear:animated];[self queueAvatarPump];}
- (void)tgApplyAppearance {
    TGThemeApplyChrome(self);TGThemeTable(self.tableView);
    self.filter.tintColor=TGThemeColor(@"accent");self.refreshControl.tintColor=TGThemeColor(@"accent");
    self.tableView.rowHeight=MAX(62,TGThemeDensity()-12);
    [self.tableView reloadData];[self updateFooter];[self queueAvatarPump];
}
- (void)invalidate {
    ++self.generation;self.busy=NO;self.loaded=NO;self.hasMore=NO;
    [self.rows removeAllObjects];[self.seen removeAllObjects];
    self.failure=@"Account changed";self.filter.enabled=NO;
    [self.refreshControl endRefreshing];[self.tableView reloadData];[self updateFooter];
}
- (void)filterChanged {
    if(self.busy)return;
    ++self.generation;self.loaded=NO;self.hasMore=NO;self.offset=0;self.rawLoaded=0;
    [self.rows removeAllObjects];[self.seen removeAllObjects];[self.tableView reloadData];
    [self loadPage:YES];
}
- (void)refresh {[self loadPage:YES];}
- (void)more {
    if(![self valid]||self.busy)return;
    [self loadPage:!self.loaded||self.retryReset];
}
- (void)updateFooter {
    NSString *label=nil,*button=nil;
    if(self.busy)label=@"Loading calls…";
    else if(self.failure){label=self.failure;if(TGCMSlotValid(self.slot))button=@"Retry";}
    else if(self.hasMore)button=@"Load older calls";
    else if(self.loaded&&!self.rows.count)label=self.filter.selectedSegmentIndex?@"No missed calls":@"No calls yet";
    else if(self.rawLoaded>=TGCALL_MAX_ROWS)label=@"Latest 500 calls";
    if(!label&&!button){self.tableView.tableFooterView=[UIView new];return;}
    CGFloat w=MAX(1,CGRectGetWidth(self.tableView.bounds));
    UIView *v=[[UIView alloc] initWithFrame:CGRectMake(0,0,w,(label?44:0)+(button?44:0))];
    v.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    if(label){UILabel *l=[[UILabel alloc] initWithFrame:CGRectMake(12,0,MAX(1,w-24),44)];l.autoresizingMask=UIViewAutoresizingFlexibleWidth;l.text=label;l.textAlignment=NSTextAlignmentCenter;l.numberOfLines=2;l.font=[UIFont systemFontOfSize:13];l.textColor=TGThemeColor(@"secondary");[v addSubview:l];}
    if(button){UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.frame=CGRectMake(0,label?44:0,w,44);b.autoresizingMask=UIViewAutoresizingFlexibleWidth;b.tintColor=TGThemeColor(@"accent");[b setTitle:button forState:UIControlStateNormal];[b addTarget:self action:@selector(more) forControlEvents:UIControlEventTouchUpInside];[v addSubview:b];}
    self.tableView.tableFooterView=v;
}
- (void)loadPage:(BOOL)reset {
    if(!TGCMSlotValid(self.slot)){[self invalidate];return;}
    if(self.busy||(!reset&&!self.hasMore&&!self.failure)){[self.refreshControl endRefreshing];return;}
    self.busy=YES;self.failure=nil;self.retryReset=reset;self.filter.enabled=NO;
    uint32_t cursor=reset?0:self.offset;BOOL missed=self.filter.selectedSegmentIndex==1;
    NSUInteger gen=++self.generation;
    [self updateFooter];
    uint8_t b[80];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=TGCallHistoryRequest(&w,missed,cursor);
    __weak TGCMCallsController *weak=self;
    RPC(Body(&w,ok),@"messages.Messages",self.slot,NO,^(id result,NSString *error){
        TGCMCallsController *c=weak;if(!c||c.generation!=gen)return;
        if(!TGCMSlotValid(c.slot)){[c invalidate];return;}
        c.busy=NO;c.filter.enabled=YES;[c.refreshControl endRefreshing];
        NSString *kind=[result isKindOfClass:[NSDictionary class]]?result[@"_"]:nil;
        NSArray *raw=[result isKindOfClass:[NSDictionary class]]?result[@"messages"]:nil;
        BOOL slice=[kind isEqual:@"messages.messagesSlice"];
        if(error||(!slice&&![kind isEqual:@"messages.messages"])||![raw isKindOfClass:[NSArray class]]){
            c.failure=error?:@"Call history unavailable";[c updateFooter];return;
        }
        if(reset){[c.rows removeAllObjects];[c.seen removeAllObjects];[c.failedAvatars removeAllObjects];c.rawLoaded=0;c.lastRefresh=[NSDate timeIntervalSinceReferenceDate];}
        NSDictionary *peers=PeerMap(result);uint32_t next=0;
        for(NSDictionary *m in raw){
            if(![m isKindOfClass:[NSDictionary class]])continue;
            uint32_t mid=[m[@"id"] unsignedIntValue];if(!mid||mid>INT32_MAX||(cursor&&mid>=cursor))continue;
            if(!next||mid<next)next=mid;
            if(c.rows.count>=TGCALL_MAX_ROWS||[c.seen containsObject:@(mid)])continue;
            NSDictionary *action=m[@"action"];if(![m[@"_"] isEqual:@"messageService"]||![action[@"_"] isEqual:@"messageActionPhoneCall"])continue;
            NSString *key=TGAdvancedPeerKey(m[@"peer_id"]);if(![key hasPrefix:@"user:"])continue;
            NSDictionary *dialog=peers[key];BOOL out=[m[@"out"] boolValue],video=[action[@"video"] boolValue];
            NSString *reason=action[@"reason"][@"_"];BOOL wasMissed=!out&&[reason isEqual:@"phoneCallDiscardReasonMissed"];
            NSString *direction=out?@"Outgoing":@"Incoming";
            if([reason isEqual:@"phoneCallDiscardReasonMissed"])direction=out?@"Canceled":@"Missed";
            else if([reason isEqual:@"phoneCallDiscardReasonBusy"])direction=@"Declined";
            else if([reason isEqual:@"phoneCallDiscardReasonDisconnect"])direction=@"Disconnected";
            uint32_t seconds=[action[@"duration"] unsignedIntValue];uint32_t date=[m[@"date"] unsignedIntValue];
            NSMutableDictionary *r=dialog?[dialog mutableCopy]:[@{@"peerKey":key,@"name":@"Unavailable user",@"initial":@"?"} mutableCopy];
            r[@"callType"]=[NSString stringWithFormat:@"%@ %@",direction,video?@"video":@"voice"];
            r[@"callDate"]=@(date);r[@"callDuration"]=@(seconds);r[@"callMissed"]=@(wasMissed);
            r[@"callRoutable"]=@(IsUser(dialog));r[@"callID"]=@(mid);
            [c.seen addObject:@(mid)];[c.rows addObject:r];
        }
        c.rawLoaded+=(uint32_t)MIN((NSUInteger)TGCALL_MAX_ROWS,raw.count);
        c.offset=next;c.loaded=YES;c.retryReset=NO;
        c.hasMore=TGCallHistoryNext(cursor,next,(uint32_t)raw.count,[result[@"count"] unsignedIntValue],c.rawLoaded,slice);
        [c.tableView reloadData];[c updateFooter];[c queueAvatarPump];
    });
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section{(void)t;(void)section;return self.rows.count;}
- (NSDictionary *)rowAt:(NSIndexPath *)p{return p.row>=0&&p.row<(NSInteger)self.rows.count?self.rows[p.row]:nil;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    TGCMContactCell *cell=[t dequeueReusableCellWithIdentifier:@"Call" forIndexPath:p];NSDictionary *r=[self rowAt:p];
    [cell configure:r saved:YES];
    NSString *date=[r[@"callDate"] unsignedIntValue]?[self.dateFormat stringFromDate:[NSDate dateWithTimeIntervalSince1970:[r[@"callDate"] doubleValue]]]:@"";
    NSUInteger duration=[r[@"callDuration"] unsignedIntegerValue];
    NSString *detail=duration?[NSString stringWithFormat:@"%@ · %lu:%02lu · %@",r[@"callType"],(unsigned long)(duration/60),(unsigned long)(duration%60),date]:[NSString stringWithFormat:@"%@ · %@",r[@"callType"],date];
    cell.subtitleLabel.text=detail;
    if([r[@"callMissed"] boolValue])cell.subtitleLabel.textColor=[UIColor colorWithRed:.86 green:.22 blue:.22 alpha:1];
    cell.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",r[@"name"],detail];
    cell.selectionStyle=[r[@"callRoutable"] boolValue]?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;
    [cell setNeedsLayout];return cell;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:NO];NSDictionary *r=[self rowAt:p];
    if([self valid]&&[r[@"callRoutable"] boolValue]&&self.route)self.route(r);
}
- (void)tableView:(UITableView *)t willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)p{(void)t;(void)cell;(void)p;[self queueAvatarPump];}
- (void)queueAvatarPump {
    if(self.avatarPumpQueued)return;self.avatarPumpQueued=YES;__weak TGCMCallsController *weak=self;
    dispatch_async(dispatch_get_main_queue(),^{TGCMCallsController *c=weak;if(c){c.avatarPumpQueued=NO;[c pumpAvatars];}});
}
- (void)pumpAvatars {
    if(![self valid]||self.busy||self.tableView.dragging||self.tableView.decelerating||self.tableView.tracking||self.failedAvatars.count>=TGCALL_MAX_ROWS)return;
    for(NSIndexPath *p in self.tableView.indexPathsForVisibleRows){
        if(self.pendingAvatars.count>=2)break;NSDictionary *r=[self rowAt:p];if(![r[@"callRoutable"] boolValue])continue;
        TGCMContactCell *cell=(TGCMContactCell *)[self.tableView cellForRowAtIndexPath:p];NSString *key=[TGChatAvatarService keyForRow:r];
        if(!key.length||![cell.avatarKey isEqual:key]||[self.pendingAvatars containsObject:key]||[self.failedAvatars containsObject:key])continue;
        UIImage *image=[TGChatAvatarService cachedAvatarForRow:r];if(image){cell.avatar.image=image;continue;}
        [self.pendingAvatars addObject:key];__weak TGCMCallsController *weak=self;
        [TGChatAvatarService fetchAvatarForRow:r completion:^(UIImage *photo){
            TGCMCallsController *c=weak;if(!c)return;[c.pendingAvatars removeObject:key];if(![c valid])return;
            if(!photo)[c.failedAvatars addObject:key];
            else for(TGCMContactCell *v in c.tableView.visibleCells)if([v isKindOfClass:[TGCMContactCell class]]&&[v.avatarKey isEqual:key])v.avatar.image=photo;
            [c queueAvatarPump];
        }];
    }
}
- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d{(void)s;if(!d)[self queueAvatarPump];}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)s{(void)s;[self queueAvatarPump];}
@end

UIViewController *TGCMCallsTabRoot(NSString *slot,TGCMRoute route){
    TGCMCallsController *c=[[TGCMCallsController alloc] initWithStyle:UITableViewStylePlain];
    c.slot=slot;c.route=route;c.title=@"Calls";return c;
}

// Global search is separate from the sidebar's existing peer search/index.
static NSString *TG23ShortText(id value,NSUInteger limit){
    if(![value isKindOfClass:[NSString class]])return @"";
    NSString *s=value;if(s.length<=limit)return s;
    return [[s substringWithRange:[s rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,limit)]] stringByAppendingString:@"…"];
}
static NSURL *TG23HTTPURL(NSString *raw){
    if(![raw isKindOfClass:[NSString class]]||!raw.length||[raw lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>2048)return nil;
    NSURL *url=[NSURL URLWithString:raw];NSString *scheme=url.scheme.lowercaseString;
    return url.host.length&&!url.user.length&&!url.password.length&&([scheme isEqual:@"http"]||[scheme isEqual:@"https"])?url:nil;
}
void TG23FetchPreview(NSString *url,NSString *slot,void (^done)(NSDictionary *,NSString *)){
    if(!TG23HTTPURL(url)||!TGCMSlotValid(slot)){if(done)done(nil,@"Link unavailable");return;}
    uint8_t b[2080];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=TG23PreviewWire(&w,url.UTF8String);
    RPC(Body(&w,ok),@"messages.WebPagePreview",slot,NO,^(id value,NSString *error){
        if(error){if(done)done(nil,error);return;}
        if(![value[@"_"] isEqual:@"messages.webPagePreview"]){if(done)done(nil,@"Preview unavailable");return;}
        NSDictionary *media=value[@"media"];NSDictionary *page=[media[@"_"] isEqual:@"messageMediaWebPage"]?media[@"webpage"]:nil;
        if([page[@"_"] isEqual:@"webPagePending"]){if(done)done(@{@"pending":@YES},nil);return;}
        NSURL *parsed=TG23HTTPURL(page[@"url"]);if(![page[@"_"] isEqual:@"webPage"]||!parsed){if(done)done(nil,nil);return;}
        NSString *host=parsed.host?:@"";
        NSString *title=TG23ShortText(page[@"title"],256);if(!title.length)title=host;
        NSString *detail=TG23ShortText(page[@"description"],256);if(!detail.length)detail=host;
        if(done)done(@{@"title":title,@"detail":detail,@"url":parsed.absoluteString},nil);
    });
}

@interface TG23SearchController : UITableViewController <UITextFieldDelegate>
@property(nonatomic,copy) NSString *slot,*initialQuery,*query,*failure;
@property(nonatomic,strong) TGCMSearchField *field;
@property(nonatomic,strong) UISegmentedControl *scope;
@property(nonatomic,strong) UIView *header;
@property(nonatomic,strong) NSMutableArray *rows;
@property(nonatomic,strong) NSMutableSet *seen;
@property(nonatomic,strong) NSDictionary *offsetPeer;
@property(nonatomic,strong) NSDateFormatter *formatter;
@property(nonatomic) uint32_t offsetRate,offsetID,pages;
@property(nonatomic) NSUInteger revision;
@property(nonatomic) BOOL busy,pending,loaded,more,limited,visible;
- (void)changed;
- (void)start;
- (void)loadPage;
- (void)footer;
@end
@implementation TG23SearchController
- (BOOL)valid{return TGCMSlotValid(self.slot)&&self.visible&&self.isViewLoaded&&self.view.window&&self.navigationController.topViewController==self;}
- (void)viewDidLoad{
    [super viewDidLoad];UILongPressGestureRecognizer *manage=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(tg24SearchPress:)];manage.minimumPressDuration=.32;manage.allowableMovement=8;manage.delaysTouchesBegan=NO;manage.delaysTouchesEnded=NO;[self.tableView addGestureRecognizer:manage];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg24SearchChanged:) name:TG24DialogChanged object:nil];self.title=@"Search messages";self.rows=[NSMutableArray new];self.seen=[NSMutableSet new];
    self.tableView.rowHeight=70;self.tableView.estimatedRowHeight=0;self.tableView.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    self.formatter=[NSDateFormatter new];self.formatter.dateStyle=NSDateFormatterShortStyle;self.formatter.timeStyle=NSDateFormatterShortStyle;
    CGFloat w=MAX(1,CGRectGetWidth(self.tableView.bounds));
    self.header=[[UIView alloc]initWithFrame:CGRectMake(0,0,w,80)];
    self.field=[[TGCMSearchField alloc]initWithFrame:CGRectMake(8,6,MAX(1,w-16),34)];self.field.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    self.field.borderStyle=UITextBorderStyleNone;self.field.layer.cornerRadius=6;self.field.clipsToBounds=YES;
    self.field.font=[UIFont systemFontOfSize:15];self.field.placeholder=@"Search messages";self.field.text=self.initialQuery;
    self.field.returnKeyType=UIReturnKeySearch;self.field.clearButtonMode=UITextFieldViewModeWhileEditing;self.field.autocapitalizationType=UITextAutocapitalizationTypeNone;self.field.autocorrectionType=UITextAutocorrectionTypeNo;self.field.delegate=self;
    [self.field addTarget:self action:@selector(changed) forControlEvents:UIControlEventEditingChanged];
    self.scope=[[UISegmentedControl alloc]initWithItems:@[@"Messages",@"Links"]];self.scope.selectedSegmentIndex=0;
    self.scope.frame=CGRectMake(8,46,MAX(1,w-16),28);self.scope.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    [self.scope addTarget:self action:@selector(changed) forControlEvents:UIControlEventValueChanged];
    [self.header addSubview:self.field];[self.header addSubview:self.scope];self.tableView.tableHeaderView=self.header;
    [self tgApplyAppearance];
}
- (void)tgApplyAppearance{
    TGThemeApplyChrome(self);TGThemeTable(self.tableView);
    self.header.backgroundColor=TGThemeColor(@"group");TGThemeField(self.field);self.scope.tintColor=TGThemeColor(@"accent");
    [self.tableView reloadData];[self footer];
}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];CGFloat w=CGRectGetWidth(self.tableView.bounds);if(w>0&&fabs(w-CGRectGetWidth(self.header.frame))>.5){CGRect f=self.header.frame;f.size.width=w;self.header.frame=f;self.tableView.tableHeaderView=self.header;}}
- (void)tg24SearchPress:(UILongPressGestureRecognizer *)g{
    if(g.state!=UIGestureRecognizerStateBegan||![self valid])return;NSIndexPath *p=[self.tableView indexPathForRowAtPoint:[g locationInView:self.tableView]];
    if(!p||p.row<0||p.row>=(NSInteger)self.rows.count)return;NSDictionary *dialog=self.rows[p.row][@"dialog"];if(dialog)TG25PresentAnchoredManagement(self,dialog,self.slot,[self.tableView cellForRowAtIndexPath:p],nil,nil);
}
- (void)tg24SearchChanged:(NSNotification *)note{
    if(![note.userInfo[@"slot"] isEqual:self.slot]||![note.userInfo[@"removed"] boolValue])return;
    [self changed];
}
- (void)dealloc{[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];self.visible=YES;if(!TGCMSlotValid(self.slot)){[self.rows removeAllObjects];[self.tableView reloadData];self.failure=@"Account changed";[self footer];return;}if(!self.loaded&&!self.busy)[self changed];else if(self.pending)[self start];}
- (void)viewWillDisappear:(BOOL)animated{TG24CancelPendingManagement(self);[super viewWillDisappear:animated];self.visible=NO;[self.field resignFirstResponder];}
- (BOOL)textFieldShouldClear:(UITextField *)field{field.text=@"";[self changed];return NO;}
- (BOOL)textFieldShouldReturn:(UITextField *)field{[field resignFirstResponder];[self start];return YES;}
- (void)changed{
    ++self.revision;self.query=Trim(self.field.text);self.offsetPeer=nil;self.offsetRate=0;self.offsetID=0;self.pages=0;
    self.loaded=NO;self.more=NO;self.limited=NO;self.failure=nil;
    [self.rows removeAllObjects];[self.seen removeAllObjects];[self.tableView reloadData];
    self.pending=self.query.length>0&&[self.query lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=512;
    if(self.query.length&&!self.pending)self.failure=@"Search text is too long";
    [self footer];
    NSUInteger revision=self.revision;__weak TG23SearchController *weak=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.45*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TG23SearchController *c=weak;if(c&&c.revision==revision)[c start];});
}
- (void)start {if([self valid]&&self.pending&&!self.busy){self.pending=NO;[self loadPage];}}
- (void)retryOrMore{if(![self valid]||self.busy)return;if(self.pending){[self start];return;}if(self.failure||self.more)[self loadPage];}
- (void)footer{
    NSString *status=nil,*action=nil;
    if(self.busy||self.pending)status=@"Searching Telegram…";
    else if(self.failure){status=self.failure;if(TGCMSlotValid(self.slot)&&self.query.length&&[self.query lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=512)action=@"Retry";}
    else if(self.more)action=@"Load more";
    else if(self.limited)status=@"Result limit reached. Refine your search.";
    else if(self.loaded&&!self.rows.count)status=@"No matching messages";
    else if(!self.query.length)status=@"Enter a search query";
    if(!status&&!action){self.tableView.tableFooterView=[UIView new];return;}
    CGFloat w=MAX(1,CGRectGetWidth(self.tableView.bounds));
    UIView *v=[[UIView alloc]initWithFrame:CGRectMake(0,0,w,(status?48:0)+(action?44:0))];
    if(status){UILabel *l=[[UILabel alloc]initWithFrame:CGRectMake(10,0,MAX(1,w-20),48)];l.autoresizingMask=UIViewAutoresizingFlexibleWidth;l.text=status;l.textAlignment=NSTextAlignmentCenter;l.numberOfLines=2;l.font=[UIFont systemFontOfSize:13];l.textColor=TGThemeColor(@"secondary");[v addSubview:l];}
    if(action){UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.frame=CGRectMake(0,status?48:0,w,44);b.autoresizingMask=UIViewAutoresizingFlexibleWidth;b.tintColor=TGThemeColor(@"accent");[b setTitle:action forState:UIControlStateNormal];[b addTarget:self action:@selector(retryOrMore) forControlEvents:UIControlEventTouchUpInside];[v addSubview:b];}
    self.tableView.tableFooterView=v;
}
- (void)loadPage{
    if(self.busy||![self valid]||!self.query.length||self.pages>=TG23_PAGE_CAP)return;
    self.busy=YES;self.failure=nil;[self footer];
    uint32_t rate=self.offsetRate,mid=self.offsetID;NSDictionary *previous=self.offsetPeer;
    uint8_t b[768];TLWriter w;tl_writer_init(&w,b,sizeof(b));
    BOOL ok=TG23SearchHead(&w,self.query.UTF8String,self.scope.selectedSegmentIndex==1,rate)&&TGWriteInputPeer(&w,previous)&&TG23SearchTail(&w,mid);
    NSUInteger revision=self.revision;__weak TG23SearchController *weak=self;
    RPC(Body(&w,ok),@"messages.Messages",self.slot,NO,^(id result,NSString *error){
        TG23SearchController *c=weak;if(!c)return;c.busy=NO;
        if(!TGCMSlotValid(c.slot)){[c.rows removeAllObjects];[c.tableView reloadData];c.pending=NO;c.failure=@"Account changed";[c footer];return;}
        if(c.revision!=revision){[c footer];[c start];return;}
        NSString *kind=[result isKindOfClass:[NSDictionary class]]?result[@"_"]:nil;NSArray *messages=[result isKindOfClass:[NSDictionary class]]?result[@"messages"]:nil;
        BOOL slice=[kind isEqual:@"messages.messagesSlice"];
        if(error||(!slice&&![kind isEqual:@"messages.messages"])||![messages isKindOfClass:[NSArray class]]){c.failure=error?:@"Message search unavailable";[c footer];return;}
        NSDictionary *peers=PeerMap(result);NSMutableDictionary *topics=[NSMutableDictionary new];
        for(NSDictionary *topic in result[@"topics"])if([topic[@"_"] isEqual:@"forumTopic"]&&topic[@"id"]&&topic[@"peer"][@"channel_id"])topics[[NSString stringWithFormat:@"channel:%@:%@",topic[@"peer"][@"channel_id"],topic[@"id"]]]=topic;
        NSDictionary *rawLast=messages.lastObject;NSString *lastKey=TGAdvancedPeerKey(rawLast[@"peer_id"]);NSDictionary *lastPeer=lastKey?peers[lastKey]:nil;
        uint32_t nextID=[rawLast[@"id"] unsignedIntValue],nextRate=result[@"next_rate"]?[result[@"next_rate"] unsignedIntValue]:[rawLast[@"date"] unsignedIntValue];
        for(NSDictionary *m in messages){
            if(c.rows.count>=TG23_ROW_LIMIT)break;
            if(![m[@"_"] isEqual:@"message"]&&![m[@"_"] isEqual:@"messageService"])continue;
            NSString *key=TGAdvancedPeerKey(m[@"peer_id"]);uint32_t messageID=[m[@"id"] unsignedIntValue];if(!key.length||!messageID||messageID>INT32_MAX)continue;
            NSString *identity=[NSString stringWithFormat:@"%@:%u",key,messageID];if([c.seen containsObject:identity])continue;[c.seen addObject:identity];
            NSDictionary *dialog=peers[key];NSString *name=dialog[@"name"]?:@"Unavailable chat";
            if([dialog[@"peer"][@"self"] boolValue])name=@"Saved Messages";
            NSString *text=TG23ShortText(m[@"message"],512);if(!text.length)text=TG23ShortText(m[@"media"][@"webpage"][@"url"],512);if(!text.length)text=m[@"action"]?@"Service message":@"Media attachment";
            NSMutableDictionary *r=[@{@"name":name,@"text":text,@"id":@(messageID),@"date":m[@"date"]?:@0} mutableCopy];if(dialog)r[@"dialog"]=dialog;
            if([dialog[@"peer"][@"forum"] boolValue]){
                NSDictionary *reply=m[@"reply_to"];NSNumber *topicID=reply[@"reply_to_top_id"];if(!topicID&&[reply[@"forum_topic"] boolValue])topicID=reply[@"reply_to_msg_id"];
                if(!topicID&&[m[@"action"][@"_"] isEqual:@"messageActionTopicCreate"])topicID=@(messageID);
                if(!topicID)topicID=@1;
                NSDictionary *topic=topics[[NSString stringWithFormat:@"%@:%@",key,topicID]];
                if(topic)r[@"topic"]=topic;else r[@"forumFallback"]=@YES;
            }
            [c.rows addObject:r];
        }
        c.pages++;c.loaded=YES;
        BOOL progress=lastPeer&&TG23CursorProgress(rate,mid,[previous[@"peerKey"] isEqual:lastKey],nextRate,nextID);
        BOOL likelyMore=slice&&messages.count>0&&(messages.count>=TG23_PAGE_LIMIT||result[@"next_rate"]!=nil||[result[@"count"] unsignedIntegerValue]>c.rows.count);
        c.limited=c.rows.count>=TG23_ROW_LIMIT||c.pages>=TG23_PAGE_CAP;
        c.more=likelyMore&&progress&&!c.limited;
        if(likelyMore&&!progress&&!c.limited){c.limited=YES;}
        if(c.more){c.offsetRate=nextRate;c.offsetID=nextID;c.offsetPeer=lastPeer;}
        [c.tableView reloadData];[c footer];
    });
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section{(void)t;(void)section;return TGCMSlotValid(self.slot)?self.rows.count:0;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{
    UITableViewCell *cell=[t dequeueReusableCellWithIdentifier:@"GlobalMessage"];if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"GlobalMessage"];
    NSDictionary *r=self.rows[p.row];TGThemeCell(cell);
    NSString *date=[r[@"date"] unsignedIntValue]?[self.formatter stringFromDate:[NSDate dateWithTimeIntervalSince1970:[r[@"date"] doubleValue]]]:@"";
    cell.textLabel.text=[NSString stringWithFormat:@"%@ · %@",r[@"name"],date];cell.textLabel.font=[UIFont boldSystemFontOfSize:14*TGThemeInterfaceScale()];
    cell.detailTextLabel.text=[r[@"forumFallback"] boolValue]?[NSString stringWithFormat:@"[Open topics] %@",r[@"text"]]:r[@"text"];cell.detailTextLabel.font=[UIFont systemFontOfSize:14*TGThemeInterfaceScale()];cell.detailTextLabel.numberOfLines=2;
    cell.accessoryType=r[@"dialog"]?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;cell.selectionStyle=r[@"dialog"]?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;
    return cell;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{
    [t deselectRowAtIndexPath:p animated:NO];if(![self valid]||p.row<0||p.row>=(NSInteger)self.rows.count)return;
    NSDictionary *r=self.rows[p.row],*dialog=r[@"dialog"];if(!dialog)return;[self.field resignFirstResponder];
    UIViewController *next=nil;uint32_t mid=[r[@"id"] unsignedIntValue];
    if([dialog[@"peer"][@"forum"] boolValue]){if(r[@"topic"])next=TGSharedOpenForumSearchResult(dialog,r[@"topic"],mid);if(!next)next=TGForumOpen(dialog);}
    else {TGConversationController *chat=[[TGConversationController alloc]initWithDialog:dialog];[chat tgOpenSearchMessageID:mid];next=chat;}
    if(!next)return;
    if(self.splitViewController&&!self.splitViewController.collapsed)[self.splitViewController showDetailViewController:[[UINavigationController alloc]initWithRootViewController:next] sender:self];
    else [self.navigationController pushViewController:next animated:TGThemeMotion()];
}
@end
void TG23OpenSearch(UIViewController *owner,NSString *slot,NSString *query){
    if(!TGCMSlotValid(slot)||owner.presentedViewController||owner.navigationController.topViewController!=owner)return;
    [owner.view endEditing:YES];TG23SearchController *c=[[TG23SearchController alloc]initWithStyle:UITableViewStylePlain];
    c.slot=slot;c.initialQuery=query;[owner.navigationController pushViewController:c animated:TGThemeMotion()];
}

// 53124: Always resolve the exact peer and its current dialog before presenting
// management controls. Search/contact rows alone do not imply a server dialog.
static void TG25Fresh(NSDictionary *source,NSString *slot,BOOL fullNeeded,void (^done)(NSDictionary *,NSString *)){
    if(!TG24RegularPeer(source)||!TGCMSlotValid(slot)){done(nil,@"Peer unavailable");return;}
    uint8_t b[128];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=tl_write_u32(&w,TGCM_PEER_DIALOGS)&&tl_write_vector(&w,1)&&DialogPeer(&w,source);
    RPC(Body(&w,ok),@"messages.PeerDialogs",slot,NO,^(id result,NSString *error){
        if(error){done(nil,error);return;}
        NSString *key=source[@"peerKey"];NSDictionary *resolved=PeerMap(result)[key];NSMutableDictionary *r=[source mutableCopy];[r removeObjectForKey:@"tgGlobalResult"];[r removeObjectForKey:@"tg24Full"];r[@"tg24PolicyVerified"]=@NO;r[@"tg24HasDialog"]=@NO;r[@"topMessage"]=@0;
        if(resolved)r[@"peer"]=resolved[@"peer"];
        for(NSDictionary *d in result[@"dialogs"]){
            if(![d[@"_"] isEqual:@"dialog"]||![TGAdvancedPeerKey(d[@"peer"]) isEqual:key])continue;
            if(!resolved){done(nil,@"Server peer details unavailable");return;}
            r[@"tg24HasDialog"]=@YES;r[@"topMessage"]=d[@"top_message"]?:@0;r[@"pinned"]=d[@"pinned"]?:@NO;r[@"unread"]=d[@"unread_count"]?:@0;r[@"readInbox"]=d[@"read_inbox_max_id"]?:@0;r[@"tgFolderUnreadMark"]=d[@"unread_mark"]?:@NO;r[@"tgFolderArchive"]=d[@"folder_id"]?:@0;r[@"tgFolderNotify"]=d[@"notify_settings"]?:@{};break;
        }
        if(!TG24RegularPeer(r)){done(nil,@"Peer unavailable");return;}
        if(!fullNeeded){done(r,nil);return;}
        // Full user provides current contact metadata and blocked state. Full group
        // details provide fresh rights for owner/member operations.
        TGFetchPeerDetails(r,slot,^(NSDictionary *full,NSString *err){
            if(!TGCMSlotValid(slot)){done(nil,@"Account changed");return;}
            NSDictionary *fresh=(!err&&full)?PeerMap(full)[key]:nil;
            if(!err&&full){
                if(fresh)r[@"peer"]=fresh[@"peer"];
                NSDictionary *info=full[@"full_user"]?:full[@"full_chat"];
                if(info){r[@"tg24Full"]=info;if(info[@"notify_settings"])r[@"tgFolderNotify"]=info[@"notify_settings"];}
            }
            if(!TG24RegularPeer(r)){done(nil,@"Peer unavailable");return;}
            // No stale mutation of contacts, group ownership or membership if the
            // full fetch failed. Dialog-level actions still use the fresh snapshot.
            r[@"tg24PolicyVerified"]=@(!err&&fresh!=nil&&r[@"tg24Full"]!=nil);done(r,nil);
        });
    });
}
static void TG24Fresh(NSDictionary *source,NSString *slot,void (^done)(NSDictionary *,NSString *)){TG25Fresh(source,slot,YES,done);}
static BOOL TG24OwnerValid(UIViewController *owner,NSString *slot){
    if(!owner||!owner.isViewLoaded||!owner.view.window||!TGCMSlotValid(slot)||owner.presentedViewController||(owner.navigationController&&owner.navigationController.topViewController!=owner))return NO;
    UITabBarController *tab=owner.tabBarController;if(tab){UIViewController *branch=owner;while(branch.parentViewController&&branch.parentViewController!=tab)branch=branch.parentViewController;if(branch.parentViewController==tab&&tab.selectedViewController!=branch)return NO;}
    return YES;
}
static NSString *TG24BusyKey(NSString *slot){return [slot copy];}
static NSMutableSet *TG24Busy(void){static NSMutableSet *busy;static dispatch_once_t once;dispatch_once(&once,^{busy=[NSMutableSet new];});return busy;}
// Snapshot membership is supplied by the shared folder filter. Never advance past
// the top message captured at confirmation; preserve messages arriving later.
// On an ambiguous RPC error, consult the actual current dialog before retrying.
// Another client can finish the same read while this batch is processing.
BOOL TG49CanReadFolderRow(NSDictionary *row){
    return TG24RegularPeer(row)&&![row[@"tgGlobalResult"] boolValue]&&![row[@"peer"][@"self"] boolValue]&&(![row[@"unread"] unsignedIntValue]||([row[@"topMessage"] unsignedIntValue]>0&&[row[@"topMessage"] unsignedIntValue]<=INT32_MAX));
}
static BOOL TG48Flood(NSString *error){return error&&[error rangeOfString:@"FLOOD" options:NSCaseInsensitiveSearch].location!=NSNotFound;}
static void TG48ReadOne(NSDictionary *row,NSString *slot,BOOL retry,TGCMCompletion done){
    TG29ReadBegin(row);
    TGCMPerform(TGCMRead,row,slot,^(NSString *error){
        if(!TGCMSlotValid(slot)){done(@"Account changed");return;}
        if(!error){done(nil);return;}
        NSLog(@"[ReadAll] %@ read RPC: %@",row[@"peerKey"],error);
        if(TG48Flood(error)){done(error);return;}
        TG25Fresh(row,slot,NO,^(NSDictionary *fresh,NSString *verifyError){
            if(!TGCMSlotValid(slot)){done(@"Account changed");return;}
            if(verifyError||![fresh[@"tg24HasDialog"] boolValue]){
                NSLog(@"[ReadAll] %@ verification: %@",row[@"peerKey"],verifyError?:@"Dialog absent");
                if(TG48Flood(verifyError)){done(verifyError);return;}done(error);return;
            }
            uint32_t mid=[row[@"topMessage"] unsignedIntValue];
            BOOL historyOK=TG48HistoryConfirmed(mid,[row[@"unread"] unsignedIntValue],[fresh[@"readInbox"] unsignedIntValue],[fresh[@"unread"] unsignedIntValue]);
            BOOL markOK=TG48MarkConfirmed([row[@"tgFolderUnreadMark"] boolValue],[fresh[@"tgFolderUnreadMark"] boolValue]);
            // Preserve newer messages: even a retry uses the original watermark.
            TGReadSeed(fresh);
            TG29ReadFinish(row,historyOK,markOK&&[row[@"tgFolderUnreadMark"] boolValue]);
            if(historyOK&&markOK){done(nil);return;}
            if(!retry){done(error);return;}
            NSMutableDictionary *candidate=[row mutableCopy];candidate[@"peer"]=fresh[@"peer"];
            if(historyOK)candidate[@"unread"]=@0;
            if(markOK)candidate[@"tgFolderUnreadMark"]=@NO;
            TG48ReadOne(candidate,slot,NO,done);
        });
    });
}
static void TG46ReadNext(NSArray *rows,NSString *slot,NSUInteger index,NSUInteger success,NSUInteger failed,NSString *firstError,void (^done)(NSUInteger,NSUInteger,NSString *)){
    if(!TGCMSlotValid(slot)||index>=rows.count){[TG24Busy() removeObject:slot];if(done)done(success,failed+(rows.count-index),TGCMSlotValid(slot)?firstError:@"Account changed");return;}
    NSDictionary *row=rows[index];if(!TG24RegularPeer(row)||[row[@"tgGlobalResult"] boolValue]||[row[@"peer"][@"self"] boolValue]){
        dispatch_async(dispatch_get_main_queue(),^{TG46ReadNext(rows,slot,index+1,success,failed+1,firstError?:@"Peer unavailable",done);});return;
    }
    NSDictionary *confirmed=TGReadMerge(row);
    if(![confirmed[@"unread"] unsignedIntValue]&&![confirmed[@"tgFolderUnreadMark"] boolValue]){
        TG29ReadFinish(row,YES,[row[@"tgFolderUnreadMark"] boolValue]);
        dispatch_async(dispatch_get_main_queue(),^{TG46ReadNext(rows,slot,index+1,success+1,failed,firstError,done);});return;
    }
    TG48ReadOne(row,slot,YES,^(NSString *error){
        if(!TGCMSlotValid(slot)){[TG24Busy() removeObject:slot];if(done)done(success,failed+rows.count-index,@"Account changed");return;}
        if(TG48Flood(error)){[TG24Busy() removeObject:slot];if(done)done(success,failed+rows.count-index,error);return;}
        dispatch_async(dispatch_get_main_queue(),^{TG46ReadNext(rows,slot,index+1,success+(error?0:1),failed+(error?1:0),firstError?:error,done);});
    });
}
void TG46ReadFolderRows(NSArray *rows,NSString *slot,void (^done)(NSUInteger,NSUInteger,NSString *)){
    if(!TGCMSlotValid(slot)||[TG24Busy() containsObject:slot]){if(done)done(0,rows.count,@"Chat management is busy or account changed");return;}
    if(!rows.count){if(done)done(0,0,nil);return;}[TG24Busy() addObject:slot];TG46ReadNext([rows copy],[slot copy],0,0,0,nil,done);
}
static void TG24After(UIViewController *owner,NSString *slot,void (^work)(UIViewController *)){
    __weak UIViewController *weak=owner;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.4*NSEC_PER_SEC)),dispatch_get_main_queue(),^{UIViewController *c=weak;if(TG24OwnerValid(c,slot))work(c);});
}
static void TG24Do(UIViewController *owner,NSDictionary *row,NSString *slot,TGCMAction action){
    if(!TG24OwnerValid(owner,slot)||[TG24Busy() containsObject:TG24BusyKey(slot)])return;
    [TG24Busy() addObject:TG24BusyKey(slot)];__weak UIViewController *weak=owner;
    if(action==TGCMRead)TG29ReadBegin(row);
    TGCMPerform(action,row,slot,^(NSString *error){
        [TG24Busy() removeObject:TG24BusyKey(slot)];if(!TGCMSlotValid(slot))return;
        if(!error&&action==TGCMUnread)TG29UnreadReset(row);
        if(!error&&action<=TGCMTop&&action!=TGCMRead)TG24Changed(row,slot,NO);
        if(error){UIViewController *c=weak;if(TG24OwnerValid(c,slot))TGCMShowError(c,error);}
    });
}
static void TG24EditContact(UIViewController *owner,NSDictionary *row,NSString *slot){
    if(TG24OwnerValid(owner,slot)&&IsUser(row)&&![TG24Busy() containsObject:slot])TG28OpenContactForm(owner,slot,row);
}
static void TG24ShowMembers(UIViewController *owner,NSDictionary *row,NSString *slot);
static char TG24RequestKey,TG25PanelKey;

void TG24CancelPendingManagement(UIViewController *owner){
    if(!owner)return;
    TGContextMenu *panel=objc_getAssociatedObject(owner,&TG25PanelKey);[panel dismiss];
    objc_setAssociatedObject(owner,&TG25PanelKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(owner,&TG24RequestKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static NSDictionary *TG25Item(NSString *key,NSString *title,NSString *icon,NSString *group,BOOL danger){
    return @{@"key":key,@"title":title,@"icon":icon,@"group":group,@"destructive":@(danger)};
}
static TGContextMenu *TG25Panel(UIViewController *owner,UIView *anchor,NSString *title,NSString *message,NSArray *items,void (^pick)(NSString *)){
    if(!owner||!owner.isViewLoaded||!owner.view.window)return nil;
    UIView *host=owner.tabBarController.view?:owner.splitViewController.view?:owner.navigationController.view?:owner.view;
    if(!host.window||host.window!=owner.view.window)host=owner.view;
    if(!anchor.window||anchor.window!=host.window)anchor=owner.navigationController.navigationBar;
    if(!anchor.window||anchor.window!=host.window)anchor=owner.view;
    TGContextMenu *old=objc_getAssociatedObject(owner,&TG25PanelKey);[old dismiss];
    TGContextMenu *menu=[TGContextMenu showInView:host anchor:anchor title:title?:@"Manage Chat" message:message rows:items selection:pick];
    objc_setAssociatedObject(owner,&TG25PanelKey,menu,OBJC_ASSOCIATION_RETAIN_NONATOMIC);return menu;
}
static void TG25Confirm(UIViewController *owner,UIView *anchor,NSDictionary *row,NSString *slot,TGCMAction action,NSString *title,NSString *message){
    if(!TG24OwnerValid(owner,slot))return;
    __weak UIViewController *weak=owner;
    TG25Panel(owner,anchor,title,message,@[TG25Item(@"confirm",title,@"check",@"confirm",action!=TGCMUnblock),TG25Item(@"cancel",@"Cancel",@"cancel",@"cancel",NO)],^(NSString *key){
        UIViewController *c=weak;if([key isEqual:@"confirm"]&&TG24OwnerValid(c,slot))TG24Do(c,row,slot,action);
    });
}
static void TG25DeleteOptions(UIViewController *owner,UIView *anchor,NSDictionary *row,NSString *slot){
    if(!TG24OwnerValid(owner,slot))return;
    NSMutableArray *items=[NSMutableArray arrayWithObject:TG25Item(@"me",@"Delete for Me",@"trash",@"delete",YES)];
    if(![row[@"peer"][@"bot"] boolValue])[items addObject:TG25Item(@"both",@"Delete for Both",@"trash",@"delete",YES)];
    [items addObject:TG25Item(@"cancel",@"Cancel",@"cancel",@"cancel",NO)];__weak UIViewController *weak=owner;
    TG25Panel(owner,anchor,@"Delete Chat",@"Delete the conversation up to the verified snapshot. Newer messages are excluded. This cannot be undone.",items,^(NSString *key){
        UIViewController *c=weak;if(!TG24OwnerValid(c,slot))return;
        if([key isEqual:@"me"])TG24Do(c,row,slot,TGCMDeleteChat);
        else if([key isEqual:@"both"])TG24Do(c,row,slot,TGCMDeleteBoth);
    });
}
static NSString *TG25ActionKey(TGCMAction action){return [NSString stringWithFormat:@"a%lu",(unsigned long)action];}
static BOOL TG25DecodeAction(NSString *key,TGCMAction *action){
    if(![key hasPrefix:@"a"]||key.length<2)return NO;
    NSInteger n=[[key substringFromIndex:1] integerValue];if(n<0||n>TGCMReportSpam||![key isEqual:TG25ActionKey((TGCMAction)n)])return NO;
    *action=(TGCMAction)n;return YES;
}
static BOOL TG25RequiresFull(NSString *key){
    if([key isEqual:@"edit"]||[key isEqual:@"block-state"]||[key isEqual:@"members"]||[key isEqual:@"administration"]||[key isEqual:@"chat-actions"]||[key isEqual:@"notifications"])return YES;
    TGCMAction action;if(!TG25DecodeAction(key,&action))return NO;
    return action==TGCMRemoveContact||action==TGCMBlock||action==TGCMUnblock||action==TGCMLeave||action==TGCMDeleteGroup||action==TGCMReportSpam;
}
// The initial panel is a local snapshot. No fresh RPC or profile lookup in its construction.
// Only the selected operation enters this cancelable preflight.
static void TG25RequestManagement(UIViewController *owner,UIView *anchor,NSDictionary *row,NSString *slot,BOOL full,void (^ready)(UIViewController *,UIView *,NSDictionary *)){
    if(!TG24OwnerValid(owner,slot)||!TG24RegularPeer(row))return;
    if([TG24Busy() containsObject:slot]){TGCMShowError(owner,@"Another chat action is in progress");return;}
    __weak UIViewController *weak=owner;__weak UIView *weakAnchor=anchor;
    NSObject *token=[NSObject new];objc_setAssociatedObject(owner,&TG24RequestKey,token,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    TGContextMenu *pending=TG25Panel(owner,anchor,row[@"name"]?:@"Manage Chat",nil,@[
        @{@"key":@"wait",@"title":@"Checking chat…",@"group":@"load",@"disabled":@YES,@"loading":@YES},
        TG25Item(@"cancel",@"Cancel",@"cancel",@"cancel",NO)],nil);
    if(!pending||!pending.superview)return;
    TG25Fresh(row,slot,full,^(NSDictionary *fresh,NSString *error){
        UIViewController *c=weak;if(!c||objc_getAssociatedObject(c,&TG24RequestKey)!=token||!pending.superview)return;
        [pending dismiss];objc_setAssociatedObject(c,&TG24RequestKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if(!TG24OwnerValid(c,slot))return;
        if(error){TGCMShowError(c,error);return;}
        ready(c,weakAnchor,fresh);
    });
}
static BOOL TG25ActionAllowed(TGCMAction action,NSDictionary *row){
    NSDictionary *p=row[@"peer"];NSString *key=row[@"peerKey"];BOOL selfPeer=[p[@"self"] boolValue],user=[key hasPrefix:@"user:"],channel=[key hasPrefix:@"channel:"],has=[row[@"tg24HasDialog"] boolValue],verified=[row[@"tg24PolicyVerified"] boolValue],hasHistory=[row[@"topMessage"] unsignedIntValue]>0;
    switch(action){
        case TGCMArchive:case TGCMUnarchive:case TGCMUnread:case TGCMRead:case TGCMMute:case TGCMUnmute:return has&&!selfPeer;
        case TGCMPin:case TGCMUnpin:return has;
        case TGCMTop:return has&&[row[@"pinned"] boolValue];
        case TGCMClear:return has&&hasHistory&&(!channel||([p[@"megagroup"] boolValue]&&![p[@"forum"] boolValue]));
        case TGCMDeleteChat:case TGCMDeleteBoth:return has&&hasHistory&&user&&!selfPeer&&(action!=TGCMDeleteBoth||![p[@"bot"] boolValue]);
        case TGCMRemoveContact:return verified&&IsUser(row)&&[p[@"contact"] boolValue];
        case TGCMBlock:case TGCMUnblock:return verified&&IsUser(row);
        case TGCMReportSpam:return verified&&IsUser(row)&&[row[@"tg24Full"][@"settings"][@"report_spam"] boolValue];
        case TGCMLeave:case TGCMDeleteGroup:return TG24GroupAllowed(user,verified,[p[@"creator"] boolValue],[p[@"left"] boolValue],action==TGCMDeleteGroup);
    }
    return NO;
}
static void TG25Execute(UIViewController *owner,UIView *anchor,NSDictionary *row,NSString *slot,TGCMAction action){
    if(!TG25ActionAllowed(action,row)){TGCMShowError(owner,@"This action is no longer available for this chat.");return;}
    BOOL archived=[row[@"tgFolderArchive"] boolValue],pinned=[row[@"pinned"] boolValue],unread=[row[@"unread"] unsignedIntValue]||[row[@"tgFolderUnreadMark"] boolValue],muted=[row[@"tgFolderNotify"][@"mute_until"] doubleValue]>[[NSDate date] timeIntervalSince1970];
    if((action==TGCMArchive&&archived)||(action==TGCMUnarchive&&!archived)||(action==TGCMPin&&pinned)||(action==TGCMUnpin&&!pinned)||(action==TGCMRead&&!unread)||(action==TGCMUnread&&unread)||(action==TGCMMute&&muted)||(action==TGCMUnmute&&!muted)){
        TG24Changed(row,slot,NO);return;
    }
    if(action==TGCMClear)TG25Confirm(owner,anchor,row,slot,action,@"Clear History",@"Clear your history up to the verified snapshot. Newer messages are excluded. This cannot be undone.");
    else if(action==TGCMDeleteChat)TG25DeleteOptions(owner,anchor,row,slot);
    else if(action==TGCMRemoveContact)TG25Confirm(owner,anchor,row,slot,action,@"Delete Contact",@"Remove this person from your contacts. The chat and its messages are not deleted.");
    else if(action==TGCMBlock||action==TGCMUnblock){
        BOOL blocked=[row[@"tg24Full"][@"blocked"] boolValue];if(blocked==(action==TGCMBlock)){TG24Changed(row,slot,NO);return;}
        TG25Confirm(owner,anchor,row,slot,action,blocked?@"Unblock User":@"Block User",blocked?@"Allow this user to contact you again.":@"Prevent this user from contacting you.");
    }
    else if(action==TGCMReportSpam)TG25Confirm(owner,anchor,row,slot,action,@"Report Spam",@"Send a spam report to Telegram for this peer. Only report genuine spam.");
    else if(action==TGCMLeave||action==TGCMDeleteGroup){
        BOOL channel=[row[@"peerKey"] hasPrefix:@"channel:"]&&![row[@"peer"][@"megagroup"] boolValue];
        NSString *title=action==TGCMLeave?(channel?@"Leave Channel":@"Leave Group"):(channel?@"Delete Channel":@"Delete Group");
        TG25Confirm(owner,anchor,row,slot,action,title,action==TGCMLeave?@"Leave this group or channel. You may need an invitation to rejoin.":@"Permanently delete this group or channel for everyone. This cannot be undone.");
    }else TG24Do(owner,row,slot,action);
}
static void TG25Menu(UIViewController *owner,UIView *anchor,NSDictionary *row,NSString *slot,NSArray *extras,void (^extraPick)(NSString *));
static void TG25Select(UIViewController *owner,UIView *anchor,NSDictionary *row,NSString *slot,NSString *key,NSArray *extras,void (^extraPick)(NSString *)){
    if([key isEqual:@"cancel"])return;
    for(NSDictionary *extra in extras)if([key isEqual:extra[@"key"]]){if(extraPick)extraPick(key);return;}
    TGCMAction fastAction;
    if(TG25DecodeAction(key,&fastAction)&&fastAction==TGCMRead&&TG24OwnerValid(owner,slot)&&TG24RegularPeer(row)&&![row[@"tgGlobalResult"] boolValue]&&![row[@"peer"][@"self"] boolValue]&&(!row[@"tg24HasDialog"]||[row[@"tg24HasDialog"] boolValue])&&([row[@"topMessage"] unsignedIntValue]||[row[@"tgFolderUnreadMark"] boolValue])){
        TG24Do(owner,row,slot,TGCMRead);return;
    }
    TG25RequestManagement(owner,anchor,row,slot,TG25RequiresFull(key),^(UIViewController *c,UIView *a,NSDictionary *fresh){
        if([key isEqual:@"chat-actions"]){TG25Menu(c,a,fresh,slot,extras,extraPick);return;}
        if([key isEqual:@"edit"]){
            if(![fresh[@"tg24PolicyVerified"] boolValue]||!IsUser(fresh)||![fresh[@"peer"][@"contact"] boolValue]){TGCMShowError(c,@"Contact is no longer available");return;}TG24EditContact(c,fresh,slot);return;
        }
        if([key isEqual:@"administration"]){if(![fresh[@"tg24PolicyVerified"] boolValue]){TGCMShowError(c,@"Group details unavailable");return;}TG26Administration(c,fresh,slot);return;}
        if([key isEqual:@"members"]){
            NSDictionary *p=fresh[@"peer"];BOOL channel=[fresh[@"peerKey"] hasPrefix:@"channel:"];
            if(![fresh[@"tg24PolicyVerified"] boolValue]||[p[@"left"] boolValue]||(![p[@"creator"] boolValue]&&![p[@"admin_rights"][@"ban_users"] boolValue])||(channel&&![p[@"megagroup"] boolValue])||[fresh[@"peerKey"] hasPrefix:@"user:"]){TGCMShowError(c,@"Member management permission unavailable");return;}
            TG24ShowMembers(c,fresh,slot);return;
        }
        if([key isEqual:@"block-state"]){
            TG25Execute(c,a,fresh,slot,[fresh[@"tg24Full"][@"blocked"] boolValue]?TGCMUnblock:TGCMBlock);return;
        }
        if([key isEqual:@"notifications"]){
            BOOL muted=[fresh[@"tgFolderNotify"][@"mute_until"] doubleValue]>[[NSDate date] timeIntervalSince1970];
            TGCMAction action=muted?TGCMUnmute:TGCMMute;
            if(!TG25ActionAllowed(action,fresh)){TGCMShowError(c,@"Notification settings unavailable");return;}
            __weak UIViewController *weak=c;
            TG25Panel(c,a,@"Notifications",nil,@[TG25Item(@"apply",muted?@"Unmute Notifications":@"Mute Notifications",muted?@"unmute":@"mute",@"notify",NO),TG25Item(@"cancel",@"Cancel",@"cancel",@"cancel",NO)],^(NSString *choice){UIViewController *owner=weak;if([choice isEqual:@"apply"]&&TG24OwnerValid(owner,slot))TG24Do(owner,fresh,slot,action);});return;
        }
        TGCMAction action;if(TG25DecodeAction(key,&action))TG25Execute(c,a,fresh,slot,action);
    });
}
static void TG25Menu(UIViewController *owner,UIView *anchor,NSDictionary *row,NSString *slot,NSArray *extras,void (^extraPick)(NSString *)){
    if(!TG24OwnerValid(owner,slot)||!TG24RegularPeer(row))return;
    NSDictionary *p=row[@"peer"];NSString *key=row[@"peerKey"];BOOL user=[key hasPrefix:@"user:"],channel=[key hasPrefix:@"channel:"],selfPeer=[p[@"self"] boolValue],creator=[p[@"creator"] boolValue],left=[p[@"left"] boolValue];
    BOOL has=row[@"tg24HasDialog"]?[row[@"tg24HasDialog"] boolValue]:(![row[@"tgGlobalResult"] boolValue]&&(row[@"tgFolderArchive"]!=nil||row[@"pinned"]!=nil||[row[@"topMessage"] unsignedIntValue]>0));
    BOOL verified=[row[@"tg24PolicyVerified"] boolValue];NSDictionary *full=row[@"tg24Full"];BOOL knownFull=full!=nil;
    NSMutableArray *items=[NSMutableArray new];void (^add)(TGCMAction,NSString *,NSString *,NSString *,BOOL)=^(TGCMAction action,NSString *title,NSString *icon,NSString *group,BOOL danger){[items addObject:TG25Item(TG25ActionKey(action),title,icon,group,danger)];};
    if(has){
        BOOL archive=[row[@"tgFolderArchive"] boolValue],pinned=[row[@"pinned"] boolValue],unread=[row[@"unread"] unsignedIntValue]||[row[@"tgFolderUnreadMark"] boolValue];
        if(!selfPeer)add(unread?TGCMRead:TGCMUnread,unread?@"Mark as Read":@"Mark as Unread",unread?@"read":@"unread",@"chat",NO);
        add(pinned?TGCMUnpin:TGCMPin,pinned?@"Unpin Chat":@"Pin Chat",pinned?@"unpin":@"pin",@"chat",NO);if(pinned)add(TGCMTop,@"Move Pin to Top",@"pin",@"chat",NO);
        if(!selfPeer){
            NSDictionary *notify=row[@"tgFolderNotify"]?:full[@"notify_settings"];
            if(notify){BOOL mute=[notify[@"mute_until"] doubleValue]>[[NSDate date] timeIntervalSince1970];add(mute?TGCMUnmute:TGCMMute,mute?@"Unmute Notifications":@"Mute Notifications",mute?@"unmute":@"mute",@"chat",NO);}
            else [items addObject:TG25Item(@"notifications",@"Notifications…",@"mute",@"chat",NO)];
            add(archive?TGCMUnarchive:TGCMArchive,archive?@"Unarchive":@"Archive",archive?@"unarchive":@"archive",@"chat",NO);
        }
    }else if(!row[@"tg24HasDialog"])[items addObject:TG25Item(@"chat-actions",@"Chat Actions…",@"manage",@"chat",NO)];
    if(extras.count)[items addObjectsFromArray:extras];
    if(user&&!selfPeer&&IsUser(row)&&(!row[@"tg24HasDialog"]||verified)){
        if([p[@"contact"] boolValue]){[items addObject:TG25Item(@"edit",@"Edit Contact",@"edit-contact",@"contact",NO)];add(TGCMRemoveContact,@"Delete Contact",@"contact",@"contact",YES);}
        if(knownFull){BOOL blocked=[full[@"blocked"] boolValue];add(blocked?TGCMUnblock:TGCMBlock,blocked?@"Unblock User":@"Block User",@"block",@"contact",!blocked);}
        else [items addObject:TG25Item(@"block-state",@"Block / Unblock…",@"block",@"contact",YES)];
        if((!knownFull&&![p[@"contact"] boolValue])||[full[@"settings"][@"report_spam"] boolValue])add(TGCMReportSpam,@"Report Spam",@"report",@"contact",YES);
    }
    if(!user&&!left&&(!row[@"tg24HasDialog"]||verified)){
        [items addObject:TG25Item(@"administration",@"Administration",@"members",@"group",NO)];
        if((creator||[p[@"admin_rights"][@"ban_users"] boolValue])&&(!channel||[p[@"megagroup"] boolValue]))[items addObject:TG25Item(@"members",@"Manage Members",@"members",@"group",NO)];
        add(creator?TGCMDeleteGroup:TGCMLeave,creator?(channel&&![p[@"megagroup"] boolValue]?@"Delete Channel":@"Delete Group"):(channel&&![p[@"megagroup"] boolValue]?@"Leave Channel":@"Leave Group"),creator?@"trash":@"leave",@"danger",YES);
    }
    if(has&&[row[@"topMessage"] unsignedIntValue]){
        if(!channel||([p[@"megagroup"] boolValue]&&![p[@"forum"] boolValue]))add(TGCMClear,@"Clear History",@"clear",@"danger",YES);
        if(user&&!selfPeer)add(TGCMDeleteChat,@"Delete Chat…",@"trash",@"danger",YES);
    }
    if(!items.count){TGCMShowError(owner,@"No management actions available for this peer.");return;}
    __weak UIViewController *weak=owner;__weak UIView *weakAnchor=anchor;
    TG25Panel(owner,anchor,row[@"name"]?:@"Manage Chat",nil,items,^(NSString *selected){
        UIViewController *c=weak;if(TG24OwnerValid(c,slot))TG25Select(c,weakAnchor,row,slot,selected,extras,extraPick);
    });
}
void TG25PresentAnchoredManagement(UIViewController *owner,NSDictionary *row,NSString *slot,UIView *anchor,NSArray *extras,void (^extraPick)(NSString *)){
    if(!TG24OwnerValid(owner,slot))return;
    double start=CACurrentMediaTime();TG24CancelPendingManagement(owner);
    if(TG24RegularPeer(row))TG25Menu(owner,anchor,[row copy],slot,extras,extraPick);
    else if(extras.count){__weak UIViewController *weak=owner;TG25Panel(owner,anchor,row[@"name"]?:@"Profile",nil,extras,^(NSString *key){if(TG24OwnerValid(weak,slot)&&extraPick)extraPick(key);});}
    else return;
    TGPerfMetric(@"chat_manage_menu_open_ms",(CACurrentMediaTime()-start)*1000.0);
}
void TG24PresentManagement(UIViewController *owner,NSDictionary *row,NSString *slot){TG25PresentAnchoredManagement(owner,row,slot,nil,nil,nil);}
void TG25QuickAnchoredManagement(UIViewController *owner,NSDictionary *row,NSString *slot,UIView *anchor,TGCMAction action){
    TG25RequestManagement(owner,anchor,row,slot,NO,^(UIViewController *c,UIView *anchor,NSDictionary *fresh){TG25Execute(c,anchor,fresh,slot,action);});
}
void TG24QuickManagement(UIViewController *owner,NSDictionary *row,NSString *slot,TGCMAction action){TG25QuickAnchoredManagement(owner,row,slot,nil,action);}

@interface TG24MembersController : UITableViewController
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) NSDictionary *group;
@property(nonatomic,strong) NSMutableArray *members;
@property(nonatomic,strong) NSMutableSet *seen;
@property(nonatomic) NSUInteger offset;
@property(nonatomic) BOOL busy,more;
@property(nonatomic,copy) NSString *status;
@end
@implementation TG24MembersController
- (BOOL)valid{return TG24OwnerValid(self,self.slot);}
- (void)viewDidLoad{
    [super viewDidLoad];self.title=@"Remove Members";self.members=[NSMutableArray new];self.seen=[NSMutableSet new];self.more=YES;
    TGThemeTable(self.tableView);TGThemeApplyChrome(self);[self loadNext];
}
- (void)loadNext{
    if(self.busy||!self.more||!TGCMSlotValid(self.slot))return;
    self.busy=YES;self.status=@"Loading…";[self.tableView reloadData];
    BOOL channel=[self.group[@"peerKey"] hasPrefix:@"channel:"];uint8_t b[128];TLWriter w;tl_writer_init(&w,b,sizeof(b));
    BOOL ok=channel?(tl_write_u32(&w,TG24_GET_PARTICIPANTS)&&InputChannel(&w,self.group)&&tl_write_u32(&w,TG24_RECENT)&&tl_write_u32(&w,(uint32_t)self.offset)&&tl_write_u32(&w,100)&&tl_write_u64(&w,0)):(tl_write_u32(&w,0xaeb00b34u)&&tl_write_u64(&w,[self.group[@"peer"][@"id"] unsignedLongLongValue]));
    __weak TG24MembersController *weak=self;
    RPC(Body(&w,ok),channel?@"channels.ChannelParticipants":@"messages.ChatFull",self.slot,NO,^(id result,NSString *error){
        TG24MembersController *c=weak;if(!c)return;c.busy=NO;if(!TGCMSlotValid(c.slot)){[c.members removeAllObjects];c.more=NO;c.status=@"Account changed";[c.tableView reloadData];return;}
        if(error){c.status=@"Load failed · Tap to retry";[c.tableView reloadData];return;}
        NSDictionary *map=PeerMap(result);NSArray *records=channel?result[@"participants"]:result[@"full_chat"][@"participants"][@"participants"];
        if(![records isKindOfClass:[NSArray class]]){c.more=NO;c.status=@"Member list unavailable";[c.tableView reloadData];return;}
        for(NSDictionary *record in records){
            if(c.members.count>=1000)break;
            // Do not offer owner, admin, banned or self rows.
            if(![record[@"_"] isEqual:(channel?@"channelParticipant":@"chatParticipant")])continue;
            NSString *key=[NSString stringWithFormat:@"user:%@",record[@"user_id"]];NSDictionary *r=map[key];
            if(!IsUser(r)||[c.seen containsObject:key])continue;[c.seen addObject:key];[c.members addObject:r];
        }
        c.offset+=records.count;c.more=channel&&records.count>=100&&c.offset<[result[@"count"] unsignedIntegerValue]&&c.offset<2000&&c.members.count<1000;
        c.status=c.more?@"Load more":(c.members.count?@"End of available members":@"No removable members");[c.tableView reloadData];
    });
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{(void)t;(void)s;return self.members.count+1;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{
    UITableViewCell *cell=[t dequeueReusableCellWithIdentifier:@"Member"];if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"Member"];TGThemeCell(cell);
    NSDictionary *r=p.row<(NSInteger)self.members.count?self.members[p.row]:nil;cell.textLabel.text=r?r[@"name"]:self.status;cell.detailTextLabel.text=r?r[@"preview"]:@"";cell.accessoryType=r?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;return cell;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{
    [t deselectRowAtIndexPath:p animated:YES];if(self.busy||![self valid])return;
    if(p.row==(NSInteger)self.members.count){[self loadNext];return;}if(p.row<0||p.row>=(NSInteger)self.members.count)return;
    NSDictionary *member=self.members[p.row];BOOL channel=[self.group[@"peerKey"] hasPrefix:@"channel:"];
    UIAlertController *a=[UIAlertController alertControllerWithTitle:channel?@"Remove and Ban Member?":@"Remove Member?" message:channel?@"This user will be removed and prevented from rejoining until an admin unbans them. Existing messages are not deleted.":@"This user will be removed from the group. Existing messages are not deleted." preferredStyle:UIAlertControllerStyleAlert];__weak TG24MembersController *weak=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:channel?@"Remove & Ban":@"Remove" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *item){(void)item;TG24After(weak,weak.slot,^(UIViewController *owner){
        TG24MembersController *c=(TG24MembersController *)owner;if(c.busy||!IsUser(member))return;c.busy=YES;
        TG24Fresh(c.group,c.slot,^(NSDictionary *fresh,NSString *err){
            if(!TGCMSlotValid(c.slot))return;
            NSDictionary *peer=fresh[@"peer"];BOOL allowed=!err&&[fresh[@"tg24PolicyVerified"] boolValue]&&![peer[@"left"] boolValue]&&([peer[@"creator"] boolValue]||[peer[@"admin_rights"][@"ban_users"] boolValue]);
            if(!allowed){c.busy=NO;if([c valid])TGCMShowError(c,err?:@"Removal permission unavailable");return;}
            if(![c valid]){c.busy=NO;return;}
            uint8_t b[128];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=channel?(tl_write_u32(&w,TG24_EDIT_BANNED)&&InputChannel(&w,fresh)&&TGWriteInputPeer(&w,member)&&TG24BanRights(&w)):(TG24RemoveBasicHead(&w,[peer[@"id"] unsignedLongLongValue])&&InputUser(&w,member));
            RPC(Body(&w,ok),@"Updates",c.slot,YES,^(id result,NSString *error){(void)result;c.busy=NO;if(!TGCMSlotValid(c.slot))return;if(error){if([c valid])TGCMShowError(c,error);return;}[c.members removeAllObjects];[c.seen removeAllObjects];c.offset=0;c.more=YES;[c loadNext];TG24Changed(fresh,c.slot,NO);});
        });
    });}]];
    [self presentViewController:a animated:YES completion:nil];
}
@end
static void TG24ShowMembers(UIViewController *owner,NSDictionary *row,NSString *slot){
    if(!TG24OwnerValid(owner,slot)||!owner.navigationController)return;
    TG24MembersController *c=[[TG24MembersController alloc]initWithStyle:UITableViewStylePlain];c.slot=slot;c.group=row;[owner.navigationController pushViewController:c animated:TGThemeMotion()];
}
