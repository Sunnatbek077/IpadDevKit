#import "TG83MediaDisk.h"
#import "TG80MediaCache.h"
#import "TGAnimatedSticker53145.h"
#import "TGVideo.h"
#import "TGPerf5316.h"
#import "TGAccountScope.h"
#import "TGPhotoService.h"
#import "TGNetworkQueue.h"
#import "TGReadRPC53153.h"
#import "TGSharedConnection.h"
#import "TGMediaDC.h"
#import <ImageIO/ImageIO.h>
#include "TGDCProtocol.h"
#include "TGPhotoWire.h"
#include "auth_store.h"
#include <unistd.h>
#include <string.h>
#include <math.h>
#include "TGStickerDecode.h"
#include "TG38Stripped.h"
#define PREVIEW_MAX (512u*1024u)
NSDictionary *TGPhotoMetadata(NSDictionary *media){
    if(![media[@"_"] isEqual:@"messageMediaPhoto"]||[media[@"spoiler"] boolValue]||media[@"ttl_seconds"])return nil;
    NSDictionary *p=media[@"photo"];
    if(![p isKindOfClass:[NSDictionary class]]||![p[@"_"] isEqual:@"photo"]||![p[@"id"] unsignedLongLongValue]||!p[@"access_hash"]||![p[@"file_reference"] isKindOfClass:[NSData class]]||![p[@"file_reference"] length]||[p[@"file_reference"] length]>4096||![p[@"dc_id"] unsignedIntValue]||[p[@"dc_id"] unsignedIntValue]>TG_DC_MAX_ID)return nil;
    NSMutableArray *sizes=[NSMutableArray array];
    for(NSDictionary *s in p[@"sizes"]){
        if(![s isKindOfClass:[NSDictionary class]])continue;
        NSString *type=s[@"type"]; if(![type isKindOfClass:[NSString class]]||!type.length||type.length>8||[type rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"] invertedSet]].location!=NSNotFound)continue;
        uint32_t w=[s[@"w"] unsignedIntValue],h=[s[@"h"] unsignedIntValue];if(!w||!h||w>16384||h>16384)continue;
        NSUInteger bytes=0;
        if([s[@"_"] isEqual:@"photoSize"])bytes=[s[@"size"] unsignedIntegerValue];
        else if([s[@"_"] isEqual:@"photoSizeProgressive"])bytes=[[s[@"sizes"] lastObject] unsignedIntegerValue];
        else continue;
        if(!bytes)continue;
        [sizes addObject:@{@"type":type,@"w":@(w),@"h":@(h),@"size":@(bytes)}];
    }
    if(!sizes.count)return nil;
    return @{@"id":p[@"id"],@"access_hash":p[@"access_hash"],@"file_reference":p[@"file_reference"],@"dc_id":p[@"dc_id"],@"sizes":sizes,@"tg106AttachedStickers":@([p[@"has_stickers"] boolValue])};
}
NSDictionary *TGStickerPhoto(NSDictionary *d){
    if(TG45AnimatedSticker(d)){
        NSDictionary *thumb=TGVideoThumb(d);if(thumb)return thumb;
        NSData *embedded=d[@"tg38Embedded"];
        if([embedded isKindOfClass:[NSData class]]&&embedded.length>3&&embedded.length<=64*1024&&d[@"id"]&&d[@"dc_id"])
            return @{@"id":d[@"id"],@"dc_id":d[@"dc_id"],@"sizes":@[@{@"type":@"embed",@"w":@40,@"h":@40,@"size":@(embedded.length)}],@"tgPickerPreview":@YES,@"tg38EmbeddedOnly":@YES,@"tg38Embedded":embedded,@"tg38Stripped":d[@"tg38Stripped"]?:@NO};
        return nil;
    }
    if(!TG51StaticSticker(d)||![d[@"id"] unsignedLongLongValue]||![d[@"access_hash"] isKindOfClass:[NSNumber class]]||![d[@"file_reference"] isKindOfClass:[NSData class]]||![d[@"file_reference"] length]||[d[@"file_reference"] length]>4096||![d[@"size"] unsignedLongLongValue]||[d[@"size"] unsignedLongLongValue]>TG_STICKER_MAX_BYTES||![d[@"dc_id"] unsignedIntValue]||[d[@"dc_id"] unsignedIntValue]>TG_DC_MAX_ID)return nil;
    unsigned w=[d[@"w"] unsignedIntValue],h=[d[@"h"] unsignedIntValue];if(w>512||h>512)return nil;
    return @{@"tgSticker":@YES,@"id":d[@"id"],@"access_hash":d[@"access_hash"],@"file_reference":d[@"file_reference"],@"dc_id":d[@"dc_id"],@"sizes":@[@{@"type":@"full",@"w":@(w?:512),@"h":@(h?:512),@"size":d[@"size"]}]};
}
static NSDictionary *Pick(NSDictionary *photo,BOOL large){
    NSDictionary *best=nil;double bestScore=1e30;double target=large?1600:([photo[@"tgPickerPreview"] boolValue]?256:400);
    for(NSDictionary *s in photo[@"sizes"]){
        NSUInteger n=[s[@"size"] unsignedIntegerValue];if(!large&&n>PREVIEW_MAX)continue;
        double dim=MAX([s[@"w"] doubleValue],[s[@"h"] doubleValue]);if(dim<=0)continue;
        double score=large?-dim:fabs(log(dim/target))+(dim<target?.15:0);
        if(score<bestScore){best=s;bestScore=score;}
    }
    if(!best&&!large&&![photo[@"tgPickerPreview"] boolValue]){for(NSDictionary *s in photo[@"sizes"])if(!best||[s[@"size"] unsignedIntegerValue]<[best[@"size"] unsignedIntegerValue])best=s;}
    return best;
}
static NSString *TGPhotoDiskKey(NSDictionary *photo,BOOL large){
    NSDictionary *s=Pick(photo,large);if(!s)return nil;
    // Numeric-only filename, no access hash or file reference stored in filenames.
    if([photo[@"tgSticker"] boolValue])return [NSString stringWithFormat:@"sticker-%s-%llu-%u%@",tg_auth_store_slot(),[photo[@"id"] unsignedLongLongValue],[photo[@"dc_id"] unsignedIntValue],[photo[@"tg64Reaction"] boolValue]?@"-r64":[photo[@"tgPickerPreview"] boolValue]?@"-p256":@""];
    NSString *base=[NSString stringWithFormat:@"%@%llu-%u-%@-%u",[photo[@"documentThumb"] boolValue]?@"video-":@"",[photo[@"id"] unsignedLongLongValue],[photo[@"dc_id"] unsignedIntValue],s[@"type"],large?1600u:400u];return [photo[@"tgPickerPreview"] boolValue]?[NSString stringWithFormat:@"picker-%s-%@",tg_auth_store_slot(),base]:base;
}
NSString *TGPhotoKey(NSDictionary *photo,BOOL large){
    NSString *key=TGPhotoDiskKey(photo,large);if(!key)return nil;
    if([photo[@"tgSticker"] boolValue]||[photo[@"tgPickerPreview"] boolValue])return key;
    return [NSString stringWithFormat:@"photo-%s-%@",tg_auth_store_slot(),key];
}
static NSCache *Memory(void){return TG80MediaCache(TG80Photo);}
UIImage *TGPhotoCached(NSDictionary *photo,BOOL large){NSString *key=TGPhotoKey(photo,large);return key?[Memory() objectForKey:key]:nil;}
void TGPhotoClearMemory(void){[Memory() removeAllObjects];}
static void TGStickerRelease(void *info,const void *data,size_t size){(void)info;(void)size;free((void *)data);}
static UIImage *TGRenderStickerSized(NSData *data,unsigned pixelsMax){
    int w=0,h=0;uint8_t *pixels=TGStickerDecodeScaled(data.bytes,data.length,&w,&h,pixelsMax);if(!pixels)return nil;
    CGDataProviderRef provider=CGDataProviderCreateWithData(NULL,pixels,(size_t)w*h*4,TGStickerRelease);if(!provider){free(pixels);return nil;}
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();CGImageRef cg=cs?CGImageCreate(w,h,8,32,w*4,cs,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big,provider,NULL,YES,kCGRenderingIntentDefault):NULL;if(cs)CGColorSpaceRelease(cs);CGDataProviderRelease(provider);if(!cg)return nil;
    UIImage *image=[UIImage imageWithCGImage:cg scale:1 orientation:UIImageOrientationUp];CGImageRelease(cg);return image;
}
static UIImage *TGRenderSticker(NSData *data,BOOL preview){return TGRenderStickerSized(data,preview?256:512);}
static UIImage *RenderSized(NSData *data,NSUInteger pixels){
    if(data.length<4)return nil;
    CGImageSourceRef src=CGImageSourceCreateWithData((__bridge CFDataRef)data,NULL);if(!src)return nil;
    if(CGImageSourceGetCount(src)!=1||CGImageSourceGetStatus(src)!=kCGImageStatusComplete){CFRelease(src);return nil;}
    NSDictionary *opts=@{(__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,(__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform:@YES,(__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@(pixels),(__bridge NSString *)kCGImageSourceShouldCache:@YES};
    CGImageRef thumb=CGImageSourceCreateThumbnailAtIndex(src,0,(__bridge CFDictionaryRef)opts);CFRelease(src);if(!thumb)return nil;
    size_t w=CGImageGetWidth(thumb),h=CGImageGetHeight(thumb);if(!w||!h||w>1600||h>1600){CGImageRelease(thumb);return nil;}
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();CGContextRef ctx=cs?CGBitmapContextCreate(NULL,w,h,8,w*4,cs,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big):NULL;if(cs)CGColorSpaceRelease(cs);
    if(!ctx){CGImageRelease(thumb);return nil;}CGContextDrawImage(ctx,CGRectMake(0,0,w,h),thumb);CGImageRelease(thumb);
    CGImageRef out=CGBitmapContextCreateImage(ctx);CGContextRelease(ctx);if(!out)return nil;UIImage *image=[UIImage imageWithCGImage:out scale:1 orientation:UIImageOrientationUp];CGImageRelease(out);return image;
}
static UIImage *Render(NSData *data,BOOL large){return RenderSized(data,large?1600:400);}
static UIImage *TG38EmbeddedImage(NSDictionary *photo){
    NSData *data=photo[@"tg38Embedded"];if(![data isKindOfClass:[NSData class]]||!data.length||data.length>64*1024)return nil;
    if([photo[@"tg38Stripped"] boolValue]){uint8_t out[4718];size_t n=TG38ExpandStripped(data.bytes,data.length,out,sizeof(out));if(!n)return nil;data=[NSData dataWithBytes:out length:n];}
    UIImage *image=RenderSized(data,256);return image?:TGRenderSticker(data,YES);
}
UIImage *TGPhotoPickerPlaceholder(NSDictionary *photo){if(![photo[@"tg38Stripped"] boolValue])return nil;NSString *key=TGPhotoKey(photo,NO);if(!key)return nil;NSString *cacheKey=[key stringByAppendingString:@"-inline"];UIImage *image=[Memory() objectForKey:cacheKey];if(!image){image=TG38EmbeddedImage(photo);if(image)[Memory() setObject:image forKey:cacheKey cost:CGImageGetBytesPerRow(image.CGImage)*CGImageGetHeight(image.CGImage)];}return image;}
@interface TGPhotoReply : NSObject
@property(nonatomic,strong) NSData *data;
@property(nonatomic,copy) NSString *decodeError;
@property(nonatomic,strong) NSDictionary *pickerJob;
@property(nonatomic) BOOL pickerDelivered;
@end
@implementation TGPhotoReply
@end
static bool Decode(const uint8_t *data,size_t len,void *context){const uint8_t *bytes;size_t count;TGPhotoReply *reply=(__bridge TGPhotoReply *)context;if(!tg_photo_reply(data,len,&bytes,&count)){uint32_t kind=0,type=0;if(len>=4)memcpy(&kind,data,4);if(len>=8)memcpy(&type,data+4,4);reply.decodeError=[NSString stringWithFormat:@"Photo response rejected: %08x / %08x (%lu bytes)",(unsigned)kind,(unsigned)type,(unsigned long)len];return false;}reply.data=[NSData dataWithBytes:bytes length:count];return true;}
static NSData *DownloadAt(NSDictionary *p,NSDictionary *s,uint32_t dc,uint32_t *migration,BOOL *retry,NSString **error){
    TGRPCClient client={0};TGAuthKey auth={0};int fd=-1;int64_t offset=0;BOOL secondary=dc!=tg_auth_home_dc(),opened=NO,invalidate=NO;
    BOOL picker=[p[@"tgPickerPreview"] boolValue];NSString *requestSlot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    NSData *result=nil;NSData *reference=p[@"file_reference"];NSUInteger expected=[s[@"size"] unsignedIntegerValue];
    uint64_t received=0;NSString *temp=nil;NSFileHandle *output=nil;NSMutableData *small=nil;
    if(picker){if(!expected||expected>PREVIEW_MAX){*error=@"Preview too large";goto done;}small=[NSMutableData dataWithCapacity:expected];}else{temp=[TGAccountTempDirectory() stringByAppendingPathComponent:[[NSUUID UUID] UUIDString]];
    NSDictionary *disk=[[NSFileManager defaultManager] attributesOfFileSystemForPath:TGAccountTempDirectory() error:NULL];NSNumber *available=disk[NSFileSystemFreeSize];
    if(available&&available.unsignedLongLongValue<expected){*error=@"Not enough storage";goto done;}
    if(![[NSFileManager defaultManager] createFileAtPath:temp contents:nil attributes:@{NSFilePosixPermissions:@0600}]){*error=@"Temporary file creation failed";goto done;}
    output=[NSFileHandle fileHandleForWritingAtPath:temp];if(!output){*error=@"Temporary file open failed";goto done;}}
    if(secondary){if(!(picker?TGMediaDCOpenDocument(dc,&client):TGMediaDCOpen(dc,&client))){*error=@"Media DC unavailable";goto done;}opened=YES;}
    else {if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){*error=@"Session unavailable";goto done;}fd=TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset)){*error=@"Connection unavailable";goto done;}}
    tg_auth_clear(&auth);
    while(received<expected){
        if(!tg_auth_store_matches(requestSlot.UTF8String)){*error=@"Account changed";goto done;}
        uint8_t body[8192];size_t used=0;
        if(!([p[@"tgSticker"] boolValue]?tg_sticker_request(body,sizeof(body),&used,[p[@"id"] unsignedLongLongValue],[p[@"access_hash"] unsignedLongLongValue],reference.bytes,reference.length,received):tg_photo_request(body,sizeof(body),&used,[p[@"id"] unsignedLongLongValue],[p[@"access_hash"] unsignedLongLongValue],reference.bytes,reference.length,[s[@"type"] UTF8String],received))){*error=@"Invalid photo location";goto done;}
        if([p[@"documentThumb"] boolValue]){if(used<12){*error=@"Invalid thumbnail location";goto done;}if(body[8]!=0xfe||body[9]!=0x1f||body[10]!=0x18||body[11]!=0x40){*error=@"Unexpected thumbnail wire location";goto done;}body[8]=0x84;body[9]=0x75;body[10]=0xd0;body[11]=0xba;}
        TGPhotoReply *reply=[TGPhotoReply new];
        if(!TG53ReadMediaRPC(&client,body,used,Decode,(__bridge void *)reply)){
            if(client.last_error[0]){*error=[NSString stringWithUTF8String:client.last_error];if(!tg_dc_parse_file_migrate(client.last_error,migration)&&secondary&&(!strcmp(client.last_error,"AUTH_KEY_UNREGISTERED")||!strcmp(client.last_error,"AUTH_KEY_INVALID")||!strcmp(client.last_error,"SESSION_REVOKED"))){invalidate=YES;*retry=YES;}}
            else *error=@"Photo download failed";
            if(reply.decodeError)*error=reply.decodeError;
            else if(!client.usable && [*error hasPrefix:@"RPC failed:"])*retry=YES;
            goto done;
        }
        if(!reply.data.length||reply.data.length>expected-received){*error=@"Invalid photo length";goto done;}
        @try{if(picker)[small appendData:reply.data];else [output writeData:reply.data];}@catch(NSException *e){(void)e;*error=@"Photo disk write failed";goto done;}
        received+=reply.data.length;if(reply.data.length<TG_PHOTO_CHUNK&&received<expected){*error=@"Incomplete photo";goto done;}
    }
    if(received==expected){if(picker)result=small;else{[output closeFile];output=nil;result=[NSData dataWithContentsOfFile:temp options:NSDataReadingMappedAlways error:NULL];if(!result)*error=@"Photo mapping failed";}}
done:
    [output closeFile];if(temp)[[NSFileManager defaultManager] removeItemAtPath:temp error:NULL];
    if(secondary){if(opened){if(picker&&result&&client.usable&&tg_auth_store_matches(requestSlot.UTF8String))TGMediaDCParkDocument(&client);else TGMediaDCClose(&client,invalidate);}}else if(fd>=0){if(client.usable&&tg_auth_store_matches(requestSlot.UTF8String))tg_rpc_persist(&client);TGSharedClear(&client);close(fd);}tg_auth_clear(&auth);return result;
}
static NSData *Download(NSDictionary *p,NSDictionary *s,BOOL large,NSString **error){
    (void)large;uint32_t dc=[p[@"dc_id"] unsignedIntValue];for(unsigned i=0;i<3;i++){uint32_t migration=0;BOOL retry=NO;NSData *data=DownloadAt(p,s,dc,&migration,&retry,error);if(data)return data;if(migration&&migration!=dc&&migration<=TG_DC_MAX_ID){dc=migration;continue;}if(retry)continue;break;}return nil;
}
static NSString *Directory(void){
    TGAuthKey auth={0};int64_t offset=0;if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){tg_auth_clear(&auth);return nil;}
    NSMutableString *owner=[NSMutableString string];for(unsigned i=0;i<8;i++)[owner appendFormat:@"%02x",(unsigned)auth.auth_key_id[i]];tg_auth_clear(&auth);
    NSString *root=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];return [[root stringByAppendingPathComponent:@"TelegramLegacy/Photos"] stringByAppendingPathComponent:owner];
}
// Main-thread admission control: at most two chat jobs across disk, RPC and decode.
static NSMutableDictionary *pending,*failures;static NSMutableSet *TG38PickerPending;
// Picker disk I/O and decode must not occupy the chat RPC queue. One network
// group is admitted at a time; twelve picker requests may be pending.
static dispatch_queue_t TG37DiskQueue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("tg.picker.disk",DISPATCH_QUEUE_SERIAL);});return q;}
// One active group, up to six independently identified preview RPCs.
static NSMutableArray *TG38Waiting;
static NSSet *TG40VisibleKeys;
static BOOL TG38GroupBusy,TG38Scheduled;
static dispatch_queue_t TG38MediaQueue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("tg.picker.media",DISPATCH_QUEUE_SERIAL);});return q;}
static void TG38Pump(void);
static void TG38Enqueue(NSDictionary *job);
static void TG38FinishGroup(void){dispatch_async(TG37DiskQueue(),^{TG38GroupBusy=NO;TG38Pump();});}
static void TG37Write(NSString *directory,NSString *path,NSData *data){
    TG83JPEGWrite(directory,path,data,TG83DiskPhoto);
}
static void TG37Finish(NSString *key,NSString *slot,UIImage *image,NSString *failure){
    BOOL measure=[key hasPrefix:@"sticker-"]&&TGPerfEnabled();CFTimeInterval queuedAt=measure?CACurrentMediaTime():0;
    dispatch_async(dispatch_get_main_queue(),^{
        CFTimeInterval start=measure?CACurrentMediaTime():0;if(measure)TGPerfMetric(@"sticker_main_queue_wait_ms",(start-queuedAt)*1000);
        BOOL valid=tg_auth_store_matches(slot.UTF8String);UIImage *out=valid?image:nil;
        NSArray *callbacks=[pending[key] copy];[pending removeObjectForKey:key];[TG38PickerPending removeObject:key];
        if(out){[Memory() setObject:out forKey:key cost:CGImageGetBytesPerRow(out.CGImage)*CGImageGetHeight(out.CGImage)];[failures removeObjectForKey:key];}
        else if(valid){if(failures.count>512)[failures removeAllObjects];failures[key]=[NSDate dateWithTimeIntervalSinceNow:3];}
        for(void (^callback)(UIImage *,NSString *) in callbacks)callback(out,valid?(out?nil:failure?:@"Unable to decode preview"):@"Account changed");
        if(measure)TGPerfMetric(@"sticker_main_completion_ms",(CACurrentMediaTime()-start)*1000);
    });
}
static UIImage *TG37Decode(NSData *data,BOOL sticker,BOOL reaction){CFTimeInterval started=CACurrentMediaTime();UIImage *im=sticker?TGRenderStickerSized(data,reaction?64:256):RenderSized(data,256);if(!im&&!sticker)im=TGRenderSticker(data,YES);if(sticker&&TGPerfEnabled())TGPerfMetric(@"webp_decode_ms",(CACurrentMediaTime()-started)*1000);return im;}

