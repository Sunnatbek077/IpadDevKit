#import "TGAnimatedSticker53145.h"
#import "TGVideo.h"
#import "TGReadState.h"
#import "TGDocument.h"
#import "TGAccountScope.h"
#import <objc/runtime.h>
#import <AVKit/AVKit.h>
#import <AVFoundation/AVFoundation.h>
#include <math.h>
#import "TGVideoDiagnostics.h"
#import <mach/mach.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
#include <errno.h>

// Bounded, local-only log. No document names, paths, IDs, URLs or auth data.
void TGVideoDiag(NSString *event, NSString *fields) {
    static dispatch_queue_t queue; static dispatch_once_t once;
    dispatch_once(&once, ^{ queue=dispatch_queue_create("com.telegramlegacy.video.diagnostics", DISPATCH_QUEUE_SERIAL); });
    NSString *line=[NSString stringWithFormat:@"%.3f %@ %@",[[NSDate date] timeIntervalSince1970],event,fields?:@""];
    if(line.length>900)line=[line substringToIndex:900];
    line=[[line stringByReplacingOccurrencesOfString:@"\n" withString:@" "] stringByReplacingOccurrencesOfString:@"\r" withString:@" "];
    dispatch_async(queue, ^{ @autoreleasepool {
        NSString *path=[NSHomeDirectory() stringByAppendingPathComponent:@"Library/TelegramLegacy-video.log"];
        mach_task_basic_info_data_t info; mach_msg_type_number_t count=MACH_TASK_BASIC_INFO_COUNT;
        kern_return_t kr=task_info(mach_task_self(),MACH_TASK_BASIC_INFO,(task_info_t)&info,&count);
        NSString *entry=[line stringByAppendingFormat:@" rss_bytes=%llu\n",kr==KERN_SUCCESS?(unsigned long long)info.resident_size:0ULL];
        NSData *data=[entry dataUsingEncoding:NSUTF8StringEncoding];
        struct stat st; if(stat(path.fileSystemRepresentation,&st)==0 && st.st_size+(off_t)data.length>256*1024){
            NSString *old=[path stringByAppendingString:@".1"];
            if(rename(path.fileSystemRepresentation,old.fileSystemRepresentation)!=0)return;
        }
        int fd=open(path.fileSystemRepresentation,O_WRONLY|O_CREAT|O_APPEND,0600); if(fd<0)return;
        const char *b=data.bytes; size_t left=data.length; while(left){ssize_t n=write(fd,b,left);if(n<0&&errno==EINTR)continue;if(n<=0)break;b+=n;left-=(size_t)n;} close(fd);
    }});
}
void TGVideoDiagError(NSString *event,NSError *error){
    TGVideoDiag(event,[NSString stringWithFormat:@"domain=%@ code=%ld underlying_domain=%@ underlying_code=%ld",error.domain?:@"none",(long)error.code,[(NSError *)error.userInfo[NSUnderlyingErrorKey] domain]?:@"none",(long)[(NSError *)error.userInfo[NSUnderlyingErrorKey] code]]);
}

