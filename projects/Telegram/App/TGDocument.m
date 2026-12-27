#import "TGAnimatedSticker53145.h"
#import "TGVideoDiagnostics.h"
#import "TGAccountScope.h"
#import "TGAudio.h"
#import "TGDocument.h"
#import "TGVideo.h"
#import "TGReadState.h"
#import <AVFoundation/AVFoundation.h>
#import <AVKit/AVKit.h>
#import <MobileCoreServices/MobileCoreServices.h>
#import <objc/runtime.h>
#import "TGHistoryService.h"
#import "TGMediaDC.h"
#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#import "TGDCProtocol.h"
#include "auth_store.h"
#include "tl.h"
#include "v25_generated.h"
#include <unistd.h>
#import <QuartzCore/QuartzCore.h>
#include "tcp.h"
#include "v266_media.h"
#include <string.h>
#include <mach/mach.h>
#include <stdlib.h>
#include "TGDownloadLedger.h"
#include "TGTransferPolicy.h"
#include "TG86CDNWire.h"
#define CHUNK 32768u
#define MAX_CHUNK (512u*1024u)
// Playback lifecycle is published from main; the transfer coordinator reads it.
static unsigned tgPlaybackActive;
static BOOL TGPlaybackActive(void){return __atomic_load_n(&tgPlaybackActive,__ATOMIC_ACQUIRE)!=0;}
static void TGPlaybackBegin(void){__atomic_add_fetch(&tgPlaybackActive,1u,__ATOMIC_ACQ_REL);}
static void TGPlaybackEnd(void){__atomic_sub_fetch(&tgPlaybackActive,1u,__ATOMIC_ACQ_REL);}
NSDictionary *TGDocumentMetadata(NSDictionary *media){NSDictionary *d=media[@"document"];if(![d isKindOfClass:[NSDictionary class]]||![d[@"_"] isEqual:@"document"]||![d[@"id"] unsignedLongLongValue]||![d[@"size"] unsignedLongLongValue]||![d[@"file_reference"] isKindOfClass:[NSData class]])return nil;NSString *name=@"document";for(NSDictionary *a in d[@"attributes"])if([a[@"_"] isEqual:@"documentAttributeFilename"]&&[a[@"file_name"] isKindOfClass:[NSString class]])name=a[@"file_name"];name=name.lastPathComponent;if(!name.length||[name isEqual:@"."]||[name isEqual:@".."])name=@"document";NSMutableDictionary *metadata=[@{@"id":d[@"id"],@"access_hash":d[@"access_hash"]?:@0,@"file_reference":d[@"file_reference"],@"size":d[@"size"],@"dc_id":d[@"dc_id"]?:@(tg_auth_home_dc()),@"name":name} mutableCopy];if([d[@"mime_type"] isKindOfClass:[NSString class]])metadata[@"mime_type"]=d[@"mime_type"];if(![media[@"spoiler"] boolValue]&&!media[@"ttl_seconds"]&&[d[@"file_reference"] length]>0&&[d[@"file_reference"] length]<=4096&&[d[@"dc_id"] unsignedIntValue]>0&&[d[@"dc_id"] unsignedIntValue]<=TG_DC_MAX_ID&&d[@"access_hash"]){
    BOOL sticker=NO;unsigned w=512,h=512;NSString *kind=[d[@"mime_type"] isEqual:@"application/x-tgsticker"]?@"tgs":([d[@"mime_type"] isEqual:@"video/webm"]?@"webm":nil);
    for(NSDictionary *a in d[@"attributes"]){if([a[@"_"] isEqual:@"documentAttributeSticker"]||[a[@"_"] isEqual:@"documentAttributeCustomEmoji"])sticker=YES;if([a[@"_"] isEqual:@"documentAttributeImageSize"]||[a[@"_"] isEqual:@"documentAttributeVideo"]){w=[a[@"w"] unsignedIntValue];h=[a[@"h"] unsignedIntValue];}}
    if(kind&&sticker&&w>0&&h>0&&w<=512&&h<=512&&[d[@"size"] unsignedLongLongValue]<=([kind isEqual:@"tgs"]?256u*1024u:1024u*1024u)){metadata[@"tg45StickerKind"]=kind;metadata[@"w"]=@(w);metadata[@"h"]=@(h);}
    }for(NSDictionary *a in d[@"attributes"]){if([a[@"_"] isEqual:@"documentAttributeHasStickers"])metadata[@"tg106AttachedStickers"]=@YES;if([a[@"_"] isEqual:@"documentAttributeSticker"]||[a[@"_"] isEqual:@"documentAttributeCustomEmoji"])metadata[@"tg106Sticker"]=@YES;}TGVideoMetadata(media,metadata);TGAudioMetadata(media,metadata);
    if(![media[@"spoiler"] boolValue]&&!media[@"ttl_seconds"]&&[d[@"mime_type"] isEqual:@"image/webp"]&&[d[@"size"] unsignedLongLongValue]<=512u*1024u&&[d[@"file_reference"] length]>0&&[d[@"file_reference"] length]<=4096&&[d[@"dc_id"] unsignedIntValue]>0&&[d[@"dc_id"] unsignedIntValue]<=TG_DC_MAX_ID&&d[@"access_hash"]){
        BOOL sticker=NO;unsigned w=512,h=512;
        for(NSDictionary *a in d[@"attributes"]){if(![a isKindOfClass:[NSDictionary class]])continue;if([a[@"_"] isEqual:@"documentAttributeSticker"]||[a[@"_"] isEqual:@"documentAttributeCustomEmoji"])sticker=YES;else if([a[@"_"] isEqual:@"documentAttributeImageSize"]){w=[a[@"w"] unsignedIntValue];h=[a[@"h"] unsignedIntValue];}}
        if(sticker&&w>0&&h>0&&w<=512&&h<=512&&!TGVideoIsVideo(metadata)&&!TGAudioIsAudio(metadata)){metadata[@"tgStaticSticker"]=@YES;metadata[@"w"]=@(w);metadata[@"h"]=@(h);}
    }return metadata;}
@interface TGDocChunk:NSObject
@property(nonatomic,strong) NSData *data;
@end
@implementation TGDocChunk
@end
static bool Decode(const uint8_t *data,size_t size,void *ctx){TLReader r;tl_reader_init(&r,data,size);uint32_t k,t,m;const uint8_t *p;size_t n;if(!tl_read_u32(&r,&k))return false;if(k!=TG25_FILE){/* Direct requests never advertise cdn_supported. Never write an unsolicited redirect to the file. */if(k==(uint32_t)-242427324){TG86Redirect redirect;tg86_decode_redirect(data,size,&redirect);tg86_clear_redirect(&redirect);}return false;}if(!tl_read_u32(&r,&t)||!tl_read_u32(&r,&m)||!tl_read_bytes(&r,&p,&n)||n>MAX_CHUNK||tl_reader_remaining(&r))return false;((__bridge TGDocChunk *)ctx).data=[NSData dataWithBytes:p length:n];return true;}
// Serial document transfer; shared queue only for secondary authorization/lease bookkeeping.
static dispatch_queue_t DocumentQueue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("com.telegramlegacy.document.transfer",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_UTILITY,0));});return q;}
// New defaults intentionally ignore v27.3 experimental 12/16-lane settings.
static NSUInteger TGDownloadWorkers(void){NSInteger n=[[NSUserDefaults standardUserDefaults] integerForKey:@"TGStableDownloadWorkers"];switch(n){case 1:case 2:case 4:case 6:case 8:return (NSUInteger)n;default:return 0;}}
static NSUInteger TGDownloadWindow(void){return 16;}
void TGDownloadSettings(UIViewController *controller){
    if(!controller.view.window||controller.presentedViewController)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Download Engine" message:@"Automatic starts at 4 media connections and evaluates sustained goodput. 16 MiB disk window. Settings apply to the next file." preferredStyle:UIAlertControllerStyleAlert];
    for(NSNumber *n in @[@0,@1,@2,@4,@6,@8]){
        NSString *title=n.integerValue?[NSString stringWithFormat:@"%@ worker%@",n,n.integerValue==1?@"":@"s"]:@"Automatic (recommended)";
        if(n.unsignedIntegerValue==TGDownloadWorkers())title=[title stringByAppendingString:@" (current)"];
        [a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){(void)action;[[NSUserDefaults standardUserDefaults] setInteger:n.integerValue forKey:@"TGStableDownloadWorkers"];}]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[controller presentViewController:a animated:YES completion:nil];
}

static unsigned ChooseChunk(uint64_t offset,unsigned desired){unsigned n=desired;while(n>CHUNK && (offset%n || (offset%1048576u)+n>1048576u))n/=2;return n;}
static TGRPCClient docParked;
static CFTimeInterval docParkedAt;
static NSUInteger docGeneration;
static void DocDrop(void){if(docParked.session){int fd=docParked.fd;tg_rpc_clear(&docParked);if(fd>=0)close(fd);}docGeneration++;}
static BOOL DocMainOpen(TGRPCClient *client){
    TGAuthKey auth={0};int64_t offset=0;BOOL ok=NO;
    if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){DocDrop();tg_auth_clear(&auth);return NO;}
    if(docParked.session&&docParked.usable&&docParked.session->received_count<1400&&CACurrentMediaTime()-docParkedAt<30&&!memcmp(docParked.session->auth.auth_key_id,auth.auth_key_id,8)){
        *client=docParked;memset(&docParked,0,sizeof(docParked));docGeneration++;ok=YES;
    }else{
        DocDrop();ok=TGMediaDCOpenHomeDocument(client);
    }
    tg_auth_clear(&auth);return ok;
}
static BOOL DocOpen(uint32_t dc,TGRPCClient *client,NSString **lease){
    if(dc==tg_auth_home_dc())return DocMainOpen(client);
    __block BOOL ok=NO;__block NSString *account=nil;dispatch_sync(TGNetworkQueue(),^{ok=TGMediaDCOpenDocument(dc,client);if(ok)account=TGMediaDCDetachDocument();});*lease=account;return ok;
}
static void DocClose(uint32_t dc,TGRPCClient *client,NSString *lease,BOOL reusable){
    if(dc!=tg_auth_home_dc()){dispatch_sync(TGNetworkQueue(),^{TGMediaDCReleaseDocument(client,lease,reusable);});return;}
    int fd=client->fd;
    if(reusable&&client->session&&client->usable&&client->initialized&&client->session->received_count<1400){
        DocDrop();docParked=*client;docParkedAt=CACurrentMediaTime();memset(client,0,sizeof(*client));client->fd=-1;
        NSUInteger generation=++docGeneration;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,30ll*NSEC_PER_SEC),DocumentQueue(),^{if(generation==docGeneration)DocDrop();});
    }else{tg_rpc_clear(client);if(fd>=0)close(fd);}
}

// The known serial path stays available. If the home DC has no supported
// media-only endpoint, reuse the single main session on its own queue rather
// than creating another ordinary main session with the account key.
static BOOL SerialRPC(uint32_t dc,const void *body,size_t len,TGDocChunk *chunk,NSString **error,uint32_t *migration,BOOL *retry,BOOL *opened,double *openMs,double *rpcMs){
    TGRPCClient client={0};client.fd=-1;NSString *lease=nil;
    double begin=CACurrentMediaTime();BOOL ready=DocOpen(dc,&client,&lease);double connected=CACurrentMediaTime();
    *opened=ready;*openMs=(connected-begin)*1000;*retry=NO;*migration=0;
    if(!ready&&dc==tg_auth_home_dc()){
        __block BOOL result=NO,sharedOpened=NO,sharedRetry=NO;__block NSString *sharedError=nil;__block uint32_t migrate=0;
        dispatch_sync(TGNetworkQueue(),^{
            TGAuthKey auth={0};int64_t offset=0;TGRPCClient c={0};c.fd=-1;int fd=-1;
            if(tg_auth_store_load(&auth,&offset)==TG_STORE_OK){
                fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);
                if(fd>=0&&TGSharedStart(fd)&&TGSharedInit(&c,fd,&auth,offset)){
                    sharedOpened=YES;result=tg_rpc_call_media(&c,body,len,Decode,(__bridge void *)chunk);
                    if(!result){sharedError=c.last_error[0]?[NSString stringWithUTF8String:c.last_error]:@"File RPC failed";tg_dc_parse_file_migrate(c.last_error,&migrate);sharedRetry=!c.usable;}
                }
                if(fd>=0){if(c.usable)tg_rpc_persist(&c);TGSharedClear(&c);close(fd);}
            }
            tg_auth_clear(&auth);
        });
        *opened=sharedOpened;*retry=sharedRetry||!sharedOpened;*migration=migrate;*error=result?nil:sharedError?:@"Media connection unavailable";*rpcMs=(CACurrentMediaTime()-connected)*1000;return result;
    }
    if(!ready){*retry=NO;*error=client.last_error[0]?[NSString stringWithUTF8String:client.last_error]:[NSString stringWithFormat:@"DC%u media connection unavailable",dc];*rpcMs=0;return NO;}
    BOOL ok=tg_rpc_call_media(&client,body,len,Decode,(__bridge void *)chunk);
    if(!ok){*error=client.last_error[0]?[NSString stringWithUTF8String:client.last_error]:@"File RPC failed";tg_dc_parse_file_migrate(client.last_error,migration);*retry=!client.usable;}
    *rpcMs=(CACurrentMediaTime()-connected)*1000;DocClose(dc,&client,lease,ok);return ok;
}

// Only the document coordinator owns these lanes. Each concurrent RPC has
// its own socket, session, decoder and result; no shared RPC client.
@interface TGDocLane:NSObject { @public TGRPCClient client; }
@property(nonatomic,copy) NSString *lease;
@property(nonatomic,assign) uint32_t dc;
@property(nonatomic,strong) NSData *data;
@property(nonatomic,assign) BOOL ok;
@property(nonatomic,assign) BOOL busy;
@property(nonatomic,copy) NSString *error;
@property(nonatomic,assign) double openSeconds;
@property(nonatomic,assign) uint64_t delivered;
@property(nonatomic,assign) double rpcSeconds;
@property(nonatomic,assign) NSUInteger calls;
@end
@implementation TGDocLane
@end
static void CloseLane(TGDocLane *lane){
    if(lane->client.session){int fd=lane->client.fd;tg_rpc_clear(&lane->client);if(fd>=0)close(fd);}
    lane.lease=nil;lane.data=nil;
}
static BOOL OpenLane(TGDocLane *lane,uint32_t dc){
    if(lane->client.session&&lane->client.usable&&lane.dc==dc&&lane->client.session->received_count<1300)return YES;
    CloseLane(lane);lane->client.fd=-1;lane.dc=dc;
    return TGMediaDCOpenParallel(dc,&lane->client);
}
static void FetchLane(TGDocLane *lane,NSDictionary *doc,uint64_t offset,unsigned limit,uint64_t expected){
    @autoreleasepool {
        lane.ok=NO;lane.data=nil;
        uint8_t body[8192];TLWriter w;tl_writer_init(&w,body,sizeof(body));NSData *ref=doc[@"file_reference"];
        if(!tl_write_u32(&w,TG266_WITHOUT_UPDATES)||!tl_write_u32(&w,TG25_GET_FILE)||!tl_write_u32(&w,0)||!tl_write_u32(&w,TG25_DOC)||!tl_write_u64(&w,[doc[@"id"] unsignedLongLongValue])||!tl_write_u64(&w,[doc[@"access_hash"] unsignedLongLongValue])||!tl_write_bytes(&w,ref.bytes,ref.length)||!tl_write_string(&w,"")||!tl_write_u64(&w,offset)||!tl_write_u32(&w,limit))return;
        TGDocChunk *chunk=[TGDocChunk new];
        if(!tg_rpc_call_media(&lane->client,body,w.offset,Decode,(__bridge void *)chunk)){lane.error=lane->client.last_error[0]?[NSString stringWithUTF8String:lane->client.last_error]:@"File RPC failed";return;}
        if(chunk.data.length!=MIN((uint64_t)limit,expected-offset)){lane.error=@"Incomplete chunk";return;}
        lane.data=chunk.data;lane.ok=YES;
    }
}

