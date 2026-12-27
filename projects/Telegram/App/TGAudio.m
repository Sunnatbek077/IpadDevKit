#import "TGAccountScope.h"
#import "TGAudio.h"
#import "TGReadState.h"
#import "TGDocument.h"
#import <QuartzCore/QuartzCore.h>
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <opusfile.h>
#include <stdio.h>
#include <stdint.h>
#include <math.h>
void TGAudioMetadata(NSDictionary *media,NSMutableDictionary *doc){
    NSDictionary *d=media[@"document"];
    for(NSDictionary *a in d[@"attributes"]){if(![a[@"_"] isEqual:@"documentAttributeAudio"])continue;
        doc[@"tgAudio"]=@YES;doc[@"tgAudioDuration"]=a[@"duration"]?:@0;
        if([a[@"waveform"] isKindOfClass:[NSData class]])doc[@"tgWaveform"]=a[@"waveform"];
        if([a[@"title"] isKindOfClass:[NSString class]])doc[@"tgAudioTitle"]=a[@"title"];
        if([a[@"performer"] isKindOfClass:[NSString class]])doc[@"tgAudioArtist"]=a[@"performer"];
        doc[@"tgVoice"]=@([a[@"voice"] boolValue]||([a[@"flags"] unsignedIntValue]&1024)!=0);
    }
    if([d[@"mime_type"] isKindOfClass:[NSString class]])doc[@"tgAudioMime"]=d[@"mime_type"];
}
BOOL TGAudioIsAudio(NSDictionary *doc){if([doc[@"tgAudio"] boolValue])return YES;NSString *ext=[doc[@"name"] pathExtension].lowercaseString;return [@[@"ogg",@"oga",@"opus",@"mp3",@"m4a",@"aac",@"wav"] containsObject:ext?:@""];}
static void Put16(FILE *f,uint16_t v){fputc(v&255,f);fputc(v>>8,f);}
static void Put32(FILE *f,uint32_t v){Put16(f,(uint16_t)v);Put16(f,(uint16_t)(v>>16));}
// Decode in bounded blocks; no complete audio asset is held in memory.
static BOOL DecodeOpus(NSString *input,NSString *output){int err=0;OggOpusFile *op=op_open_file(input.fileSystemRepresentation,&err);if(!op)return NO;
    FILE *f=fopen(output.fileSystemRepresentation,"wb");if(!f){op_free(op);return NO;}
    uint8_t zero[44]={0};BOOL ok=fwrite(zero,1,44,f)==44;uint64_t bytes=0;opus_int16 pcm[5760*2];int holes=0;
    while(ok){int n=op_read_stereo(op,pcm,11520);if(!n)break;if(n==OP_HOLE&&holes++<8)continue;if(n<0||bytes+(uint64_t)n*4>UINT32_MAX-36u){ok=NO;break;}size_t count=(size_t)n*4;ok=fwrite(pcm,1,count,f)==count;bytes+=count;}
    if(ok&&bytes&&fseek(f,0,SEEK_SET)==0){fwrite("RIFF",1,4,f);Put32(f,(uint32_t)bytes+36);fwrite("WAVEfmt ",1,8,f);Put32(f,16);Put16(f,1);Put16(f,2);Put32(f,48000);Put32(f,192000);Put16(f,4);Put16(f,16);fwrite("data",1,4,f);Put32(f,(uint32_t)bytes);ok=!ferror(f);}else ok=NO;
    if(fclose(f)!=0)ok=NO;op_free(op);if(!ok)[[NSFileManager defaultManager] removeItemAtPath:output error:NULL];return ok;
}
NSString *const TGAudioChanged=@"TGAudioChanged";
@implementation TGAudioWave
- (void)setProgress:(double)p{if(_progress==p||(p>0&&fabs(_progress-p)<.005))return;_progress=p;[self setNeedsDisplay];}
- (void)setSamples:(NSData *)samples{if([_samples isEqual:samples])return;_samples=samples;[self setNeedsDisplay];}
- (void)setAccent:(UIColor *)accent{if([_accent isEqual:accent])return;_accent=accent;[self setNeedsDisplay];}
- (void)drawRect:(CGRect)rect {
    (void)rect;CGContextRef c=UIGraphicsGetCurrentContext();if(!c)return;
    const uint8_t *p=self.samples.bytes;NSUInteger count=self.samples.length*8/5;
    NSUInteger bars=MIN(count?:40,(NSUInteger)48);CGFloat h=self.bounds.size.height;
    CGFloat w=self.bounds.size.width/bars;if(w<=0||h<=0)return;
    CGFloat line=MIN(3.0,MAX(.5,w-1.0));line=MIN(line,h);
    UIColor *accent=self.accent?:[UIColor blueColor];CGColorRef active=accent.CGColor;
    UIColor *muted=[accent colorWithAlphaComponent:.55];
    CGContextSetLineCap(c,kCGLineCapRound);CGContextSetLineWidth(c,line);
    for(NSUInteger i=0;i<bars;i++){
        unsigned v=0;if(count){NSUInteger bit=(i*count/bars)*5,b=bit/8;v=p[b];if(b+1<self.samples.length)v|=(unsigned)p[b+1]<<8;v=(v>>(bit%8))&31;}
        CGFloat bh=MIN(h,MAX(line,h*v/31.0));CGFloat x=(i+.5)*w;
        CGColorRef color=(double)i/bars<self.progress?active:muted.CGColor;
        if(bh<=line+.01){CGContextSetFillColorWithColor(c,color);CGContextFillEllipseInRect(c,CGRectMake(x-line/2,(h-line)/2,line,line));}
        else{CGContextSetStrokeColorWithColor(c,color);CGContextMoveToPoint(c,x,(h-bh+line)/2);CGContextAddLineToPoint(c,x,(h+bh-line)/2);CGContextStrokePath(c);}
    }
}
- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event{(void)touch;(void)event;return YES;}
- (void)endTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event{(void)event;if(touch&&self.bounds.size.width>0){self.progress=MAX(0,MIN(1,[touch locationInView:self].x/self.bounds.size.width));[self sendActionsForControlEvents:UIControlEventValueChanged];}}
@end
@interface TGAudioManager:NSObject<AVAudioPlayerDelegate>
@property(nonatomic,strong) AVAudioPlayer *player;
@property(nonatomic,strong) UIView *panel;
@property(nonatomic,strong) UILabel *label;
@property(nonatomic,strong) UISlider *slider;
@property(nonatomic,strong) UIButton *toggle;
@property(nonatomic,strong) UIButton *rateButton;
@property(nonatomic,strong) TGAudioWave *wave;
@property(nonatomic,strong) NSTimer *timer;
@property(nonatomic,copy) NSString *path;
@property(nonatomic,copy) NSString *decoded;
@property(nonatomic,strong) NSDictionary *doc;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) BOOL resumeAfterInterrupt;
@property(nonatomic,strong) NSArray *voiceQueue;
@property(nonatomic,strong) NSDictionary *selected;
@property(nonatomic,strong) UIViewController *queueController;
@property(nonatomic,copy) NSString *queueToken;
@property(nonatomic,copy) NSString *preparedPath;
@property(nonatomic,copy) NSString *preparedPCM;
@property(nonatomic,copy) NSString *preparingPath;
@property(nonatomic) BOOL waitingForNext;
@property(nonatomic) float preferredRate;
- (void)prefetchNext;
- (void)fileReady:(NSString *)path doc:(NSDictionary *)doc controller:(UIViewController *)controller;
- (void)clearQueue;
- (void)resetPlayback;
- (void)open:(NSString *)path doc:(NSDictionary *)doc controller:(UIViewController *)c;