#include "TGTransferPolicy.h"
void TGVideoMetadata(NSDictionary *media,NSMutableDictionary *metadata){
    if([media[@"spoiler"] boolValue]||media[@"ttl_seconds"]){metadata[@"tg43Protected"]=@YES;return;}
    NSDictionary *d=media[@"document"];NSDictionary *video=nil;
    BOOL animated=[d[@"mime_type"] isEqual:@"image/gif"], sticker=NO;
    for(NSDictionary *a in d[@"attributes"]){if([a[@"_"] isEqual:@"documentAttributeAnimated"])animated=YES;if([a[@"_"] isEqual:@"documentAttributeSticker"]||[a[@"_"] isEqual:@"documentAttributeCustomEmoji"])sticker=YES;}
    if(animated&&!sticker)metadata[@"tgGIF"]=@YES;
    for(NSDictionary *a in d[@"attributes"])if([a isKindOfClass:[NSDictionary class]]&&[a[@"_"] isEqual:@"documentAttributeVideo"]){video=a;break;}
    if(!video&&(!animated||sticker)&&!TG45AnimatedSticker(metadata))return;
    if(!video){for(NSDictionary *a in d[@"attributes"])if([a[@"_"] isEqual:@"documentAttributeImageSize"]){metadata[@"w"]=a[@"w"]?:@0;metadata[@"h"]=a[@"h"]?:@0;}}
    // Layer schema: documentAttributeVideo.round_message = flags.0?true.
    // Retain explicit type even when an older decoder omits the optional boolean.
    NSNumber *flags=[video[@"flags"] isKindOfClass:[NSNumber class]]?video[@"flags"]:nil;
    BOOL round=[video[@"round_message"] boolValue]||(flags&&([flags unsignedIntValue]&1u));
    if(!TG45AnimatedSticker(metadata))metadata[@"video"]=@YES;metadata[@"tgRoundVideo"]=@(round);if(round){metadata[@"tgRoundVideo"]=@YES;if(![[metadata[@"name"] pathExtension] length])metadata[@"name"]=@"video-note.mp4";}metadata[@"duration"]=video[@"duration"]?:@0;metadata[@"w"]=video[@"w"]?:metadata[@"w"]?:@0;metadata[@"h"]=video[@"h"]?:metadata[@"h"]?:@0;
    NSMutableArray *sizes=[NSMutableArray array];NSData *embedded=nil;BOOL stripped=NO;
    for(NSDictionary *t in d[@"thumbs"]){
        if(TG45AnimatedSticker(metadata)){NSData *bytes=t[@"bytes"];if([bytes isKindOfClass:[NSData class]]&&bytes.length>3){
            if([t[@"_"] isEqual:@"photoCachedSize"]&&bytes.length<=64*1024){embedded=bytes;stripped=NO;}
            else if(!embedded&&[t[@"_"] isEqual:@"photoStrippedSize"]&&bytes.length<=4096){embedded=bytes;stripped=YES;}
        }}
        NSString *type=t[@"type"];if(![type isKindOfClass:[NSString class]]||!type.length||type.length>8||[type rangeOfCharacterFromSet:[[NSCharacterSet alphanumericCharacterSet] invertedSet]].location!=NSNotFound)continue;
        NSUInteger n=0;if([t[@"_"] isEqual:@"photoSize"])n=[t[@"size"] unsignedIntegerValue];else if([t[@"_"] isEqual:@"photoSizeProgressive"])n=[[t[@"sizes"] lastObject] unsignedIntegerValue];
        if(!n||![t[@"w"] unsignedIntValue]||![t[@"h"] unsignedIntValue])continue;
        [sizes addObject:@{@"type":type,@"w":t[@"w"],@"h":t[@"h"],@"size":@(n)}];
    }
    if(sizes.count)metadata[@"videoThumbs"]=sizes;if(embedded){metadata[@"tg38Embedded"]=embedded;metadata[@"tg38Stripped"]=@(stripped);}
}
// Old history rows lost the animated attribute. Recover only exact IDs from
// the authenticated account GIF picker, never infer GIF from MP4 alone.
static NSMutableOrderedSet *TG43KnownGIFs;
static NSString *TG43KnownSlot;
static NSString *TG43GIFIndexKey(void){
    if(tg_auth_store_disabled())return nil;const char *raw=tg_auth_store_slot();if(!raw)return nil;
    NSString *slot=[NSString stringWithUTF8String:raw];if(!slot.length)return nil;
    if(![slot isEqual:TG43KnownSlot]){TG43KnownSlot=slot;TG43KnownGIFs=[NSMutableOrderedSet orderedSetWithArray:[[NSUserDefaults standardUserDefaults] arrayForKey:[@"TG43.GIFIDs." stringByAppendingString:slot]]?:@[]];}
    return [@"TG43.GIFIDs." stringByAppendingString:slot];
}
void TG43RememberGIFDocuments(NSArray *docs){
    if(![NSThread isMainThread])return;NSString *key=TG43GIFIndexKey();if(!key)return;
    BOOL changed=NO;for(NSDictionary *d in docs)if(d[@"tg37GIFKind"]&&[d[@"id"] isKindOfClass:[NSNumber class]]&&![TG43KnownGIFs containsObject:d[@"id"]]){[TG43KnownGIFs addObject:d[@"id"]];changed=YES;}
    while(TG43KnownGIFs.count>2048)[TG43KnownGIFs removeObjectAtIndex:0];if(changed)[[NSUserDefaults standardUserDefaults] setObject:TG43KnownGIFs.array forKey:key];
}
BOOL TGVideoIsGIF(NSDictionary *doc){
    if(TG45AnimatedSticker(doc))return NO;
    if([doc[@"tg43Protected"] boolValue]||[doc[@"tgRoundVideo"] boolValue]||[doc[@"tgStaticSticker"] boolValue]||doc[@"tgSticker"]||doc[@"tgStickerSet"]||[doc[@"tgVoice"] boolValue])return NO;
    if([doc[@"tgGIF"] boolValue]||doc[@"tg37GIFKind"]!=nil||[doc[@"mime_type"] isEqual:@"image/gif"])return YES;
    return [doc[@"video"] boolValue]&&doc[@"id"]&&[NSThread isMainThread]&&TG43GIFIndexKey()&&[TG43KnownGIFs containsObject:doc[@"id"]];
}
BOOL TGVideoIsVideo(NSDictionary *doc){
    if(TG45AnimatedSticker(doc))return NO;
    if(TGVideoIsGIF(doc))return YES;
    if([doc[@"tgRoundVideo"] boolValue]||[doc[@"video"] boolValue])return YES;
    NSString *mime=[doc[@"mime_type"] isKindOfClass:[NSString class]]?[doc[@"mime_type"] lowercaseString]:@"";
    if([mime hasPrefix:@"audio/"]||[mime hasPrefix:@"image/"]||[doc[@"tgVoice"] boolValue]||[doc[@"tgAudio"] boolValue])return NO;
    NSString *name=[doc[@"name"] isKindOfClass:[NSString class]]?doc[@"name"]:@"";
    return [mime hasPrefix:@"video/"]||TGTransferVideoExtension(name.pathExtension.lowercaseString.UTF8String);
}
BOOL TGVideoCanStream(NSDictionary *doc){
    if(!TGVideoIsVideo(doc))return NO;
    NSString *ext=[[doc[@"name"] pathExtension] lowercaseString];
    // Container eligibility only; AVFoundation still determines codec support.
    return TGTransferNativeContainer(ext.UTF8String);
}
CGFloat TGVideoHeight(NSDictionary *doc){double w=[doc[@"w"] doubleValue],h=[doc[@"h"] doubleValue];return w>0&&h>0?MAX(120,MIN(300,246*h/w)):180;}
NSString *TGVideoDuration(NSDictionary *doc){double d=[doc[@"duration"] doubleValue];if(!isfinite(d)||d<=0||d>864000)return @"Video";unsigned n=(unsigned)d;return n>=3600?[NSString stringWithFormat:@"%u:%02u:%02u",n/3600,n/60%60,n%60]:[NSString stringWithFormat:@"%u:%02u",n/60,n%60];}
NSDictionary *TGVideoThumb(NSDictionary *doc){if(![doc[@"videoThumbs"] count]||!doc[@"file_reference"]||!doc[@"id"])return nil;return @{@"documentThumb":@YES,@"id":doc[@"id"],@"access_hash":doc[@"access_hash"]?:@0,@"file_reference":doc[@"file_reference"],@"dc_id":doc[@"dc_id"]?:@2,@"sizes":doc[@"videoThumbs"]};}
// Interactive transition for the existing AVKit controllers (iOS 8+).
@interface TGVideoDismissGesture : NSObject <UIGestureRecognizerDelegate>
@property(nonatomic,weak) AVPlayerViewController *controller;
@property(nonatomic,strong) UIView *backdrop;
@property(nonatomic) BOOL dragging;
@property(nonatomic) BOOL settling;
@end
@implementation TGVideoDismissGesture
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    AVPlayerViewController *c=self.controller;
    if(!c.presentingViewController||c.presentedViewController||self.settling)return NO;
    CGPoint p=[touch locationInView:c.view];
    if(p.y<45||p.y>c.view.bounds.size.height-105)return NO;
    for(UIView *v=touch.view;v&&v!=c.view;v=v.superview)if([v isKindOfClass:[UIControl class]]||[v isKindOfClass:[UIScrollView class]])return NO;
    return YES;
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    AVPlayerViewController *c=self.controller;
    CGPoint v=[(UIPanGestureRecognizer *)g velocityInView:c.view];
    return c.presentingViewController&&!c.presentedViewController&&!c.isBeingDismissed&&!self.settling&&v.y>0&&v.y>fabs(v.x)*1.25;
}
- (void)applyOffset:(CGFloat)y progress:(CGFloat)p {
    UIView *v=self.controller.view;
    CGFloat scale=1-.30*p;
    v.transform=CGAffineTransformMake(scale,0,0,scale,0,y);
    self.backdrop.alpha=1-p;
    // AVKit owns its internal opaque video surface; fade the whole card only
    // near the end, while the separate black backdrop fades continuously.
    v.alpha=1-.15*p;
}
- (void)pan:(UIPanGestureRecognizer *)g {
    AVPlayerViewController *c=self.controller;UIView *v=c.view;UIWindow *w=v.window;
    if(!c||!w)return;
    if(g.state==UIGestureRecognizerStateBegan){
        self.dragging=YES;
        UIView *parent=v.superview;
        if(parent){UIView *bg=[[UIView alloc] initWithFrame:parent.bounds];bg.backgroundColor=[UIColor blackColor];bg.userInteractionEnabled=NO;bg.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[parent insertSubview:bg belowSubview:v];self.backdrop=bg;}
        return;
    }
    if(!self.dragging)return;
    CGFloat y=MAX(0,[g translationInView:w].y),h=MAX(1,v.bounds.size.height),p=MIN(1,y/(h*.32));
    if(g.state==UIGestureRecognizerStateChanged){[self applyOffset:y progress:p];return;}
    if(g.state!=UIGestureRecognizerStateEnded&&g.state!=UIGestureRecognizerStateCancelled&&g.state!=UIGestureRecognizerStateFailed)return;
    BOOL commit=g.state==UIGestureRecognizerStateEnded&&(y>h*.20||(y>35&&[g velocityInView:w].y>650));
    self.dragging=NO;self.settling=YES;
    if(commit)[c.player pause];
    [UIView animateWithDuration:.24 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionCurveEaseOut animations:^{
        [self applyOffset:commit?MAX(y,h):0 progress:commit?1:0];if(commit)v.alpha=0;
    } completion:^(BOOL finished){(void)finished;[self.backdrop removeFromSuperview];self.backdrop=nil;self.settling=NO;
        if(commit)[c dismissViewControllerAnimated:NO completion:nil];
    }];
}
- (void)dealloc {[_backdrop removeFromSuperview];}
@end
void TGInstallVideoInteractiveDismiss(AVPlayerViewController *controller){
    static char key;
    if(objc_getAssociatedObject(controller,&key))return;
    TGVideoDismissGesture *helper=[TGVideoDismissGesture new];helper.controller=controller;
    objc_setAssociatedObject(controller,&key,helper,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc] initWithTarget:helper action:@selector(pan:)];pan.maximumNumberOfTouches=1;pan.delegate=helper;[controller.view addGestureRecognizer:pan];
}