// A bounded group uses the existing authorized session, not extra ordinary DC connections.
// Bounded rolling transfer. All offsets are 512 KiB aligned and no request
// crosses Telegram's 1 MiB boundary. Shared session runs shorter slices.
static BOOL RunGroup(TGRPCClient *c,NSDictionary *doc,uint64_t offset,uint64_t expected,NSUInteger maxParts,NSUInteger window,NSMutableData *out,NSString **error){
    enum { Count=16, Part=512*1024 };NSMutableData *storage=[NSMutableData dataWithLength:Count*8192];uint8_t (*body)[8192]=storage.mutableBytes;const void *methods[Count];size_t sizes[Count];void *contexts[Count];
    NSUInteger parts=MIN(maxParts,(NSUInteger)MIN((uint64_t)Count,(expected-offset)/Part));
    if(parts<2){*error=@"Not enough full chunks";return NO;}
    NSMutableArray *chunks=[NSMutableArray arrayWithCapacity:parts];NSData *ref=doc[@"file_reference"];
    for(NSUInteger i=0;i<parts;i++){
        TLWriter w;tl_writer_init(&w,body[i],sizeof(body[i]));
        if(!tl_write_u32(&w,TG266_WITHOUT_UPDATES)||!tl_write_u32(&w,TG25_GET_FILE)||!tl_write_u32(&w,0)||!tl_write_u32(&w,TG25_DOC)||!tl_write_u64(&w,[doc[@"id"] unsignedLongLongValue])||!tl_write_u64(&w,[doc[@"access_hash"] unsignedLongLongValue])||!tl_write_bytes(&w,ref.bytes,ref.length)||!tl_write_string(&w,"")||!tl_write_u64(&w,offset+(uint64_t)i*Part)||!tl_write_u32(&w,Part)){*error=@"Invalid file location";return NO;}
        TGDocChunk *chunk=[TGDocChunk new];[chunks addObject:chunk];contexts[i]=(__bridge void *)chunk;methods[i]=body[i];sizes[i]=w.offset;
    }
    NSUInteger first=0;BOOL ok=YES;
    if(!c->initialized){ok=tg_rpc_call_media(c,methods[0],sizes[0],Decode,contexts[0]);first=1;}
    if(ok&&parts-first==1)ok=tg_rpc_call_media(c,methods[first],sizes[first],Decode,contexts[first]);
    else if(ok)ok=tg_rpc_media_rolling(c,methods+first,sizes+first,Decode,contexts+first,parts-first,window);
    if(!ok){*error=c->last_error[0]?[NSString stringWithUTF8String:c->last_error]:@"Rolling media interrupted";return NO;}
    for(TGDocChunk *chunk in chunks){if(chunk.data.length!=Part){*error=@"Incomplete media group";return NO;}}
    for(TGDocChunk *chunk in chunks)[out appendData:chunk.data];return YES;
}
static BOOL GroupRPC(uint32_t dc,NSDictionary *doc,uint64_t offset,uint64_t expected,BOOL wide,NSMutableData *data,NSString **error){
    TGRPCClient c={0};c.fd=-1;NSString *lease=nil;
    if(DocOpen(dc,&c,&lease)){BOOL ok=RunGroup(&c,doc,offset,expected,TGPlaybackActive()?4:(wide?16:8),TGPlaybackActive()?4:(wide?8:4),data,error);DocClose(dc,&c,lease,ok);return ok;}
    if(dc!=tg_auth_home_dc()){*error=c.last_error[0]?[NSString stringWithUTF8String:c.last_error]:[NSString stringWithFormat:@"DC%u media connection unavailable",dc];return NO;}
    __block BOOL ok=NO;__block NSString *e=nil;
    dispatch_sync(TGNetworkQueue(),^{
        TGAuthKey auth={0};int64_t clock=0;TGRPCClient client={0};client.fd=-1;int fd=-1;
        if(tg_auth_store_load(&auth,&clock)==TG_STORE_OK){fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd>=0&&TGSharedStart(fd)&&TGSharedInit(&client,fd,&auth,clock))ok=RunGroup(&client,doc,offset,expected,TGPlaybackActive()?4:(wide?8:4),TGPlaybackActive()?4:(wide?6:4),data,&e);}
        if(fd>=0){if(client.usable)tg_rpc_persist(&client);TGSharedClear(&client);close(fd);}tg_auth_clear(&auth);
    });*error=e?: (ok?nil:@"Media connection unavailable");return ok;
}

static NSString *TGJournal(NSString *part){return [part stringByAppendingString:@".prefix"];}
static double TGServerWait(NSString *error){
    const char *raw=error.UTF8String;if(!raw)return 0;const char *p=NULL;
    if(!strncmp(raw,"FLOOD_PREMIUM_WAIT_",19))p=raw+19;
    else if(!strncmp(raw,"FLOOD_WAIT_",11))p=raw+11;
    if(!p||*p<'0'||*p>'9')return 0;
    char *end=NULL;errno=0;unsigned long long n=strtoull(p,&end,10);
    if(errno||!end||*end)return 0;return MAX(1.0,(double)n);
}
static NSString *Owner(void);
@class TGDocJob;
static NSMutableDictionary *Jobs(void);
@interface TGDocJob:NSObject { TGDLWindow _ledger; }
// Main-queue-only playback intent; do not mutate the transfer document.
@property(nonatomic,assign) BOOL playAfterDownload;
@property(nonatomic,assign) BOOL exportRequested;
@property(nonatomic,strong) NSDictionary *doc;
@property(nonatomic,strong) NSDictionary *audioRequestDoc;
@property(nonatomic,copy) NSString *key;
@property(nonatomic,copy) NSString *finalPath;
@property(atomic,assign) BOOL paused;
@property(atomic,assign) BOOL running;
@property(atomic,assign) BOOL queued;
@property(nonatomic,assign) BOOL finished;
@property(nonatomic,assign) BOOL stepQueued;
@property(nonatomic,copy) NSString *failure;
@property(nonatomic,weak) UIViewController *originController;
@property(nonatomic,assign) BOOL refreshingReference;
@property(nonatomic,strong) NSFileHandle *file;
@property(nonatomic,copy) NSString *path;
@property(atomic,assign) uint64_t offset;
@property(atomic,assign) double bytesPerSecond;
@property(nonatomic,assign) unsigned retryCount;
@property(nonatomic,assign) unsigned chunkCeiling;
@property(nonatomic,assign) unsigned desiredChunk;
@property(nonatomic,copy) NSString *accountOwner;
@property(nonatomic,assign) uint32_t dc;
@property(atomic,assign) BOOL cancelled;
@property(nonatomic,assign) unsigned migrations;
@property(nonatomic,strong) NSMutableArray *lanes;
@property(nonatomic,assign) NSUInteger parallelWidth;
@property(nonatomic,assign) BOOL parallelDisabled;
@property(nonatomic,assign) BOOL parallelPrimed;
@property(nonatomic,assign) double groupRetryAt;
@property(nonatomic,assign) BOOL groupWideDisabled;
@property(nonatomic,assign) double parallelRetryAt;
@property(nonatomic,assign) BOOL parallelCapped;
@property(nonatomic,assign) double parallelBaseline;
- (void)finish:(NSString *)error;
- (void)closeLanes;
@property(nonatomic,strong) NSMutableDictionary *pipeReady;
@property(nonatomic,assign) uint64_t pipeNext;
@property(nonatomic,assign) uint64_t pipeMeasured;
@property(nonatomic,assign) NSUInteger pipeActive;
@property(nonatomic,assign) NSUInteger pipeSlow;
@property(nonatomic,assign) CFTimeInterval pipeStarted;
@property(nonatomic,assign) BOOL pipeMode;
@property(nonatomic,assign) BOOL pipeFailed;
@property(nonatomic,assign) BOOL pipeDiskError;
@property(nonatomic,assign) NSUInteger pipeLimit;
@property(nonatomic,assign) NSUInteger pipePreviousWidth;
@property(nonatomic,assign) double pipePreviousSpeed;
@property(nonatomic,assign) NSUInteger pipeSamples;
@property(nonatomic,assign) double pipeSampleSum;
@property(nonatomic,assign) BOOL pipeWarmup;
@property(nonatomic,assign) BOOL pipeRetune;
@property(nonatomic,assign) uint64_t pipeOrigin;
@property(nonatomic,assign) CFTimeInterval pipeOriginTime;
@property(nonatomic,assign) double pipePeak;
@property(nonatomic,strong) NSMutableDictionary *pipeRetries;
@property(nonatomic,strong) NSMutableArray *pipePending;
@property(nonatomic,assign) NSUInteger pipeTarget;
@property(nonatomic,assign) double pipeEMA;
@property(nonatomic,assign) NSUInteger pipeCooldown;
@property(nonatomic,assign) BOOL pipeTrial;
@property(nonatomic,assign) NSUInteger manualWorkers;
@property(nonatomic,assign) NSUInteger windowMiB;
@property(nonatomic,assign) BOOL tuningLoaded;
@property(nonatomic,assign) NSUInteger totalRetries;
@property(nonatomic,strong) NSMutableDictionary *pipeRetryDue;
@property(nonatomic,copy) NSString *pipeFatal;
@property(nonatomic,assign) uint64_t pipeReceived;
@property(nonatomic,assign) uint64_t pipeCheckpoint;
@property(nonatomic,assign) uint64_t pipeTuneBytes;
@property(nonatomic,assign) uint64_t transferOrigin;
@property(nonatomic,assign) double transferStarted;
@property(nonatomic,assign) double pipeOwnerChecked;
@property(nonatomic,assign) double pipeLogAt;
@property(nonatomic,assign) double pipeDiskMs;
@property(nonatomic,assign) double pipeTuneStarted;
@property(nonatomic,assign) double pipeTuneNotBefore;
@property(nonatomic,assign) BOOL pipeTuneLocked;
@property(nonatomic,assign) double pipeWakeAt;
@property(nonatomic,assign) NSUInteger pipeWakeToken;
@property(nonatomic,assign) NSUInteger serialWakeToken;
@property(nonatomic,assign) NSUInteger pipeOpenFailures;
@property(atomic,assign) double waitUntil;

