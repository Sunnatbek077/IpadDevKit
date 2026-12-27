#import "TG83MediaDisk.h"
#import "TG80MediaCache.h"
#import "TGMediaDC.h"
#include "TGDCProtocol.h"
#include <string.h>
#import "TGSharedConnection.h"
#import "TGChatAvatarService.h"
#import "TGNetworkQueue.h"
#import "TGReadRPC53153.h"
#import "TGInputPeer.h"
#import <ImageIO/ImageIO.h>
#include <unistd.h>
#include "auth_store.h"
#include "rpc.h"
#include "tcp.h"
#include "tl.h"
#include "file_generated.h"

#define CHUNK 32768u
#define MAX_AVATAR (512u * 1024u)
@interface TGAvatarReply : NSObject
@property(nonatomic,strong) NSData *data;
@end
@implementation TGAvatarReply
@end
static NSCache *Cache(void) {return TG80MediaCache(TG80Avatar);}
static UIImage *Render(NSData *data) {
    if (data.length < 4 || data.length > MAX_AVATAR) return nil;
    CGImageSourceRef src=CGImageSourceCreateWithData((__bridge CFDataRef)data,NULL);
    if (!src) return nil;
    if (CGImageSourceGetCount(src)!=1 || CGImageSourceGetStatus(src)!=kCGImageStatusComplete) { CFRelease(src); return nil; }
    NSDictionary *opts=@{(__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,(__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@100,(__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform:@YES};
    CGImageRef thumb=CGImageSourceCreateThumbnailAtIndex(src,0,(__bridge CFDictionaryRef)opts); CFRelease(src);
    if (!thumb) return nil;
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx=cs?CGBitmapContextCreate(NULL,100,100,8,400,cs,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big):NULL;
    if(cs) CGColorSpaceRelease(cs);
    if(!ctx){CGImageRelease(thumb);return nil;}
    CGContextClearRect(ctx,CGRectMake(0,0,100,100));
    // Preserve the square thumbnail; the view applies its own corner radius.
    CGFloat w=CGImageGetWidth(thumb),h=CGImageGetHeight(thumb),s=MAX(100/w,100/h);
    CGContextDrawImage(ctx,CGRectMake((100-w*s)/2,(100-h*s)/2,w*s,h*s),thumb);
    CGImageRelease(thumb); CGImageRef bitmap=CGBitmapContextCreateImage(ctx); CGContextRelease(ctx);
    if(!bitmap)return nil;
    UIImage *image=[UIImage imageWithCGImage:bitmap scale:2 orientation:UIImageOrientationUp]; CGImageRelease(bitmap); return image;
}
static bool Decode(const uint8_t *data,size_t size,void *context){
    TGAvatarReply *reply=(__bridge TGAvatarReply *)context;
    TLReader r; tl_reader_init(&r,data,size); uint32_t kind,type,mtime; const uint8_t *bytes; size_t n;
    if(!tl_read_u32(&r,&kind)||kind!=TG_UPLOAD_FILE||!tl_read_u32(&r,&type)||!tl_read_u32(&r,&mtime)||!tl_read_bytes(&r,&bytes,&n)||n>CHUNK||tl_reader_remaining(&r))return false;
    if(type!=TG_STORAGE_FILE_JPEG && type!=TG_STORAGE_FILE_UNKNOWN)return false;
    reply.data=[NSData dataWithBytes:bytes length:n]; return true;
}
static NSData *DownloadAtDC(NSDictionary *row,uint32_t dc,uint32_t *migration,BOOL *retryAuth){
    TGAuthKey auth={0}; TGRPCClient client={0}; int fd=-1; int64_t offset=0;
    NSData *result=nil; NSMutableData *image=[NSMutableData data]; NSDictionary *photo=row[@"peer"][@"photo"];
    uint64_t pid=[photo[@"photo_id"] unsignedLongLongValue];
    BOOL secondary=dc!=tg_auth_home_dc(), opened=NO, invalidate=NO;
    if(!pid||!dc||dc>TG_DC_MAX_ID)goto cleanup;
    if(secondary){
        if(!TGMediaDCOpen(dc,&client))goto cleanup;
        opened=YES;
    }else{
        if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK)goto cleanup;
        fd=TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset))goto cleanup;
    }
    tg_auth_clear(&auth);
    while(image.length<MAX_AVATAR){
        uint8_t body[128]; TLWriter w; tl_writer_init(&w,body,sizeof(body));
        if(!tl_write_u32(&w,TG_UPLOAD_GET_FILE)||!tl_write_u32(&w,0)||!tl_write_u32(&w,TG_INPUT_PEER_PHOTO_FILE_LOCATION)||!tl_write_u32(&w,0)||!TGWriteInputPeer(&w,row)||!tl_write_u64(&w,pid)||!tl_write_u64(&w,image.length)||!tl_write_u32(&w,CHUNK))goto cleanup;
        TGAvatarReply *reply=[TGAvatarReply new];
        if(!TG53ReadRPC(&client,body,w.offset,Decode,(__bridge void *)reply)){
            if(client.last_error[0]){
                NSLog(@"[Avatar] DC%u RPC: %s",dc,client.last_error);
                if(!tg_dc_parse_file_migrate(client.last_error,migration)&&secondary&&
                   (!strcmp(client.last_error,"AUTH_KEY_UNREGISTERED")||!strcmp(client.last_error,"SESSION_REVOKED")||!strcmp(client.last_error,"AUTH_KEY_INVALID"))){
                    invalidate=YES;*retryAuth=YES;
                }
            }
            goto cleanup;
        }
        if(!reply.data||reply.data.length>MAX_AVATAR-image.length)goto cleanup;
        [image appendData:reply.data]; if(reply.data.length<CHUNK){ if(image.length)result=[image copy];break; }
    }
cleanup:
    if(secondary){if(opened)TGMediaDCClose(&client,invalidate);}
    else if(fd>=0){if(client.usable)tg_rpc_persist(&client);TGSharedClear(&client);close(fd);}
    tg_auth_clear(&auth);return result;
}
static NSData *Download(NSDictionary *row){
    uint32_t dc=[row[@"peer"][@"photo"][@"dc_id"] unsignedIntValue];
    if(!dc||dc>TG_DC_MAX_ID)return nil;
    for(unsigned attempt=0;attempt<3;attempt++){
        uint32_t migration=0;BOOL retryAuth=NO;
        NSData *result=DownloadAtDC(row,dc,&migration,&retryAuth);
        if(result)return result;
        if(migration&&migration!=dc){dc=migration;continue;}
        if(retryAuth)continue;
        break;
    }
    return nil;
}
// Disk IO and decode never occupy the shared MTProto queue. All pending
// requests and disk mutations are serialized here; network RPC remains on its original queue.
static dispatch_queue_t AvatarQueue(void){
    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{q=dispatch_queue_create("legacy.avatar.cache",DISPATCH_QUEUE_SERIAL);}); return q;
}
static NSMutableDictionary *Pending(void){static NSMutableDictionary *p; static dispatch_once_t once;dispatch_once(&once, ^{p=[NSMutableDictionary new];});return p;}
static BOOL Active(NSString *slot){return !tg_auth_store_disabled()&&[slot isEqualToString:[NSString stringWithUTF8String:tg_auth_store_slot()]];}
static void Finish(NSString *key,NSString *slot,UIImage *image){
    NSArray *callbacks=[Pending()[key] copy];[Pending() removeObjectForKey:key];
    if(image&&Active(slot))[Cache() setObject:image forKey:key cost:40000];
    dispatch_async(dispatch_get_main_queue(), ^{UIImage *safe=Active(slot)?image:nil;for(void (^callback)(UIImage *) in callbacks)callback(safe);});
}
static void Save(UIImage *image,NSString *dir,NSString *path){
    NSData *data=UIImageJPEGRepresentation(image,0.90);if(data.length)TG83JPEGWrite(dir,path,data,TG83DiskAvatar);
}
@implementation TGChatAvatarService
+ (NSString *)keyForRow:(NSDictionary *)row {
    NSDictionary *photo=row[@"peer"][@"photo"]; NSNumber *pid=photo[@"photo_id"];
    uint32_t dc=[photo[@"dc_id"] unsignedIntValue];
    if(!pid.unsignedLongLongValue||!dc||dc>TG_DC_MAX_ID||![row[@"peerKey"] length])return nil;
    return [NSString stringWithFormat:@"%@-%@-%@-%u",[NSString stringWithUTF8String:tg_auth_store_slot()],row[@"peerKey"],pid,dc];
}
+ (UIImage *)cachedAvatarForRow:(NSDictionary *)row { NSString *key=[self keyForRow:row];return key?[Cache() objectForKey:key]:nil; }
// Disk-only path: never joins or starts an RPC request.
+ (void)readCachedAvatarForRow:(NSDictionary *)row completion:(void (^)(UIImage *))completion {
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];NSString *key=[self keyForRow:row];
    if(!key||!Active(slot)){if(completion)completion(nil);return;}
    dispatch_async(AvatarQueue(), ^{@autoreleasepool {
        UIImage *image=nil;
        if(Active(slot)){
            image=[Cache() objectForKey:key];
            if(!image){
                NSString *root=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];
                NSString *dir=[[root stringByAppendingPathComponent:@"TelegramLegacy/ChatAvatars"] stringByAppendingPathComponent:slot];
                NSString *path=[dir stringByAppendingPathComponent:[key stringByAppendingString:@".thumb.jpg"]];
                image=Render([NSData dataWithContentsOfFile:path]);
                if(!image){path=[dir stringByAppendingPathComponent:[key stringByAppendingString:@".jpg"]];image=Render([NSData dataWithContentsOfFile:path]);}
                if(image&&Active(slot)){[Cache() setObject:image forKey:key cost:40000];TG83Touch(path);}
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{if(completion)completion(Active(slot)?image:nil);});
    }});
}
+ (void)fetchAvatarForRow:(NSDictionary *)row completion:(void (^)(UIImage *))completion {
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];NSString *key=[self keyForRow:row];
    if(!key||!Active(slot)){dispatch_async(dispatch_get_main_queue(), ^{if(completion)completion(nil);});return;}
    NSDictionary *request=[row copy];
    dispatch_async(AvatarQueue(), ^{@autoreleasepool {
        if(!Active(slot)){dispatch_async(dispatch_get_main_queue(), ^{if(completion)completion(nil);});return;}
        NSMutableArray *waiters=Pending()[key];if(waiters){if(completion)[waiters addObject:[completion copy]];return;}
        waiters=[NSMutableArray array];if(completion)[waiters addObject:[completion copy]];Pending()[key]=waiters;
        UIImage *avatar=[Cache() objectForKey:key];if(avatar){Finish(key,slot,avatar);return;}
        NSString *root=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];
        NSString *dir=[[root stringByAppendingPathComponent:@"TelegramLegacy/ChatAvatars"] stringByAppendingPathComponent:slot];
        NSString *path=[dir stringByAppendingPathComponent:[key stringByAppendingString:@".thumb.jpg"]];
        NSString *legacy=[dir stringByAppendingPathComponent:[key stringByAppendingString:@".jpg"]];
        avatar=Render([NSData dataWithContentsOfFile:path]);
        if(avatar){TG83Touch(path);NSLog(@"[AvatarCache] disk hit");Finish(key,slot,avatar);return;}
        avatar=Render([NSData dataWithContentsOfFile:legacy]);
        if(avatar){if(Active(slot))Save(avatar,dir,path);NSLog(@"[AvatarCache] legacy disk hit");Finish(key,slot,avatar);return;}
        NSLog(@"[AvatarCache] network miss");
        TGNetworkBackground( ^{@autoreleasepool {
            NSData *data=Active(slot)?Download(request):nil;
            dispatch_async(AvatarQueue(), ^{@autoreleasepool {
                UIImage *decoded=Active(slot)?Render(data):nil;Finish(key,slot,decoded);if(decoded&&Active(slot))Save(decoded,dir,path);
            }});
        }});
    }});
}
@end