@interface TGRoundReceiptPlayer : AVPlayerViewController <UIGestureRecognizerDelegate>
@property(nonatomic,strong) id receiptObserver;
@property(nonatomic,strong) AVPlayerItem *observedItem;
@property(nonatomic,assign) BOOL playbackErrorShown;
- (void)watchPlaybackItem:(AVPlayerItem *)item;
@property(nonatomic,copy) NSDictionary *receiptDoc;
- (void)observeReceipt;
@end
static char TGLocalPlaybackStatusContext;
@implementation TGRoundReceiptPlayer

- (void)viewDidLoad {
    [super viewDidLoad];TGInstallVideoInteractiveDismiss(self);TGInstallVideoExportControls(self,self.receiptDoc);
}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];TGInstallVideoExportControls(self,self.receiptDoc);}
- (void)showPlaybackError {
    if(self.playbackErrorShown||!self.view.window||self.presentedViewController)return;
    self.playbackErrorShown=YES;[self.player pause];
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Video" message:@"This video could not be played on iOS 8. The codec may be unsupported or the file damaged." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)watchPlaybackItem:(AVPlayerItem *)item {
    self.observedItem=item;
    [item addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionInitial|NSKeyValueObservingOptionNew context:&TGLocalPlaybackStatusContext];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(playbackFailed:) name:AVPlayerItemFailedToPlayToEndTimeNotification object:item];
}
- (void)playbackFailed:(NSNotification *)note {(void)note;__weak TGRoundReceiptPlayer *weakSelf=self;dispatch_async(dispatch_get_main_queue(),^{[weakSelf showPlaybackError];});}
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if(context!=&TGLocalPlaybackStatusContext){[super observeValueForKeyPath:keyPath ofObject:object change:change context:context];return;}
    if([(AVPlayerItem *)object status]==AVPlayerItemStatusFailed){__weak TGRoundReceiptPlayer *weakSelf=self;dispatch_async(dispatch_get_main_queue(),^{[weakSelf showPlaybackError];});}
}