- (BOOL)startPipeline:(uint64_t)expected;
- (void)pipelinePump:(uint64_t)expected;
- (void)step;
- (void)pipeWake:(uint64_t)expected at:(double)deadline;
- (BOOL)sealPipeline;
@end
static bool TGDownloadContinue(void *opaque){TGDocJob *job=(__bridge TGDocJob *)opaque;return !job.paused&&!job.cancelled;}
// One active document transfer per app: the global lane cap is not multiplied
// by the number of queued files, and a serial RPC cannot stall another pipeline.
static TGDocJob *activeTransfer;
static NSMutableArray *waitingTransfers;
static BOOL TransferAcquire(TGDocJob *job){
    static dispatch_once_t once;dispatch_once(&once,^{waitingTransfers=[NSMutableArray new];
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidReceiveMemoryWarningNotification object:nil queue:nil usingBlock:^(NSNotification *note){(void)note;dispatch_async(DocumentQueue(),^{
            TGDocJob *j=activeTransfer;if(j.pipeMode){j.pipeTarget=MIN((NSUInteger)2,j.pipeTarget);j.pipeTuneLocked=YES;NSLog(@"[MediaStable] memory warning: retire idle lanes");[j pipelinePump:[j.doc[@"size"] unsignedLongLongValue]];}
        });}];
    });
    if(!activeTransfer||activeTransfer==job){activeTransfer=job;[waitingTransfers removeObject:job];job.queued=NO;return YES;}
    if(![waitingTransfers containsObject:job])[waitingTransfers addObject:job];job.queued=YES;job.bytesPerSecond=0;return NO;
}
static void TransferRelease(TGDocJob *job){
    [waitingTransfers removeObject:job];job.queued=NO;
    if(activeTransfer!=job)return;activeTransfer=nil;
    if(waitingTransfers.count){TGDocJob *next=[waitingTransfers firstObject];[waitingTransfers removeObjectAtIndex:0];activeTransfer=next;[next step];}
}
static void Nudge(TGDocJob *job){dispatch_async(DocumentQueue(),^{
    if(job.finished)return;
    if(job.pipeMode){[job pipelinePump:[job.doc[@"size"] unsignedLongLongValue]];return;}
    if(job.queued||(job.waitUntil>CACurrentMediaTime()&&(job.paused||job.cancelled))){job.serialWakeToken++;[job step];}
});}
@implementation TGDocJob
// Parallel batches only at aligned offsets, after the original serial path
// has established the correct DC and successfully negotiated 512 KiB.
- (void)closeLanes {
    for(TGDocLane *lane in self.lanes)CloseLane(lane);
    self.lanes=nil;
}
// Coordinator owns all scheduling and disk writes. Workers own only their RPC
// while busy. Four-chunk window bounds out-of-order memory to 2 MiB.
// Coordinator owns all scheduling and disk writes. Workers own only their RPC
// while busy. Window is bounded to 16 chunks (8 MiB payload).
// Coordinator owns the contiguous file prefix and all lane scheduling.
// Coordinator owns offsets, checkpoint and scheduling. Worker callbacks never
// block on another lane's TCP connect, and completed chunks go straight to disk.
- (void)pipeWake:(uint64_t)expected at:(double)deadline {
    double now=CACurrentMediaTime();if(self.pipeWakeAt>0&&self.pipeWakeAt<=deadline)return;
    self.pipeWakeAt=deadline;NSUInteger token=++self.pipeWakeToken;
    double delay=MAX(.01,MIN(60.0,deadline-now));
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay*NSEC_PER_SEC)),DocumentQueue(),^{
        if(!self.pipeMode||token!=self.pipeWakeToken)return;
        self.pipeWakeAt=0;[self pipelinePump:expected];
    });
}
- (BOOL)sealPipeline {
    NSString *journal=TGJournal(self.path);
    BOOL ok=tgdl_seal(self.file.fileDescriptor,journal.fileSystemRepresentation,self.offset);
    self.pipeMode=NO;self.pipeWakeAt=0;self.pipeWakeToken++;
    [self closeLanes];return ok;
}
- (void)pipelinePump:(uint64_t)expected {
    if(!self.pipeMode)return;
    double now=CACurrentMediaTime();
    // Account verification is periodic, not a Keychain read on every packet.
    if(now-self.pipeOwnerChecked>=2){self.pipeOwnerChecked=now;if(![self.accountOwner isEqualToString:Owner()])self.pipeFatal=@"Account changed";}
    if(self.cancelled||self.paused||self.pipeFailed||self.pipeFatal||self.pipeDiskError||self.offset==expected){
        if(self.pipeActive)return;
        BOOL sealed=[self sealPipeline];
        if(self.cancelled){[self finish:@"Cancelled"];return;}
        if(!sealed||self.pipeDiskError){[self finish:@"Disk/checkpoint write failed"];return;}
        if(self.pipeFatal){[self finish:self.pipeFatal];return;}
        if(self.offset==expected){[self finish:nil];return;}
        if(self.pipeFailed){self.parallelRetryAt=CACurrentMediaTime()+30;self.parallelDisabled=YES;}
        [self step];return;
    }
    // Retune without discarding a single successful chunk or closing busy lanes.
    while(self.lanes.count>self.pipeTarget){
        TGDocLane *idle=nil;for(TGDocLane *lane in [self.lanes reverseObjectEnumerator])if(!lane.busy){idle=lane;break;}
        if(!idle)break;CloseLane(idle);[self.lanes removeObject:idle];
    }
    while(self.lanes.count<self.pipeTarget){TGDocLane *lane=[TGDocLane new];lane->client.fd=-1;[self.lanes addObject:lane];}
    self.parallelWidth=self.lanes.count;
    // Count unique successfully written payload bytes, not bursts of prefix commits.
    double elapsed=now-self.pipeStarted;
    if(elapsed>=1.0){
        double speed=(self.pipeReceived-self.pipeMeasured)/elapsed;
        double alpha=elapsed/(3.0+elapsed);self.pipeEMA=self.pipeEMA>0?self.pipeEMA*(1-alpha)+speed*alpha:speed;
        self.bytesPerSecond=now<self.waitUntil?0:self.pipeEMA;self.pipePeak=MAX(self.pipePeak,speed);
        self.pipeMeasured=self.pipeReceived;self.pipeStarted=now;
    }
    if(now-self.pipeLogAt>=5){
        mach_task_basic_info_data_t info={0};mach_msg_type_number_t count=MACH_TASK_BASIC_INFO_COUNT;
        kern_return_t kr=task_info(mach_task_self(),MACH_TASK_BASIC_INFO,(task_info_t)&info,&count);
        NSLog(@"[MediaStable] target=%lu active=%lu rx_KiBs=%.1f total_avg_KiBs=%.1f peak_KiBs=%.1f prefix=%llu ahead=%lu retries=%lu disk_ms=%.1f rss_MiB=%.1f wait_s=%.1f",(unsigned long)self.pipeTarget,(unsigned long)self.pipeActive,self.pipeEMA/1024.0,(self.offset-self.transferOrigin)/MAX(.001,now-self.transferStarted)/1024.0,self.pipePeak/1024.0,(unsigned long long)self.offset,(unsigned long)self->_ledger.ready,(unsigned long)self.totalRetries,self.pipeDiskMs,kr==KERN_SUCCESS?(double)info.resident_size/1048576.0:-1.0,MAX(0,self.waitUntil-now));
        NSUInteger index=0;for(TGDocLane *lane in self.lanes)NSLog(@"[MediaStable] lane=%lu calls=%lu rpc_ms=%.1f open_ms=%.1f goodput_KiBs=%.1f",(unsigned long)++index,(unsigned long)lane.calls,lane.calls?lane.rpcSeconds*1000.0/lane.calls:0.0,lane.openSeconds*1000.0,lane.rpcSeconds>0?lane.delivered/1024.0/lane.rpcSeconds:0.0);
        self.pipeDiskMs=0;self.pipeLogAt=now;
    }
    // One warmup + one full 24-second goodput sample per configuration.
    // Never select a configuration from a short burst of reordered writes.
    BOOL playback=TGPlaybackActive();
    if(playback){self.pipeTuneStarted=0;self.pipeTuneNotBefore=now+10;}
    if(!playback&&!self.manualWorkers&&!self.pipeTuneLocked&&now>=self.waitUntil&&expected-self.offset>=32ull*MAX_CHUNK){
        NSUInteger healthy=0;for(TGDocLane *lane in self.lanes)if(lane.delivered>0)healthy++;
        if(!self.pipeTuneStarted&&now>=self.pipeTuneNotBefore&&healthy>=self.pipeTarget){self.pipeTuneStarted=now;self.pipeTuneBytes=self.pipeReceived;}
        else if(self.pipeTuneStarted&&now-self.pipeTuneStarted>=24){
            double measured=(self.pipeReceived-self.pipeTuneBytes)/(now-self.pipeTuneStarted);
            NSUInteger next=self.pipeTarget==4?6:self.pipeTarget==6?8:self.pipeTarget;
            if(self.pipeTrial&&measured<self.pipePreviousSpeed*1.12){
                self.pipeTarget=self.pipePreviousWidth;self.pipeTuneLocked=YES;
                NSLog(@"[MediaStable] retain %lu lanes; trial %.1f vs %.1f KiB/s",(unsigned long)self.pipeTarget,measured/1024.0,self.pipePreviousSpeed/1024.0);
            }else if(next>self.pipeTarget&&measured>0){
                self.pipePreviousSpeed=measured;self.pipePreviousWidth=self.pipeTarget;self.pipeTarget=next;self.pipeTrial=YES;self.pipeTuneNotBefore=now+10;
                NSLog(@"[MediaStable] trial %lu lanes after baseline %.1f KiB/s",(unsigned long)next,measured/1024.0);
            }else self.pipeTuneLocked=YES;
            self.pipeTuneStarted=0;
        }
    }
    if(now<self.waitUntil){self.bytesPerSecond=0;[self pipeWake:expected at:MIN(self.waitUntil,now+1)];return;}
    // A 16 MiB disk-offset window, not a 16 MiB in-memory payload queue.
    // A 1-second timer keeps speed measurement truthful even when no RPC returns.
    [self pipeWake:expected at:now+1];
    for(TGDocLane *lane in self.lanes){
        if(lane.busy||self.pipeActive>=(playback?MIN((NSUInteger)2,self.pipeTarget):self.pipeTarget))continue;
        NSNumber *pending=nil;
        for(NSNumber *key in self.pipePending){if([self.pipeRetryDue[key] doubleValue]<=now){if(!pending||key.unsignedLongLongValue<pending.unsignedLongLongValue)pending=key;}}
        uint64_t at;
        if(pending){at=pending.unsignedLongLongValue;[self.pipePending removeObject:pending];[self.pipeRetryDue removeObjectForKey:pending];}
        else{if(self.pipeNext>=expected||self.pipeNext-self.offset>=TGDL_WINDOW)continue;at=self.pipeNext;self.pipeNext+=MIN((uint64_t)MAX_CHUNK,expected-at);}
        lane.busy=YES;self.pipeActive++;NSDictionary *doc=self.doc;uint32_t dc=self.dc;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{@autoreleasepool{
            double start=CACurrentMediaTime();BOOL opened=!self.paused&&!self.cancelled&&OpenLane(lane,dc);double connected=CACurrentMediaTime();
            if(opened){int flags=fcntl(lane->client.fd,F_GETFL,0);if(flags<0||fcntl(lane->client.fd,F_SETFL,flags|O_NONBLOCK)<0){CloseLane(lane);opened=NO;}}
            tg_tcp_set_continue(TGDownloadContinue,(__bridge void *)self);
            lane.ok=NO;lane.data=nil;lane.error=nil;
            if(opened)FetchLane(lane,doc,at,MAX_CHUNK,expected);else lane.error=@"No dedicated media endpoint/session";
            tg_tcp_set_continue(NULL,NULL);
            double end=CACurrentMediaTime();NSString *error=lane.error?:@"Media RPC failed";BOOL ok=lane.ok;NSData *data=lane.data;lane.data=nil;
            if(!ok)CloseLane(lane);
            dispatch_async(DocumentQueue(),^{@autoreleasepool{
                lane.busy=NO;self.pipeActive--;lane.calls++;lane.openSeconds+=connected-start;lane.rpcSeconds+=end-connected;
                if(ok){lane.delivered+=data.length;self.pipeOpenFailures=0;}
                if(!self.cancelled&&!self.pipeFatal&&!self.pipeDiskError){
                    if(ok){
                        double diskStart=CACurrentMediaTime();
                        if(!tgdl_valid(&self->_ledger,at,data.length)||!tgdl_pwrite(self.file.fileDescriptor,data.bytes,data.length,at)||!tgdl_mark(&self->_ledger,at,data.length))self.pipeDiskError=YES;
                        else{
                            self.offset=self->_ledger.prefix;self.pipeReceived+=data.length;[self.pipeRetries removeObjectForKey:@(at)];
                            // Publish a conservative contiguous checkpoint, not sparse file size.
                            if(self.offset-self.pipeCheckpoint>=16ull*1024*1024){
                                NSString *journal=TGJournal(self.path),*tmp=[journal stringByAppendingString:@".tmp"];
                                if(!tgdl_checkpoint(self.file.fileDescriptor,journal.fileSystemRepresentation,tmp.fileSystemRepresentation,self.offset,expected))self.pipeDiskError=YES;
                                else self.pipeCheckpoint=self.offset;
                            }
                        }
                        self.pipeDiskMs+=(CACurrentMediaTime()-diskStart)*1000;
                    }else if(!self.paused&&!self.pipeFailed){
                        double retryAt=CACurrentMediaTime();double serverWait=TGServerWait(error);
                        if(serverWait>0){
                            self.waitUntil=MAX(self.waitUntil,retryAt+serverWait);self.pipeTuneStarted=0;self.pipeTuneNotBefore=self.waitUntil+10;self.pipeTuneLocked=YES;
                            [self.pipePending addObject:@(at)];self.pipeRetryDue[@(at)]=@(self.waitUntil);
                            NSLog(@"[MediaStable] respecting server wait %@",error);
                        }else if([error hasPrefix:@"FILE_REFERENCE_"]||[error isEqualToString:@"AUTH_KEY_DUPLICATED"]||[error isEqualToString:@"FILE_ID_INVALID"]){self.pipeFatal=error;}
                        else if(!opened){
                            // One failed connection must not destroy the good lanes.
                            self.pipeOpenFailures++;self.pipeTuneLocked=YES;
                            [self.lanes removeObject:lane];self.pipeTarget=MAX((NSUInteger)1,self.pipeTarget-1);
                            if(self.pipeTarget==1&&self.pipeOpenFailures>=4)self.pipeFailed=YES;
                            else{[self.pipePending addObject:@(at)];self.pipeRetryDue[@(at)]=@(retryAt+.5);}
                            NSLog(@"[MediaStable] open failure: retain %lu lanes target=%lu",(unsigned long)self.lanes.count,(unsigned long)self.pipeTarget);
                        }else if([error hasPrefix:@"AUTH_KEY_"]||[error hasPrefix:@"FILE_MIGRATE_"]||[error isEqualToString:@"LIMIT_INVALID"]||[error isEqualToString:@"OFFSET_INVALID"]){self.pipeFailed=YES;}
                        else{
                            NSUInteger retry=[self.pipeRetries[@(at)] unsignedIntegerValue];
                            if(retry<2){self.totalRetries++;self.pipeRetries[@(at)]=@(retry+1);[self.pipePending addObject:@(at)];self.pipeRetryDue[@(at)]=@(retryAt+(retry?1.5:.5));}
                            else self.pipeFailed=YES;
                            NSLog(@"[MediaStable] chunk offset=%llu attempt=%lu error=%@ rpc_ms=%.1f",(unsigned long long)at,(unsigned long)(retry+1),error,(end-connected)*1000);
                        }
                    }
                }
                [self pipelinePump:expected];
            }});
        }});
    }
}
- (BOOL)startPipeline:(uint64_t)expected {
    uint64_t start=self.offset;
    if(!self.parallelPrimed||self.parallelDisabled||self.manualWorkers==1||self.chunkCeiling!=MAX_CHUNK||self.desiredChunk!=MAX_CHUNK||start%MAX_CHUNK||expected-start<8ull*MAX_CHUNK)return NO;
    NSString *journal=TGJournal(self.path),*tmp=[journal stringByAppendingString:@".tmp"];
    if(!tgdl_checkpoint(self.file.fileDescriptor,journal.fileSystemRepresentation,tmp.fileSystemRepresentation,start,expected)){self.parallelDisabled=YES;return NO;}
    tgdl_init(&self->_ledger,start,expected);self.pipeCheckpoint=start;
    self.lanes=[NSMutableArray new];self.pipeTarget=self.manualWorkers?:4;self.pipeTarget=MIN((NSUInteger)8,self.pipeTarget);
    self.pipePending=[NSMutableArray new];self.pipeRetries=[NSMutableDictionary new];self.pipeRetryDue=[NSMutableDictionary new];
    double now=CACurrentMediaTime();self.pipeNext=start;self.pipeReceived=0;self.pipeMeasured=0;self.pipeStarted=now;self.pipeLogAt=now;self.pipeOwnerChecked=now;self.pipeTuneNotBefore=now+10;self.pipeTuneStarted=0;self.pipeTrial=NO;self.pipeTuneLocked=NO;self.pipeEMA=0;self.pipePeak=0;self.pipeDiskMs=0;self.pipeWakeAt=0;self.pipeActive=0;self.pipeOpenFailures=0;self.pipeFailed=NO;self.pipeDiskError=NO;self.pipeFatal=nil;self.waitUntil=0;
    self.pipeMode=YES;
    NSLog(@"[MediaStable] start dc=%u workers=%lu chunk=%u disk_window=%llu",self.dc,(unsigned long)self.pipeTarget,MAX_CHUNK,(unsigned long long)TGDL_WINDOW);
    [self pipelinePump:expected];return YES;
}

