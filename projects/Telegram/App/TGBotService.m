#import "TGBotService.h"
#import "TGBotWire.h"
#import "TGAdvancedMessage.h"
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#import "TGInputPeer.h"
#import "TGSchemaDecoder.h"
#include "auth_store.h"
#include "rpc.h"
#include <unistd.h>
extern void TGUpdatesWake(void);
NSDictionary *TGBotMarkup(id raw){
    if(![raw isKindOfClass:[NSDictionary class]])return @{};
    NSString *kind=raw[@"_"];BOOL inlineKeyboard=[kind isEqual:@"replyInlineMarkup"];
    if(([kind isEqual:@"replyKeyboardHide"]||[kind isEqual:@"replyKeyboardForceReply"])&&![raw[@"selective"] boolValue])return @{@"hide":@YES};
    if(!inlineKeyboard&&![kind isEqual:@"replyKeyboardMarkup"])return @{};
    // Selective keyboards require recipient validation; do not expose them yet.
    if([raw[@"selective"] boolValue])return @{};
    NSArray *rows=raw[@"rows"];if(![rows isKindOfClass:[NSArray class]])return @{};
    NSMutableArray *result=[NSMutableArray array];NSUInteger count=0;
    for(id row in rows){
        if(![row isKindOfClass:[NSDictionary class]]||![row[@"buttons"] isKindOfClass:[NSArray class]])continue;
        NSMutableArray *buttons=[NSMutableArray array];
        for(id b in row[@"buttons"]){
            if(count>=64)break;
            if(![b isKindOfClass:[NSDictionary class]]||![b[@"text"] isKindOfClass:[NSString class]]||![b[@"text"] length]||[b[@"text"] length]>256)continue;
            NSMutableDictionary *entry=[@{@"text":b[@"text"],@"kind":@"unsupported"} mutableCopy];
            NSString *type=b[@"_"];
            if(inlineKeyboard&&[type isEqual:@"keyboardButtonCallback"]&&![b[@"requires_password"] boolValue]&&[b[@"data"] isKindOfClass:[NSData class]]&&[b[@"data"] length]<=TGBOT_MAX_DATA){entry[@"kind"]=@"callback";entry[@"data"]=b[@"data"];}
            else if(inlineKeyboard&&[type isEqual:@"keyboardButtonUrl"]&&[b[@"url"] isKindOfClass:[NSString class]]&&[b[@"url"] length]<=4096){entry[@"kind"]=@"url";entry[@"url"]=b[@"url"];}
            else if(!inlineKeyboard&&[type isEqual:@"keyboardButton"]){entry[@"kind"]=@"reply";}
            else if(!inlineKeyboard&&[type isEqual:@"keyboardButtonRequestPeer"]&&[b[@"peer_type"] isKindOfClass:[NSDictionary class]]&&[b[@"peer_type"][@"_"] isEqual:@"requestPeerTypeUser"]&&[b[@"button_id"] isKindOfClass:[NSNumber class]]&&[b[@"max_quantity"] intValue]>0&&[b[@"max_quantity"] intValue]<=10){entry[@"kind"]=@"requestPeer";entry[@"peer_type"]=b[@"peer_type"];entry[@"button_id"]=b[@"button_id"];entry[@"max_quantity"]=b[@"max_quantity"];}

            [buttons addObject:[entry copy]];count++;
        }
        if(buttons.count)[result addObject:[buttons copy]];
        if(count>=64)break;
    }
    return result.count?@{@"rows":[result copy],@"inline":@(inlineKeyboard),@"singleUse":@(!inlineKeyboard&&[raw[@"single_use"] boolValue])}:@{};
}
@interface TGBotResult : NSObject
@property(nonatomic,strong) NSDictionary *value;
@end
@implementation TGBotResult
@end
static bool TGBotDecode(const uint8_t *data,size_t size,void *ctx){
    TGBotResult *result=(__bridge TGBotResult *)ctx;
    id value=[[TGSchemaDecoder new] decodeData:[NSData dataWithBytes:data length:size] type:@"messages.BotCallbackAnswer"];
    if(![value isKindOfClass:[NSDictionary class]]||![value[@"_"] isEqual:@"messages.botCallbackAnswer"])return false;
    result.value=value;return true;
}
static BOOL TGBotSlotValid(NSString *slot){const char *current=tg_auth_store_slot();return current&&slot.length&&[slot isEqual:[NSString stringWithUTF8String:current]]&&!tg_auth_store_disabled();}
void TGBotCallback(NSDictionary *dialog,NSString *slot,uint32_t mid,NSData *data,void (^done)(NSDictionary *,NSString *)){
    NSDictionary *target=[dialog copy];NSString *owner=[slot copy];NSData *payload=[data copy];
    dispatch_async(TGNetworkQueue(),^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t offset=0;
        NSString *error=@"Bot response unconfirmed. Check the chat before pressing again.";
        TGBotResult *result=[TGBotResult new];uint8_t bytes[512];TLWriter w;tl_writer_init(&w,bytes,sizeof(bytes));
        // A zero-length callback is valid; pass a non-null sentinel to the wire helper.
        if(!TGAdvancedLayerSupported()||!TGBotSlotValid(owner)||!payload||!TGBotCallbackHead(&w)||!TGWriteInputPeer(&w,target)||!TGBotCallbackTail(&w,mid,payload.length?payload.bytes:"",payload.length)){error=@"Invalid callback or account changed";goto cleanup;}
        if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){error=@"Session unavailable";goto cleanup;}
        if(!TGBotSlotValid(owner)){error=@"Account changed";goto cleanup;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset))goto cleanup;
        tg_auth_clear(&auth);
        if(!TGBotSlotValid(owner)){error=@"Account changed";goto cleanup;}
        if(tg_rpc_call(&client,bytes,w.offset,TGBotDecode,(__bridge void *)result))error=nil;
        else if(client.last_error[0])error=[NSString stringWithUTF8String:client.last_error];
    cleanup:
        if(client.usable&&TGBotSlotValid(owner))tg_rpc_persist(&client);
        if(fd>=0){TGSharedClear(&client);close(fd);}tg_auth_clear(&auth);
        dispatch_async(dispatch_get_main_queue(),^{if(done)done(TGBotSlotValid(owner)?result.value:nil,TGBotSlotValid(owner)?error:@"Account changed");if(TGBotSlotValid(owner))TGUpdatesWake();});
    }});
}