@end
@implementation TGAudioManager
- (instancetype)init{if((self=[super init])){float saved=[[NSUserDefaults standardUserDefaults] floatForKey:@"TGAudioPreferredRate"];self.preferredRate=(saved==1.5f||saved==2.0f)?saved:1.0f;MPRemoteCommandCenter *r=[MPRemoteCommandCenter sharedCommandCenter];[r.playCommand addTarget:self action:@selector(remotePlay:)];[r.pauseCommand addTarget:self action:@selector(remotePause:)];[r.togglePlayPauseCommand addTarget:self action:@selector(remoteToggle:)];[r.stopCommand addTarget:self action:@selector(remoteStop:)];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(interruption:) name:AVAudioSessionInterruptionNotification object:nil];}return self;}
- (MPRemoteCommandHandlerStatus)remotePlay:(MPRemoteCommandEvent *)event{(void)event;dispatch_async(dispatch_get_main_queue(),^{if(self.waitingForNext)return;if([self.player play])TGVoicePlaybackStarted(self.doc);[self nowPlaying];[self tick];});return MPRemoteCommandHandlerStatusSuccess;}
- (MPRemoteCommandHandlerStatus)remotePause:(MPRemoteCommandEvent *)event{(void)event;dispatch_async(dispatch_get_main_queue(),^{if(self.waitingForNext){[self stop];return;}[self.player pause];[self nowPlaying];[self tick];});return MPRemoteCommandHandlerStatusSuccess;}
- (MPRemoteCommandHandlerStatus)remoteToggle:(MPRemoteCommandEvent *)event{(void)event;dispatch_async(dispatch_get_main_queue(),^{[self togglePlayback];});return MPRemoteCommandHandlerStatusSuccess;}
- (MPRemoteCommandHandlerStatus)remoteStop:(MPRemoteCommandEvent *)event{(void)event;dispatch_async(dispatch_get_main_queue(),^{[self stop];});return MPRemoteCommandHandlerStatusSuccess;}
- (void)interruption:(NSNotification *)n{if([n.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue]==AVAudioSessionInterruptionTypeBegan){self.resumeAfterInterrupt=self.player.playing;[self.player pause];}else if(self.resumeAfterInterrupt&&([n.userInfo[AVAudioSessionInterruptionOptionKey] unsignedIntegerValue]&AVAudioSessionInterruptionOptionShouldResume)){[[AVAudioSession sharedInstance] setActive:YES error:NULL];if([self.player play])TGVoicePlaybackStarted(self.doc);} [self tick];}
- (void)nowPlaying{if(!self.player)return;NSMutableDictionary *d=[@{MPMediaItemPropertyTitle:([self.doc[@"tgVoice"] boolValue]?@"Voice message":self.doc[@"tgAudioTitle"]?:self.doc[@"name"]?:@"Audio"),MPMediaItemPropertyPlaybackDuration:@(self.player.duration),MPNowPlayingInfoPropertyElapsedPlaybackTime:@(self.player.currentTime),MPNowPlayingInfoPropertyPlaybackRate:@(self.player.playing?self.player.rate:0)} mutableCopy];if(self.doc[@"tgAudioArtist"])d[MPMediaItemPropertyArtist]=self.doc[@"tgAudioArtist"];[MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo=d;}
- (void)tick{if(self.player)[[NSNotificationCenter defaultCenter] postNotificationName:TGAudioChanged object:nil];}
- (void)togglePlayback{if(self.waitingForNext){[self stop];return;}if(self.player.playing)[self.player pause];else if([self.player play])TGVoicePlaybackStarted(self.doc);[self nowPlaying];[self tick];}
- (void)seek:(UISlider *)s{self.player.currentTime=self.player.duration*s.value;[self tick];}
- (void)changeRate{float r=self.player.rate;self.player.rate=r<1.25?1.5:r<1.75?2:1;self.preferredRate=self.player.rate;[[NSUserDefaults standardUserDefaults] setFloat:self.preferredRate forKey:@"TGAudioPreferredRate"];[self nowPlaying];[self tick];}
- (void)clearQueue{self.queueToken=nil;self.selected=nil;self.voiceQueue=nil;self.queueController=nil;self.waitingForNext=NO;self.preparingPath=nil;if(self.preparedPCM)[[NSFileManager defaultManager] removeItemAtPath:self.preparedPCM error:NULL];self.preparedPCM=nil;self.preparedPath=nil;}
- (void)stop{[self clearQueue];[self resetPlayback];}
- (void)resetPlayback{self.generation++;[self.timer invalidate];self.timer=nil;[self.player stop];self.player=nil;[self.panel removeFromSuperview];self.panel=nil;if(self.decoded)[[NSFileManager defaultManager] removeItemAtPath:self.decoded error:NULL];self.decoded=nil;self.path=nil;self.doc=nil;[[NSNotificationCenter defaultCenter] postNotificationName:TGAudioChanged object:nil];[MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo=nil;[[AVAudioSession sharedInstance] setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:NULL];}
- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)p successfully:(BOOL)ok{if(p!=self.player)return;if(!ok||!self.voiceQueue.count){[self stop];return;}self.selected=self.voiceQueue.firstObject;self.voiceQueue=[self.voiceQueue subarrayWithRange:NSMakeRange(1,self.voiceQueue.count-1)];self.waitingForNext=YES;[self tick];TGOpenDocument(self.selected,self.queueController);}
- (void)prefetchNext{if(!self.voiceQueue.count||!self.queueToken)return;NSMutableDictionary *next=[self.voiceQueue.firstObject mutableCopy];next[@"tgAudioPrefetch"]=@YES;TGOpenDocument(next,self.queueController);}
- (void)fileReady:(NSString *)path doc:(NSDictionary *)doc controller:(UIViewController *)controller{
    NSString *token=doc[@"tgAudioRequest"];
    if(token&&![token isEqual:self.queueToken])return;if(!token){[self open:path doc:doc controller:controller];return;}
    BOOL selected=token&&[doc[@"id"] isEqual:self.selected[@"id"]]&&[doc[@"tgOriginMessage"] isEqual:self.selected[@"tgOriginMessage"]];
    if(selected&&(![doc[@"tgAudioPrefetch"] boolValue]||self.waitingForNext)){
        if(self.preparingPath&&[self.preparingPath isEqual:path])return;
        [self open:path doc:self.selected controller:controller?:self.queueController];self.waitingForNext=NO;return;
    }
    if(![doc[@"tgAudioPrefetch"] boolValue]||!token)return;
    NSDictionary *next=self.voiceQueue.firstObject;if(![next[@"tgOriginMessage"] isEqual:doc[@"tgOriginMessage"]])return;
    if([self.preparedPath isEqual:path]||[self.preparingPath isEqual:path])return;
    self.preparingPath=path;NSString *temp=[TGAccountTempDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"tg-prefetch-%@.wav",[[NSUUID UUID] UUIDString]]];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{BOOL ok=DecodeOpus(path,temp);dispatch_async(dispatch_get_main_queue(),^{
        if(![token isEqual:self.queueToken]||![self.preparingPath isEqual:path]){if(ok)[[NSFileManager defaultManager] removeItemAtPath:temp error:NULL];return;}
        self.preparingPath=nil;if(ok){if(self.preparedPCM)[[NSFileManager defaultManager] removeItemAtPath:self.preparedPCM error:NULL];self.preparedPath=path;self.preparedPCM=temp;}
        if(self.waitingForNext&&[doc[@"tgOriginMessage"] isEqual:self.selected[@"tgOriginMessage"]]){[self open:path doc:self.selected controller:self.queueController];self.waitingForNext=NO;}
    });}});
}
- (void)tgPlayingTick{if(self.player.playing&&[UIApplication sharedApplication].applicationState==UIApplicationStateActive)[self tick];}
- (void)show:(UIViewController *)c{(void)c;self.timer=[NSTimer scheduledTimerWithTimeInterval:.25 target:self selector:@selector(tgPlayingTick) userInfo:nil repeats:YES];[self nowPlaying];[self tick];}
- (void)open:(NSString *)path doc:(NSDictionary *)doc controller:(UIViewController *)c{if([self.path isEqualToString:path]&&self.player&&!self.waitingForNext&&self.player.currentTime<self.player.duration&&[self.doc[@"tgOriginMessage"] isEqual:doc[@"tgOriginMessage"]]){[self togglePlayback];return;}
 NSString *prepared=nil;if([self.preparedPath isEqual:path]){prepared=self.preparedPCM;self.preparedPCM=nil;self.preparedPath=nil;}
 if(!doc[@"tgAudioRequest"])[self clearQueue];[self resetPlayback];self.path=path;self.doc=doc;NSUInteger gen=self.generation;NSString *ext=path.pathExtension.lowercaseString;BOOL opus=[@[@"ogg",@"oga",@"opus"] containsObject:ext]||[doc[@"tgAudioMime"] isEqual:@"audio/ogg"]||[doc[@"tgVoice"] boolValue];NSString *temp=prepared?:[TGAccountTempDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"tg-audio-%@.wav",[[NSUUID UUID] UUIDString]]];
 dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{BOOL ok=!opus||prepared!=nil||DecodeOpus(path,temp);dispatch_async(dispatch_get_main_queue(),^{if(gen!=self.generation){if(opus)[[NSFileManager defaultManager] removeItemAtPath:temp error:NULL];return;}NSError *error=nil;if(opus&&ok)self.decoded=temp;if(ok){AVAudioSession *session=[AVAudioSession sharedInstance];[session setCategory:AVAudioSessionCategoryPlayback error:&error];if(!error)[session setActive:YES error:&error];if(!error)self.player=[[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:opus?temp:path] error:&error];}if(!self.player){[self stop];if(c.view.window&&!c.presentedViewController){UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Audio" message:error.localizedDescription?:@"Unable to decode Ogg/Opus audio" preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[c presentViewController:a animated:YES completion:nil];}return;}self.player.delegate=self;self.player.enableRate=YES;self.player.rate=self.preferredRate>0?self.preferredRate:1;[self.player prepareToPlay];if([self.player play])TGVoicePlaybackStarted(self.doc);[self show:c];[self prefetchNext];});}});
}
@end
static TGAudioManager *manager;
static TGAudioManager *Manager(void){static dispatch_once_t once;dispatch_once(&once,^{manager=[TGAudioManager new];});return manager;}
void TGAudioPlay(NSString *path,NSDictionary *doc,UIViewController *controller){[Manager() fileReady:path doc:doc controller:controller];}
void TGAudioFileReady(NSString *path,NSDictionary *doc,UIViewController *controller){TGAudioManager *m=Manager();if(doc[@"tgAudioRequest"])[m fileReady:path doc:doc controller:controller];else if(controller.view.window&&!controller.presentedViewController)[m open:path doc:doc controller:controller];}
void TGAudioFileFailed(NSDictionary *doc){TGAudioManager *m=Manager();if([doc[@"tgAudioRequest"] isEqual:m.queueToken]&&[doc[@"tgOriginMessage"] isEqual:m.selected[@"tgOriginMessage"]])[m stop];}
NSDictionary *TGAudioSelect(NSDictionary *doc,NSArray *next,UIViewController *controller){TGAudioManager *m=Manager();if(!m.waitingForNext&&TGAudioMatches(doc)&&[m.doc[@"tgOriginMessage"] isEqual:doc[@"tgOriginMessage"]]&&[m.doc[@"tgOriginDialog"][@"peerKey"] isEqual:doc[@"tgOriginDialog"][@"peerKey"]]){TGAudioToggle();return nil;}[m stop];m.queueToken=[[NSUUID UUID] UUIDString];m.queueController=controller;NSMutableDictionary *first=[doc mutableCopy];first[@"tgAudioRequest"]=m.queueToken;first[@"tgVoiceReceiptSlot"]=[NSString stringWithUTF8String:tg_auth_store_slot()];m.selected=first;NSMutableArray *q=[NSMutableArray array];for(NSDictionary *d in next){NSMutableDictionary *item=[d mutableCopy];item[@"tgAudioRequest"]=m.queueToken;item[@"tgVoiceReceiptSlot"]=first[@"tgVoiceReceiptSlot"];[q addObject:item];}m.voiceQueue=q;return first;}
UIImage *TGAudioControlIcon(BOOL playing,UIColor *color){UIGraphicsBeginImageContextWithOptions(CGSizeMake(20,20),NO,0);CGContextRef c=UIGraphicsGetCurrentContext();CGContextSetFillColorWithColor(c,color.CGColor);if(playing){CGContextFillRect(c,CGRectMake(4,3,4,14));CGContextFillRect(c,CGRectMake(12,3,4,14));}else{CGContextMoveToPoint(c,5,2);CGContextAddLineToPoint(c,17,10);CGContextAddLineToPoint(c,5,18);CGContextClosePath(c);CGContextFillPath(c);}UIImage *image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();return image;}
NSDictionary *TGAudioState(void){TGAudioManager *m=Manager();if(!m.player)return nil;return @{@"doc":m.doc?:@{},@"time":@(m.player.currentTime),@"duration":@(m.player.duration),@"playing":@(m.player.playing),@"rate":@(m.player.rate)};}
BOOL TGAudioMatches(NSDictionary *doc){NSDictionary *d=TGAudioState()[@"doc"];return d&&doc[@"id"]&&[d[@"id"] isEqual:doc[@"id"]]&&[d[@"access_hash"] isEqual:doc[@"access_hash"]];}
void TGAudioToggle(void){[Manager() togglePlayback];}
void TGAudioSeek(double fraction){TGAudioManager *m=Manager();m.player.currentTime=m.player.duration*MAX(0,MIN(1,fraction));[m nowPlaying];[m tick];}
void TGAudioRate(void){[Manager() changeRate];}
void TGAudioStop(void){[manager stop];}