- (void)finish:(NSString *)error {
    if(self.finished)return;self.finished=YES;self.serialWakeToken++;
    [self closeLanes];[self.file closeFile];self.file=nil;
    if(!error&&!self.cancelled){
        NSDictionary *attrs=[[NSFileManager defaultManager] attributesOfItemAtPath:self.path error:NULL];
        if(!attrs||[attrs fileSize]!=[self.doc[@"size"] unsignedLongLongValue])error=@"Incomplete file";
        else if(![[NSFileManager defaultManager] moveItemAtPath:self.path toPath:self.finalPath error:NULL])error=@"Unable to finalize file";
    }
    if(self.cancelled){
        NSFileManager *fm=[NSFileManager defaultManager];[fm removeItemAtPath:self.path error:NULL];[fm removeItemAtPath:TGJournal(self.path) error:NULL];[fm removeItemAtPath:[TGJournal(self.path) stringByAppendingString:@".tmp"] error:NULL];
    }
    if(!error&&!self.cancelled)NSLog(@"[MediaStable] completed bytes=%llu average_KiBs=%.1f retries=%lu",(unsigned long long)(self.offset-self.transferOrigin),(self.offset-self.transferOrigin)/MAX(.001,CACurrentMediaTime()-self.transferStarted)/1024.0,(unsigned long)self.totalRetries);
    if(TGVideoIsVideo(self.doc))TGVideoDiag(@"download.finish",[NSString stringWithFormat:@"error=%d cancelled=%d offset=%llu expected=%llu play=%d",error!=nil,self.cancelled,(unsigned long long)self.offset,[self.doc[@"size"] unsignedLongLongValue],self.playAfterDownload]);
    TransferRelease(self);
    if(error&&!self.cancelled)NSLog(@"[MediaError] dc=%u offset=%llu reason=%@",self.dc,(unsigned long long)self.offset,error);
    dispatch_async(dispatch_get_main_queue(),^{
        self.running=NO;self.failure=error;
        if((!error||self.cancelled)&&Jobs()[self.key]==self){[Jobs() removeObjectForKey:self.key];UIViewController *c=self.originController;if(!error&&!self.cancelled&&!self.exportRequested&&TGAudioIsAudio(self.doc)&&[self.accountOwner isEqualToString:Owner()])TGAudioFileReady(self.finalPath,self.audioRequestDoc?:self.doc,c);else if(!error&&!self.cancelled&&self.playAfterDownload&&TGVideoIsVideo(self.doc)&&![self.doc[@"tgRoundVideo"] boolValue]&&[self.accountOwner isEqualToString:Owner()]&&c.view.window&&!c.presentedViewController&&(!c.navigationController||c.navigationController.topViewController==c)&&[UIApplication sharedApplication].applicationState==UIApplicationStateActive)TGVideoPlay(self.finalPath,c,self.doc);else if(self.cancelled)TGAudioFileFailed(self.audioRequestDoc?:self.doc);return;}
        if(self.cancelled||Jobs()[self.key]!=self||![error hasPrefix:@"FILE_REFERENCE_"]||[self.doc[@"tgRefreshed"] boolValue]){if(error)TGAudioFileFailed(self.audioRequestDoc?:self.doc);return;}
        NSDictionary *dialog=self.doc[@"tgOriginDialog"];uint32_t mid=[self.doc[@"tgOriginMessage"] unsignedIntValue];
        if(!dialog.count||!mid||mid>=INT32_MAX||!self.originController)return;
        self.refreshingReference=YES;
        [TGHistoryService fetchDialog:dialog beforeID:mid+1 completion:^(NSArray *rows,BOOL more,NSString *historyError){
            (void)more;
            self.refreshingReference=NO;
            if(self.cancelled||Jobs()[self.key]!=self)return;
            if(![self.accountOwner isEqualToString:Owner()])return;
            if(historyError){self.failure=historyError;NSLog(@"[MediaError] Reference lookup: %@",historyError);TGAudioFileFailed(self.audioRequestDoc?:self.doc);return;}
            for(NSDictionary *row in rows){
                if([row[@"id"] unsignedIntValue]!=mid)continue;
                NSDictionary *fresh=row[@"document"];
                if(![fresh[@"id"] isEqual:self.doc[@"id"]]||![fresh[@"access_hash"] isEqual:self.doc[@"access_hash"]]||![fresh[@"size"] isEqual:self.doc[@"size"]]||![fresh[@"file_reference"] isKindOfClass:[NSData class]]||![fresh[@"file_reference"] length])break;
                UIViewController *controller=self.originController;if(!controller)break;
                NSMutableDictionary *replacement=[(self.audioRequestDoc?:self.doc) mutableCopy];replacement[@"file_reference"]=fresh[@"file_reference"];replacement[@"dc_id"]=fresh[@"dc_id"]?:self.doc[@"dc_id"];replacement[@"tgRefreshed"]=@YES;if(self.playAfterDownload)replacement[@"tgPlayAfterDownload"]=@YES;if(self.exportRequested){if([row[@"tgNoForward"] boolValue]||[fresh[@"tg43Protected"] boolValue]){self.failure=@"Media export is restricted.";return;}replacement[@"tg106ExportOnly"]=@YES;}
                NSLog(@"[MediaError] Reference refreshed; resume existing partial file");
                TGOpenDocument(replacement,controller);return;
            }
            self.failure=@"FILE_REFERENCE_REFRESH_FAILED";TGAudioFileFailed(self.audioRequestDoc?:self.doc);
        }];
    });
}
- (void)step{@synchronized(self){if(self.stepQueued)return;self.stepQueued=YES;}dispatch_async(DocumentQueue(),^{@autoreleasepool{@synchronized(self){self.stepQueued=NO;}if(self.finished||self.pipeMode)return;if(self.cancelled){[self finish:@"Cancelled"];return;}if(self.paused){self.serialWakeToken++;[self closeLanes];TransferRelease(self);dispatch_async(dispatch_get_main_queue(),^{self.running=NO;if(!self.paused||self.cancelled){self.running=YES;[self step];}});return;}
if(!TransferAcquire(self))return;
if(!self.transferStarted){self.transferStarted=CACurrentMediaTime();self.transferOrigin=self.offset;}
if(self.waitUntil>CACurrentMediaTime()){
    self.bytesPerSecond=0;NSUInteger token=++self.serialWakeToken;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),DocumentQueue(),^{if(!self.finished&&token==self.serialWakeToken)[self step];});return;
}self.waitUntil=0;if(![self.accountOwner isEqualToString:Owner()]){[self finish:@"Account changed"];return;}CFTimeInterval started=CACurrentMediaTime();uint64_t expected=[self.doc[@"size"] unsignedLongLongValue];if(!self.tuningLoaded){self.manualWorkers=TGDownloadWorkers();self.windowMiB=TGDownloadWindow();self.tuningLoaded=YES;if(self.manualWorkers==1)self.parallelDisabled=YES;}
if(!self.chunkCeiling)self.chunkCeiling=MAX_CHUNK;if(!self.desiredChunk)self.desiredChunk=MAX_CHUNK;
// Keep the proven adaptive serial path as fallback.
if(self.offset==expected){[self finish:nil];return;}
if(self.offset>expected){[self finish:@"Invalid file offset"];return;}
if(self.parallelDisabled&&self.parallelRetryAt>0&&CACurrentMediaTime()>=self.parallelRetryAt&&self.manualWorkers!=1){self.parallelDisabled=NO;self.parallelRetryAt=0;}
if([self startPipeline:expected])return;
// Refill up to eight outstanding file requests on the dedicated session (six on shared).
// Commit only a complete, validated contiguous group. No sparse resume changes.
if(self.parallelPrimed&&self.manualWorkers!=1&&self.chunkCeiling==MAX_CHUNK&&self.desiredChunk==MAX_CHUNK&&self.offset%MAX_CHUNK==0&&expected-self.offset>=2ull*MAX_CHUNK&&CACurrentMediaTime()>=self.groupRetryAt){
    NSMutableData *data=[NSMutableData dataWithCapacity:8*1024*1024];NSString *groupError=nil;double groupStart=CACurrentMediaTime();
    if(GroupRPC(self.dc,self.doc,self.offset,expected,!self.groupWideDisabled,data,&groupError)){
        @try{[self.file writeData:data];}@catch(NSException *e){(void)e;@try{[self.file truncateFileAtOffset:self.offset];}@catch(NSException *ignored){(void)ignored;}[self finish:@"Disk write failed"];return;}
        self.offset+=data.length;double rate=data.length/MAX(.001,CACurrentMediaTime()-groupStart);self.bytesPerSecond=self.bytesPerSecond>0?self.bytesPerSecond*.7+rate*.3:rate;
        NSLog(@"[MediaStable] single-session group bytes=%lu KiBs=%.1f",(unsigned long)data.length,rate/1024.0);
        if(self.offset==expected)[self finish:nil];else [self step];return;
    }
    double wait=TGServerWait(groupError);if(wait>0){self.waitUntil=CACurrentMediaTime()+wait;[self step];return;}
    if([groupError hasPrefix:@"AUTH_KEY_"]||[groupError hasPrefix:@"FILE_REFERENCE_"]){[self finish:groupError];return;}
    self.groupWideDisabled=YES;self.groupRetryAt=CACurrentMediaTime()+5;NSLog(@"[MediaStable] single-session group unavailable: %@",groupError);
}
[self closeLanes];
unsigned requestChunk=ChooseChunk(self.offset,MIN(self.chunkCeiling,self.desiredChunk));
NSString *error=nil;TGDocChunk *chunk=[TGDocChunk new];uint8_t body[8192];TLWriter w;NSData *ref=self.doc[@"file_reference"];tl_writer_init(&w,body,sizeof(body));
BOOL opened=NO,retry=NO;uint32_t migration=0;double openMs=0,rpcMs=0;
if(!tl_write_u32(&w,TG266_WITHOUT_UPDATES)||!tl_write_u32(&w,TG25_GET_FILE)||!tl_write_u32(&w,0)||!tl_write_u32(&w,TG25_DOC)||!tl_write_u64(&w,[self.doc[@"id"] unsignedLongLongValue])||!tl_write_u64(&w,[self.doc[@"access_hash"] unsignedLongLongValue])||!tl_write_bytes(&w,ref.bytes,ref.length)||!tl_write_string(&w,"")||!tl_write_u64(&w,self.offset)||!tl_write_u32(&w,requestChunk))error=@"Invalid file location";
else (void)SerialRPC(self.dc,body,w.offset,chunk,&error,&migration,&retry,&opened,&openMs,&rpcMs);
BOOL smaller=TGTransferLimitError(error.UTF8String);
NSLog(@"[MediaPerf] dc=%u chunk=%u bytes=%lu open_ms=%.1f rpc_ms=%.1f ok=%d",self.dc,requestChunk,(unsigned long)chunk.data.length,openMs,rpcMs,error==nil);
double serverWait=TGServerWait(error);if(serverWait>0&&!self.cancelled){self.waitUntil=CACurrentMediaTime()+serverWait;NSLog(@"[MediaStable] respecting server wait %@",error);[self step];return;}
if([error hasPrefix:@"AUTH_KEY_"]||[error hasPrefix:@"FILE_REFERENCE_"]){[self finish:error];return;}
if(migration&&migration!=self.dc&&self.migrations++<2){self.dc=migration;self.parallelPrimed=NO;[self step];return;}if(error&&!self.cancelled&&smaller&&requestChunk>CHUNK){NSLog(@"[MediaRoute] limit downgrade from %u: %@",requestChunk,error);self.chunkCeiling=requestChunk/2;self.desiredChunk=self.chunkCeiling;[self step];return;}if(error&&retry&&self.retryCount++<2&&!self.cancelled){[self step];return;}if(error){[self finish:error];return;}self.retryCount=0;if(!chunk.data.length||chunk.data.length>requestChunk||chunk.data.length>expected-self.offset||(chunk.data.length<requestChunk&&self.offset+chunk.data.length<expected)){[self finish:@"Incomplete file"];return;}@try{[self.file writeData:chunk.data];}@catch(NSException *e){(void)e;@try{[self.file truncateFileAtOffset:self.offset];}@catch(NSException *ignored){(void)ignored;}[self finish:@"Disk write failed"];return;}self.offset+=chunk.data.length;self.parallelPrimed=YES;if(self.desiredChunk<self.chunkCeiling)self.desiredChunk=MIN(self.chunkCeiling,self.desiredChunk*2);double speed=chunk.data.length/MAX(.001,CACurrentMediaTime()-started);self.bytesPerSecond=self.bytesPerSecond>0?self.bytesPerSecond*.7+speed*.3:speed;if(self.offset==expected)[self finish:nil];else [self step];}});}
@end
static NSMutableDictionary *Jobs(void){static NSMutableDictionary *jobs;static dispatch_once_t once;dispatch_once(&once,^{jobs=[NSMutableDictionary new];});return jobs;}
static NSString *Owner(void){TGAuthKey auth={0};int64_t offset=0;if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){tg_auth_clear(&auth);return nil;}NSMutableString *owner=[NSMutableString string];for(unsigned i=0;i<8;i++)[owner appendFormat:@"%02x",(unsigned)auth.auth_key_id[i]];tg_auth_clear(&auth);return owner;}
static NSString *Key(NSDictionary *doc){return [NSString stringWithFormat:@"%@-%@-%@",doc[@"id"],doc[@"access_hash"],doc[@"size"]];}
static NSString *FinalPath(NSDictionary *doc,NSString *owner){if(!owner)return nil;NSString *root=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];return [[[[root stringByAppendingPathComponent:@"TelegramLegacy/Documents"] stringByAppendingPathComponent:owner] stringByAppendingPathComponent:Key(doc)] stringByAppendingPathComponent:doc[@"name"]];}
NSString *TGDocumentSize(uint64_t n){if(n>=1024ull*1024*1024)return [NSString stringWithFormat:@"%.2f GiB",n/1073741824.0];if(n>=1024*1024)return [NSString stringWithFormat:@"%.2f MiB",n/1048576.0];if(n>=1024)return [NSString stringWithFormat:@"%.1f KiB",n/1024.0];return [NSString stringWithFormat:@"%llu B",(unsigned long long)n];}
static NSString *activeOwner;
static BOOL ownerRead;
NSDictionary *TGDocumentStatus(NSDictionary *doc){if(!doc.count)return @{};if(!ownerRead){activeOwner=Owner();ownerRead=activeOwner!=nil;}TGDocJob *j=Jobs()[Key(doc)];uint64_t size=[doc[@"size"] unsignedLongLongValue];NSString *path=FinalPath(doc,activeOwner);NSDictionary *attrs=path&&(!j||j.failure)?[[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL]:nil;if(size&&[attrs fileSize]==size)return @{@"state":@"ready",@"progress":@1};if(j){if(j.cancelled)return @{ @"state":@"idle",@"progress":@0 };if(j.refreshingReference)return @{@"state":@"loading",@"progress":@(size?(double)j.offset/size:0),@"refreshing":@YES};if(j.failure)return @{@"state":@"failed",@"progress":@0,@"error":j.failure};return @{@"state":j.paused?@"paused":@"loading",@"progress":@(size?(double)j.offset/size:0),@"speed":@(j.queued||j.waitUntil>CACurrentMediaTime()?0:j.bytesPerSecond),@"queued":@(j.queued),@"wait":@(MAX(0,j.waitUntil-CACurrentMediaTime())),@"eta":@(j.queued||j.waitUntil>CACurrentMediaTime()?0:j.bytesPerSecond>0&&size>=j.offset?(size-j.offset)/j.bytesPerSecond:0)};}return @{@"state":@"idle",@"progress":@0};}
NSString *TGDocumentReadyPath(NSDictionary *doc){NSString *owner=Owner();if(!owner||!doc.count)return nil;NSString *path=FinalPath(doc,owner);uint64_t size=[doc[@"size"] unsignedLongLongValue];return size&&path&&[[[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil] fileSize]==size?path:nil;}
void TGOpenDocument(NSDictionary *doc,UIViewController *c){if(TGVideoIsVideo(doc))TGVideoDiag(@"document.open",[NSString stringWithFormat:@"bytes=%llu window=%d modal=%d",[doc[@"size"] unsignedLongLongValue],c.view.window!=nil,c.presentedViewController!=nil]);if(!doc.count)return;BOOL exportOnly=[doc[@"tg106ExportOnly"] boolValue];if(exportOnly&&!TGDocumentCanExport(doc))return;NSString *owner=Owner();if(!owner)return;if(![activeOwner isEqualToString:owner]){for(TGDocJob *old in [Jobs() allValues]){old.cancelled=YES;if(!old.running){old.running=YES;[old step];}else Nudge(old);}[Jobs() removeAllObjects];activeOwner=owner;ownerRead=YES;}NSString *key=Key(doc);NSString *path=FinalPath(doc,owner);uint64_t size=[doc[@"size"] unsignedLongLongValue];NSDictionary *attrs=[[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];if(size&&[attrs fileSize]==size){if(exportOnly)return;if([doc[@"tgRoundInlineOnly"] boolValue]&&[doc[@"tgRoundVideo"] boolValue])return;if(TGVideoIsVideo(doc)){TGVideoPlay(path,c,doc);return;}if(TGAudioIsAudio(doc)){TGAudioFileReady(path,doc,c);return;}if(TGDocumentCanExport(doc))TGDocumentExport(doc,c,NO);return;}TGDocJob *job=Jobs()[key];if(job&&(job.cancelled||job.refreshingReference))return;if(job&&!job.failure){if(exportOnly){job.exportRequested=YES;job.playAfterDownload=NO;job.originController=c;if(job.paused){job.paused=NO;if(!job.running){job.running=YES;[job step];}}return;}if([doc[@"tgPlayAfterDownload"] boolValue]){job.playAfterDownload=YES;job.originController=c;if(job.paused){job.paused=NO;if(!job.running){job.running=YES;[job step];}}return;}if(doc[@"tgAudioRequest"]){job.audioRequestDoc=doc;job.originController=c;if(job.paused){job.paused=NO;if(!job.running){job.running=YES;[job step];}}return;}if(job.paused){job.paused=NO;if(!job.running){job.running=YES;[job step];}}else{job.playAfterDownload=NO;job.paused=YES;Nudge(job);}return;}if(!size||size>INT64_MAX||(!job&&Jobs().count>=128)){UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Document" message:@"Invalid file size or too many download jobs." preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[c presentViewController:a animated:YES completion:nil];return;}NSString *dir=path.stringByDeletingLastPathComponent;NSFileManager *fm=[NSFileManager defaultManager];if(![fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:NULL])return;NSString *part=[dir stringByAppendingString:@".part"];
NSDictionary *partial=[fm attributesOfItemAtPath:part error:NULL];
if(partial&&(![partial[NSFileType] isEqual:NSFileTypeRegular]||[partial fileSize]>size)){if(![fm removeItemAtPath:part error:NULL])return;partial=nil;}
if(!partial&&![fm createFileAtPath:part contents:nil attributes:@{NSFilePosixPermissions:@0600,NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication}])return;
NSString *journal=TGJournal(part);uint64_t actual=[partial fileSize];
uint64_t resume=tgdl_resume(journal.fileSystemRepresentation,actual,size);
if(resume==size&&actual==size){if([fm moveItemAtPath:part toPath:path error:NULL]){[fm removeItemAtPath:journal error:NULL];if(exportOnly)return;if([doc[@"tgRoundInlineOnly"] boolValue]&&[doc[@"tgRoundVideo"] boolValue])return;if(TGVideoIsVideo(doc))TGVideoPlay(path,c,doc);else if(TGAudioIsAudio(doc))TGAudioFileReady(path,doc,c);else if(TGDocumentCanExport(doc))TGDocumentExport(doc,c,NO);return;}resume=0;}
resume=TGTransferResumeOffset(resume,size,TGDownloadWorkers()!=1);
NSDictionary *disk=[fm attributesOfFileSystemForPath:dir error:NULL];
NSNumber *freeBytes=disk[NSFileSystemFreeSize];
if(freeBytes && [freeBytes unsignedLongLongValue]<size-resume){
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Not enough storage" message:[NSString stringWithFormat:@"Required: %@. Available: %@.",TGDocumentSize(size-resume),TGDocumentSize([freeBytes unsignedLongLongValue])] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[c presentViewController:a animated:YES completion:nil];return;
}
job=[TGDocJob new];job.exportRequested=exportOnly;job.playAfterDownload=!exportOnly&&([doc[@"tgPlayAfterDownload"] boolValue]||(TGVideoIsVideo(doc)&&![doc[@"tgRoundVideo"] boolValue]));job.originController=c;job.accountOwner=owner;job.doc=doc;job.key=key;job.path=part;job.finalPath=path;job.offset=resume;job.dc=[doc[@"dc_id"] unsignedIntValue]?:tg_auth_home_dc();job.running=YES;Jobs()[key]=job;
TGDocJob *preparedJob=job;uint64_t preparedOffset=resume;
dispatch_async(DocumentQueue(),^{@autoreleasepool{
    if(preparedJob.cancelled){[preparedJob finish:@"Cancelled"];return;}
    preparedJob.file=[NSFileHandle fileHandleForWritingAtPath:part];
    if(!preparedJob.file){[preparedJob finish:@"Partial file open failed"];return;}
    if(!tgdl_seal(preparedJob.file.fileDescriptor,journal.fileSystemRepresentation,preparedOffset)){[preparedJob finish:@"Disk checkpoint failed"];return;}
    [[NSFileManager defaultManager] removeItemAtPath:[journal stringByAppendingString:@".tmp"] error:NULL];
    NSLog(@"[MediaRoute] full download dc=%u bytes=%llu resume=%llu",preparedJob.dc,(unsigned long long)size,(unsigned long long)preparedOffset);
    [preparedJob step];
}});}
void TGCancelDocument(NSDictionary *doc){TGDocJob *job=Jobs()[Key(doc)];if(!job){NSString *path=FinalPath(doc,Owner());if(path){NSString *part=[path.stringByDeletingLastPathComponent stringByAppendingString:@".part"];NSFileManager *fm=[NSFileManager defaultManager];[fm removeItemAtPath:part error:NULL];[fm removeItemAtPath:TGJournal(part) error:NULL];[fm removeItemAtPath:[TGJournal(part) stringByAppendingString:@".tmp"] error:NULL];}return;}if(job.failure){NSFileManager *fm=[NSFileManager defaultManager];[fm removeItemAtPath:job.path error:NULL];[fm removeItemAtPath:TGJournal(job.path) error:NULL];[fm removeItemAtPath:[TGJournal(job.path) stringByAppendingString:@".tmp"] error:NULL];[Jobs() removeObjectForKey:Key(doc)];return;}job.cancelled=YES;if(!job.running){job.running=YES;[job step];}else Nudge(job);}

// Main-thread only. Never unlink an active download or a server message.
BOOL TGDeleteDocumentCache(NSDictionary *doc){
    NSString *owner=Owner();
    if(!owner||!doc.count)return NO;
    TGDocJob *job=Jobs()[Key(doc)];
    if(job&&job.running)return NO;
    NSString *path=FinalPath(doc,owner);
    if(!path)return NO;
    NSFileManager *fm=[NSFileManager defaultManager];
    NSDictionary *attrs=[fm attributesOfItemAtPath:path error:NULL];
    if(![attrs[NSFileType] isEqual:NSFileTypeRegular]||[attrs fileSize]!=[doc[@"size"] unsignedLongLongValue])return NO;
    NSString *part=[path.stringByDeletingLastPathComponent stringByAppendingString:@".part"];
    if([fm fileExistsAtPath:part]&&![fm removeItemAtPath:part error:NULL])return NO;
    [fm removeItemAtPath:TGJournal(part) error:NULL];[fm removeItemAtPath:[TGJournal(part) stringByAppendingString:@".tmp"] error:NULL];
    if(![fm removeItemAtPath:path error:NULL])return NO;
    if(job){[job.file closeFile];[Jobs() removeObjectForKey:Key(doc)];}
    return YES;
}

// Streaming uses the same authenticated serial range path as documents.
// Standard HTTP byte ranges on a private loopback listener, for legacy AVPlayer.
#include <sys/socket.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <sys/time.h>
#include <errno.h>
#include <strings.h>
#include <stdlib.h>
#include <string.h>

// Strict single-range parser. Inclusive endpoints, 64-bit, no overflow.
static BOOL TGStreamNumber(const char **p,uint64_t *v){
    const char *s=*p;if(*s<'0'||*s>'9')return NO;uint64_t n=0;
    while(*s>='0'&&*s<='9'){unsigned d=(unsigned)(*s-'0');if(n>(UINT64_MAX-d)/10)return NO;n=n*10+d;s++;}
    *p=s;*v=n;return YES;
}
static BOOL TGStreamRange(const char *s,uint64_t total,uint64_t *lo,uint64_t *hi){
    if(!total||strncasecmp(s,"bytes=",6))return NO;s+=6;uint64_t a=0,b=0;
    if(*s=='-'){s++;if(!TGStreamNumber(&s,&b)||!b||*s)return NO;*lo=b>=total?0:total-b;*hi=total-1;return YES;}
    if(!TGStreamNumber(&s,&a)||*s!='-'||a>=total)return NO;s++;
    if(*s){if(!TGStreamNumber(&s,&b)||*s||b<a)return NO;}else b=total-1;
    *lo=a;*hi=MIN(b,total-1);return YES;
}
static BOOL TGStreamWrite(int fd,const void *bytes,size_t len){
    const uint8_t *p=bytes;while(len){ssize_t n=send(fd,p,len,0);if(n<0&&errno==EINTR)continue;if(n<=0)return NO;p+=n;len-=(size_t)n;}return YES;
}
static BOOL TGStreamText(int fd,NSString *text){NSData *d=[text dataUsingEncoding:NSUTF8StringEncoding];return TGStreamWrite(fd,d.bytes,d.length);}
#include <math.h>
@interface TGHTTPStream : NSObject
@property(nonatomic,strong) NSDictionary *doc;
@property(nonatomic,copy) NSString *owner;
@property(nonatomic,copy) NSString *token;
@property(nonatomic,copy) NSString *streamFilename;
@property(nonatomic,copy) NSString *streamMIME;
@property(nonatomic,weak) AVPlayerViewController *viewer;
- (void)offerLocalFallback:(NSString *)reason;
@property(nonatomic,strong) NSCache *cache;
@property(nonatomic,assign) int rangeFD;
@property(nonatomic,strong) NSMutableSet *diskRanges;
@property(nonatomic,assign) BOOL diskWriteFailed;
@property(nonatomic,assign) double lastReportedDuration;
- (NSData *)cachedRange:(uint64_t)base;
- (void)storeRange:(NSData *)data base:(uint64_t)base;
@property(nonatomic,strong) NSMutableDictionary *startupCache;
@property(atomic,assign) BOOL startupDone;
@property(atomic,assign) BOOL playerReady;
@property(nonatomic,assign) BOOL durationLogged;
@property(atomic,copy) NSString *startupStage;
@property(nonatomic,strong) UILabel *statusLabel;
@property(nonatomic,strong) dispatch_source_t listener;
@property(nonatomic,assign) uint64_t length;
@property(nonatomic,assign) uint32_t dc;
@property(atomic,assign) BOOL stopped;
@property(nonatomic,assign) BOOL playbackRegistered;
@property(atomic,assign) double lastProgress;
@property(atomic,assign) NSUInteger requests;
@property(atomic,copy) NSString *lastError;
@property(nonatomic,assign) NSUInteger clients;
@property(nonatomic,strong) NSMutableSet *clientFDs;
@property(nonatomic,assign) BOOL presented;
@property(nonatomic,assign) BOOL refreshed;
- (NSURL *)start;
- (void)stop;
- (void)serve:(int)fd;
- (void)watch;
- (NSData *)fetch:(uint64_t)base through:(uint64_t)end;
- (void)prepareIndex;
@end
static uint32_t TGMP4U32(const uint8_t *p){return ((uint32_t)p[0]<<24)|((uint32_t)p[1]<<16)|((uint32_t)p[2]<<8)|p[3];}
static uint64_t TGMP4U64(const uint8_t *p){return ((uint64_t)TGMP4U32(p)<<32)|TGMP4U32(p+4);}
@implementation TGHTTPStream
- (instancetype)init {
    if((self=[super init])){
        _rangeFD=-1;_diskRanges=[NSMutableSet new];
        NSString *path=[TGAccountTempDirectory() stringByAppendingPathComponent:@"tg-stream-XXXXXX"];
        char *name=strdup(path.fileSystemRepresentation);
        if(name){int fd=mkstemp(name);if(fd>=0){if(unlink(name)==0)_rangeFD=fd;else close(fd);}free(name);}
    }
    return self;
}
// Accessed only on DocumentQueue; the descriptor stays alive until all HTTP
// handlers release this stream. Never read uncommitted sparse file holes.
- (NSData *)cachedRange:(uint64_t)base {
    NSNumber *key=@(base);NSData *data=[self.cache objectForKey:key];if(data)return data;
    if(self.rangeFD<0||![self.diskRanges containsObject:key]||base>=self.length)return nil;
    NSUInteger length=(NSUInteger)MIN((uint64_t)MAX_CHUNK,self.length-base);
    NSMutableData *buf=[NSMutableData dataWithLength:length];size_t done=0;
    while(done<length){ssize_t n=pread(self.rangeFD,(uint8_t *)buf.mutableBytes+done,length-done,(off_t)(base+done));if(n<0&&errno==EINTR)continue;if(n<=0){[self.diskRanges removeObject:key];return nil;}done+=(size_t)n;}
    [self.cache setObject:buf forKey:key cost:buf.length];return buf;
}
- (void)storeRange:(NSData *)data base:(uint64_t)base {
    if(base>=self.length||data.length!=MIN((uint64_t)MAX_CHUNK,self.length-base))return;
    NSNumber *key=@(base);[self.cache setObject:data forKey:key cost:data.length];
    if(self.rangeFD<0||self.diskWriteFailed||[self.diskRanges containsObject:key])return;
    size_t done=0;while(done<data.length){ssize_t n=pwrite(self.rangeFD,(const uint8_t *)data.bytes+done,data.length-done,(off_t)(base+done));if(n<0&&errno==EINTR)continue;if(n<=0){self.diskWriteFailed=YES;return;}done+=(size_t)n;}
    [self.diskRanges addObject:key];
}
- (void)stop {
    @synchronized(self){if(self.stopped)return;self.stopped=YES;if(self.playbackRegistered){self.playbackRegistered=NO;TGPlaybackEnd();}}
    if(self.listener){dispatch_source_cancel(self.listener);self.listener=nil;}
    @synchronized(self){for(NSNumber *fd in self.clientFDs)shutdown(fd.intValue,SHUT_RDWR);}
    [self.cache removeAllObjects];
    @synchronized(self){[self.startupCache removeAllObjects];}
}
- (NSURL *)start {
    int fd=socket(AF_INET,SOCK_STREAM,0);if(fd<0)return nil;
    struct sockaddr_in addr;memset(&addr,0,sizeof(addr));addr.sin_len=sizeof(addr);addr.sin_family=AF_INET;addr.sin_addr.s_addr=htonl(INADDR_LOOPBACK);addr.sin_port=0;
    if(bind(fd,(struct sockaddr *)&addr,sizeof(addr))<0||listen(fd,8)<0){close(fd);return nil;}
    socklen_t n=sizeof(addr);if(getsockname(fd,(struct sockaddr *)&addr,&n)<0){close(fd);return nil;}
    int flags=fcntl(fd,F_GETFL,0);if(flags<0||fcntl(fd,F_SETFL,flags|O_NONBLOCK)<0){close(fd);return nil;}
    dispatch_queue_t q=dispatch_queue_create("com.telegramlegacy.stream.accept",DISPATCH_QUEUE_SERIAL);
    dispatch_source_t source=dispatch_source_create(DISPATCH_SOURCE_TYPE_READ,(uintptr_t)fd,0,q);if(!source){close(fd);return nil;}
    self.listener=source;__weak TGHTTPStream *weakSelf=self;
    dispatch_source_set_cancel_handler(source,^{close(fd);});
    dispatch_source_set_event_handler(source,^{
        TGHTTPStream *s=weakSelf;if(!s||s.stopped)return;
        for(;;){int client=accept(fd,NULL,NULL);if(client<0){if(errno==EINTR)continue;break;}
            int f=fcntl(client,F_GETFL,0);if(f>=0)(void)fcntl(client,F_SETFL,f&~O_NONBLOCK);
            int one=1;setsockopt(client,SOL_SOCKET,SO_NOSIGPIPE,&one,sizeof(one));struct timeval timeout={5,0};setsockopt(client,SOL_SOCKET,SO_RCVTIMEO,&timeout,sizeof(timeout));struct timeval sendTimeout={15,0};setsockopt(client,SOL_SOCKET,SO_SNDTIMEO,&sendTimeout,sizeof(sendTimeout));
            BOOL allow=NO;@synchronized(s){if(!s.stopped&&s.clients<6){s.clients++;[s.clientFDs addObject:@(client)];allow=YES;}}
            if(!allow){close(client);continue;}
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{[s serve:client];@synchronized(s){[s.clientFDs removeObject:@(client)];close(client);s.clients--;}}});
        }
    });
    @synchronized(self){if(!self.stopped){self.playbackRegistered=YES;TGPlaybackBegin();}}
    dispatch_resume(source);
    return [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%u/%@/%@",(unsigned)ntohs(addr.sin_port),self.token,self.streamFilename]];
}
- (BOOL)refreshReference {
    // Wait outside DocumentQueue/TGNetworkQueue; history completion runs on main.
    @synchronized(self){if(self.refreshed)return NO;self.refreshed=YES;}
    __block NSDictionary *original=nil;dispatch_sync(DocumentQueue(),^{original=self.doc;});
    NSDictionary *dialog=original[@"tgOriginDialog"];uint32_t mid=[original[@"tgOriginMessage"] unsignedIntValue];
    if(!dialog.count||!mid||mid>=INT32_MAX)return NO;
    dispatch_semaphore_t done=dispatch_semaphore_create(0);__block NSDictionary *replacement=nil;
    dispatch_async(dispatch_get_main_queue(),^{
        [TGHistoryService fetchDialog:dialog beforeID:mid+1 completion:^(NSArray *rows,BOOL more,NSString *error){(void)more;
            if(!error&&!self.stopped)for(NSDictionary *row in rows){NSDictionary *fresh=row[@"document"];
                if([row[@"id"] unsignedIntValue]==mid&&[fresh[@"id"] isEqual:original[@"id"]]&&[fresh[@"access_hash"] isEqual:original[@"access_hash"]]&&[fresh[@"size"] isEqual:original[@"size"]]&&[fresh[@"file_reference"] isKindOfClass:[NSData class]]&&[fresh[@"file_reference"] length]){NSMutableDictionary *d=[original mutableCopy];d[@"file_reference"]=fresh[@"file_reference"];d[@"dc_id"]=fresh[@"dc_id"]?:original[@"dc_id"]?:@(tg_auth_home_dc());replacement=d;break;}}
            dispatch_semaphore_signal(done);
        }];
    });
    if(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,15ll*NSEC_PER_SEC))||!replacement||self.stopped)return NO;
    dispatch_sync(DocumentQueue(),^{self.doc=replacement;self.dc=[replacement[@"dc_id"] unsignedIntValue]?:self.dc;});return YES;
}
- (NSData *)fetch:(uint64_t)base through:(uint64_t)end {
    if(self.stopped||base>=self.length)return nil;
    NSData *cached=nil;@synchronized(self){cached=self.startupCache[@(base)];}
    if(!cached)cached=[self.cache objectForKey:@(base)];if(cached)return cached;
    __block NSData *result=nil;__block NSString *reason=nil;__block uint32_t migration=0;
    // Preserve exclusive access to the existing parked media session.
    dispatch_sync(DocumentQueue(),^{@autoreleasepool{
        if(self.stopped)return;
        result=[self cachedRange:base];if(result)return;
        if(![self.owner isEqualToString:Owner()]){reason=@"Account changed";return;}
        // Read only the committed contiguous prefix, never holes in a sparse file.
        // Coordinator serializes this read with writes/truncation/finalization.
        uint64_t needed=MIN((uint64_t)MAX_CHUNK,self.length-base);
        NSString *local=FinalPath(self.doc,self.owner);
        NSDictionary *attrs=[[NSFileManager defaultManager] attributesOfItemAtPath:local error:NULL];
        if([attrs fileSize]!=self.length){
            local=nil;TGDocJob *job=activeTransfer;
            if(job&&[job.accountOwner isEqualToString:self.owner]&&[job.key isEqualToString:Key(self.doc)]&&base<=job.offset&&needed<=job.offset-base)local=job.path;
        }
        if(local&&needed){
            int fd=open(local.fileSystemRepresentation,O_RDONLY);
            if(fd>=0){NSMutableData *bytes=[NSMutableData dataWithLength:(NSUInteger)needed];size_t got=0;
                while(got<needed){ssize_t n=pread(fd,(uint8_t *)bytes.mutableBytes+got,(size_t)(needed-got),(off_t)(base+got));if(n<0&&errno==EINTR)continue;if(n<=0)break;got+=(size_t)n;}
                close(fd);if(got==needed){result=bytes;[self storeRange:result base:base];return;}
            }
        }
        // Use the proven rolling RPC path for sequential player reads. Small
        // probes and tail fragments still use one range, avoiding wasted data.
        uint64_t available=self.length-base;
        uint64_t requested=end>=base?end-base+1:0;
        NSUInteger parts=(NSUInteger)MIN(self.playerReady?4ull:2ull,MIN(available/MAX_CHUNK,requested/MAX_CHUNK));
        for(NSUInteger i=1;i<parts;i++){uint64_t at=base+(uint64_t)i*MAX_CHUNK;if([self.cache objectForKey:@(at)]||[self.diskRanges containsObject:@(at)]){parts=i;break;}}
        if(parts>=2&&!self.stopped){
            NSMutableData *batch=[NSMutableData new];NSString *groupError=nil;
            uint64_t cap=base+(uint64_t)parts*MAX_CHUNK;
            double begin=CACurrentMediaTime();
            if(GroupRPC(self.dc,self.doc,base,cap,NO,batch,&groupError)&&batch.length==(NSUInteger)(cap-base)){
                for(NSUInteger i=0;i<parts;i++){
                    NSData *piece=[batch subdataWithRange:NSMakeRange(i*MAX_CHUNK,MAX_CHUNK)];
                    [self storeRange:piece base:base+(uint64_t)i*MAX_CHUNK];
                    if(!i)result=piece;
                }
                NSLog(@"[VideoHTTP] rolling parts=%lu ms=%.1f",(unsigned long)parts,(CACurrentMediaTime()-begin)*1000);return;
            }
            NSLog(@"[VideoHTTP] rolling fallback: %@",groupError);
            if(TGServerWait(groupError)>0||[groupError hasPrefix:@"FILE_REFERENCE_"]||[groupError hasPrefix:@"AUTH_KEY_"]){reason=groupError;return;}
        }
        for(unsigned attempt=0;attempt<2&&!self.stopped;attempt++){
            NSDictionary *doc=self.doc;NSData *ref=doc[@"file_reference"];TGDocChunk *chunk=[TGDocChunk new];uint8_t body[8192];TLWriter w;tl_writer_init(&w,body,sizeof(body));
            reason=nil;migration=0;BOOL retry=NO,opened=NO;double openMs=0,rpcMs=0;
            if(!tl_write_u32(&w,TG266_WITHOUT_UPDATES)||!tl_write_u32(&w,TG25_GET_FILE)||!tl_write_u32(&w,0)||!tl_write_u32(&w,TG25_DOC)||!tl_write_u64(&w,[doc[@"id"] unsignedLongLongValue])||!tl_write_u64(&w,[doc[@"access_hash"] unsignedLongLongValue])||!tl_write_bytes(&w,ref.bytes,ref.length)||!tl_write_string(&w,"")||!tl_write_u64(&w,base)||!tl_write_u32(&w,MAX_CHUNK)){reason=@"Invalid video location";break;}
            if(!SerialRPC(self.dc,body,w.offset,chunk,&reason,&migration,&retry,&opened,&openMs,&rpcMs)&&!reason)reason=@"Media connection unavailable";
            if(!reason&&chunk.data.length==MIN((uint64_t)MAX_CHUNK,self.length-base)){result=chunk.data;[self storeRange:result base:base];break;}
            if(!reason)reason=@"Incomplete video range";
            if(migration&&migration!=self.dc){self.dc=migration;continue;}
            if(TGServerWait(reason)>0||[reason hasPrefix:@"FILE_REFERENCE_"]||[reason hasPrefix:@"AUTH_KEY_"]||(!retry&&opened))break;
        }
    }});
    if(result){self.lastProgress=CACurrentMediaTime();self.lastError=nil;return result;}
    if([reason hasPrefix:@"FILE_REFERENCE_"]&&[self refreshReference])return [self fetch:base through:end];
    self.lastError=reason?:@"Media range unavailable";NSLog(@"[VideoHTTP] offset=%llu error=%@",(unsigned long long)base,self.lastError);return nil;
}
// Read at most 16 bytes across aligned chunk boundaries. Pin the first chunk
// and moov chunks during startup so sequential reads cannot evict the index.
- (NSData *)indexBytes:(uint64_t)at count:(NSUInteger)count {
    if(at>self.length||count>self.length-at)return nil;
    NSMutableData *out=[NSMutableData dataWithCapacity:count];
    while(out.length<count&&!self.stopped){
        uint64_t pos=at+out.length,base=pos-pos%MAX_CHUNK;
        NSData *data=[self fetch:base through:base];if(!data)return nil;
        NSUInteger skip=(NSUInteger)(pos-base);if(skip>=data.length)return nil;
        NSUInteger n=MIN(count-out.length,data.length-skip);
        [out appendBytes:(const uint8_t *)data.bytes+skip length:n];
        if(base==0)@synchronized(self){if(!self.stopped)self.startupCache[@(base)]=data;}
    }
    return out.length==count?out:nil;
}
- (void)prepareIndex {
    self.startupStage=@"Locating MP4 index…";
    uint64_t pos=0;BOOL found=NO;
    // Walk top-level atom headers, skipping mdat payload without downloading it.
    // Bound speculative work; AVPlayer remains the authoritative parser.
    for(unsigned i=0;i<32&&!self.stopped&&pos<=self.length&&self.length-pos>=8;i++){@autoreleasepool{
        NSData *h=[self indexBytes:pos count:8];if(!h)break;
        const uint8_t *b=h.bytes;uint64_t length=TGMP4U32(b);uint32_t type=TGMP4U32(b+4);uint64_t header=8;
        if(length==1){NSData *ext=[self indexBytes:pos+8 count:8];if(!ext)break;length=TGMP4U64(ext.bytes);header=16;}
        else if(!length)length=self.length-pos;
        if(length<header||length>self.length-pos)break;
        if(type==0x6d6f6f76u){
            found=YES;self.startupStage=@"Loading video index…";
            uint64_t base=pos-pos%MAX_CHUNK,end=pos+length;
            // Bound pinned RAM, not playable file size. Larger indexes are
            // fetched on demand by the unchanged HTTP range server.
            if(end-base<=8ull*1024*1024){
                for(uint64_t off=base;off<end&&!self.stopped;off+=MAX_CHUNK){
                    NSData *piece=[self fetch:off through:off];if(!piece)break;
                    @synchronized(self){if(!self.stopped)self.startupCache[@(off)]=piece;}
                }
            }else{NSData *piece=[self fetch:base through:base];if(piece)@synchronized(self){if(!self.stopped)self.startupCache[@(base)]=piece;}}
            NSLog(@"[VideoHTTP] moov offset=%llu size=%llu",(unsigned long long)pos,(unsigned long long)length);break;
        }
        pos+=length;
    }}
    if(!found)NSLog(@"[VideoHTTP] index probe incomplete; standard range playback");
    self.startupStage=nil;self.startupDone=YES;
}
- (void)serve:(int)fd {
    char header[8193];size_t used=0;header[0]=0;
    while(used<sizeof(header)-1&&!self.stopped){ssize_t n=recv(fd,header+used,sizeof(header)-1-used,0);if(n<0&&errno==EINTR)continue;if(n<=0)return;used+=(size_t)n;header[used]=0;if(strstr(header,"\r\n\r\n"))break;}
    if(self.stopped||!strstr(header,"\r\n\r\n"))return;
    NSString *text=[[NSString alloc] initWithBytes:header length:used encoding:NSASCIIStringEncoding];if(!text)return;
    NSArray *lines=[text componentsSeparatedByString:@"\r\n"];NSArray *first=[lines.firstObject componentsSeparatedByString:@" "];
    if(first.count!=3||![first[1] isEqualToString:[NSString stringWithFormat:@"/%@/%@",self.token,self.streamFilename]]){TGStreamText(fd,@"HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");return;}
    BOOL head=[first[0] isEqualToString:@"HEAD"];if(!head&&![first[0] isEqualToString:@"GET"])return;
    uint64_t lo=0,hi=self.length-1;BOOL partial=NO;
    for(NSUInteger i=1;i<lines.count;i++){NSString *line=lines[i];if(!line.length)break;if([line rangeOfString:@"Range:" options:NSCaseInsensitiveSearch|NSAnchoredSearch].location!=NSNotFound){NSString *range=[[line substringFromIndex:6] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];if(head)continue;if(partial||!TGStreamRange(range.UTF8String?:"",self.length,&lo,&hi)){TGStreamText(fd,[NSString stringWithFormat:@"HTTP/1.1 416 Range Not Satisfiable\r\nContent-Range: bytes */%llu\r\nContent-Length: 0\r\nConnection: close\r\n\r\n",(unsigned long long)self.length]);return;}partial=YES;}}
    @synchronized(self){self.requests++;}
    NSMutableString *response=[NSMutableString stringWithFormat:@"HTTP/1.1 %@\r\nContent-Type: %@\r\nAccept-Ranges: bytes\r\nContent-Length: %llu\r\nConnection: close\r\nCache-Control: no-store\r\n",partial?@"206 Partial Content":@"200 OK",self.streamMIME,(unsigned long long)(hi-lo+1)];
    if(partial)[response appendFormat:@"Content-Range: bytes %llu-%llu/%llu\r\n",(unsigned long long)lo,(unsigned long long)hi,(unsigned long long)self.length];[response appendString:@"\r\n"];
    if(!TGStreamText(fd,response)||head)return;
    NSLog(@"[VideoHTTP] range=%llu-%llu total=%llu",(unsigned long long)lo,(unsigned long long)hi,(unsigned long long)self.length);
    for(uint64_t pos=lo;pos<=hi&&!self.stopped;){@autoreleasepool{
        uint64_t base=pos-pos%MAX_CHUNK;NSData *chunk=[self fetch:base through:hi];if(!chunk){NSLog(@"[VideoHTTP] incomplete range at=%llu end=%llu reason=%@",(unsigned long long)pos,(unsigned long long)hi,self.lastError);return;}
        NSUInteger skip=(NSUInteger)(pos-base);if(skip>=chunk.length)return;NSUInteger count=(NSUInteger)MIN((uint64_t)(chunk.length-skip),hi-pos+1);
        if(!count||!TGStreamWrite(fd,(const uint8_t *)chunk.bytes+skip,count))return;pos+=count;self.lastProgress=CACurrentMediaTime();
    }}
    if(!self.stopped)NSLog(@"[VideoHTTP] range finished %llu-%llu",(unsigned long long)lo,(unsigned long long)hi);
}
- (void)offerLocalFallback:(NSString *)reason {
    AVPlayerViewController *v=self.viewer;UIViewController *origin=v.presentingViewController;
    TGVideoDiagError(@"stream.fallback",v.player.currentItem.error);
    TGVideoDiag(@"stream.summary",[NSString stringWithFormat:@"requests=%lu status=%ld network_error=%d",(unsigned long)self.requests,(long)v.player.currentItem.status,self.lastError!=nil]);
    if([self.doc[@"tgRoundVideo"] boolValue]){[v.player pause];[self stop];return;}
    NSDictionary *doc=[self.doc copy];NSString *owner=[self.owner copy];
    [v.player pause];[self stop];
    if(!origin||v.isBeingDismissed||v.presentedViewController)return;
    NSLog(@"[VideoHTTP] Local fallback offered: %@",reason);
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Streaming unavailable" message:reason preferredStyle:UIAlertControllerStyleAlert];
    __weak UIViewController *weakOrigin=origin;
    [a addAction:[UIAlertAction actionWithTitle:@"Download and play" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){(void)action;
        [weakOrigin dismissViewControllerAnimated:YES completion:^{UIViewController *c=weakOrigin;if(!c.view.window||c.presentedViewController||![owner isEqualToString:Owner()])return;NSMutableDictionary *d=[doc mutableCopy];d[@"tgPlayAfterDownload"]=@YES;TGOpenDocument(d,c);}];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action){(void)action;[weakOrigin dismissViewControllerAnimated:YES completion:nil];}]];
    [v presentViewController:a animated:YES completion:nil];
}
- (void)watch {
    if(self.stopped)return;AVPlayerViewController *v=self.viewer;if(!v||(self.presented&&!v.presentingViewController)){[self stop];return;}
    AVPlayerItem *item=v.player.currentItem;self.playerReady=item.status==AVPlayerItemStatusReadyToPlay;NSString *failure=self.lastError;
    if([self.doc[@"tgRoundVideo"] boolValue]&&v.player.rate>0&&CMTimeGetSeconds(v.player.currentTime)>.05)TGVoicePlaybackStarted(self.doc);
    if(self.playerReady&&CMTIME_IS_NUMERIC(item.duration)){
        double d=CMTimeGetSeconds(item.duration), expected=[self.doc[@"duration"] doubleValue];
        if(!self.durationLogged||fabs(d-self.lastReportedDuration)>0.5){
            if(!self.durationLogged)TGVideoDiag(@"stream.ready",[NSString stringWithFormat:@"duration=%.3f expected=%.3f bytes=%llu",d,expected,(unsigned long long)self.length]);
            self.durationLogged=YES;self.lastReportedDuration=d;
            NSLog(@"[VideoHTTP] asset duration=%.3f metadata duration=%.3f total=%llu",d,expected,(unsigned long long)self.length);
            if(expected>0&&d+2<expected)NSLog(@"[VideoHTTP] duration mismatch; asset not yet confirmed complete");
            NSString *diagnostic=[NSString stringWithFormat:@"asset_duration=%.3f expected_duration=%.3f file_bytes=%llu\n",d,expected,(unsigned long long)self.length];
            NSString *logPath=[TGAccountTempDirectory() stringByAppendingPathComponent:@"TelegramLegacy-stream-duration.log"];
            [diagnostic writeToFile:logPath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        }
    }
    if(item.status==AVPlayerItemStatusFailed){self.statusLabel.hidden=NO;self.statusLabel.text=failure?:item.error.localizedDescription?:@"Video playback failed";[self offerLocalFallback:self.statusLabel.text];return;}
    if(item.status==AVPlayerItemStatusReadyToPlay&&(item.playbackLikelyToKeepUp||(!item.playbackBufferEmpty&&v.player.rate==0))&&!failure)self.statusLabel.hidden=YES;
    else{self.statusLabel.hidden=NO;self.statusLabel.text=failure?:self.startupStage?:(!self.requests?@"Opening video…":[NSString stringWithFormat:@"Buffering video… (%lu HTTP requests)",(unsigned long)self.requests]);}
    if(item.status!=AVPlayerItemStatusReadyToPlay&&CACurrentMediaTime()-self.lastProgress>35){self.statusLabel.hidden=NO;self.statusLabel.text=failure?:(!self.requests?@"Player did not request HTTP bytes":@"Video range timed out");[self offerLocalFallback:self.statusLabel.text];return;}
    __weak TGHTTPStream *weakSelf=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{[weakSelf watch];});
}
- (void)dealloc {if(_rangeFD>=0)close(_rangeFD);if(_playbackRegistered)TGPlaybackEnd();if(_listener)dispatch_source_cancel(_listener);}
@end
extern void TGInstallVideoInteractiveDismiss(AVPlayerViewController *controller);
@interface TGStreamPlayerController : AVPlayerViewController <UIGestureRecognizerDelegate>
@property(nonatomic,strong) TGHTTPStream *httpStream;
@end
@implementation TGStreamPlayerController

