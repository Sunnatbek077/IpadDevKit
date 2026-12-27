#import "TG83MediaDisk.h"
#import "TGAppearance.h"
#import "TG80MediaCache.h"
#import "TGAnimatedSticker53145.h"
#import "TGPickerGIF53141.h"
#import "TGPickerGIFPolicy53141.h"
#import "TGDocument.h"
#import "TGVideo.h"
#import "TGMediaDC.h"
#import "TGNetworkQueue.h"
#import "TGReadRPC53153.h"
#import "TGSharedConnection.h"
#import "TGPhotoWire.h"
#import "TGPerf5316.h"
#import <AVFoundation/AVFoundation.h>
#import <ImageIO/ImageIO.h>
#import <CoreVideo/CoreVideo.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/pixfmt.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <errno.h>
#include "TG51StickerPolicy.h"
#include "TG60StartupPolicy.h"
#include "TG61RenderPolicy.h"
#include "TG70ReactionSync.h"
#include <stdio.h>
#include "auth_store.h"
#include "TGDCProtocol.h"
#include <unistd.h>
#include <string.h>
#include <math.h>

static NSCache *Frames(void){return TG80MediaCache(TG80VideoFrames);}
NSString * const TG55AnimationReadyNotification=@"TG55AnimationReady";
static NSCache *TG55TGSCache(void){return TG80MediaCache(TG80TGSFrames);}
static BOOL TG64PosterKey(NSString *key){return [key hasSuffix:@"-p64.tgs"]||[key hasSuffix:@"-p64.webm"];}
static NSCache *TG64PosterCache(void){return TG80MediaCache(TG80ReactionPoster);}
static NSCache *TG55CacheForKey(NSString *key){if(TG64PosterKey(key))return TG64PosterCache();return [key hasSuffix:@".tgs"]?TG55TGSCache():Frames();}
static NSObject *InterestLock(void){static NSObject *lock;static dispatch_once_t once;dispatch_once(&once,^{lock=[NSObject new];});return lock;}
static NSSet *wanted,*chatWanted,*reactionWanted,*menuWanted,*warmWanted,*tapWanted;
BOOL TG43GIFAutoplayEnabled(void){id v=[[NSUserDefaults standardUserDefaults] objectForKey:@"TG43.GIFAutoplay"];return v?[v boolValue]:YES;}
void TG43GIFSetAutoplay(BOOL enabled){[[NSUserDefaults standardUserDefaults] setBool:enabled forKey:@"TG43.GIFAutoplay"];}
void TG43GIFSetChatWanted(NSSet *keys){@synchronized(InterestLock()){chatWanted=[keys copy];}}
void TG51GIFSetReactionWanted(NSSet *keys){@synchronized(InterestLock()){reactionWanted=[keys copy];}}
void TG69GIFSetMenuWanted(NSSet *keys){@synchronized(InterestLock()){menuWanted=[keys copy];}}
void TG71GIFSetWarmWanted(NSSet *keys){@synchronized(InterestLock()){warmWanted=[keys copy];}}
void TG73GIFSetTapWanted(NSSet *keys){@synchronized(InterestLock()){tapWanted=[keys copy];}}
static NSMutableSet *pending;
static NSMutableDictionary *cooldown,*failureReasons;
static NSUInteger workerBacklog[TG42_WORKERS];
static BOOL Wanted(NSString *key){@synchronized(InterestLock()){return [wanted containsObject:key]||[chatWanted containsObject:key]||[reactionWanted containsObject:key]||[menuWanted containsObject:key]||[warmWanted containsObject:key]||[tapWanted containsObject:key];}}
void TG41GIFSetWanted(NSSet *keys){@synchronized(InterestLock()){wanted=[keys copy];}}
static void TG56StopAll(void);
void TG41GIFClearMemory(void){TG56StopAll();[Frames() removeAllObjects];[TG55TGSCache() removeAllObjects];[TG64PosterCache() removeAllObjects];TG41GIFSetWanted(nil);TG43GIFSetChatWanted(nil);TG51GIFSetReactionWanted(nil);TG69GIFSetMenuWanted(nil);TG71GIFSetWarmWanted(nil);TG73GIFSetTapWanted(nil);[cooldown removeAllObjects];[failureReasons removeAllObjects];}
static BOOL Valid(NSString *slot){return slot.length&&!tg_auth_store_disabled()&&tg_auth_store_matches(slot.UTF8String);}
static BOOL IsGIF(NSDictionary *doc){return [doc[@"mime_type"] isEqual:@"image/gif"]||[[doc[@"name"] pathExtension].lowercaseString isEqual:@"gif"];}
static NSNumber *TG84TintForDoc(NSDictionary *doc){
    if(![doc[@"tg63TextColor"] boolValue])return nil;
    UIColor *c=TGThemeColor(@"text");CGFloat r=0,g=0,b=0,a=0,w=0;
    if(![c getRed:&r green:&g blue:&b alpha:&a]){if(![c getWhite:&w alpha:&a])return nil;r=g=b=w;}
    return @(((unsigned)lround(MAX(0,MIN(1,r))*255)<<16)|((unsigned)lround(MAX(0,MIN(1,g))*255)<<8)|(unsigned)lround(MAX(0,MIN(1,b))*255));
}
NSString *TG61GIFKey(NSDictionary *doc,NSString *slot,NSUInteger pixels){
    if(!Valid(slot)||(!TGVideoIsGIF(doc)&&!TG45AnimatedSticker(doc))||!TG41SizeOK([doc[@"size"] unsignedLongLongValue])||![doc[@"id"] unsignedLongLongValue]||![doc[@"access_hash"] isKindOfClass:[NSNumber class]]||![doc[@"file_reference"] isKindOfClass:[NSData class]]||![doc[@"file_reference"] length]||[doc[@"file_reference"] length]>4096||![doc[@"dc_id"] unsignedIntValue]||[doc[@"dc_id"] unsignedIntValue]>TG_DC_MAX_ID)return nil;
    if(!TG45AnimatedSticker(doc)&&!IsGIF(doc)&&![doc[@"mime_type"] isEqual:@"video/mp4"]&&![doc[@"mime_type"] isEqual:@"video/quicktime"]&&!TGVideoIsVideo(doc))return nil;
    if([slot rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-"] invertedSet]].location!=NSNotFound)return nil;
    if([TG46StickerKind(doc) isEqual:@"tgs"]){
        NSUInteger tone=[doc[@"tg84Tone"] unsignedIntegerValue];if(tone>5)return nil;
        NSString *base=[NSString stringWithFormat:@"%@-%llu-%llu-q61-%lu",slot,[doc[@"id"] unsignedLongLongValue],[doc[@"size"] unsignedLongLongValue],(unsigned long)TG61Pixels(pixels,1)];
        if(tone)base=[base stringByAppendingFormat:@"-f84-%lu",(unsigned long)tone];NSNumber *tint=TG84TintForDoc(doc);if(tint)base=[base stringByAppendingFormat:@"-c84-%06x",tint.unsignedIntValue];return [base stringByAppendingString:@".tgs"];
    }
    return [NSString stringWithFormat:@"%@-%llu-%llu.%@",slot,[doc[@"id"] unsignedLongLongValue],[doc[@"size"] unsignedLongLongValue],TG45AnimatedSticker(doc)?TG46StickerKind(doc):(IsGIF(doc)?@"gif":@"mp4")];
}
NSString *TG64ReactionPosterKey(NSDictionary *doc,NSString *slot){
    NSString *key=TG61GIFKey(doc,slot,64);return key?[[key stringByDeletingPathExtension] stringByAppendingFormat:@"-p64.%@",key.pathExtension]:nil;
}
NSString *TG68ReactionAnimationKey(NSDictionary *doc,NSString *slot){NSString *key=TG61GIFKey(doc,slot,64);return [key hasSuffix:@".webm"]?[[key stringByDeletingPathExtension] stringByAppendingString:@"-r68.webm"]:key;}
NSString *TG41GIFKey(NSDictionary *doc,NSString *slot){return TG61GIFKey(doc,slot,112);}
NSString *TG71EffectKey(NSDictionary *doc,NSString *slot){NSString *key=TG61GIFKey(doc,slot,112);return [key hasSuffix:@".tgs"]?[[key stringByDeletingPathExtension] stringByAppendingString:@"-e71.tgs"]:key;}
static NSNumber *TG84KeyTint(NSString *key){NSRange r=[key rangeOfString:@"-c84-" options:NSBackwardsSearch];if(r.location==NSNotFound||key.length<NSMaxRange(r)+6)return nil;unsigned rgb=0;NSScanner *s=[NSScanner scannerWithString:[key substringWithRange:NSMakeRange(NSMaxRange(r),6)]];return [s scanHexInt:&rgb]&&s.isAtEnd?@(rgb):nil;}
static unsigned TG61KeyPixels(NSString *key){NSRange r=[key rangeOfString:@"-q61-" options:NSBackwardsSearch];if(r.location==NSNotFound)return 112;return TG61Pixels([[key substringFromIndex:NSMaxRange(r)] intValue],1);}
NSDictionary *TG41GIFCached(NSString *key){return key?[TG55CacheForKey(key) objectForKey:key]:nil;}
// One main-thread display clock shared by all visible TGS views. Cache
// snapshots are immutable; later batches extend the existing timeline.
@interface TG56PlaybackState : NSObject
@property(nonatomic,copy) NSString *key;
@property(nonatomic,strong) NSDictionary *snapshot;
@property(nonatomic) NSUInteger position,total,updates,underruns;
@property(nonatomic) double fps,nextDue,reportStart,syncEpoch;
@property(nonatomic) BOOL oneShot;
@property(nonatomic,strong) UIImage *tg101RestPoster;
@end
@implementation TG56PlaybackState
@end
// Only the center icon holds visible artwork; the surrounding effect may fade out.
static char TG101CoverageKey;
UIImage *TG101VisibleReactionImage(UIImage *candidate,UIImage *fallback){
    if(!candidate)return fallback;NSNumber *cached=objc_getAssociatedObject(candidate,&TG101CoverageKey);if(cached)return cached.boolValue?candidate:fallback;
    CGImageRef cg=candidate.CGImage;if(!cg)return fallback;
    CGImageAlphaInfo alpha=CGImageGetAlphaInfo(cg);
    if(alpha==kCGImageAlphaNone||alpha==kCGImageAlphaNoneSkipFirst||alpha==kCGImageAlphaNoneSkipLast)return candidate;
    unsigned char coverage[64]={0};CGContextRef ctx=CGBitmapContextCreate(coverage,8,8,8,8,NULL,kCGImageAlphaOnly);
    if(!ctx)return candidate;
    CGContextSetInterpolationQuality(ctx,kCGInterpolationLow);CGContextDrawImage(ctx,CGRectMake(0,0,8,8),cg);CGContextRelease(ctx);
    BOOL visible=NO;for(unsigned i=0;i<64;i++)if(coverage[i]){visible=YES;break;}
    objc_setAssociatedObject(candidate,&TG101CoverageKey,@(visible),OBJC_ASSOCIATION_RETAIN_NONATOMIC);return visible?candidate:fallback;
}
static void TG101DisplayReactionFrame(UIImageView *view,TG56PlaybackState *state,UIImage *frame){
    view.image=state.tg101RestPoster?TG101VisibleReactionImage(frame,view.image?:state.tg101RestPoster):frame;
}
static NSMapTable *TG56Views;
static CADisplayLink *TG56Display;
@interface TG56DisplayTarget : NSObject
+ (void)tick:(CADisplayLink *)link;
@end
@implementation TG56DisplayTarget
+ (void)tick:(CADisplayLink *)link{
    double now=link.timestamp;NSArray *views=TG56Views.keyEnumerator.allObjects;
    for(UIImageView *view in views){
        TG56PlaybackState *state=[TG56Views objectForKey:view];if(!state)continue;
        if(!view.window||view.hidden||!Wanted(state.key)||[[UIApplication sharedApplication] applicationState]!=UIApplicationStateActive){TG56StopPlayback(view);continue;}
        NSDictionary *fresh=state.syncEpoch>0?nil:TG41GIFCached(state.key);
        if([fresh[@"tg56Total"] unsignedIntegerValue]==state.total&&fabs([fresh[@"tg56FPS"] doubleValue]-state.fps)<.01&&[fresh[@"frames"] count]>=[state.snapshot[@"frames"] count])state.snapshot=fresh;
        else if(fresh&&[fresh[@"tg55Stage"] intValue]>=3&&![fresh[@"tg56Total"] unsignedIntegerValue]){view.image=fresh[@"poster"];TG56StopPlayback(view);continue;}
        NSArray *frames=state.snapshot[@"frames"];
        if(state.syncEpoch>0&&state.oneShot){
            NSUInteger target=TG70ReactionFrameAt(now-state.syncEpoch,state.fps,(unsigned)state.total);
            if(target>=state.total){if(state.tg101RestPoster)view.image=state.tg101RestPoster;else if(frames.count)view.image=frames.lastObject;TG56StopPlayback(view);continue;}
            if(frames.count){NSUInteger available=MIN(target,frames.count-1);if(available!=state.position){state.position=available;TG101DisplayReactionFrame(view,state,frames[available]);}}
            continue;
        }
        if(now+0.0001<state.nextDue||!frames.count)continue;
        double period=1.0/state.fps;
        NSUInteger advance=(NSUInteger)MIN((double)state.total,MAX(1,floor((now-state.nextDue)/period+1)));
        if(state.oneShot&&state.position+advance>=state.total&&frames.count>=state.total){TG101DisplayReactionFrame(view,state,frames.lastObject);TG56StopPlayback(view);continue;}
        NSUInteger target=(state.position+advance)%state.total;
        if(frames.count<state.total&&state.position+advance>=frames.count){
            state.underruns++;
            if(state.position+1<frames.count){state.position++;TG101DisplayReactionFrame(view,state,frames[state.position]);state.updates++;}
            state.nextDue=now+period; // hold position, resume without restarting
        }else{
            if(target!=state.position){state.position=target;TG101DisplayReactionFrame(view,state,frames[target]);state.updates++;}
            state.nextDue+=advance*period;
        }
        if(now-state.reportStart>=3){double measured=state.updates/(now-state.reportStart);
            NSLog(@"[TGS56] displayed_fps=%.1f target_fps=%.1f underruns=%lu",measured,state.fps,(unsigned long)state.underruns);
            TGPerfMetric(@"tgs_display_fps",measured);TGPerfMetric(@"tgs_buffer_underruns",state.underruns);
            state.reportStart=now;state.updates=0;state.underruns=0;}
    }
    if(!TG56Views.count){[TG56Display invalidate];TG56Display=nil;}
}
@end
BOOL TG56PlaybackActive(UIImageView *view){return view&&[TG56Views objectForKey:view]!=nil;}
void TG56StopPlayback(UIImageView *view){if(view){TG56PlaybackState *state=[TG56Views objectForKey:view];if(state.tg101RestPoster)view.image=state.tg101RestPoster;[TG56Views removeObjectForKey:view];}if(!TG56Views.count){[TG56Display invalidate];TG56Display=nil;}}
static void TG56StopAll(void){[TG56Views removeAllObjects];[TG56Display invalidate];TG56Display=nil;}
static void TG68Present(UIImageView *view,NSString *key,NSDictionary *animation,BOOL play,BOOL oneShot,CFTimeInterval epoch){
    if(!view||!key)return;NSUInteger total=[animation[@"tg56Total"] unsignedIntegerValue];double fps=[animation[@"tg56FPS"] doubleValue];NSArray *frames=animation[@"frames"];
    // WebM frames have duration rather than TGS timeline metadata.
    if(!total&&frames.count>=2&&[animation[@"duration"] doubleValue]>0){total=frames.count;fps=MIN(60,(double)total/[animation[@"duration"] doubleValue]);}
    if(!play||total<2||!isfinite(fps)||fps<=0||!frames.count){TG56StopPlayback(view);UIImage *poster=animation[@"poster"]?:frames.firstObject;if(poster&&view.image!=poster)view.image=poster;return;}
    if(!TG56Views)TG56Views=[NSMapTable weakToStrongObjectsMapTable];
    TG56PlaybackState *state=[TG56Views objectForKey:view];
    if(state&&[state.key isEqual:key]&&state.total==total&&state.oneShot==oneShot&&fabs(state.fps-fps)<.01){if(frames.count>=[state.snapshot[@"frames"] count])state.snapshot=animation;return;}
    [view stopAnimating];view.animationImages=nil;state=[TG56PlaybackState new];state.key=key;state.snapshot=animation;state.total=total;state.fps=fps;state.oneShot=oneShot;
    state.syncEpoch=epoch;state.reportStart=epoch>0?epoch:CACurrentMediaTime();state.nextDue=state.reportStart+1/fps;view.image=frames.firstObject;
    [TG56Views setObject:state forKey:view];
    if(!TG56Display){TG56Display=[CADisplayLink displayLinkWithTarget:[TG56DisplayTarget class] selector:@selector(tick:)];TG56Display.frameInterval=1;[TG56Display addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];}
}
void TG56PresentPlayback(UIImageView *view,NSString *key,NSDictionary *animation,BOOL play){TG68Present(view,key,animation,play,NO,0);}
void TG68PresentReactionPlayback(UIImageView *view,NSString *key,NSDictionary *animation,BOOL oneShot){TG68Present(view,key,animation,YES,oneShot,0);}
void TG70PresentReactionAt(UIImageView *view,NSString *key,NSDictionary *animation,CFTimeInterval epoch){TG68Present(view,key,animation,YES,YES,epoch);}
void TG101PresentCenterReactionAt(UIImageView *view,NSString *key,NSDictionary *animation,CFTimeInterval epoch){
    UIImage *rest=TG101VisibleReactionImage(view.image,nil);
    rest=TG101VisibleReactionImage(animation[@"poster"],rest);
    if(!rest)for(UIImage *frame in animation[@"frames"]){rest=TG101VisibleReactionImage(frame,nil);if(rest)break;}
    TG70PresentReactionAt(view,key,animation,epoch);
    TG56PlaybackState *state=[TG56Views objectForKey:view];state.tg101RestPoster=rest;
    if(rest)view.image=TG101VisibleReactionImage(view.image,rest);
}
static dispatch_queue_t Network(NSUInteger index){
    static dispatch_queue_t q[TG42_WORKERS];static dispatch_once_t once;dispatch_once(&once,^{q[0]=dispatch_queue_create("tg.picker.gif.network.0",DISPATCH_QUEUE_SERIAL);q[1]=dispatch_queue_create("tg.picker.gif.network.1",DISPATCH_QUEUE_SERIAL);});return q[index];
}
BOOL TG42GIFHasWork(void){return pending.count>=TG42_WORKERS;}
NSString *TG42GIFFailure(NSString *key){return key?failureReasons[key]:nil;}
void TG42GIFRetryReference(NSString *key){if(key&&[failureReasons[key] isEqual:@"reference"]){[cooldown removeObjectForKey:key];[failureReasons removeObjectForKey:key];}}
static dispatch_queue_t Decoder(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("tg.picker.gif.decode",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_UTILITY,0));});return q;}
// Read local TGS data independently of a potentially blocked download lane.
static dispatch_queue_t TG60TGSLocal(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("tg.tgs60.local",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_USER_INITIATED,0));});return q;}
static dispatch_queue_t TG55TGSDecoder(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("tg.sticker.tgs.decode",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_USER_INITIATED,0));});return q;}
@interface TG41Chunk:NSObject
@property(nonatomic,strong) NSData *data;
@end
@implementation TG41Chunk
@end
static bool DecodeChunk(const uint8_t *p,size_t n,void *ctx){const uint8_t *bytes;size_t count;if(!tg_photo_reply(p,n,&bytes,&count))return false;((__bridge TG41Chunk *)ctx).data=[NSData dataWithBytes:bytes length:count];return true;}
// Each worker owns its dedicated media lane. Shared fallback handles exactly
// one chunk and returns the secondary lease before the next worker can use it.
@interface TG42Lane:NSObject { @public TGRPCClient client; }
@property(nonatomic,copy) NSString *slot;
@property(nonatomic) uint32_t dc;
@property(nonatomic) NSUInteger generation;
@end
@implementation TG42Lane
@end
static TG42Lane *Lane(NSUInteger index){
    static NSArray *lanes;static dispatch_once_t once;dispatch_once(&once,^{lanes=@[[TG42Lane new],[TG42Lane new]];});return lanes[index];
}
static void CloseLane(TG42Lane *lane){
    if(lane->client.session){int fd=lane->client.fd;tg_rpc_clear(&lane->client);if(fd>=0)close(fd);}
    memset(&lane->client,0,sizeof(lane->client));lane->client.fd=-1;lane.dc=0;lane.slot=nil;lane.generation++;
}
static BOOL OpenLane(TG42Lane *lane,uint32_t dc,NSString *slot){
    if(lane->client.session&&lane->client.usable&&lane.dc==dc&&[lane.slot isEqual:slot]&&lane->client.session->received_count<1300)return YES;
    CloseLane(lane);
    BOOL ok=dc==tg_auth_home_dc()?TGMediaDCOpenHomeDocument(&lane->client):TGMediaDCOpenParallel(dc,&lane->client);
    if(ok){lane.slot=[slot copy];lane.dc=dc;}return ok;
}
static void ParkLane(TG42Lane *lane,NSUInteger worker){
    NSUInteger g=++lane.generation;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,12ll*NSEC_PER_SEC),Network(worker),^{if(g==lane.generation)CloseLane(lane);});
}
static NSString *RPCFailure(TGRPCClient *client){
    if(strstr(client->last_error,"FILE_REFERENCE_"))return @"reference";
    if(strstr(client->last_error,"FLOOD_"))return @"flood";
    if(strstr(client->last_error,"AUTH_KEY_")||strstr(client->last_error,"SESSION_"))return @"auth";
    return @"network";
}
static BOOL SharedChunk(uint32_t dc,const void *body,size_t n,TG41Chunk *reply,NSString *slot,uint32_t *migration,NSString **reason){
    __block BOOL ok=NO;__block uint32_t moved=0;__block NSString *failure=@"network";
    TG53BackgroundSync(^{
        if(!Valid(slot))return;
        TGAuthKey auth={0};int64_t offset=0;TGRPCClient c={0};c.fd=-1;int fd=-1;
        if(dc!=tg_auth_home_dc()){
            if(TGMediaDCOpenDocument(dc,&c)){
                if(Valid(slot)){ok=TG53ReadMediaRPC(&c,body,n,DecodeChunk,(__bridge void *)reply);if(!ok){failure=RPCFailure(&c);tg_dc_parse_file_migrate(c.last_error,&moved);}}
                if(c.usable&&Valid(slot))TGMediaDCParkDocument(&c);else TGMediaDCClose(&c,NO);
            }
        }else if(tg_auth_store_load(&auth,&offset)==TG_STORE_OK){
            fd=TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);
            if(fd>=0&&TGSharedStart(fd)&&TGSharedInit(&c,fd,&auth,offset)&&Valid(slot)){
                ok=TG53ReadMediaRPC(&c,body,n,DecodeChunk,(__bridge void *)reply);if(!ok){failure=RPCFailure(&c);tg_dc_parse_file_migrate(c.last_error,&moved);}
            }
            if(fd>=0){if(c.usable&&Valid(slot))tg_rpc_persist(&c);TGSharedClear(&c);close(fd);}
        }
        tg_auth_clear(&auth);
    });*migration=moved;if(!ok)*reason=failure;return ok;
}
static NSString *TG67RawAnimationKey(NSString *key){
    if(TG64PosterKey(key))key=[key stringByReplacingOccurrencesOfString:@"-p64." withString:@"."];
    if([key hasSuffix:@"-r68.webm"])key=[[key substringToIndex:key.length-9] stringByAppendingString:@".webm"];
    if([key hasSuffix:@".tgs"]){
        NSRange tier=[key rangeOfString:@"-q61-" options:NSBackwardsSearch];
        if(tier.location!=NSNotFound)return [[key substringToIndex:tier.location] stringByAppendingString:@".tgs"];
    }
    return key;
}
static NSString *TG67CachePath(NSString *slot,NSString *rawKey){
    NSString *root=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];
    return [[[[root stringByAppendingPathComponent:@"TelegramLegacy/Picker"] stringByAppendingPathComponent:slot] stringByAppendingPathComponent:@"GIF"] stringByAppendingPathComponent:rawKey];
}
static NSString *CacheFile(NSString *slot,NSString *key){return TG67CachePath(slot,TG67RawAnimationKey(key));}
// Versioned, account-scoped, bounded decoded-frame cache. No JSON or network
// data is trusted as raster metadata. Only complete, validated loops are stored.
#define TG58_DISK_LIMIT (48u*1024u*1024u)
#define TG58_FRAME_LIMIT (TG61_LOOP_BYTES+40u)
typedef struct {uint32_t magic,w,h,count,poster,reserved;double duration;} TG58RasterHeader;
static NSString *TG58RasterPath(NSString *key){
    NSString *root=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];
    return [[root stringByAppendingPathComponent:@"TelegramLegacy/TGS58"] stringByAppendingPathComponent:[key stringByAppendingString:@".rgba"]];
}
static BOOL TG58TrimRaster(NSString *dir,NSUInteger need,NSString *keep){
    NSFileManager *fm=[NSFileManager defaultManager];NSMutableArray *files=[NSMutableArray new];uint64_t total=need;
    for(NSString *name in [fm contentsOfDirectoryAtPath:dir error:nil]){
        if(![name hasSuffix:@".rgba"])continue;NSString *p=[dir stringByAppendingPathComponent:name];if([p isEqual:keep])continue;
        NSDictionary *a=[fm attributesOfItemAtPath:p error:nil];if(![a[NSFileType] isEqual:NSFileTypeRegular])continue;
        total+=[a fileSize];[files addObject:@{@"p":p,@"n":@([a fileSize]),@"d":a[NSFileModificationDate]?:[NSDate distantPast]}];
    }
    uint64_t limit=MIN((uint64_t)TG58_DISK_LIMIT,TG83CacheLimit(TG83DiskRaster));
    if(total<=limit)return YES;
    [files sortUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"d" ascending:YES]]];
    for(NSDictionary *f in files){if(total<=limit)break;if([fm removeItemAtPath:f[@"p"] error:nil])total-=[f[@"n"] unsignedLongLongValue];}
    return total<=limit;
}
static BOOL TG66RasterDimensions(unsigned w,unsigned h,unsigned count,NSString *key){
    if(TG64PosterKey(key))return count==1&&w&&h&&w<=64&&h<=64&&(w==64||h==64);
    return TG61RasterDimensions(w,h,count,TG61KeyPixels(key));
}
static NSDictionary *TG58ReadRaster(NSString *key){
    CFTimeInterval begin=CACurrentMediaTime();NSString *path=TG58RasterPath(key);NSFileManager *fm=[NSFileManager defaultManager];
    NSDictionary *attributes=[fm attributesOfItemAtPath:path error:nil];uint64_t length=[attributes fileSize];
    if(![attributes[NSFileType] isEqual:NSFileTypeRegular]||length<sizeof(TG58RasterHeader)||length>TG58_FRAME_LIMIT)return nil;
    NSData *data=[NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:nil];if(data.length!=length)return nil;
    TG58RasterHeader h;memcpy(&h,data.bytes,sizeof(h));
    if(h.magic!=0x54475362||!TG66RasterDimensions(h.w,h.h,h.count,key)||h.poster>=h.count||!TG60RasterFormatValid(h.reserved)||!isfinite(h.duration)||h.duration<=0||h.duration>3.1||h.count/h.duration>60.6)return nil;
    if(h.reserved&&[[NSUserDefaults standardUserDefaults] boolForKey:@"TG59.DisableRLottie"])return nil;
    NSUInteger bytes=h.w*h.h*4;if(data.length!=sizeof(h)+bytes*h.count)return nil;
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();if(!cs)return nil;
    CGBitmapInfo layout=h.reserved==TG60RasterNativeBGRA?(kCGBitmapByteOrder32Little|kCGImageAlphaPremultipliedFirst):(kCGBitmapByteOrder32Big|kCGImageAlphaPremultipliedLast);
    NSMutableArray *frames=[NSMutableArray new];
    for(NSUInteger i=0;i<h.count;i++){@autoreleasepool{
        NSData *pixels=[data subdataWithRange:NSMakeRange(sizeof(h)+i*bytes,bytes)];
        CGDataProviderRef provider=CGDataProviderCreateWithCFData((__bridge CFDataRef)pixels);
        CGImageRef cg=provider?CGImageCreate(h.w,h.h,8,32,h.w*4,cs,layout,provider,NULL,true,kCGRenderingIntentDefault):NULL;
        if(provider)CGDataProviderRelease(provider);if(!cg)break;
        UIImage *im=[UIImage imageWithCGImage:cg];CGImageRelease(cg);if(!im)break;[frames addObject:im];
    }}
    CGColorSpaceRelease(cs);if(frames.count!=h.count)return nil;
    TG83Touch(path);
    TGPerfMetric(@"tgs58_disk_hit_ms",(CACurrentMediaTime()-begin)*1000);TGPerfMetric(h.reserved?@"tgs59_disk_rlottie":@"tgs59_disk_coregraphics",1);
    return @{@"frames":frames,@"poster":frames[h.poster],@"duration":@(h.duration),@"cost":@(bytes*h.count),@"native":@NO,@"tg55Stage":@3,@"tg56Total":@(h.count),@"tg56FPS":@(h.count/h.duration),@"tg59Engine":@(h.reserved!=TG60RasterLegacyRGBA)};
}
static void TG58WriteRaster(NSString *key,NSDictionary *animation){
    NSArray *frames=animation[@"frames"];NSUInteger count=frames.count;
    if((TG64PosterKey(key)?count!=1:(count<2||count>186||count!=[animation[@"tg56Total"] unsignedIntegerValue]))||[animation[@"tg55Stage"] intValue]!=3)return;
    NSUInteger poster=[frames indexOfObjectIdenticalTo:animation[@"poster"]];if(poster==NSNotFound)return;
    CGImageRef first=[(UIImage *)frames.firstObject CGImage];if(!first)return;
    size_t w=CGImageGetWidth(first),h=CGImageGetHeight(first);double duration=[animation[@"duration"] doubleValue];
    if(!TG66RasterDimensions((unsigned)w,(unsigned)h,(unsigned)count,key)||!isfinite(duration)||duration<=0||duration>3.1||count/duration>60.6)return;
    CGBitmapInfo layout=CGImageGetBitmapInfo(first)&(kCGBitmapByteOrderMask|kCGBitmapAlphaInfoMask);
    BOOL native=[animation[@"tg59Engine"] boolValue];uint32_t format=native?TG60RasterNativeRGBA:TG60RasterLegacyRGBA;
    if(layout==(kCGBitmapByteOrder32Little|kCGImageAlphaPremultipliedFirst)&&native)format=TG60RasterNativeBGRA;
    else if(layout!=(kCGBitmapByteOrder32Big|kCGImageAlphaPremultipliedLast))return;
    // Only one pending cache writer; never queue many full raster loops in RAM.
    static NSObject *lock;static dispatch_queue_t queue;static dispatch_once_t once;static BOOL busy;
    dispatch_once(&once,^{lock=[NSObject new];queue=dispatch_queue_create("tg.tgs58.disk",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_UTILITY,0));});
    @synchronized(lock){if(busy)return;busy=YES;}
    dispatch_async(queue,^{@autoreleasepool{@try{
        TG58RasterHeader header={0x54475362,(uint32_t)w,(uint32_t)h,(uint32_t)count,(uint32_t)poster,format,duration};
        NSMutableData *data=[NSMutableData dataWithCapacity:sizeof(header)+w*h*4*count];[data appendBytes:&header length:sizeof(header)];
        for(UIImage *im in frames){@autoreleasepool{
            CGImageRef cg=im.CGImage;
            if(!cg||CGImageGetWidth(cg)!=w||CGImageGetHeight(cg)!=h||CGImageGetBitsPerComponent(cg)!=8||CGImageGetBitsPerPixel(cg)!=32||CGImageGetBytesPerRow(cg)!=w*4||(CGImageGetBitmapInfo(cg)&(kCGBitmapByteOrderMask|kCGBitmapAlphaInfoMask))!=layout)return;
            CGDataProviderRef provider=CGImageGetDataProvider(cg);CFDataRef pixels=provider?CGDataProviderCopyData(provider):NULL;
            if(!pixels)return;BOOL good=CFDataGetLength(pixels)==w*h*4;if(good)[data appendBytes:CFDataGetBytePtr(pixels) length:w*h*4];CFRelease(pixels);if(!good)return;
        }}
        NSString *path=TG58RasterPath(key),*dir=path.stringByDeletingLastPathComponent;NSFileManager *fm=[NSFileManager defaultManager];
        if(![fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil])return;
        if(!TG58TrimRaster(dir,data.length,path))return;
        if([data writeToFile:path options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:nil])TGPerfMetric(@"tgs58_disk_write_bytes",data.length);
    }@catch(NSException *e){(void)e;}@finally{@synchronized(lock){busy=NO;}}}});
}
static NSObject *CacheLock(void){static NSObject *lock;static dispatch_once_t once;dispatch_once(&once,^{lock=[NSObject new];});return lock;}
static NSMutableDictionary *reservations;
static BOOL Reserve(NSString *path,uint64_t expected){
    @synchronized(CacheLock()){
        if(!reservations)reservations=[NSMutableDictionary new];
        if(reservations[path])return NO; // exclusive raw-file reservation
        NSFileManager *fm=[NSFileManager defaultManager];NSString *dir=path.stringByDeletingLastPathComponent;
        if(![fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil])return NO;
        NSString *part=[path stringByAppendingString:@".part"];
        NSMutableArray *files=[NSMutableArray new];uint64_t total=expected;NSUInteger count=1;
        for(NSString *active in reservations)if([active.stringByDeletingLastPathComponent isEqual:dir]){total+=[reservations[active] unsignedLongLongValue];count++;}
        for(NSString *name in [fm contentsOfDirectoryAtPath:dir error:nil]){
            NSString *p=[dir stringByAppendingPathComponent:name];if([p isEqual:path]||[p isEqual:part]||reservations[p]||([p hasSuffix:@".part"]&&reservations[[p substringToIndex:p.length-5]]))continue;
            NSDictionary *a=[fm attributesOfItemAtPath:p error:nil];if(![a[NSFileType] isEqual:NSFileTypeRegular])continue;
            total+=[a fileSize];count++;[files addObject:@{@"path":p,@"size":@([a fileSize]),@"date":a[NSFileModificationDate]?:[NSDate distantPast]}];
        }
        uint64_t limit=MIN((uint64_t)TG41_DISK_MAX,TG83CacheLimit(TG83DiskAnimation));
        if(total>limit||count>256)[files sortUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"date" ascending:YES]]];
        for(NSDictionary *f in files){if(total<=limit&&count<=256)break;if([fm removeItemAtPath:f[@"path"] error:nil]){total-=[f[@"size"] unsignedLongLongValue];count--;}}
        if(total>limit||count>256)return NO;
        reservations[path]=@(expected);return YES;
    }
}
static void Unreserve(NSString *path){@synchronized(CacheLock()){[reservations removeObjectForKey:path];}}
static BOOL WriteAll(int fd,NSData *data){const uint8_t *p=data.bytes;size_t n=data.length;while(n){ssize_t k=write(fd,p,n);if(k<0&&errno==EINTR)continue;if(k<=0)return NO;p+=k;n-=(size_t)k;}return YES;}
static BOOL Download(NSDictionary *doc,NSString *slot,NSString *key,NSString *path,TG42Lane *lane,NSString **reason){
    uint64_t expected=[doc[@"size"] unsignedLongLongValue];if(!TG41SizeOK(expected))return NO;
    NSString *part=[path stringByAppendingString:@".part"];int fd=open(part.fileSystemRepresentation,O_CREAT|O_RDWR|O_NOFOLLOW,0600);
    if(fd<0){*reason=@"disk";return NO;}
    [[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions:@0600,NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication} ofItemAtPath:part error:nil];
    struct stat st;BOOL ok=NO;
    if(fstat(fd,&st)!=0||!S_ISREG(st.st_mode)){close(fd);*reason=@"disk";return NO;}
    uint64_t offset=TG42ResumeOffset(st.st_size<0?0:(uint64_t)st.st_size,expected);
    if(ftruncate(fd,(off_t)offset)!=0||lseek(fd,(off_t)offset,SEEK_SET)<0){close(fd);*reason=@"disk";return NO;}
    uint32_t dc=[doc[@"dc_id"] unsignedIntValue];NSData *ref=doc[@"file_reference"];BOOL migrated=NO,fallback=NO;unsigned retry=0;
    while(offset<expected){
        if(!Wanted(key)||!Valid(slot)){*reason=@"cancelled";break;}
        BOOL opened=!fallback&&OpenLane(lane,dc,slot);if(!opened)fallback=YES;
        if(!Valid(slot)||!Wanted(key)){*reason=@"cancelled";break;}
        uint8_t body[8192];size_t n=0;
        if(!tg_sticker_request(body,sizeof(body),&n,[doc[@"id"] unsignedLongLongValue],[doc[@"access_hash"] unsignedLongLongValue],ref.bytes,ref.length,offset)||n>sizeof(body)-4){*reason=@"metadata";break;}
        memmove(body+4,body,n);body[0]=0xb7;body[1]=0x59;body[2]=0x94;body[3]=0xbf;n+=4;
        TG41Chunk *reply=[TG41Chunk new];uint32_t next=0;BOOL received=opened?tg_rpc_call_media(&lane->client,body,n,DecodeChunk,(__bridge void *)reply):SharedChunk(dc,body,n,reply,slot,&next,reason);
        if(!received){
            if(opened){*reason=RPCFailure(&lane->client);tg_dc_parse_file_migrate(lane->client.last_error,&next);}
            BOOL move=!migrated&&next&&next<=TG_DC_MAX_ID&&next!=dc;CloseLane(lane);
            if(move){dc=next;migrated=YES;fallback=NO;continue;}
            if([*reason isEqual:@"network"]&&retry++<1){fallback=YES;continue;}break;
        }
        if(!TG42ChunkOK(offset,expected,reply.data.length)){*reason=@"incomplete";CloseLane(lane);break;}
        if(!Valid(slot)||!Wanted(key)){*reason=@"cancelled";break;}
        if(!WriteAll(fd,reply.data)){ftruncate(fd,(off_t)offset);*reason=@"disk";break;}offset+=reply.data.length;retry=0;
    }
    if(offset==expected&&Valid(slot)&&Wanted(key)){
        int closed=close(fd);fd=-1;if(closed==0&&Valid(slot))ok=rename(part.fileSystemRepresentation,path.fileSystemRepresentation)==0;
        if(!ok)*reason=@"disk";
        if(ok)[[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions:@0600,NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication} ofItemAtPath:path error:nil];
    }
    if(fd>=0)close(fd);
    // A cancelled transfer stays resumable; old account data must not be recreated.
    if(!Valid(slot))[[NSFileManager defaultManager] removeItemAtPath:part error:nil];
    return ok;
}
static UIImage *Downsample(CVPixelBufferRef buffer,NSUInteger *cost){
    if(!buffer||CVPixelBufferLockBaseAddress(buffer,kCVPixelBufferLock_ReadOnly)!=kCVReturnSuccess)return nil;
    size_t w=CVPixelBufferGetWidth(buffer),h=CVPixelBufferGetHeight(buffer),stride=CVPixelBufferGetBytesPerRow(buffer);UIImage *out=nil;
    if(w&&h&&w<=4096&&h<=4096&&CVPixelBufferGetBaseAddress(buffer)){
        CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();CGContextRef in=cs?CGBitmapContextCreate(CVPixelBufferGetBaseAddress(buffer),w,h,8,stride,cs,kCGBitmapByteOrder32Little|kCGImageAlphaNoneSkipFirst):NULL;
        double scale=MIN(1.0,(double)TG41_MAX_PIXEL/MAX(w,h));size_t tw=MAX(1,(size_t)(w*scale)),th=MAX(1,(size_t)(h*scale));
        CGContextRef small=cs?CGBitmapContextCreate(NULL,tw,th,8,tw*4,cs,kCGBitmapByteOrder32Big|kCGImageAlphaPremultipliedLast):NULL;
        CGImageRef src=in?CGBitmapContextCreateImage(in):NULL;if(src&&small){CGContextSetInterpolationQuality(small,kCGInterpolationMedium);CGContextDrawImage(small,CGRectMake(0,0,tw,th),src);CGImageRef cg=CGBitmapContextCreateImage(small);if(cg){out=[UIImage imageWithCGImage:cg];*cost+=CGImageGetBytesPerRow(cg)*CGImageGetHeight(cg);CGImageRelease(cg);}}
        if(src)CGImageRelease(src);if(in)CGContextRelease(in);if(small)CGContextRelease(small);if(cs)CGColorSpaceRelease(cs);
    }CVPixelBufferUnlockBaseAddress(buffer,kCVPixelBufferLock_ReadOnly);return out;
}
static void SequentialFrames(AVURLAsset *asset,double duration,NSUInteger count,NSString *key,NSMutableArray *frames,NSUInteger *cost){
    AVAssetTrack *track=[[asset tracksWithMediaType:AVMediaTypeVideo] firstObject];if(!track)return;
    // Non-identity transforms retain the generator's rotation-aware path.
    if(!CGAffineTransformIsIdentity(track.preferredTransform))return;
    if(fabs(track.naturalSize.width)>4096||fabs(track.naturalSize.height)>4096)return;
    AVAssetReader *reader=[[AVAssetReader alloc]initWithAsset:asset error:nil];if(!reader)return;
    AVAssetReaderTrackOutput *output=[[AVAssetReaderTrackOutput alloc]initWithTrack:track outputSettings:@{(__bridge NSString *)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA)}];
    output.alwaysCopiesSampleData=NO;if(![reader canAddOutput:output])return;[reader addOutput:output];reader.timeRange=CMTimeRangeMake(kCMTimeZero,CMTimeMakeWithSeconds(duration,600));
    if(![reader startReading])return;
    unsigned next=0;unsigned read=0;double first=NAN;
    while(next<count&&read++<420&&Wanted(key)){
        @autoreleasepool{
            CMSampleBufferRef sample=[output copyNextSampleBuffer];if(!sample)break;
            double pts=CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample));if(!isfinite(first))first=pts;
            if(isfinite(pts)&&pts-first+.04>=(duration*next/count)){
                UIImage *im=Downsample(CMSampleBufferGetImageBuffer(sample),cost);if(im){[frames addObject:im];next++;}
            }CFRelease(sample);
        }
    }[reader cancelReading];
}
// Bounded software fallback for older AVFoundation decoders. No new dylib.
typedef struct { __unsafe_unretained NSString *key; CFTimeInterval deadline; } TG43DecodeGuard;
static int TG43Interrupt(void *opaque){TG43DecodeGuard *g=opaque;return !Wanted(g->key)||CACurrentMediaTime()>g->deadline;}
static uint8_t TG43Clamp(int n){return (uint8_t)MAX(0,MIN(255,n));}
static UIImage *TG68Frame(AVFrame *f,AVFrame *alpha,NSUInteger *cost,unsigned pixels){
    int w=f->width,h=f->height;if(w<=0||h<=0||w>2048||h>2048||!f->data[0])return nil;
    BOOL rgb=f->format==AV_PIX_FMT_RGB24||f->format==AV_PIX_FMT_BGRA||f->format==AV_PIX_FMT_RGBA;
    BOOL nv=f->format==AV_PIX_FMT_NV12;
    BOOL yuv=f->format==AV_PIX_FMT_YUVA420P||f->format==AV_PIX_FMT_YUV420P||f->format==AV_PIX_FMT_YUVJ420P||f->format==AV_PIX_FMT_YUV422P||f->format==AV_PIX_FMT_YUV444P;
    if(!rgb&&!nv&&!yuv)return nil;if(!rgb&&(!f->data[1]||(!nv&&!f->data[2])))return nil;
    int sx=f->format==AV_PIX_FMT_YUV444P?0:1,sy=(f->format==AV_PIX_FMT_YUV422P||f->format==AV_PIX_FMT_YUV444P)?0:1;
    double scale=MIN(1.0,(double)(pixels?pixels:(alpha?112:TG41_MAX_PIXEL))/MAX(w,h));int tw=MAX(1,(int)(w*scale)),th=MAX(1,(int)(h*scale));
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();if(!cs)return nil;
    CGContextRef ctx=CGBitmapContextCreate(NULL,tw,th,8,tw*4,cs,kCGBitmapByteOrder32Big|kCGImageAlphaPremultipliedLast);CGColorSpaceRelease(cs);if(!ctx)return nil;
    uint8_t *dst=CGBitmapContextGetData(ctx);
    for(int y=0;y<th;y++)for(int x=0;x<tw;x++){
        int ix=x*w/tw,iy=y*h/th;uint8_t *o=dst+4*(y*tw+x);
        if(rgb){int stride=f->format==AV_PIX_FMT_RGB24?3:4;const uint8_t *p=f->data[0]+iy*f->linesize[0]+ix*stride;o[0]=p[f->format==AV_PIX_FMT_BGRA?2:0];o[1]=p[1];o[2]=p[f->format==AV_PIX_FMT_BGRA?0:2];}
        else{int yy=f->data[0][iy*f->linesize[0]+ix],u,v;if(nv){const uint8_t *p=f->data[1]+(iy/2)*f->linesize[1]+(ix/2)*2;u=p[0]-128;v=p[1]-128;}else{u=f->data[1][(iy>>sy)*f->linesize[1]+(ix>>sx)]-128;v=f->data[2][(iy>>sy)*f->linesize[2]+(ix>>sx)]-128;}
            int l=f->format==AV_PIX_FMT_YUVJ420P||f->color_range==AVCOL_RANGE_JPEG?yy*256:MAX(0,yy-16)*298;
            o[0]=TG43Clamp((l+409*v+128)>>8);o[1]=TG43Clamp((l-100*u-208*v+128)>>8);o[2]=TG43Clamp((l+516*u+128)>>8);}
        o[3]=alpha?alpha->data[0][iy*alpha->linesize[0]+ix]:(f->format==AV_PIX_FMT_YUVA420P&&f->data[3]?f->data[3][iy*f->linesize[3]+ix]:255);
        for(int k=0;k<3;k++)o[k]=(uint8_t)((o[k]*o[3]+127)/255);
    }
    CGImageRef cg=CGBitmapContextCreateImage(ctx);UIImage *im=cg?[UIImage imageWithCGImage:cg]:nil;if(cg){*cost+=CGImageGetBytesPerRow(cg)*CGImageGetHeight(cg);CGImageRelease(cg);}CGContextRelease(ctx);return im;
}
static UIImage *TG43Frame(AVFrame *f,AVFrame *alpha,NSUInteger *cost){return TG68Frame(f,alpha,cost,0);}
static double TG43Duration(double seconds){return isfinite(seconds)&&seconds>0?MIN(seconds,12.0):0;}
static unsigned TG43Count(double seconds){return seconds>0?(unsigned)MIN(32,MAX(2,ceil(seconds*8))):0;}
static void TG43SoftwareFrames(NSString *path,NSString *key,NSMutableArray *frames,NSUInteger *cost,double *duration){
    TG43DecodeGuard guard={key,CACurrentMediaTime()+6};AVFormatContext *fmt=avformat_alloc_context();AVCodecContext *codec=NULL,*alphaCodec=NULL;AVPacket *pkt=NULL;AVFrame *frame=NULL,*alphaFrame=NULL;BOOL webm=[key hasSuffix:@".webm"],expectsAlpha=NO,alphaOK=NO,bad=NO;
    if(!fmt)return;fmt->interrupt_callback=(AVIOInterruptCB){TG43Interrupt,&guard};fmt->probesize=1024*1024;fmt->max_analyze_duration=2*AV_TIME_BASE;
    if(avformat_open_input(&fmt,path.fileSystemRepresentation,NULL,NULL)<0||avformat_find_stream_info(fmt,NULL)<0)goto cleanup;
    int track=av_find_best_stream(fmt,AVMEDIA_TYPE_VIDEO,-1,-1,NULL,0);if(track<0)goto cleanup;
    AVStream *st=fmt->streams[track];if(st->codecpar->width>2048||st->codecpar->height>2048)goto cleanup;
    if(webm&&(st->codecpar->width>512||st->codecpar->height>512||(st->codecpar->codec_id!=AV_CODEC_ID_VP9&&st->codecpar->codec_id!=AV_CODEC_ID_VP8)))goto cleanup;
    AVDictionaryEntry *alphaTag=av_dict_get(st->metadata,"alpha_mode",NULL,0);expectsAlpha=webm&&alphaTag&&strcmp(alphaTag->value,"1")==0;
    const AVCodec *decoder=avcodec_find_decoder(st->codecpar->codec_id);if(!decoder){TGPerfMetric(@"gif_ffmpeg_decoder_unavailable",1);goto cleanup;}
    codec=avcodec_alloc_context3(decoder);if(!codec||avcodec_parameters_to_context(codec,st->codecpar)<0)goto cleanup;
    codec->thread_count=1;codec->max_pixels=2048*2048;if(webm)codec->max_pixels=512*512;if(avcodec_open2(codec,decoder,NULL)<0)goto cleanup;
    pkt=av_packet_alloc();frame=av_frame_alloc();if(!pkt||!frame)goto cleanup;
    double d=TG43Duration(st->duration!=AV_NOPTS_VALUE?st->duration*av_q2d(st->time_base):(double)fmt->duration/AV_TIME_BASE);BOOL unknownDuration=d<=0;if(!d)d=*duration>0?*duration:(webm?3:2);if(webm)d=MIN(3.1,d);
    unsigned count=TG43Count(d),packets=0,decoded=0;double first=NAN,last=0;BOOL eof=NO;
    while(frames.count<count&&packets++<600&&!TG43Interrupt(&guard)){
        int result=av_read_frame(fmt,pkt);if(result<0){if(eof)break;eof=YES;avcodec_send_packet(codec,NULL);}else{if(pkt->stream_index!=track){av_packet_unref(pkt);continue;}alphaOK=NO;
            if(webm){int sideSize=0;uint8_t *side=av_packet_get_side_data(pkt,AV_PKT_DATA_MATROSKA_BLOCKADDITIONAL,&sideSize);
                if(side&&sideSize>8&&!memcmp(side,"\0\0\0\0\0\0\0\1",8)){
                    expectsAlpha=YES;if(!alphaCodec){alphaCodec=avcodec_alloc_context3(decoder);alphaFrame=av_frame_alloc();if(!alphaCodec||!alphaFrame){bad=YES;break;}alphaCodec->thread_count=1;alphaCodec->max_pixels=512*512;if(avcodec_open2(alphaCodec,decoder,NULL)<0){bad=YES;break;}}
                    av_frame_unref(alphaFrame);AVPacket *ap=av_packet_alloc();if(!ap||av_new_packet(ap,sideSize-8)<0){av_packet_free(&ap);bad=YES;break;}memcpy(ap->data,side+8,sideSize-8);ap->pts=pkt->pts;ap->dts=pkt->dts;
                    alphaOK=avcodec_send_packet(alphaCodec,ap)==0&&avcodec_receive_frame(alphaCodec,alphaFrame)==0;av_packet_free(&ap);
                }
            }avcodec_send_packet(codec,pkt);av_packet_unref(pkt);}
        while(frames.count<count&&!TG43Interrupt(&guard)&&avcodec_receive_frame(codec,frame)==0){
            double pts=frame->best_effort_timestamp==AV_NOPTS_VALUE?decoded/25.0:frame->best_effort_timestamp*av_q2d(st->time_base);decoded++;if(!isfinite(first))first=pts;last=MAX(last,pts-first);
            if(pts-first+.04>=d*frames.count/count){AVFrame *a=NULL;if(webm&&expectsAlpha&&frame->format!=AV_PIX_FMT_YUVA420P){if(!alphaOK||!alphaFrame->data[0]||alphaFrame->width!=frame->width||alphaFrame->height!=frame->height||(alphaFrame->pts!=AV_NOPTS_VALUE&&frame->pts!=AV_NOPTS_VALUE&&alphaFrame->pts!=frame->pts)){bad=YES;break;}a=alphaFrame;}UIImage *im=TG43Frame(frame,a,cost);if(im)[frames addObject:im];}av_frame_unref(frame);
        }if(eof||bad)break;
    }
    if(bad){[frames removeAllObjects];*cost=0;}if(frames.count>=2)*duration=(webm&&unknownDuration&&last>0)?MIN(3.1,MAX(.1,last+.04)):d;
cleanup:
    av_frame_free(&alphaFrame);avcodec_free_context(&alphaCodec);av_frame_free(&frame);av_packet_free(&pkt);avcodec_free_context(&codec);avformat_close_input(&fmt);
}
// WebM runs independently of the proven GIF/MP4 decoder. Hold a bounded queue
// of color and BlockAdditional alpha outputs; FFmpeg may emit on later packets.
typedef struct { AVFrame *items[TG51_PAIR_CAP];unsigned n; } TG51FrameQueue;
static void TG51Pop(TG51FrameQueue *q){if(!q->n)return;av_frame_free(&q->items[0]);memmove(q->items,q->items+1,(--q->n)*sizeof(q->items[0]));}
static void TG51Clear(TG51FrameQueue *q){while(q->n)TG51Pop(q);}
static int64_t TG51PTS(AVFrame *f){return f->best_effort_timestamp!=AV_NOPTS_VALUE?f->best_effort_timestamp:f->pts;}
static BOOL TG51Drain(AVCodecContext *codec,TG51FrameQueue *q,AVFrame *scratch){
    int status;while((status=avcodec_receive_frame(codec,scratch))==0){
        if(q->n==TG51_PAIR_CAP)TG51Pop(q);
        AVFrame *copy=av_frame_clone(scratch);av_frame_unref(scratch);if(!copy)return NO;q->items[q->n++]=copy;
    }
    return status==AVERROR(EAGAIN)||status==AVERROR_EOF;
}
static BOOL TG51Feed(AVCodecContext *codec,AVPacket *p,TG51FrameQueue *q,AVFrame *scratch){
    int status=avcodec_send_packet(codec,p);
    if(status==AVERROR(EAGAIN)){if(!TG51Drain(codec,q,scratch))return NO;status=avcodec_send_packet(codec,p);}
    return (status==0||status==AVERROR_EOF)&&TG51Drain(codec,q,scratch);
}
static void TG51TakeWebM(TG51FrameQueue *color,TG51FrameQueue *alpha,BOOL expectsAlpha,AVRational timebase,double duration,unsigned maxFrames,NSMutableArray *frames,NSUInteger *cost,double *first,double *last,unsigned *decoded,unsigned pixels){
    while(color->n&&frames.count<maxFrames){
        AVFrame *f=color->items[0],*a=NULL;BOOL paired=NO;
        if(expectsAlpha&&f->format!=AV_PIX_FMT_YUVA420P){
            if(!alpha->n)return;
            int relation=TG51PairOrder(TG51PTS(f),TG51PTS(alpha->items[0]),AV_NOPTS_VALUE);
            if(relation<0){TG51Pop(color);continue;}
            if(relation>0){TG51Pop(alpha);continue;}
            a=alpha->items[0];paired=YES;
            if(!a->data[0]||a->width!=f->width||a->height!=f->height){TG51Pop(color);TG51Pop(alpha);continue;}
        }
        int64_t stamp=TG51PTS(f);double pts=stamp==AV_NOPTS_VALUE?*decoded/30.0:stamp*av_q2d(timebase);(*decoded)++;
        if(!isfinite(*first))*first=pts;*last=MAX(*last,pts-*first);
        if(pts-*first+.015>=duration*frames.count/maxFrames){UIImage *im=TG68Frame(f,a,cost,pixels);if(im)[frames addObject:im];}
        TG51Pop(color);if(paired)TG51Pop(alpha);
    }
}
static NSDictionary *TG51WebMFrames(NSString *path,NSString *key){
    TG43DecodeGuard guard={key,CACurrentMediaTime()+8};
    AVFormatContext *fmt=avformat_alloc_context();AVCodecContext *codec=NULL,*alphaCodec=NULL;AVPacket *pkt=NULL,*ap=NULL;AVFrame *scratch=NULL;
    TG51FrameQueue color={0},alpha={0};NSMutableArray *frames=[NSMutableArray new];NSUInteger cost=0;
    double duration=3,first=NAN,last=0;unsigned decoded=0;BOOL expectsAlpha=NO;NSString *failure=@"webm_open";
    if(!fmt)return nil;fmt->interrupt_callback=(AVIOInterruptCB){TG43Interrupt,&guard};fmt->probesize=1024*1024;fmt->max_analyze_duration=2*AV_TIME_BASE;
    if(avformat_open_input(&fmt,path.fileSystemRepresentation,NULL,NULL)<0||avformat_find_stream_info(fmt,NULL)<0)goto done;
    int track=av_find_best_stream(fmt,AVMEDIA_TYPE_VIDEO,-1,-1,NULL,0);if(track<0)goto done;
    AVStream *st=fmt->streams[track];if(st->codecpar->width>512||st->codecpar->height>512||(st->codecpar->codec_id!=AV_CODEC_ID_VP9&&st->codecpar->codec_id!=AV_CODEC_ID_VP8))goto done;
    AVDictionaryEntry *tag=av_dict_get(st->metadata,"alpha_mode",NULL,0);expectsAlpha=tag&&strcmp(tag->value,"1")==0;
    const AVCodec *decoder=avcodec_find_decoder(st->codecpar->codec_id);
    failure=@"webm_decoder";if(!decoder){NSLog(@"[Sticker51] FFmpeg VP8/VP9 decoder unavailable");goto done;}
    codec=avcodec_alloc_context3(decoder);if(!codec||avcodec_parameters_to_context(codec,st->codecpar)<0)goto done;
    codec->thread_count=1;codec->max_pixels=512*512;if(avcodec_open2(codec,decoder,NULL)<0)goto done;
    pkt=av_packet_alloc();ap=av_packet_alloc();scratch=av_frame_alloc();if(!pkt||!ap||!scratch)goto done;
    double d=st->duration!=AV_NOPTS_VALUE?st->duration*av_q2d(st->time_base):(double)fmt->duration/AV_TIME_BASE;
    if(isfinite(d)&&d>0)duration=MIN(3.1,d);
    unsigned count=TG64PosterKey(key)?1:TG51StickerSampleCount(duration);unsigned pixels=(TG64PosterKey(key)||[key hasSuffix:@"-r68.webm"])?64:0;failure=@"webm_frames";
    for(unsigned packets=0;packets<360&&frames.count<count&&!TG43Interrupt(&guard);packets++){
        @autoreleasepool{
            if(av_read_frame(fmt,pkt)<0){TG51Feed(codec,NULL,&color,scratch);if(alphaCodec)TG51Feed(alphaCodec,NULL,&alpha,scratch);TG51TakeWebM(&color,&alpha,expectsAlpha,st->time_base,duration,count,frames,&cost,&first,&last,&decoded,pixels);break;}
            if(pkt->stream_index!=track){av_packet_unref(pkt);continue;}
            int sideSize=0;uint8_t *side=av_packet_get_side_data(pkt,AV_PKT_DATA_MATROSKA_BLOCKADDITIONAL,&sideSize);
            BOOL hasAlpha=side&&sideSize>8&&!memcmp(side,"\0\0\0\0\0\0\0\1",8);
            if(hasAlpha){
                if(!expectsAlpha){[frames removeAllObjects];cost=0;first=NAN;last=0;decoded=0;}
                expectsAlpha=YES;failure=@"webm_alpha";
                if(!alphaCodec){alphaCodec=avcodec_alloc_context3(decoder);if(!alphaCodec)break;alphaCodec->thread_count=1;alphaCodec->max_pixels=512*512;if(avcodec_open2(alphaCodec,decoder,NULL)<0)break;}
                if(av_new_packet(ap,sideSize-8)<0)break;memcpy(ap->data,side+8,sideSize-8);ap->pts=pkt->pts;ap->dts=pkt->dts;
                BOOL ok=TG51Feed(alphaCodec,ap,&alpha,scratch);av_packet_unref(ap);if(!ok)break;
            }
            BOOL ok=TG51Feed(codec,pkt,&color,scratch);av_packet_unref(pkt);if(!ok)break;
            TG51TakeWebM(&color,&alpha,expectsAlpha,st->time_base,duration,count,frames,&cost,&first,&last,&decoded,pixels);
        }
    }
done:
    TG51Clear(&color);TG51Clear(&alpha);av_frame_free(&scratch);av_packet_free(&pkt);av_packet_free(&ap);avcodec_free_context(&codec);avcodec_free_context(&alphaCodec);if(fmt)avformat_close_input(&fmt);
    if(!TG51KeepPoster(frames.count,Wanted(key))){TGPerfMetric(failure,1);NSLog(@"[Sticker51] WebM decode failed: %@",failure);return nil;}
    if(frames.count==1)TGPerfMetric(@"webm_poster_only",1);
    // Preserve complete, alpha-matched frames even if a subsequent packet failed.
    return @{@"frames":frames,@"duration":@(MAX(.1,MIN(duration,last+.083))),@"cost":@(cost),@"native":@NO};
}
static NSDictionary *BuildAnimation(NSString *path,BOOL gif,NSString *key){
    NSMutableArray *frames=[NSMutableArray new];double duration=0;NSUInteger cost=0;BOOL native=NO;
    if([key hasSuffix:@".tgs"])return TG45TGSFrames(path,^{return Wanted(key);});
    if([key hasSuffix:@".webm"])return TG51WebMFrames(path,key);
    int fd=open(path.fileSystemRepresentation,O_RDONLY);if(fd>=0){char signature[6];ssize_t n=read(fd,signature,sizeof(signature));close(fd);if(n==6)gif=!memcmp(signature,"GIF87a",6)||!memcmp(signature,"GIF89a",6);}
    if(gif){
        CGImageSourceRef src=CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path],NULL);if(src){
        size_t count=MIN(CGImageSourceGetCount(src),(size_t)40);unsigned samples=(unsigned)MIN(count,(size_t)TG41_MAX_FRAMES);
        duration=MIN(4.0,MAX(.25,count*.10));
        NSDictionary *opts=@{(__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,(__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@(TG41_MAX_PIXEL),(__bridge NSString *)kCGImageSourceShouldCache:@YES};
        if(count>1)for(unsigned i=0;i<samples&&Wanted(key);i++){
            CGImageRef cg=CGImageSourceCreateThumbnailAtIndex(src,(size_t)i*count/samples,(__bridge CFDictionaryRef)opts);if(cg){UIImage *im=[UIImage imageWithCGImage:cg];cost+=CGImageGetBytesPerRow(cg)*CGImageGetHeight(cg);[frames addObject:im];CGImageRelease(cg);}
        }CFRelease(src);}
    }else{
        AVURLAsset *asset=[AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path] options:@{AVURLAssetPreferPreciseDurationAndTimingKey:@NO}];
        duration=TG43Duration(CMTimeGetSeconds(asset.duration));unsigned count=TG43Count(duration);
        if(count)SequentialFrames(asset,duration,count,key,frames,&cost);
        if(frames.count<2&&Wanted(key)){[frames removeAllObjects];cost=0;AVAssetImageGenerator *gen=[[AVAssetImageGenerator alloc]initWithAsset:asset];gen.appliesPreferredTrackTransform=YES;gen.maximumSize=CGSizeMake(TG41_MAX_PIXEL,TG41_MAX_PIXEL);
        gen.requestedTimeToleranceBefore=CMTimeMake(1,5);gen.requestedTimeToleranceAfter=CMTimeMake(1,5);
        for(unsigned i=0;i<count&&Wanted(key);i++){@autoreleasepool{
            if(i>=3&&!frames.count)break;
            CGImageRef cg=[gen copyCGImageAtTime:CMTimeMakeWithSeconds((duration*i/count),600) actualTime:NULL error:nil];
            if(cg){UIImage *im=[UIImage imageWithCGImage:cg];cost+=CGImageGetBytesPerRow(cg)*CGImageGetHeight(cg);[frames addObject:im];CGImageRelease(cg);}
        }}}
    }
    native=!gif&&frames.count>=2;
    if(frames.count<2&&Wanted(key)){[frames removeAllObjects];cost=0;TG43SoftwareFrames(path,key,frames,&cost,&duration);if(frames.count>=2)TGPerfMetric(@"gif_ffmpeg_decode_ok",1);}
    return frames.count>=2&&Wanted(key)?@{@"frames":frames,@"duration":@(duration),@"cost":@(cost),@"native":@(native),@"path":path}:nil;
}
static void TG64GIFRequest(NSDictionary *doc,NSString *slot,NSUInteger pixels,BOOL poster,BOOL reaction,BOOL effect,void (^done)(NSDictionary *)){
    NSString *key=effect?TG71EffectKey(doc,slot):poster?TG64ReactionPosterKey(doc,slot):reaction?TG68ReactionAnimationKey(doc,slot):TG61GIFKey(doc,slot,pixels);if(!key||!Wanted(key))return;BOOL tgs=[key hasSuffix:@".tgs"];NSDictionary *existing=TG41GIFCached(key);
    if(existing&&(!tgs||([existing[@"tg55Stage"] intValue]>=3&&![existing[@"tg61Incomplete"] boolValue])))return;
    if(!pending){pending=[NSMutableSet new];cooldown=[NSMutableDictionary new];failureReasons=[NSMutableDictionary new];}
    if(pending.count>=TG41_MAX_PENDING||[pending containsObject:key]||[cooldown[key] timeIntervalSinceNow]>0)return;
    NSString *rawKey=TG67RawAnimationKey(key);for(NSString *active in pending)if([TG67RawAnimationKey(active) isEqual:rawKey])return;
    if(poster){NSUInteger n=0;for(NSString *active in pending)if(TG64PosterKey(active))n++;if(n>=2)return;}
    if(tgs&&TG61KeyPixels(key)>112){NSUInteger large=0;for(NSString *active in pending)if([active hasSuffix:@".tgs"]&&TG61KeyPixels(active)>112)large++;if(large>=2)return;}
    NSUInteger worker=TG42WorkerIndex(workerBacklog[0],workerBacklog[1]);workerBacklog[worker]++;
    [pending addObject:key];CFTimeInterval started=CACurrentMediaTime();
    void (^finish)(NSDictionary *,NSString *)=^(NSDictionary *animation,NSString *reason){dispatch_async(dispatch_get_main_queue(),^{
        [pending removeObject:key];if(workerBacklog[worker])workerBacklog[worker]--;BOOL valid=Valid(slot)&&Wanted(key);
        if(TG45AnimatedSticker(doc)&&valid)NSLog(@"[Sticker53] kind=%@ decoded=%d frames=%lu reason=%@",TG46StickerKind(doc),animation!=nil,(unsigned long)[animation[@"frames"] count],animation?@"none":reason?:@"decode");
        if(animation&&valid){if(tgs&&[animation[@"tg56Total"] unsignedIntegerValue]>1&&[TG41GIFCached(key)[@"tg55Stage"] intValue]<2)TGPerfMetric(@"tgs_request_play_ms",(CACurrentMediaTime()-started)*1000);if(TG45AnimatedSticker(doc))TGPerfMetric(@"animated_sticker_decode_ok",1);[TG55CacheForKey(key) setObject:animation forKey:key cost:[animation[@"cost"] unsignedIntegerValue]];if([animation[@"tg61Incomplete"] boolValue]){if(cooldown.count>=256){[cooldown removeAllObjects];[failureReasons removeAllObjects];}cooldown[key]=[NSDate dateWithTimeIntervalSinceNow:12];TGPerfMetric(@"tgs61_partial_retry",1);}else{[cooldown removeObjectForKey:key];[failureReasons removeObjectForKey:key];}TGPerfMetric(@"gif_preview_ms",(CACurrentMediaTime()-started)*1000);}
        else if(tgs&&[TG41GIFCached(key)[@"tg55Stage"] intValue]<3){[TG55CacheForKey(key) removeObjectForKey:key];}
        if(!animation&&valid&&![reason isEqual:@"cancelled"]){
            if(cooldown.count>=256){[cooldown removeAllObjects];[failureReasons removeAllObjects];}
            failureReasons[key]=reason?:@"decode";if(TG45AnimatedSticker(doc))TGPerfMetric([@"animated_sticker_failure_" stringByAppendingString:failureReasons[key]],1);cooldown[key]=[NSDate dateWithTimeIntervalSinceNow:[reason isEqual:@"flood"]?60:[reason isEqual:@"reference"]?60:[reason isEqual:@"decode"]?60:10];
            TGPerfMetric(@"gif_preview_failed",1);TGPerfMetric([@"gif_failure_" stringByAppendingString:failureReasons[key]],1);
        }
        if((tgs||TG45AnimatedSticker(doc))&&valid)[[NSNotificationCenter defaultCenter] postNotificationName:TG55AnimationReadyNotification object:nil];
        if(done)done(valid?animation:nil);
    });};
    void (^decode)(NSString *,BOOL)=^(NSString *file,BOOL release){
        CFTimeInterval queued=CACurrentMediaTime();
        if(tgs&&poster){
            TG84TGSPosterAsync(file,64,[doc[@"tg84Tone"] unsignedIntegerValue],TG84KeyTint(key),TG55TGSDecoder(),^BOOL{return Valid(slot)&&Wanted(key);},^(NSDictionary *animation){
                if(release)Unreserve(file);finish(animation,Wanted(key)?@"decode":@"cancelled");
                if(animation&&Valid(slot)&&Wanted(key))TG58WriteRaster(key,animation);
            });return;
        }
        if(tgs){
            __block CFTimeInterval begin=0;
            TG84TGSAsyncFrames(file,TG61KeyPixels(key),[existing[@"tg61Incomplete"] boolValue],effect?30:0,[doc[@"tg84Tone"] unsignedIntegerValue],TG84KeyTint(key),TG55TGSDecoder(),^BOOL{
                if(!begin){begin=CACurrentMediaTime();TGPerfMetric(@"tgs_render_queue_ms",(begin-queued)*1000);}
                return Valid(slot)&&Wanted(key);
            },^(NSDictionary *preview){
                CFTimeInterval published=CACurrentMediaTime();
                dispatch_async(dispatch_get_main_queue(),^{
                    if(!Valid(slot)||!Wanted(key)||![pending containsObject:key])return;
                    NSUInteger oldStage=[TG41GIFCached(key)[@"tg55Stage"] unsignedIntegerValue];
                    [TG55CacheForKey(key) setObject:preview forKey:key cost:[preview[@"cost"] unsignedIntegerValue]];
                    if(oldStage!=[preview[@"tg55Stage"] unsignedIntegerValue]){
                        TGPerfMetric(@"tgs60_preview_main_ms",(CACurrentMediaTime()-published)*1000);
                        if([preview[@"tg55Stage"] intValue]==1)TGPerfMetric(@"tgs_request_poster_ms",(CACurrentMediaTime()-started)*1000);
                        if([preview[@"tg55Stage"] intValue]==2)TGPerfMetric(@"tgs_request_play_ms",(CACurrentMediaTime()-started)*1000);
                        [[NSNotificationCenter defaultCenter] postNotificationName:TG55AnimationReadyNotification object:nil];
                        if(done)done(preview);
                    }
                });
            },^(NSDictionary *animation){
                if(begin)TGPerfMetric(@"gif_decode_ms",(CACurrentMediaTime()-begin)*1000);if(release)Unreserve(file);
                finish(animation,Wanted(key)?@"decode":@"cancelled");
                if(animation&&Valid(slot)&&Wanted(key))TG58WriteRaster(key,animation);
            });
        }else dispatch_async(Decoder(),^{@autoreleasepool{
            if(!Valid(slot)||!Wanted(key)){if(release)Unreserve(file);finish(nil,@"cancelled");return;}
            CFTimeInterval begin=CACurrentMediaTime();NSDictionary *animation=BuildAnimation(file,IsGIF(doc),key);
            TGPerfMetric(@"gif_decode_ms",(CACurrentMediaTime()-begin)*1000);if(release)Unreserve(file);
            finish(animation,Wanted(key)?@"decode":@"cancelled");
        }});
    };
    void (^download)(void)=^{
    dispatch_async(Network(worker),^{@autoreleasepool{
        if(!Valid(slot)||!Wanted(key)){finish(nil,@"cancelled");return;}
        TG42Lane *lane=Lane(worker);NSString *path=TGDocumentReadyPath(doc);NSFileManager *fm=[NSFileManager defaultManager];BOOL reserved=NO;
        if(!path){
            path=CacheFile(slot,key);if(!Reserve(path,[doc[@"size"] unsignedLongLongValue])){finish(nil,@"disk");return;}reserved=YES;
            if([[[fm attributesOfItemAtPath:path error:nil] objectForKey:NSFileSize] unsignedLongLongValue]!=[doc[@"size"] unsignedLongLongValue]){
                NSString *reason=@"network";CFTimeInterval start=CACurrentMediaTime();
                if(!Download(doc,slot,key,path,lane,&reason)){Unreserve(path);ParkLane(lane,worker);finish(nil,reason);return;}
                TGPerfMetric(@"gif_download_ms",(CACurrentMediaTime()-start)*1000);
            }else TG83Touch(path);
        }
        ParkLane(lane,worker);
        decode(path,reserved);
    }});
    };
    if(!tgs){download();return;}
    dispatch_async(TG60TGSLocal(),^{@autoreleasepool{
        if(!Valid(slot)||!Wanted(key)){finish(nil,@"cancelled");return;}
        double lookup=CACurrentMediaTime();
        NSDictionary *raster=TG58ReadRaster(key);if(raster){TGPerfMetric(@"tgs60_local_raster_ms",(CACurrentMediaTime()-lookup)*1000);finish(raster,nil);return;}
        NSString *path=TGDocumentReadyPath(doc);
        if(path){TGPerfMetric(@"tgs60_local_file_ms",(CACurrentMediaTime()-lookup)*1000);decode(path,NO);return;}
        path=CacheFile(slot,key);
        NSFileManager *fm=[NSFileManager defaultManager];uint64_t size=[doc[@"size"] unsignedLongLongValue];
        NSDictionary *a=[fm attributesOfItemAtPath:path error:nil];
        if([a[NSFileType] isEqual:NSFileTypeRegular]&&[a fileSize]==size&&Reserve(path,size)){
            // Recheck after acquiring a reservation: another media request may
            // have trimmed the file between the initial stat and reserve.
            a=[fm attributesOfItemAtPath:path error:nil];
            if([a[NSFileType] isEqual:NSFileTypeRegular]&&[a fileSize]==size){
                TG83Touch(path);
                TGPerfMetric(@"tgs60_local_file_ms",(CACurrentMediaTime()-lookup)*1000);decode(path,YES);return;
            }
            Unreserve(path);
        }
        if(size<=256*1024){
            // Migrate an exact-size pre-67 raw TGS from any old quality tier.
            // The full raster key remains quality-specific.
            NSString *base=[TG67RawAnimationKey(key) stringByDeletingPathExtension];
            for(NSNumber *tier in @[@64,@160,@192,@256]){
                NSString *legacy=[base stringByAppendingFormat:@"-q61-%@.tgs",tier];
                NSString *oldPath=TG67CachePath(slot,legacy);
                NSDictionary *old=[fm attributesOfItemAtPath:oldPath error:nil];
                if(![old[NSFileType] isEqual:NSFileTypeRegular]||[old fileSize]!=size)continue;
                NSData *compressed=[NSData dataWithContentsOfFile:oldPath];
                if(compressed.length==size&&Valid(slot)&&Wanted(key)&&Reserve(path,size)){
                    if([compressed writeToFile:path options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:nil]){
                        TGPerfMetric(@"tgs61_reuse_compressed",1);decode(path,YES);return;
                    }Unreserve(path);
                }
            }
        }
        download();
    }});
}


void TG61GIFRequest(NSDictionary *doc,NSString *slot,NSUInteger pixels,void (^done)(NSDictionary *)){TG64GIFRequest(doc,slot,pixels,NO,NO,NO,done);}
BOOL TG64ReactionPosterCanRequest(NSString *key){return key&&![pending containsObject:key]&&[cooldown[key] timeIntervalSinceNow]<=0;}
void TG68ReactionAnimationRequest(NSDictionary *doc,NSString *slot){TG64GIFRequest(doc,slot,64,NO,YES,NO,nil);}
void TG64ReactionPosterRequest(NSDictionary *doc,NSString *slot){TG64GIFRequest(doc,slot,64,YES,YES,NO,nil);}
void TG71EffectRequest(NSDictionary *doc,NSString *slot){TG64GIFRequest(doc,slot,112,NO,NO,YES,nil);}
void TG41GIFRequest(NSDictionary *doc,NSString *slot,void (^done)(NSDictionary *)){TG61GIFRequest(doc,slot,112,done);}