- (void)observeReceipt {if(![self.receiptDoc[@"tgRoundVideo"] boolValue]||self.receiptObserver)return;__weak TGRoundReceiptPlayer *weakSelf=self;self.receiptObserver=[self.player addPeriodicTimeObserverForInterval:CMTimeMake(1,5) queue:dispatch_get_main_queue() usingBlock:^(CMTime time){TGRoundReceiptPlayer *c=weakSelf;if(c&&c.player.rate>0&&CMTimeGetSeconds(time)>.05){TGVoicePlaybackStarted(c.receiptDoc);[c.player removeTimeObserver:c.receiptObserver];c.receiptObserver=nil;}}];}
- (void)dealloc {[[NSNotificationCenter defaultCenter] removeObserver:self];if(_observedItem)[_observedItem removeObserver:self forKeyPath:@"status" context:&TGLocalPlaybackStatusContext];if(_receiptObserver)[self.player removeTimeObserver:_receiptObserver];}
@end
// Ordinary video only; round-video receipt and inline playback remain unchanged.
#import "TGVideoRemux.h"
@interface TGVideoRemuxJob : NSObject { @public TGRemuxControl control; }
@end
@implementation TGVideoRemuxJob
@end
@interface TGRegularVideoPlayer : AVPlayerViewController <UIGestureRecognizerDelegate>
@property(nonatomic,copy) NSDictionary *exportDoc;
@property(nonatomic,copy) NSString *sourcePath;
@property(nonatomic,copy) NSString *accountSlot;
@property(nonatomic,copy) NSString *remuxPath;
@property(nonatomic,strong) AVPlayerItem *watchedItem;
@property(nonatomic,strong) TGVideoRemuxJob *job;
@property(nonatomic,strong) UILabel *recoveryLabel;
@property(nonatomic,assign) BOOL triedRemux;
@property(nonatomic,assign) BOOL closed;
@property(nonatomic,assign) BOOL errorShown;
- (void)startPath:(NSString *)path;
- (void)recover:(NSString *)reason;
@end
static char TGRegularStatusKey;
static dispatch_queue_t TGVideoRecoveryQueue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("com.telegramlegacy.video.remux",DISPATCH_QUEUE_SERIAL);});return q;}
@implementation TGRegularVideoPlayer