- (void)viewDidLoad {
    [super viewDidLoad];TGInstallVideoInteractiveDismiss(self);TGInstallVideoExportControls(self,self.httpStream.doc);
}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];TGInstallVideoExportControls(self,self.httpStream.doc);}
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if(self.isBeingDismissed||!self.presentingViewController){[self.player pause];[self.httpStream stop];}
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if(self.isBeingDismissed){[self.player pause];[self.httpStream stop];}
}
@end
static __weak TGHTTPStream *TGCurrentHTTPStream;
static void TGStopHTTPStream(void){[TGCurrentHTTPStream stop];TGCurrentHTTPStream=nil;}
void TGStreamDocument(NSDictionary *doc,UIViewController *controller){
    TGVideoDiag(@"stream.request",[NSString stringWithFormat:@"video=%d eligible=%d window=%d modal=%d bytes=%llu",TGVideoIsVideo(doc),TGVideoCanStream(doc),controller.view.window!=nil,controller.presentedViewController!=nil,[doc[@"size"] unsignedLongLongValue]]);
    if(!TGVideoIsVideo(doc)||!controller.view.window||controller.presentedViewController)return;
    if(!TGVideoCanStream(doc)){NSLog(@"[MediaRoute] unsupported native container; full download");NSMutableDictionary *d=[doc mutableCopy];if(![doc[@"tgRoundVideo"] boolValue])d[@"tgPlayAfterDownload"]=@YES;TGOpenDocument(d,controller);return;}
    NSString *owner=Owner();uint64_t size=[doc[@"size"] unsignedLongLongValue];if(!owner||!size||size>INT64_MAX)return;
    if(TGDocumentReadyPath(doc)){TGOpenDocument(doc,controller);return;}
    TGStopHTTPStream();TGHTTPStream *stream=[TGHTTPStream new];stream.clientFDs=[NSMutableSet new];TGCurrentHTTPStream=stream;stream.doc=[doc copy];stream.owner=owner;stream.length=size;stream.dc=[doc[@"dc_id"] unsignedIntValue]?:tg_auth_home_dc();stream.token=[[NSUUID UUID] UUIDString];NSString *ext=[[doc[@"name"] pathExtension] lowercaseString];stream.streamFilename=[ext isEqual:@"mov"]?@"video.mov":([ext isEqual:@"m4v"]?@"video.m4v":@"video.mp4");stream.streamMIME=[ext isEqual:@"mov"]?@"video/quicktime":@"video/mp4";stream.startupCache=[NSMutableDictionary new];stream.cache=[NSCache new];stream.cache.totalCostLimit=16*1024*1024;stream.cache.countLimit=32;stream.lastProgress=CACurrentMediaTime();
    NSURL *url=[stream start];if(!url){[stream stop];NSMutableDictionary *d=[doc mutableCopy];if(![doc[@"tgRoundVideo"] boolValue])d[@"tgPlayAfterDownload"]=@YES;TGOpenDocument(d,controller);return;}
    TGStreamPlayerController *viewer=[TGStreamPlayerController new];viewer.httpStream=stream;stream.viewer=viewer;viewer.showsPlaybackControls=YES;viewer.modalPresentationStyle=UIModalPresentationOverFullScreen;
    static char streamKey;objc_setAssociatedObject(viewer,&streamKey,stream,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [controller presentViewController:viewer animated:YES completion:^{stream.presented=YES;UILabel *status=[[UILabel alloc] initWithFrame:CGRectMake(20,0,viewer.view.bounds.size.width-40,60)];status.center=CGPointMake(CGRectGetMidX(viewer.view.bounds),CGRectGetMidY(viewer.view.bounds));status.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleTopMargin|UIViewAutoresizingFlexibleBottomMargin;status.textAlignment=NSTextAlignmentCenter;status.textColor=[UIColor whiteColor];status.numberOfLines=3;status.font=[UIFont systemFontOfSize:15];status.text=@"Opening video…";[viewer.view addSubview:status];stream.statusLabel=status;[stream watch];
        stream.startupDone=YES;stream.lastProgress=CACurrentMediaTime();
        AVURLAsset *asset=[AVURLAsset URLAssetWithURL:url options:@{AVURLAssetPreferPreciseDurationAndTimingKey:@YES}];
        viewer.player=[AVPlayer playerWithPlayerItem:[AVPlayerItem playerItemWithAsset:asset]];[viewer.player play];}];
}

// Main-thread transition: stop playback/transfer; never select a different owner here.
void TGDocumentsStopForAccountTransition(void){
    TGStopHTTPStream();
    for(TGDocJob *job in [Jobs() allValues]){
        if(job.failure||job.finished)continue;
        job.paused=YES;
        if(job.running)Nudge(job);
    }
}

// Export runs only after the existing document transfer has verified the full size.
// It never launches the player, re-encodes the video, or exports a partial file.
NSDictionary *TGDocumentExportOrigin(NSDictionary *doc,NSDictionary *row,NSDictionary *dialog){
    if(![doc isKindOfClass:[NSDictionary class]]||!doc.count)return nil;
    NSMutableDictionary *d=[doc mutableCopy];
    if([row[@"tgNoForward"] boolValue]||[dialog[@"peer"][@"noforwards"] boolValue])d[@"tg106ExportBlocked"]=@YES;
    if(row[@"id"])d[@"tgOriginMessage"]=row[@"id"];
    if(dialog[@"peerKey"]&&dialog[@"peer"])d[@"tgOriginDialog"]=@{@"peerKey":dialog[@"peerKey"],@"peer":dialog[@"peer"]};
    return d;
}
BOOL TGDocumentCanExport(NSDictionary *doc){
    if(![doc isKindOfClass:[NSDictionary class]]||![doc[@"id"] unsignedLongLongValue]||![doc[@"size"] unsignedLongLongValue]||[doc[@"size"] unsignedLongLongValue]>INT64_MAX)return NO;
    if([doc[@"tg106ExportBlocked"] boolValue]||[doc[@"tgOriginDialog"][@"peer"][@"noforwards"] boolValue]||[doc[@"tg43Protected"] boolValue]||[doc[@"tg106Sticker"] boolValue]||doc[@"tg45StickerKind"]||[doc[@"tgStaticSticker"] boolValue]||doc[@"tgSticker"]||doc[@"tgStickerSet"])return NO;
    NSString *name=doc[@"name"];return [name isKindOfClass:[NSString class]]&&name.length&&[name isEqualToString:name.lastPathComponent]&&![name hasPrefix:@"."]&&[name rangeOfCharacterFromSet:[NSCharacterSet controlCharacterSet]].location==NSNotFound;
}
static BOOL TG106Visible(UIViewController *c,NSString *owner){
    return c&&c.view.window&&!c.isBeingDismissed&&(!c.navigationController||c.navigationController.topViewController==c)&&[owner isEqualToString:Owner()];
}
static void TG106Notice(UIViewController *c,NSString *title,NSString *message){
    if(!c.view.window||c.presentedViewController)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[c presentViewController:a animated:YES completion:nil];
}
static NSString *TG106ExportName(NSDictionary *doc){
    NSString *name=doc[@"name"];
    if(!name.pathExtension.length){
        NSDictionary *extensions=@{@"video/mp4":@"mp4",@"video/quicktime":@"mov",@"video/webm":@"webm",@"video/x-matroska":@"mkv",@"video/3gpp":@"3gp",@"video/x-msvideo":@"avi",@"video/avi":@"avi",@"video/mpeg":@"mpeg",@"video/x-ms-wmv":@"wmv",@"video/x-flv":@"flv",@"image/gif":@"gif",@"application/pdf":@"pdf",@"audio/mpeg":@"mp3"};
        NSString *mime=[doc[@"mime_type"] isKindOfClass:[NSString class]]?[doc[@"mime_type"] lowercaseString]:@"";NSString *ext=extensions[mime];if(ext.length)name=[name stringByAppendingPathExtension:ext];
    }
    // Leave space below the filesystem limit for collision suffixes (UTF-8).
    if([name lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>180){
        NSString *ext=name.pathExtension;name=[NSString stringWithFormat:@"file-%@",doc[@"id"]];
        if(ext.length&&[ext lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<24)name=[name stringByAppendingPathExtension:ext];
    }
    return name;
}
static dispatch_queue_t TG106ExportQueue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("com.telegramlegacy.export",DISPATCH_QUEUE_SERIAL);});return q;}
// iOS 8 exposes document handlers separately from UIActivity share extensions.
// Keep the native share sheet and add a bridge to the registered Open In handlers.
static NSString * const TG108OpenActivityType=@"com.telegramlegacy.open-in";
static char TG108ToastKey,TG108DocumentSessionKey;
static void TG108Toast(UIViewController *c,NSString *owner,NSString *message){
    UIWindow *window=c.isViewLoaded?c.view.window:nil;if(!window)window=[UIApplication sharedApplication].keyWindow;
    if(!window||![owner isEqualToString:Owner()]||[UIApplication sharedApplication].applicationState!=UIApplicationStateActive||!message.length)return;
    UIView *old=objc_getAssociatedObject(window,&TG108ToastKey);[old removeFromSuperview];
    UILabel *toast=[UILabel new];toast.text=message;toast.textColor=[UIColor whiteColor];toast.font=[UIFont boldSystemFontOfSize:15];
    toast.textAlignment=NSTextAlignmentCenter;toast.backgroundColor=[UIColor colorWithWhite:.12 alpha:.94];toast.layer.cornerRadius=12;toast.clipsToBounds=YES;toast.userInteractionEnabled=NO;
    CGRect b=window.bounds;CGFloat w=MIN(MAX(120,CGRectGetWidth(b)-32),MAX(152,[message sizeWithAttributes:@{NSFontAttributeName:toast.font}].width+36));
    toast.frame=CGRectMake((CGRectGetWidth(b)-w)*.5,MAX(12,CGRectGetHeight(b)-108),w,42);
    toast.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin|UIViewAutoresizingFlexibleRightMargin|UIViewAutoresizingFlexibleTopMargin;
    [window addSubview:toast];objc_setAssociatedObject(window,&TG108ToastKey,toast,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,message);
    __weak UIWindow *weakWindow=window;__weak UILabel *weakToast=toast;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        UIWindow *w=weakWindow;UILabel *t=weakToast;if(!w||!t||objc_getAssociatedObject(w,&TG108ToastKey)!=t)return;
        [UIView animateWithDuration:.18 animations:^{t.alpha=0;} completion:^(BOOL done){(void)done;[t removeFromSuperview];if(objc_getAssociatedObject(w,&TG108ToastKey)==t)objc_setAssociatedObject(w,&TG108ToastKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}];
    });
}
static void TG108DeleteStage(NSString *stage){
    if(!stage.length)return;
    dispatch_async(TG106ExportQueue(),^{[[NSFileManager defaultManager] removeItemAtPath:stage error:nil];});
}
static NSString *TG108DocumentUTI(NSURL *url,NSDictionary *doc){
    NSString *ext=url.pathExtension.lowercaseString;
    NSDictionary *types=@{@"mp4":@"public.mpeg-4",@"m4v":@"com.apple.m4v-video",@"mov":@"com.apple.quicktime-movie",@"mkv":@"org.matroska.mkv",@"webm":@"org.videolan.webm",@"avi":@"public.avi",@"mpg":@"public.mpeg",@"mpeg":@"public.mpeg",@"3gp":@"public.3gpp",@"wmv":@"com.microsoft.windows-media-wmv",@"flv":@"com.adobe.flv"};
    NSString *type=types[ext];if(type)return type;
    // Resolve from the actual file extension before consulting MIME, preserving identity.
    CFStringRef value=ext.length?UTTypeCreatePreferredIdentifierForTag(kUTTagClassFilenameExtension,(__bridge CFStringRef)ext,NULL):NULL;
    type=CFBridgingRelease(value);
    if(type.length&&![type hasPrefix:@"dyn."])return type;
    NSString *mime=[doc[@"mime_type"] isKindOfClass:[NSString class]]?doc[@"mime_type"]:nil;
    value=mime.length?UTTypeCreatePreferredIdentifierForTag(kUTTagClassMIMEType,(__bridge CFStringRef)mime,NULL):NULL;
    NSString *mimeType=CFBridgingRelease(value);
    return mimeType.length&&![mimeType hasPrefix:@"dyn."]?mimeType:type;
}
@interface TG108OpenActivity:UIActivity
@property(nonatomic,strong) NSURL *fileURL;
@end
@implementation TG108OpenActivity
+ (UIActivityCategory)activityCategory{return UIActivityCategoryAction;}
- (NSString *)activityType{return TG108OpenActivityType;}
- (NSString *)activityTitle{return @"Open in…";}
- (UIImage *)activityImage{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(44,44),NO,0);
    CGContextRef ctx=UIGraphicsGetCurrentContext();CGContextSetStrokeColorWithColor(ctx,[UIColor blackColor].CGColor);CGContextSetLineWidth(ctx,2.5);CGContextSetLineCap(ctx,kCGLineCapRound);CGContextSetLineJoin(ctx,kCGLineJoinRound);
    CGContextMoveToPoint(ctx,30,24);CGContextAddLineToPoint(ctx,30,35);CGContextAddLineToPoint(ctx,9,35);CGContextAddLineToPoint(ctx,9,14);CGContextAddLineToPoint(ctx,20,14);CGContextStrokePath(ctx);
    CGContextMoveToPoint(ctx,20,25);CGContextAddLineToPoint(ctx,35,10);CGContextMoveToPoint(ctx,24,10);CGContextAddLineToPoint(ctx,35,10);CGContextAddLineToPoint(ctx,35,21);CGContextStrokePath(ctx);
    UIImage *image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();return image;
}
- (BOOL)canPerformWithActivityItems:(NSArray *)items{
    for(id item in items)if([item isKindOfClass:[NSURL class]]&&[item isFileURL]&&[item isEqual:self.fileURL])return YES;
    return NO;
}
- (void)prepareWithActivityItems:(NSArray *)items{(void)items;}
- (void)performActivity{[self activityDidFinish:YES];}
@end
@interface TG108DocumentSession:NSObject<UIDocumentInteractionControllerDelegate>
@property(nonatomic,weak) UIViewController *host;
@property(nonatomic,strong) UIDocumentInteractionController *interaction;
@property(nonatomic,copy) NSString *stage;
@property(nonatomic,copy) NSString *owner;
@property(nonatomic) BOOL sending,handedOff,finished;
- (void)finish;
@end
@implementation TG108DocumentSession
- (void)finish{
    if(self.finished)return;self.finished=YES;
    NSString *stage=self.stage;self.stage=nil;
    self.interaction.delegate=nil;self.interaction=nil;
    UIViewController *host=self.host;
    if(host&&objc_getAssociatedObject(host,&TG108DocumentSessionKey)==self)objc_setAssociatedObject(host,&TG108DocumentSessionKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    TG108DeleteStage(stage);
}
- (void)dealloc{TG108DeleteStage(_stage);}
- (void)documentInteractionController:(UIDocumentInteractionController *)controller willBeginSendingToApplication:(NSString *)application{
    (void)controller;(void)application;self.sending=YES;
}
- (void)documentInteractionController:(UIDocumentInteractionController *)controller didEndSendingToApplication:(NSString *)application{
    (void)controller;(void)application;self.sending=NO;self.handedOff=YES;
    // UIKit has handed off the document. Retain the staging link through the transition.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,30*NSEC_PER_SEC),dispatch_get_main_queue(),^{[self finish];});
}
- (void)documentInteractionControllerDidDismissOpenInMenu:(UIDocumentInteractionController *)controller{
    (void)controller;
    // Some iOS versions dismiss the picker before the handoff delegate arrives.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(!self.sending&&!self.handedOff)[self finish];});
}
@end
static void TG108OpenIn(UIViewController *c,NSString *owner,NSString *stage,NSURL *url,NSDictionary *doc,NSUInteger attempt){
    if(!TG106Visible(c,owner)||!TGDocumentCanExport(doc)){TG108DeleteStage(stage);return;}
    if(c.presentedViewController){
        if(attempt>=20){TG108DeleteStage(stage);return;}
        __weak UIViewController *weak=c;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TG108OpenIn(weak,owner,stage,url,doc,attempt+1);});return;
    }
    if(![[NSFileManager defaultManager] fileExistsAtPath:url.path]){TG108DeleteStage(stage);TG106Notice(c,@"Open failed",@"The exported file is no longer available.");return;}
    TG108DocumentSession *existing=objc_getAssociatedObject(c,&TG108DocumentSessionKey);
    if(existing&&!existing.finished){
        if(existing.sending){TG108DeleteStage(stage);TG106Notice(c,@"Open in",@"Another file is being handed off. Try again.");return;}
        [existing.interaction dismissMenuAnimated:NO];[existing finish];
    }
    TG108DocumentSession *session=[TG108DocumentSession new];session.host=c;session.stage=stage;session.owner=owner;
    session.interaction=[UIDocumentInteractionController interactionControllerWithURL:url];session.interaction.delegate=session;session.interaction.name=url.lastPathComponent;
    NSString *uti=TG108DocumentUTI(url,doc);if(uti.length)session.interaction.UTI=uti;
    objc_setAssociatedObject(c,&TG108DocumentSessionKey,session,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CGRect anchor=CGRectMake(CGRectGetMidX(c.view.bounds),CGRectGetMidY(c.view.bounds),1,1);
    BOOL shown=[session.interaction presentOpenInMenuFromRect:anchor inView:c.view animated:YES];
    if(!shown){[session finish];TG106Notice(c,@"No compatible app",@"Install or open an app that supports this file type, such as VLC for videos.");}
}
static void TG108ShareResult(UIViewController *c,NSString *owner,NSString *type,BOOL completed,NSError *error,NSUInteger attempt){
    if(!TG106Visible(c,owner))return;
    if(c.presentedViewController){
        if(attempt>=20)return;
        __weak UIViewController *weak=c;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TG108ShareResult(weak,owner,type,completed,error,attempt+1);});return;
    }
    if(error){TG106Notice(c,@"Share failed",error.localizedDescription);return;}
    if(!completed)return;
    if([type isEqualToString:UIActivityTypeSaveToCameraRoll])TG108Toast(c,owner,@"Saved to Camera Roll");
    else if([type.lowercaseString rangeOfString:@"filza"].location!=NSNotFound&&type.length)TG108Toast(c,owner,@"Saved to Filza");
}