static bool TGDiscoveryDecode(const uint8_t *data,size_t size,void *ctx){
    TGBotResult *r=(__bridge TGBotResult *)ctx;
    id o=[[TGSchemaDecoder new] decodeData:[NSData dataWithBytes:data length:size] type:@"contacts.Found"];
    if(![o isKindOfClass:[NSDictionary class]]||![o[@"_"] isEqual:@"contacts.found"])return false;
    r.value=o;return true;
}
static NSArray *TGDiscoveryRows(NSDictionary *o){
    NSMutableDictionary *peers=[NSMutableDictionary new];
    for(NSString *list in @[@"users",@"chats"]){
        for(NSDictionary *p in o[list]){
            NSString *type=p[@"_"];BOOL user=[type isEqual:@"user"],channel=[type isEqual:@"channel"];
            if(!user&&!channel&&![type isEqual:@"chat"])continue;
            if(![p[@"id"] unsignedLongLongValue]||[p[@"min"] boolValue]||[p[@"deleted"] boolValue]||[p[@"kicked"] boolValue])continue;
            if((user||channel)&&!p[@"access_hash"]&&!(user&&[p[@"self"] boolValue]))continue;
            peers[[NSString stringWithFormat:@"%@:%@",user?@"user":channel?@"channel":@"chat",p[@"id"]]]=p;
        }
    }
    NSMutableArray *rows=[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];
    for(NSString *list in @[@"my_results",@"results"]){
        for(NSDictionary *ref in o[list]){
            NSString *key=TGAdvancedPeerKey(ref);NSDictionary *p=key?peers[key]:nil;
            if(!p||[seen containsObject:key]||rows.count>=50)continue;
            [seen addObject:key];BOOL user=[key hasPrefix:@"user:"];
            NSString *name=user?[[NSString stringWithFormat:@"%@ %@",p[@"first_name"]?:@"",p[@"last_name"]?:@""] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]:p[@"title"];
            if(!name.length)name=p[@"username"];if(!name.length)name=@"Unknown";
            NSString *kind=user?([p[@"bot"] boolValue]?@"Bot":@"Private chat"):([p[@"megagroup"] boolValue]||[key hasPrefix:@"chat:"]?@"Group":@"Channel");
            NSString *preview=[p[@"username"] length]?[NSString stringWithFormat:@"@%@ · Global result",p[@"username"]]:[NSString stringWithFormat:@"%@ · Global result",kind];
            [rows addObject:@{@"peerKey":key,@"peer":p,@"name":name,@"displayName":name,@"kind":kind,@"preview":preview,@"displayPreview":preview,@"initial":[name substringWithRange:[name rangeOfComposedCharacterSequenceAtIndex:0]],@"date":@0,@"topMessage":@0,@"unread":@0,@"tgGlobalResult":@YES}];
        }
    }return rows;
}
void TGDiscoverySearch(NSString *query,NSString *slot,void (^done)(NSArray *,NSString *)){
    NSString *q=[query copy],*owner=[slot copy];
    dispatch_async(TGNetworkQueue(),^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient c={0};int64_t clock=0;int fd=-1;uint8_t body[512];TLWriter w;tl_writer_init(&w,body,sizeof(body));
        TGBotResult *r=[TGBotResult new];NSArray *rows=nil;NSString *error=@"Global search unavailable";
        if(!TGBotSlotValid(owner)||!TGAdvancedLayerSupported()||!TGBotSearchWire(&w,q.UTF8String,40)||tg_auth_store_load(&auth,&clock)!=TG_STORE_OK)goto end;
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&c,fd,&auth,clock)||!TGBotSlotValid(owner))goto end;
        tg_auth_clear(&auth);
        if(tg_rpc_call(&c,body,w.offset,TGDiscoveryDecode,(__bridge void *)r)){rows=TGDiscoveryRows(r.value);error=nil;}
        else if(c.last_error[0])error=[NSString stringWithUTF8String:c.last_error];
    end:
        if(c.usable&&TGBotSlotValid(owner))tg_rpc_persist(&c);
        if(fd>=0){TGSharedClear(&c);close(fd);}tg_auth_clear(&auth);
        dispatch_async(dispatch_get_main_queue(),^{if(done)done(TGBotSlotValid(owner)?rows:nil,TGBotSlotValid(owner)?error:@"Account changed");});
    }});
}