- (void)viewDidLoad {
    [super viewDidLoad];TGInstallVideoInteractiveDismiss(self);TGInstallVideoExportControls(self,self.exportDoc);
}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];TGInstallVideoExportControls(self,self.exportDoc);}
- (BOOL)sessionValid {return !self.closed&&self.view.window&&[self.accountSlot isEqualToString:[NSString stringWithUTF8String:tg_auth_store_slot()]];}
- (void)detachItem {
    if(self.watchedItem){[self.watchedItem removeObserver:self forKeyPath:@"status" context:&TGRegularStatusKey];[[NSNotificationCenter defaultCenter] removeObserver:self name:AVPlayerItemFailedToPlayToEndTimeNotification object:self.watchedItem];self.watchedItem=nil;}
}
- (void)showFailure:(NSString *)reason {
    TGVideoDiag(@"local.final_failure",nil);if(![self sessionValid]||self.errorShown)return;self.errorShown=YES;[self.player pause];self.recoveryLabel.text=reason;
    NSLog(@"[VideoRecovery] %@",reason);
    if(self.presentedViewController)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Video playback failed" message:reason preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)startPath:(NSString *)path {
    TGVideoDiag(@"local.start",[NSString stringWithFormat:@"valid=%d retry=%d bytes=%llu",[self sessionValid],self.triedRemux,[[[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL] fileSize]]);
    if(![self sessionValid])return;[self detachItem];
    AVPlayerItem *item=[AVPlayerItem playerItemWithURL:[NSURL fileURLWithPath:path]];
    if(!self.player)self.player=[AVPlayer playerWithPlayerItem:item];else [self.player replaceCurrentItemWithPlayerItem:item];
    self.watchedItem=item;
    [item addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionInitial|NSKeyValueObservingOptionNew context:&TGRegularStatusKey];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(itemFailed:) name:AVPlayerItemFailedToPlayToEndTimeNotification object:item];
    [self.player play];
    __weak TGRegularVideoPlayer *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,20*NSEC_PER_SEC),dispatch_get_main_queue(),^{TGRegularVideoPlayer *p=weakSelf;if([p sessionValid]&&p.watchedItem==item&&item.status==AVPlayerItemStatusUnknown)[p recover:@"Native player opening timed out"];});
}
- (void)itemFailed:(NSNotification *)note {AVPlayerItem *item=note.object;__weak TGRegularVideoPlayer *weakSelf=self;dispatch_async(dispatch_get_main_queue(),^{TGRegularVideoPlayer *p=weakSelf;if(p.watchedItem==item)[p recover:item.error.localizedDescription?:@"Video decoding failed"];});}
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if(context!=&TGRegularStatusKey){[super observeValueForKeyPath:keyPath ofObject:object change:change context:context];return;}
    AVPlayerItem *item=object;__weak TGRegularVideoPlayer *weakSelf=self;
    dispatch_async(dispatch_get_main_queue(),^{TGRegularVideoPlayer *p=weakSelf;if(![p sessionValid]||p.watchedItem!=item)return;TGVideoDiag(@"local.status",[NSString stringWithFormat:@"status=%ld",(long)item.status]);if(item.status==AVPlayerItemStatusFailed)TGVideoDiagError(@"local.error",item.error);if(item.status==AVPlayerItemStatusFailed)[p recover:item.error.localizedDescription?:@"Native player rejected video"];else if(item.status==AVPlayerItemStatusReadyToPlay){p.recoveryLabel.hidden=YES;[p.player play];}});
}
- (void)recover:(NSString *)reason {
    if(![self sessionValid]||self.job)return;
    TGVideoDiag(@"local.recovery",[NSString stringWithFormat:@"already_remuxed=%d",self.triedRemux]);
    NSLog(@"[VideoRecovery] native: %@",reason);
    if(self.triedRemux){[self showFailure:reason];return;}self.triedRemux=YES;
    [self.player pause];[self detachItem];[self.player replaceCurrentItemWithPlayerItem:nil];
    NSDictionary *attrs=[[NSFileManager defaultManager] attributesOfItemAtPath:self.sourcePath error:NULL];unsigned long long bytes=[attrs fileSize];
    NSString *dir=TGAccountTempDirectory();NSNumber *freeBytes=[[[NSFileManager defaultManager] attributesOfFileSystemForPath:dir error:NULL] objectForKey:NSFileSystemFreeSize];
    if(!bytes||bytes>512ULL*1024*1024||(freeBytes&&freeBytes.unsignedLongLongValue<bytes+32ULL*1024*1024)){[self showFailure:@"File missing, too large for recovery, or insufficient free storage."];return;}
    self.recoveryLabel.hidden=NO;self.recoveryLabel.text=@"Preparing compatible video…";
    NSString *path=[dir stringByAppendingPathComponent:[NSString stringWithFormat:@"tg-remux-%@.mp4",[[NSUUID UUID] UUIDString]]];
    NSString *input=[self.sourcePath copy];TGVideoRemuxJob *job=[TGVideoRemuxJob new];self.job=job;
    __weak TGRegularVideoPlayer *weakSelf=self;
    dispatch_async(TGVideoRecoveryQueue(),^{@autoreleasepool{
        TGVideoDiag(@"remux.begin",nil);
        char detail[256]={0};int rc=TGRemuxLocal(input.fileSystemRepresentation,path.fileSystemRepresentation,&job->control,detail,sizeof(detail));
        TGVideoDiag(@"remux.end",[NSString stringWithFormat:@"rc=%d",rc]);
        NSString *message=detail[0]?[NSString stringWithUTF8String:detail]:@"Container recovery failed";
        dispatch_async(dispatch_get_main_queue(),^{TGRegularVideoPlayer *p=weakSelf;if(![p sessionValid]||p.job!=job){[[NSFileManager defaultManager] removeItemAtPath:path error:NULL];return;}p.job=nil;if(rc==0){p.remuxPath=path;[p startPath:path];}else [p showFailure:message?:@"Container recovery failed"];});
    }});
}
- (void)viewDidDisappear:(BOOL)animated {[super viewDidDisappear:animated];if(self.isBeingDismissed||!self.presentingViewController){self.closed=YES;if(self.job)__atomic_store_n(&self.job->control.cancelled,1,__ATOMIC_RELAXED);[self detachItem];[self.player pause];[self.player replaceCurrentItemWithPlayerItem:nil];if(self.remuxPath)[[NSFileManager defaultManager] removeItemAtPath:self.remuxPath error:NULL];}}
- (void)dealloc {if(_job)__atomic_store_n(&_job->control.cancelled,1,__ATOMIC_RELAXED);[self detachItem];if(_remuxPath)[[NSFileManager defaultManager] removeItemAtPath:_remuxPath error:NULL];}
@end
static void TGPlayRegularVideo(NSString *path,UIViewController *controller,NSDictionary *doc){
    TGRegularVideoPlayer *p=[TGRegularVideoPlayer new];p.sourcePath=path;p.exportDoc=doc;p.accountSlot=[NSString stringWithUTF8String:tg_auth_store_slot()];p.showsPlaybackControls=YES;p.modalPresentationStyle=UIModalPresentationOverFullScreen;
    [controller presentViewController:p animated:YES completion:^{
        if(![p sessionValid])return;
        UILabel *l=[[UILabel alloc] initWithFrame:CGRectMake(16,0,p.view.bounds.size.width-32,80)];l.center=CGPointMake(CGRectGetMidX(p.view.bounds),CGRectGetMidY(p.view.bounds));l.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleTopMargin|UIViewAutoresizingFlexibleBottomMargin;l.textAlignment=NSTextAlignmentCenter;l.numberOfLines=4;l.textColor=[UIColor whiteColor];l.font=[UIFont systemFontOfSize:15];l.text=@"Opening video…";l.userInteractionEnabled=NO;[p.view addSubview:l];p.recoveryLabel=l;
        [p startPath:path];
    }];
}