static void TG106Deliver(NSDictionary *doc,UIViewController *c,NSString *owner,BOOL saveLocal){
    if(!TG106Visible(c,owner)||c.presentedViewController||!TGDocumentCanExport(doc))return;
    NSString *source=TGDocumentReadyPath(doc);if(!source){TG106Notice(c,@"Export failed",@"The downloaded file is no longer available. Please retry.");return;}
    NSString *name=TG106ExportName(doc),*root=saveLocal?[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES) firstObject] stringByAppendingPathComponent:@"Exports"]:TGAccountTempDirectory();
    if(!root.length)return;
    NSString *stage=[root stringByAppendingPathComponent:[@".tg-export-" stringByAppendingString:[[NSUUID UUID] UUIDString]]];
    __weak UIViewController *weak=c;
    dispatch_async(TG106ExportQueue(),^{
        NSFileManager *fm=[NSFileManager new];NSError *error=nil;NSString *target=nil;
        NSDictionary *attrs=[fm attributesOfItemAtPath:source error:&error];
        BOOL ok=[attrs[NSFileType] isEqual:NSFileTypeRegular]&&[attrs fileSize]==[doc[@"size"] unsignedLongLongValue];
        if(ok)ok=[fm createDirectoryAtPath:stage withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:&error];
        NSString *staged=[stage stringByAppendingPathComponent:name];
        if(ok){if(!saveLocal&&link(source.fileSystemRepresentation,staged.fileSystemRepresentation)==0)ok=YES;else ok=[fm copyItemAtPath:source toPath:staged error:&error];}
        if(ok)ok=[[[fm attributesOfItemAtPath:staged error:&error] objectForKey:NSFileSize] unsignedLongLongValue]==[doc[@"size"] unsignedLongLongValue];
        if(ok&&saveLocal){
            target=[root stringByAppendingPathComponent:name];NSUInteger sequence=2;
            while([fm fileExistsAtPath:target]&&sequence<10000){NSString *base=[NSString stringWithFormat:@"%@-%lu",name.stringByDeletingPathExtension,(unsigned long)sequence++];if(name.pathExtension.length)base=[base stringByAppendingPathExtension:name.pathExtension];target=[root stringByAppendingPathComponent:base];}
            // Do not overwrite an existing export. moveItem fails if the name already exists.
            ok=[owner isEqualToString:Owner()]&&[fm moveItemAtPath:staged toPath:target error:&error];
        }else if(ok)target=staged;
        if(!ok||saveLocal)[fm removeItemAtPath:stage error:nil];
        NSString *failure=error.localizedDescription?:@"File unavailable or insufficient storage.";
        dispatch_async(dispatch_get_main_queue(),^{
            UIViewController *v=weak;
            if(saveLocal&&ok){TG108Toast(v,owner,@"File saved");return;}
            if(!TG106Visible(v,owner)||v.presentedViewController){if(!saveLocal)dispatch_async(TG106ExportQueue(),^{[[NSFileManager defaultManager] removeItemAtPath:stage error:nil];});return;}
            if(!ok){TG106Notice(v,@"Export failed",failure);return;}
            NSURL *url=[NSURL fileURLWithPath:target];TG108OpenActivity *open=[TG108OpenActivity new];open.fileURL=url;
            UIActivityViewController *share=[[UIActivityViewController alloc]initWithActivityItems:@[url] applicationActivities:@[open]];
            share.popoverPresentationController.sourceView=v.view;share.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(v.view.bounds),CGRectGetMidY(v.view.bounds),1,1);
            share.completionWithItemsHandler=^(NSString *type,BOOL completed,NSArray *items,NSError *activityError){
                (void)items;
                if(completed&&!activityError&&[type isEqualToString:TG108OpenActivityType]){
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TG108OpenIn(weak,owner,stage,url,doc,0);});
                    return; // Open In takes ownership of the verified staging file.
                }
                TG108DeleteStage(stage);
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TG108ShareResult(weak,owner,type,completed,activityError,0);});
            };
            [v presentViewController:share animated:YES completion:nil];
        });
    });
}
@interface TG106ExportWait:NSObject
@property(nonatomic,weak) UIViewController *controller;
@property(nonatomic,strong) UIAlertController *alert;
@property(nonatomic,copy) NSDictionary *doc;
@property(nonatomic,copy) NSString *owner;
@property(nonatomic) BOOL saveLocal;
@property(nonatomic) BOOL stopped;
- (void)poll;
@end
@implementation TG106ExportWait
- (void)poll{
    UIViewController *c=self.controller;
    if(self.stopped||!TG106Visible(c,self.owner)||c.presentedViewController!=self.alert)return;
    NSDictionary *state=TGDocumentStatus(self.doc);
    NSString *status=state[@"state"];
    BOOL ready=[status isEqual:@"ready"],failed=[status isEqual:@"failed"]||[status isEqual:@"idle"];
    if(ready||failed){self.stopped=YES;[c dismissViewControllerAnimated:YES completion:^{if(!TG106Visible(c,self.owner))return;if(ready)TG106Deliver(self.doc,c,self.owner,self.saveLocal);else TG106Notice(c,@"Download failed",state[@"error"]?:@"Please retry the export.");}];return;}
    self.alert.message=[NSString stringWithFormat:@"%@ · %.0f%%",[status isEqual:@"paused"]?@"Paused":@"Downloading original file",MAX(0,MIN(1,[state[@"progress"] doubleValue]))*100];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,500*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self poll];});
}
@end
void TGDocumentExport(NSDictionary *doc,UIViewController *c,BOOL saveLocal){
    NSString *owner=Owner();if(!TG106Visible(c,owner)||c.presentedViewController||!TGDocumentCanExport(doc))return;
    if(TGDocumentReadyPath(doc)){TG106Deliver(doc,c,owner,saveLocal);return;}
    NSMutableDictionary *download=[doc mutableCopy];download[@"tg106ExportOnly"]=@YES;
    TGOpenDocument(download,c);if(c.presentedViewController)return;
    TG106ExportWait *wait=[TG106ExportWait new];wait.controller=c;wait.owner=owner;wait.doc=doc;wait.saveLocal=saveLocal;
    wait.alert=[UIAlertController alertControllerWithTitle:saveLocal?@"Save to file":@"Share file" message:@"Downloading original file…" preferredStyle:UIAlertControllerStyleAlert];
    __weak TG106ExportWait *weakWait=wait;
    [wait.alert addAction:[UIAlertAction actionWithTitle:@"Continue in background" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a){(void)a;weakWait.stopped=YES;}]];
    [c presentViewController:wait.alert animated:YES completion:^{[wait poll];}];
}
