#import "TGForward.h"
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#import "TGInputPeer.h"
#import "TGSchemaDecoder.h"
#include "auth_store.h"
#include "v25_generated.h"
#include <openssl/rand.h>
#include <unistd.h>
static bool Decode(const uint8_t *p,size_t n,void *ctx){(void)ctx;TGSchemaDecoder *d=[TGSchemaDecoder new];return [[d decodeData:[NSData dataWithBytes:p length:n] type:@"Updates"] isKindOfClass:[NSDictionary class]];}
void TGForwardBatch(NSDictionary *from,NSDictionary *to,NSArray *ids,void (^completion)(NSString *)){
    ids=[ids copy];
    dispatch_async(TGNetworkQueue(), ^{ @autoreleasepool {
        TGAuthKey auth={0}; TGRPCClient client={0}; int64_t offset=0; int fd=-1;
        NSString *error=@"Invalid forward request"; uint8_t body[4096]; TLWriter w; tl_writer_init(&w,body,sizeof(body));
        if(!ids.count||ids.count>100||!tl_write_u32(&w,TG25_FORWARD)||!tl_write_u32(&w,0)||!TGWriteInputPeer(&w,from)||!tl_write_vector(&w,(uint32_t)ids.count))goto cleanup;
        for(NSNumber *n in ids)if(!n.unsignedIntValue||!tl_write_u32(&w,n.unsignedIntValue))goto cleanup;
        if(!tl_write_vector(&w,(uint32_t)ids.count))goto cleanup;
        for(NSNumber *n in ids){(void)n;uint64_t rid=0;if(RAND_bytes((uint8_t *)&rid,sizeof(rid))!=1||!rid||!tl_write_u64(&w,rid))goto cleanup;}
        if(!TGWriteInputPeer(&w,to))goto cleanup;
        error=@"Session unavailable";if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK)goto cleanup;
        error=@"Connection unavailable";fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset))goto cleanup;
        if(tg_rpc_call(&client,body,w.offset,Decode,NULL))error=nil;
        else error=client.last_error[0]?[NSString stringWithUTF8String:client.last_error]:@"Forward unconfirmed; check destination before retrying";
    cleanup:
        tg_auth_clear(&auth);if(fd>=0){if(client.usable)tg_rpc_persist(&client);TGSharedClear(&client);close(fd);}
        dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(error);});
    }});
}
void TGForwardMessage(NSDictionary *from,NSDictionary *to,uint32_t mid,void (^completion)(NSString *)){TGForwardBatch(from,to,@[@(mid)],completion);}
