#import "TGAdvancedMessage.h"
#import "TGAdvancedWire.h"
#import "TG75ReactionIdentity.h"
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#import "TGInputPeer.h"
#import "TGSchemaDecoder.h"
#include "auth_store.h"
#include "api_generated.h"
#include <unistd.h>
extern void TGUpdatesWake(void);
BOOL TGAdvancedLayerSupported(void){return TG_API_LAYER==225;}
NSString *TGAdvancedPeerKey(NSDictionary *p){NSString *kind=p[@"_"];if([kind isEqual:@"peerUser"])return [NSString stringWithFormat:@"user:%@",p[@"user_id"]];if([kind isEqual:@"peerChat"])return [NSString stringWithFormat:@"chat:%@",p[@"chat_id"]];if([kind isEqual:@"peerChannel"])return [NSString stringWithFormat:@"channel:%@",p[@"channel_id"]];return nil;}
NSArray *TGAdvancedReactionRows(NSDictionary *raw){
    NSMutableArray *rows=[NSMutableArray array];
    for(NSDictionary *entry in raw[@"results"]){
        NSDictionary *r=entry[@"reaction"];NSString *kind=r[@"_"];NSInteger count=[entry[@"count"] integerValue];if(count<=0)continue;
        NSNumber *customID=[kind isEqual:@"reactionCustomEmoji"]?TG76DocumentID(r[@"document_id"]):nil;
        NSString *emoji=nil;if([kind isEqual:@"reactionEmoji"])emoji=r[@"emoticon"];else if(customID!=nil)emoji=@"Custom";else if([kind isEqual:@"reactionPaid"])emoji=@"★";
        if(!emoji.length)continue;BOOL chosen=entry[@"chosen_order"]!=nil&&![raw[@"min"] boolValue];
        NSMutableDictionary *row=[@{@"emoji":emoji,@"kind":kind,@"count":@(count),@"chosen":@(chosen)} mutableCopy];if(customID)row[@"document_id"]=customID;[rows addObject:[row copy]];
    }
    return [rows copy];
}
BOOL TGAdvancedCanPin(NSDictionary *d){NSDictionary *p=d[@"peer"];NSString *key=d[@"peerKey"];if(!p||[p[@"left"] boolValue]||[p[@"deactivated"] boolValue]||[p[@"deleted"] boolValue]||[p[@"_"] hasSuffix:@"Forbidden"])return NO;
    if([key hasPrefix:@"user:"])return YES;
    if([p[@"creator"] boolValue])return YES;
    NSDictionary *rights=p[@"admin_rights"];if([p[@"broadcast"] boolValue])return [rights[@"edit_messages"] boolValue]||[rights[@"pin_messages"] boolValue];
    if([rights[@"pin_messages"] boolValue])return YES;
    if([p[@"banned_rights"][@"pin_messages"] boolValue]||[p[@"default_banned_rights"][@"pin_messages"] boolValue])return NO;
    return [key hasPrefix:@"chat:"]||([key hasPrefix:@"channel:"]&&[p[@"megagroup"] boolValue]);
}
@interface TGAdvancedResult : NSObject
@property(nonatomic,strong) NSDictionary *value;
@property(nonatomic,copy) NSString *decodeError;
@end
@implementation TGAdvancedResult
@end
static bool DecodeAdvanced(const uint8_t *data,size_t size,void *context){TGAdvancedResult *r=(__bridge TGAdvancedResult *)context;TGSchemaDecoder *d=[TGSchemaDecoder new];id value=[d decodeData:[NSData dataWithBytes:data length:size] type:@"Updates"];if(![value isKindOfClass:[NSDictionary class]]){r.decodeError=d.error;return false;}r.value=value;return true;}
static void AdvancedRequest(NSDictionary *dialog,uint32_t mid,id emoji,BOOL isPin,BOOL unpin,BOOL local,TGAdvancedCompletion done){
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];id reaction=[emoji copy];
    dispatch_async(TGNetworkQueue(),^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t offset=0;NSString *error=@"Message action not confirmed";NSArray *events=nil;
        TGAdvancedResult *result=[TGAdvancedResult new];BOOL custom=TG75IsCustom(reaction);NSData *utf8=[reaction isKindOfClass:[NSString class]]?[reaction dataUsingEncoding:NSUTF8StringEncoding]:nil;uint8_t bytes[256];TLWriter w;tl_writer_init(&w,bytes,sizeof(bytes));
        if(!TGAdvancedLayerSupported()){error=@"Unsupported API layer for message actions";goto cleanup;}
        if(!mid||![slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]]){error=@"Account changed or invalid message";goto cleanup;}
        if(isPin){if(!TGAdvancedCanPin(dialog)){error=@"Pin permission unavailable";goto cleanup;}if(!TGAPinHead(&w,unpin,local)||!TGWriteInputPeer(&w,dialog)||!tl_write_u32(&w,mid))goto cleanup;}
        else if(!TGAReactionHead(&w)||!TGWriteInputPeer(&w,dialog)||!(custom?TGACustomReactionTail(&w,mid,[reaction unsignedLongLongValue]):([reaction isKindOfClass:[NSString class]]&&TGAReactionTail(&w,mid,utf8.bytes,utf8.length))))goto cleanup;
        if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){error=@"Session unavailable";goto cleanup;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset))goto cleanup;
        tg_auth_clear(&auth);
        if(tg_rpc_call(&client,bytes,w.offset,DecodeAdvanced,(__bridge void *)result)){error=nil;events=result.value[@"updates"];if(!events&&result.value[@"update"])events=@[result.value[@"update"]];}
        else if(client.last_error[0])error=[NSString stringWithUTF8String:client.last_error];else if(result.decodeError)error=result.decodeError;
    cleanup:
        if(client.usable)tg_rpc_persist(&client);if(fd>=0){TGSharedClear(&client);close(fd);}tg_auth_clear(&auth);
        dispatch_async(dispatch_get_main_queue(),^{if(![slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]])return;if(done)done(events,error);TGUpdatesWake();});
    }});
}
void TGAdvancedSetReaction(NSDictionary *dialog,uint32_t mid,id emoji,TGAdvancedCompletion done){AdvancedRequest(dialog,mid,emoji?:@"",NO,NO,NO,done);}
void TGAdvancedSetPin(NSDictionary *dialog,uint32_t mid,BOOL unpin,BOOL local,TGAdvancedCompletion done){AdvancedRequest(dialog,mid,nil,YES,unpin,local,done);}