static char TGLocalPlaybackRequestKey;
void TGVideoPlay(NSString *path,UIViewController *controller,NSDictionary *doc){
    TGVideoDiag(@"local.request",[NSString stringWithFormat:@"inline=%d round=%d window=%d modal=%d path=%d expected_bytes=%llu",[doc[@"tgRoundInlineOnly"] boolValue],[doc[@"tgRoundVideo"] boolValue],controller.view.window!=nil,controller.presentedViewController!=nil,path.length>0,[doc[@"size"] unsignedLongLongValue]]);
    if([doc[@"tgRoundInlineOnly"] boolValue]||!controller.view.window||controller.presentedViewController||!path.length)return;
    if(![doc[@"tgRoundVideo"] boolValue]){if([TGDocumentReadyPath(doc) isEqualToString:path])TGPlayRegularVideo(path,controller,doc);else {TGVideoDiag(@"local.not_ready",nil);NSLog(@"[VideoRecovery] Local file no longer ready");}return;}
    // Streaming eligibility is irrelevant to a fully downloaded local file.
    NSObject *request=[NSObject new];objc_setAssociatedObject(controller,&TGLocalPlaybackRequestKey,request,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    NSDictionary *document=[doc copy];__weak UIViewController *weakController=controller;
    AVURLAsset *asset=[AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path] options:nil];
    [asset loadValuesAsynchronouslyForKeys:@[@"playable",@"tracks"] completionHandler:^{
        dispatch_async(dispatch_get_main_queue(),^{
            UIViewController *c=weakController;
            if(!c||objc_getAssociatedObject(c,&TGLocalPlaybackRequestKey)!=request)return;
            objc_setAssociatedObject(c,&TGLocalPlaybackRequestKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if(!c.view.window||c.presentedViewController||![slot isEqualToString:[NSString stringWithUTF8String:tg_auth_store_slot()]]||![TGDocumentReadyPath(document) isEqualToString:path])return;
            BOOL playable=[asset statusOfValueForKey:@"playable" error:NULL]==AVKeyValueStatusLoaded&&[asset statusOfValueForKey:@"tracks" error:NULL]==AVKeyValueStatusLoaded&&asset.playable&&[asset tracksWithMediaType:AVMediaTypeVideo].count>0;
            if(!playable){
                UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Video" message:@"This video format is not supported by iOS 8, or the file is damaged." preferredStyle:UIAlertControllerStyleAlert];
                [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[c presentViewController:alert animated:YES completion:nil];return;
            }
            TGRoundReceiptPlayer *player=[TGRoundReceiptPlayer new];player.receiptDoc=document;
            AVPlayerItem *item=[AVPlayerItem playerItemWithAsset:asset];player.player=[AVPlayer playerWithPlayerItem:item];
            player.showsPlaybackControls=YES;player.modalPresentationStyle=UIModalPresentationOverFullScreen;
            [c presentViewController:player animated:YES completion:^{[player watchPlaybackItem:item];[player observeReceipt];[player.player play];}];
        });
    }];
}

// Native playback controls remain intact; export has its own accessible action.
@interface TG106VideoActions:NSObject
@property(nonatomic,weak) AVPlayerViewController *controller;
@property(nonatomic,copy) NSDictionary *doc;
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,weak) UIButton *button;
- (void)open:(UIButton *)button;
@end
@implementation TG106VideoActions
- (void)open:(UIButton *)button{
    AVPlayerViewController *c=self.controller;
    if(!c.view.window||c.presentedViewController||![self.slot isEqualToString:[NSString stringWithUTF8String:tg_auth_store_slot()]])return;
    [c.player pause];
    UIAlertController *sheet=[UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    __weak TG106VideoActions *weak=self;
    for(NSNumber *save in @[@NO,@YES]){
        [sheet addAction:[UIAlertAction actionWithTitle:save.boolValue?@"Save to file":@"Share video" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TG106VideoActions *actions=weak;AVPlayerViewController *v=actions.controller;if(v.view.window&&!v.presentedViewController&&[actions.slot isEqualToString:[NSString stringWithUTF8String:tg_auth_store_slot()]])TGDocumentExport(actions.doc,v,save.boolValue);});}]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];sheet.popoverPresentationController.sourceView=button;sheet.popoverPresentationController.sourceRect=button.bounds;[c presentViewController:sheet animated:YES completion:nil];
}
@end
static char TG106VideoActionsKey;
void TGInstallVideoExportControls(AVPlayerViewController *c,NSDictionary *doc){
    if(!TGDocumentCanExport(doc))return;TG106VideoActions *existing=objc_getAssociatedObject(c,&TG106VideoActionsKey);if(existing){if(existing.button.superview==c.view&&c.view.subviews.lastObject!=existing.button)[c.view bringSubviewToFront:existing.button];return;}
    TG106VideoActions *actions=[TG106VideoActions new];actions.controller=c;actions.doc=doc;actions.slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    objc_setAssociatedObject(c,&TG106VideoActionsKey,actions,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIButton *button=[UIButton buttonWithType:UIButtonTypeCustom];button.frame=CGRectMake(MAX(0,c.view.bounds.size.width-60),56,44,44);button.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin|UIViewAutoresizingFlexibleBottomMargin;button.backgroundColor=[UIColor colorWithWhite:0 alpha:.70];button.layer.cornerRadius=22;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(24,24),NO,0);CGContextRef ctx=UIGraphicsGetCurrentContext();CGContextSetStrokeColorWithColor(ctx,[UIColor whiteColor].CGColor);CGContextSetLineWidth(ctx,1.8);CGContextSetLineCap(ctx,kCGLineCapRound);CGContextSetLineJoin(ctx,kCGLineJoinRound);
    CGContextMoveToPoint(ctx,8,8);CGContextAddLineToPoint(ctx,4,8);CGContextAddLineToPoint(ctx,4,22);CGContextAddLineToPoint(ctx,20,22);CGContextAddLineToPoint(ctx,20,8);CGContextAddLineToPoint(ctx,16,8);
    CGContextMoveToPoint(ctx,12,15);CGContextAddLineToPoint(ctx,12,2);CGContextMoveToPoint(ctx,7,7);CGContextAddLineToPoint(ctx,12,2);CGContextAddLineToPoint(ctx,17,7);CGContextStrokePath(ctx);
    UIImage *icon=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();[button setImage:icon forState:UIControlStateNormal];button.accessibilityLabel=@"Share or save video";
    [button addTarget:actions action:@selector(open:) forControlEvents:UIControlEventTouchUpInside];actions.button=button;[c.view addSubview:button];
}