// Publish decoded tiles before disk pruning. Keep background writes bounded.
static NSUInteger TG38WritesPending;
static dispatch_queue_t TG38WriteQueue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("tg.picker.cache-write",DISPATCH_QUEUE_SERIAL);});return q;}
static void TG38CacheLater(NSDictionary *job,NSData *bytes){
    if(!job[@"path"]||!bytes.length||TG38WritesPending>=24)return;TG38WritesPending++;
    dispatch_async(TG38WriteQueue(),^{@autoreleasepool{if(tg_auth_store_matches([job[@"slot"] UTF8String]))TG37Write(job[@"directory"],job[@"path"],bytes);}dispatch_async(TG37DiskQueue(),^{if(TG38WritesPending)TG38WritesPending--;});});
}
static void TG83PickerDecoded(NSDictionary *job,NSData *bytes,NSString *error,BOOL owner){
    dispatch_async(TG37DiskQueue(),^{@autoreleasepool{
        NSString *slot=job[@"slot"],*key=job[@"key"];if(!tg_auth_store_matches(slot.UTF8String)){TG37Finish(key,slot,nil,nil);return;}
        UIImage *decoded=TG37Decode(bytes,[job[@"sticker"] boolValue],[job[@"photo"][@"tg64Reaction"] boolValue]);
        BOOL remoteDecoded=decoded!=nil;TGPerfMetric(@"picker_remote_ok",remoteDecoded?1:0);
        TG37Finish(key,slot,decoded,error);if(remoteDecoded&&owner)TG38CacheLater(job,bytes);
    }});
}
static void TG38Deliver(NSDictionary *job,NSData *bytes,NSString *error){
    NSString *flight=job[@"flight"];
    if(flight)TG83RawFinish(flight,bytes,error);else TG83PickerDecoded(job,bytes,error,YES);
}
// Called by the RPC decoder for each individual successful response, not at group end.
static bool TG40DecodePreview(const uint8_t *data,size_t len,void *context){
    TGPhotoReply *reply=(__bridge TGPhotoReply *)context;
    if(!Decode(data,len,context))return false;
    if(!reply.pickerDelivered&&reply.data.length==[reply.pickerJob[@"size"][@"size"] unsignedIntegerValue]){
        reply.pickerDelivered=YES;TG38Deliver(reply.pickerJob,reply.data,nil);
        reply.data=nil;
    }
    return true;
}
static BOOL TG38Build(NSDictionary *job,uint8_t *body,size_t *n){
    NSDictionary *p=job[@"photo"],*s=job[@"size"];NSData *ref=p[@"file_reference"];NSUInteger expected=[s[@"size"] unsignedIntegerValue];
    if(!expected||expected>PREVIEW_MAX||![ref isKindOfClass:[NSData class]])return NO;
    BOOL ok=[p[@"tgSticker"] boolValue]?tg_sticker_request(body,8192,n,[p[@"id"] unsignedLongLongValue],[p[@"access_hash"] unsignedLongLongValue],ref.bytes,ref.length,0):tg_photo_request(body,8192,n,[p[@"id"] unsignedLongLongValue],[p[@"access_hash"] unsignedLongLongValue],ref.bytes,ref.length,[s[@"type"] UTF8String],0);
    if(ok&&[p[@"documentThumb"] boolValue]){if(*n<12||memcmp(body+8,"\xfe\x1f\x18\x40",4))return NO;body[8]=0x84;body[9]=0x75;body[10]=0xd0;body[11]=0xba;}
    if(ok){if(*n>8188)return NO;memmove(body+4,body,*n);body[0]=0xb7;body[1]=0x59;body[2]=0x94;body[3]=0xbf;*n+=4;} // invokeWithoutUpdates
    return ok;
}
static void TG38RunGroup(TGRPCClient *client,NSArray *jobs){
    enum { Limit=6 };uint8_t body[Limit][8192];const void *methods[Limit];size_t lengths[Limit];void *contexts[Limit];NSMutableArray *valid=[NSMutableArray new],*replies=[NSMutableArray new];
    for(NSDictionary *job in jobs){NSUInteger i=valid.count;if(i>=Limit||!TG38Build(job,body[i],&lengths[i])){TG38Deliver(job,nil,@"Invalid preview request");continue;}TGPhotoReply *reply=[TGPhotoReply new];reply.pickerJob=job;[valid addObject:job];[replies addObject:reply];methods[i]=body[i];contexts[i]=(__bridge void *)reply;}
    NSUInteger count=valid.count,first=0;BOOL ok=client&&count>0;
    if(ok&&!client->initialized){ok=tg_rpc_call_media(client,methods[0],lengths[0],TG40DecodePreview,contexts[0]);first=1;}
    if(ok&&count-first==1)ok=tg_rpc_call_media(client,methods[first],lengths[first],TG40DecodePreview,contexts[first]);
    else if(ok&&count-first>=2)ok=tg_rpc_media_rolling(client,methods+first,lengths+first,TG40DecodePreview,contexts+first,count-first,MIN((NSUInteger)6,count-first));
    NSString *error=!ok?(client&&client->last_error[0]?[NSString stringWithUTF8String:client->last_error]:@"Preview group interrupted"):nil;
    for(NSUInteger i=0;i<count;i++){TGPhotoReply *r=replies[i];if(r.pickerDelivered)continue;NSDictionary *job=valid[i];NSData *bytes=r.data.length==[job[@"size"][@"size"] unsignedIntegerValue]?r.data:nil;uint32_t migration=0;if(!bytes&&error.length&&![job[@"retried"] boolValue]&&tg_dc_parse_file_migrate(error.UTF8String,&migration)&&migration>0&&migration<=TG_DC_MAX_ID&&migration!=[job[@"photo"][@"dc_id"] unsignedIntValue]){NSMutableDictionary *retry=[job mutableCopy],*photo=[job[@"photo"] mutableCopy];photo[@"dc_id"]=@(migration);retry[@"photo"]=photo;retry[@"retried"]=@YES;dispatch_async(TG37DiskQueue(),^{TG38Enqueue(retry);});}else if(!bytes&&count>1&&![job[@"isolated"] boolValue]&&![error hasPrefix:@"FLOOD_"]&&![error hasPrefix:@"AUTH_KEY_"]&&![error hasPrefix:@"SESSION_"]){NSMutableDictionary *retry=[job mutableCopy];retry[@"isolated"]=@YES;dispatch_async(TG37DiskQueue(),^{TG38Enqueue(retry);});}else TG38Deliver(job,bytes,bytes?nil:(r.decodeError?:error?:@"Incomplete preview"));}
    TGPerfMetric(@"picker_group_count",count);
}
static void TG38SharedGroup(NSArray *jobs,uint32_t dc,NSString *slot){
    TGNetworkBackground(^{@autoreleasepool{
        if(!tg_auth_store_matches(slot.UTF8String)){for(NSDictionary *job in jobs)TG38Deliver(job,nil,@"Account changed");TG38FinishGroup();return;}
        TGRPCClient client={0};TGAuthKey auth={0};int fd=-1;int64_t offset=0;BOOL secondary=dc!=tg_auth_home_dc(),opened=NO;
        if(secondary)opened=TGMediaDCOpenDocument(dc,&client);
        else if(tg_auth_store_load(&auth,&offset)==TG_STORE_OK){fd=TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);opened=fd>=0&&TGSharedStart(fd)&&TGSharedInit(&client,fd,&auth,offset);}
        if(opened&&tg_auth_store_matches(slot.UTF8String)){tg_tcp_set_continue(TG53ReadContinue,NULL);TG38RunGroup(&client,jobs);tg_tcp_set_continue(NULL,NULL);}else for(NSDictionary *job in jobs)TG38Deliver(job,nil,@"Media connection unavailable");
        if(secondary&&opened){if(client.usable&&tg_auth_store_matches(slot.UTF8String))TGMediaDCParkDocument(&client);else TGMediaDCClose(&client,client.last_error[0]&&(!strcmp(client.last_error,"AUTH_KEY_UNREGISTERED")||!strcmp(client.last_error,"AUTH_KEY_INVALID")||!strcmp(client.last_error,"SESSION_REVOKED")));}
        else if(fd>=0){if(client.usable&&tg_auth_store_matches(slot.UTF8String))tg_rpc_persist(&client);TGSharedClear(&client);close(fd);}
        tg_auth_clear(&auth);TG38FinishGroup();
    }});
}
// Dedicated media-only session is reused by consecutive groups for up to 20 seconds.
// Its RPC state belongs exclusively to TG38MediaQueue; never persist a media session.
static TGRPCClient TG38Lane;
static NSString *TG38LaneSlot;
static uint32_t TG38LaneDC;
static NSUInteger TG38LaneGeneration;
static NSMutableDictionary *TG38Unavailable;
static void TG38CloseLane(void){if(TG38Lane.session){int fd=TG38Lane.fd;tg_rpc_clear(&TG38Lane);if(fd>=0)close(fd);}memset(&TG38Lane,0,sizeof(TG38Lane));TG38Lane.fd=-1;TG38LaneSlot=nil;TG38LaneDC=0;}
static void TG38Run(NSArray *jobs){
    NSDictionary *first=jobs.firstObject;NSString *slot=first[@"slot"];uint32_t dc=[first[@"photo"][@"dc_id"] unsignedIntValue];
    dispatch_async(TG38MediaQueue(),^{@autoreleasepool{
        if(!tg_auth_store_matches(slot.UTF8String)){TG38CloseLane();for(NSDictionary *job in jobs)TG38Deliver(job,nil,@"Account changed");TG38FinishGroup();return;}
        if(!TG38Lane.session||!TG38Lane.usable||TG38LaneDC!=dc||![TG38LaneSlot isEqual:slot]||TG38Lane.session->received_count>=1300){
            TG38CloseLane();NSString *key=[NSString stringWithFormat:@"%@:%u",slot,dc];if(!TG38Unavailable)TG38Unavailable=[NSMutableDictionary new];
            BOOL allowed=[TG38Unavailable[key] timeIntervalSinceNow]<=0;
            BOOL opened=allowed&&TGMediaDCOpenParallel(dc,&TG38Lane);
            if(!opened){if(TG38Unavailable.count>32)[TG38Unavailable removeAllObjects];if(allowed)TG38Unavailable[key]=[NSDate dateWithTimeIntervalSinceNow:45];TG38SharedGroup(jobs,dc,slot);return;}
            TG38LaneDC=dc;TG38LaneSlot=slot;
        }
        if(!tg_auth_store_matches(slot.UTF8String)){TG38CloseLane();for(NSDictionary *job in jobs)TG38Deliver(job,nil,@"Account changed");TG38FinishGroup();return;}
        TG38RunGroup(&TG38Lane,jobs);if(!TG38Lane.usable)TG38CloseLane();
        NSUInteger gen=++TG38LaneGeneration;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,20ll*NSEC_PER_SEC),TG38MediaQueue(),^{if(gen==TG38LaneGeneration)TG38CloseLane();});TG38FinishGroup();
    }});
}
static void TG38Pump(void){
    if(TG38GroupBusy||TG38Scheduled||!TG38Waiting.count)return;
    TG38Scheduled=YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,25ll*NSEC_PER_MSEC),TG37DiskQueue(),^{
        TG38Scheduled=NO;if(TG38GroupBusy||!TG38Waiting.count)return;
        // Prefer the current viewport over previously queued lookahead work.
        NSSet *promoted=TG83RawPrioritySnapshot();
        NSArray *waiting=[TG38Waiting sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){
            BOOL ap=a[@"flight"]&&[promoted containsObject:a[@"flight"]],bp=b[@"flight"]&&[promoted containsObject:b[@"flight"]];
            if(ap!=bp)return ap?NSOrderedAscending:NSOrderedDescending;
            BOOL av=[TG40VisibleKeys containsObject:a[@"key"]],bv=[TG40VisibleKeys containsObject:b[@"key"]];
            return av==bv?NSOrderedSame:(av?NSOrderedAscending:NSOrderedDescending);
        }];
        NSDictionary *first=waiting.firstObject;NSMutableArray *group=[NSMutableArray new];
        for(NSDictionary *job in waiting){
            if(group.count>=6||([first[@"isolated"] boolValue]&&group.count))break;if(job!=first&&[job[@"isolated"] boolValue])continue;
            if([job[@"slot"] isEqual:first[@"slot"]]&&[job[@"photo"][@"dc_id"] isEqual:first[@"photo"][@"dc_id"]]){[group addObject:job];[TG38Waiting removeObjectIdenticalTo:job];}
        }
        TG38GroupBusy=YES;TG38Run(group);
    });
}
void TGPhotoPrioritizePickerKeys(NSSet *keys){
    NSSet *snapshot=[keys copy];dispatch_async(TG37DiskQueue(),^{TG40VisibleKeys=snapshot;TG38Pump();});
}
static void TG38Enqueue(NSDictionary *job){if(!TG38Waiting)TG38Waiting=[NSMutableArray new];[TG38Waiting addObject:job];TG38Pump();}
static NSString *TG67StickerSourceKey(NSString *renderKey){
    for(NSString *suffix in @[@"-p256",@"-r64"])if([renderKey hasSuffix:suffix])return [renderKey substringToIndex:renderKey.length-suffix.length];
    return renderKey;
}
static NSString *TG83StickerFlight(NSString *path,NSString *slot,NSDictionary *photo,NSDictionary *size){
    if(!path.length||![photo[@"tgSticker"] boolValue])return nil;
    return [NSString stringWithFormat:@"%@|%@|%@|%@|%@",slot,path,photo[@"access_hash"]?:@0,size[@"type"]?:@"",size[@"size"]?:@0];
}
static void TG37PickerWork(NSDictionary *photo,NSDictionary *size,NSString *key,NSString *slot,BOOL sticker){
    dispatch_async(TG37DiskQueue(),^{@autoreleasepool{
        if(!tg_auth_store_matches(slot.UTF8String)){TG37Finish(key,slot,nil,nil);return;}
        if(photo[@"tg38Embedded"]&&(![photo[@"tg38Stripped"] boolValue]||[photo[@"tg38EmbeddedOnly"] boolValue])){UIImage *embedded=TG38EmbeddedImage(photo);if(embedded||[photo[@"tg38EmbeddedOnly"] boolValue]){TG37Finish(key,slot,embedded,nil);return;}}
        NSString *directory=Directory();if(!tg_auth_store_matches(slot.UTF8String)){TG37Finish(key,slot,nil,nil);return;}
        if([photo[@"tg38EmbeddedOnly"] boolValue]){TG37Finish(key,slot,nil,nil);return;}
        if([size[@"type"] rangeOfCharacterFromSet:[[NSCharacterSet alphanumericCharacterSet] invertedSet]].location!=NSNotFound)directory=nil;
        NSString *diskKey=sticker?TG67StickerSourceKey(key):key;
        NSString *path=[directory stringByAppendingPathComponent:[diskKey stringByAppendingString:@".jpg"]];
        NSData *data=nil;if(path){NSDictionary *a=[[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];if([a[NSFileType] isEqual:NSFileTypeRegular]&&[a[NSFileSize] unsignedLongLongValue]==[size[@"size"] unsignedLongLongValue])data=[NSData dataWithContentsOfFile:path options:NSDataReadingMappedAlways error:NULL];}
        UIImage *image=TG37Decode(data,sticker,[photo[@"tg64Reaction"] boolValue]);
        if(image){if(sticker)TGPerfMetric(@"sticker67_webp_disk_hit",1);TG83Touch(path);TG37Finish(key,slot,image,nil);return;}
        NSMutableDictionary *job=[@{@"photo":photo,@"size":size,@"key":key,@"slot":slot,@"sticker":@(sticker)} mutableCopy];if(path){job[@"path"]=path;job[@"directory"]=directory;}
        NSString *flight=TG83StickerFlight(path,slot,photo,size);
        if(flight){job[@"flight"]=flight;if(!TG83RawJoin(flight,^(NSData *bytes,NSString *error,BOOL owner){TG83PickerDecoded(job,bytes,error,owner);}))return;}
        TG38Enqueue(job);
    }});
}

static dispatch_queue_t TG50PhotoDecodeQueue(void){
    static dispatch_queue_t q;static dispatch_once_t once;
    dispatch_once(&once,^{q=dispatch_queue_create("tg.chat.photo.decode",DISPATCH_QUEUE_SERIAL);});
    return q;
}
static UIImage *TG50Decode(NSData *data,BOOL sticker,BOOL preview,BOOL large){
    if(!data.length)return nil;
    CFTimeInterval before=CACurrentMediaTime();
    UIImage *image=sticker?TGRenderSticker(data,preview):Render(data,large);
    if(!image&&!sticker&&data.length>=12&&!memcmp(data.bytes,"RIFF",4)&&!memcmp((const uint8_t *)data.bytes+8,"WEBP",4))image=TGRenderSticker(data,YES);
    TGPerfMetric(sticker?@"webp_decode_ms":@"photo_decode_ms",(CACurrentMediaTime()-before)*1000);
    return image;
}

void TG52PhotoRetry(NSDictionary *photo){NSString *key=TGPhotoKey(photo,NO);if([NSThread isMainThread]&&key)[failures removeObjectForKey:key];}
BOOL TGPhotoFetch(NSDictionary *photo,BOOL large,void (^completion)(UIImage *,NSString *)){
    NSString *key=TGPhotoKey(photo,large);NSDictionary *s=Pick(photo,large);if(!key||!s)return NO;
    UIImage *cached=TGPhotoCached(photo,large);if([photo[@"tgSticker"] boolValue])TGPerfMetric(@"sticker_memory_hit",cached?1:0);if(cached){if(completion)completion(cached,nil);return YES;}
    if(!pending){pending=[NSMutableDictionary new];failures=[NSMutableDictionary new];TG38PickerPending=[NSMutableSet new];}
    NSMutableArray *waiters=pending[key];if(waiters){if(completion){if(waiters.count>=8)return NO;[waiters addObject:[completion copy]];}return YES;}
    BOOL picker=[photo[@"tgPickerPreview"] boolValue];if((picker?TG38PickerPending.count>=12:pending.count-TG38PickerPending.count>=2)||[failures[key] timeIntervalSinceNow]>0)return NO;
    waiters=[NSMutableArray array];if(completion)[waiters addObject:[completion copy]];pending[key]=waiters;
    BOOL sticker=[photo[@"tgSticker"] boolValue];BOOL preview=sticker&&[photo[@"tgPickerPreview"] boolValue];NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    if(picker){[TG38PickerPending addObject:key];TG37PickerWork(photo,s,key,slot,sticker);return YES;}
    // Two admitted chat jobs, but cache lookup/decode/pruning never consume the RPC queue.
    NSString *diskKey=TGPhotoDiskKey(photo,large);if(sticker)diskKey=TG67StickerSourceKey(diskKey);
    dispatch_async(TG50PhotoDecodeQueue(), ^{@autoreleasepool{
        if(!tg_auth_store_matches(slot.UTF8String)){TG37Finish(key,slot,nil,nil);return;}
        NSString *directory=Directory();NSString *safeType=s[@"type"];
        if([safeType rangeOfCharacterFromSet:[[NSCharacterSet alphanumericCharacterSet] invertedSet]].location!=NSNotFound)directory=nil;
        if(!tg_auth_store_matches(slot.UTF8String)){TG37Finish(key,slot,nil,nil);return;}
        NSString *path=[directory stringByAppendingPathComponent:[diskKey stringByAppendingString:@".jpg"]];
        NSData *data=nil;
        if(path){NSDictionary *attrs=[[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];if([attrs[NSFileType] isEqual:NSFileTypeRegular]&&[attrs[NSFileSize] unsignedLongLongValue]==[s[@"size"] unsignedLongLongValue])data=[NSData dataWithContentsOfFile:path options:NSDataReadingMappedAlways error:NULL];}
        UIImage *image=TG50Decode(data,sticker,preview,large);
        if(image){
            if(sticker){TGPerfMetric(@"sticker67_webp_disk_hit",1);}TG83Touch(path);
            TG37Finish(key,slot,image,nil);return;
        }
        NSString *flight=TG83StickerFlight(path,slot,photo,s);
        TG83RawCompletion deliver=^(NSData *downloaded,NSString *error,BOOL owner){
            dispatch_async(TG50PhotoDecodeQueue(),^{@autoreleasepool{
                if(!tg_auth_store_matches(slot.UTF8String)){TG37Finish(key,slot,nil,nil);return;}
                UIImage *decoded=TG50Decode(downloaded,sticker,preview,large);
                TG37Finish(key,slot,decoded,error?:@"Unable to decode photo");
                if(owner&&decoded&&path&&tg_auth_store_matches(slot.UTF8String))TG37Write(directory,path,downloaded);
            }});
        };
        if(flight&&!TG83RawJoin(flight,deliver)){TG83RawPromote(flight);return;}
        TGNetworkBackground(^{@autoreleasepool{
            if(!tg_auth_store_matches(slot.UTF8String)){if(flight)TG83RawFinish(flight,nil,@"Account changed");else deliver(nil,@"Account changed",YES);return;}
            CFTimeInterval before=CACurrentMediaTime();NSString *error=nil;
            NSData *downloaded=Download(photo,s,large,&error);
            TGPerfMetric(@"photo_rpc_ms",(CACurrentMediaTime()-before)*1000);
            if(flight)TG83RawFinish(flight,downloaded,error);else deliver(downloaded,error,YES);
        }});
    }});return YES;
}
