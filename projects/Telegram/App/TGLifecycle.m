#import "TGLifecycle.h"
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#import "TGInputPeer.h"
#import "TGSchemaDecoder.h"
#include "auth_store.h"
#include "tl.h"
#include <unistd.h>
#include "lifecycle_generated.h"
extern void TGUpdatesWake(void);
@interface TGLifecycleResult : NSObject
@property(nonatomic,copy) NSString *type;
@end
@implementation TGLifecycleResult
@end
static BOOL TG98WriteEntities(TLWriter *w,NSArray *entities,NSString *text){
    if(entities.count>128||!tl_write_vector(w,(uint32_t)entities.count))return NO;
    for(NSDictionary *e in entities){if(![e isKindOfClass:[NSDictionary class]])return NO;NSString *k=e[@"_"];uint32_t kind=0;BOOL quote=NO;NSString *extra=nil;
        if([k isEqual:@"messageEntityBold"])kind=(uint32_t)-1117713463;else if([k isEqual:@"messageEntityItalic"])kind=(uint32_t)-2106619040;else if([k isEqual:@"messageEntityUnderline"])kind=(uint32_t)-1672577397;else if([k isEqual:@"messageEntityStrike"])kind=(uint32_t)-1090087980;
        else if([k isEqual:@"messageEntityCode"])kind=681706865u;else if([k isEqual:@"messageEntityPre"]){kind=1938967520u;extra=e[@"language"]?:@"";}else if([k isEqual:@"messageEntitySpoiler"])kind=852137487u;else if([k isEqual:@"messageEntityTextUrl"]){kind=1990644519u;extra=e[@"url"];if(![extra isKindOfClass:[NSString class]]||!extra.length)return NO;}else if([k isEqual:@"messageEntityBlockquote"]){kind=(uint32_t)-238245204;quote=YES;}else return NO;
        NSUInteger o=[e[@"offset"] unsignedIntegerValue],n=[e[@"length"] unsignedIntegerValue];if(!n||o>text.length||n>text.length-o||CFStringIsSurrogateLowCharacter([text characterAtIndex:o])||(o+n<text.length&&CFStringIsSurrogateLowCharacter([text characterAtIndex:o+n])))return NO;
        if(!tl_write_u32(w,kind)||(quote&&!tl_write_u32(w,0))||!tl_write_u32(w,(uint32_t)o)||!tl_write_u32(w,(uint32_t)n))return NO;
        if(extra){if(![extra isKindOfClass:[NSString class]])return NO;NSData *d=[extra dataUsingEncoding:NSUTF8StringEncoding];if(d.length>2048||!tl_write_bytes(w,d.bytes,d.length))return NO;}
    }return YES;
}
static bool DecodeLifecycle(const uint8_t *bytes,size_t size,void *context){
    TGLifecycleResult *r=(__bridge TGLifecycleResult *)context;
    TGSchemaDecoder *d=[TGSchemaDecoder new];
    id obj=[d decodeData:[NSData dataWithBytes:bytes length:size] type:r.type];
    return [obj isKindOfClass:[NSDictionary class]];
}
static void ChangeBatch(NSDictionary *dialog,NSArray *ids,NSString *text,BOOL revoke,TGLifecycleCompletion done){
    ids=[ids copy];
    NSString *slot=dialog[@"tg93Slot"]?:[NSString stringWithUTF8String:tg_auth_store_slot()];
    uint32_t mid=[ids.firstObject unsignedIntValue];
    dispatch_async(TGNetworkQueue(), ^{ @autoreleasepool {
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t offset=0;
        NSString *error=@"Connection or RPC confirmation failed";
        NSData *utf8=[text dataUsingEncoding:NSUTF8StringEncoding];
        TGLifecycleResult *result=[TGLifecycleResult new];
        NSDictionary *peer=dialog[@"peer"];
        BOOL channel=[dialog[@"peerKey"] hasPrefix:@"channel:"];
        uint8_t body[8192];TLWriter w;tl_writer_init(&w,body,sizeof(body));
        if(![slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]]){error=@"Account changed";goto cleanup;}
        if(!mid || !ids.count || ids.count>100 || (text && ids.count!=1))goto cleanup;
        for(NSNumber *n in ids)if(!n.unsignedIntValue)goto cleanup;
        if(text){
            result.type=@"Updates";
            if(!utf8.length||utf8.length>4096||!tl_write_u32(&w,TG_EDIT)||!tl_write_u32(&w,(1u<<11)|(dialog[@"tg97Entities"]?8u:0u))||!TGWriteInputPeer(&w,dialog)||!tl_write_u32(&w,mid)||!tl_write_bytes(&w,utf8.bytes,utf8.length)||(dialog[@"tg97Entities"]&&!TG98WriteEntities(&w,dialog[@"tg97Entities"],text)))goto cleanup;
        }else{
            result.type=@"messages.AffectedMessages";
            if(channel){
                if(!peer[@"id"]||!peer[@"access_hash"]||!tl_write_u32(&w,TG_CHANNEL_DELETE)||!tl_write_u32(&w,TG_INPUT_CHANNEL)||!tl_write_u64(&w,[peer[@"id"] unsignedLongLongValue])||!tl_write_u64(&w,[peer[@"access_hash"] unsignedLongLongValue]))goto cleanup;
            }else if(!tl_write_u32(&w,TG_DELETE)||!tl_write_u32(&w,revoke?1:0))goto cleanup;
            if(!tl_write_vector(&w,(uint32_t)ids.count))goto cleanup;
            for(NSNumber *n in ids)if(!tl_write_u32(&w,n.unsignedIntValue))goto cleanup;
        }
        if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK)goto cleanup;
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset))goto cleanup;
        tg_auth_clear(&auth);
        if(tg_rpc_call(&client,body,w.offset,DecodeLifecycle,(__bridge void *)result))error=nil;
        else if(client.last_error[0])error=[NSString stringWithUTF8String:client.last_error];
    cleanup:
        if(client.usable)tg_rpc_persist(&client);
        TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(), ^{if(![slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]])return;if(done)done(error);TGUpdatesWake();});
    }});
}

void TGLifecycleChange(NSDictionary *dialog,uint32_t mid,NSString *text,BOOL revoke,TGLifecycleCompletion done){ChangeBatch(dialog,@[@(mid)],text,revoke,done);}
void TGLifecycleDeleteBatch(NSDictionary *dialog,NSArray *ids,BOOL revoke,TGLifecycleCompletion done){ChangeBatch(dialog,ids,nil,revoke,done);}
