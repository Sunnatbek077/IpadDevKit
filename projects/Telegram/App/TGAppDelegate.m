#import "TGLocalCache.h"
#import "TG83MediaDisk.h"
#import "TGMediaDC.h"
#import "TG80MediaCache.h"
#import "TGStickerPanel.h"
#import "TGPickerGIF53141.h"
#import "TGTouch53114.h"
#import "TGPerf5316.h"
#import "TGPerf5317Core.h"
#include <mach/mach.h>
#include <mach/mach_host.h>
#include <mach/host_info.h>
#include <pthread.h>
#include <stdio.h>
#include <sys/stat.h>
#include <errno.h>
#import "TGAppearance.h"
#import "TGStorageController.h"
#import "TGUpdateService.h"
#import "TGAppDelegate.h"
#import "TGManagement53126.h"
#import "TGChatsController.h"
#import "TGChatManagement53119.h"
#import "TGConversationController.h"
#import "TGProfileController.h"
#import "TGLoginController.h"
#include "auth_store.h"
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#import "TGAudio.h"
#import "TGMessageCell.h"
#import "TGDocument.h"
#import <Security/Security.h>
#include "tl.h"
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>


// Diagnostic-only isolation: normal mode leaves application recognizers intact.
static NSMapTable *tg114Tables;
static NSString *tg114Mode=@"off", *tg114Dir;
static NSMutableString *tg114Buffer;
static NSUInteger tg114Sequence, tg114Active;
static double tg114LastMove;
static BOOL tg114Trace(void){return ![tg114Mode isEqualToString:@"off"];}
static void TG114Line(NSString *line){
    if(!tg114Buffer)tg114Buffer=[NSMutableString new];
    if(tg114Buffer.length<131072)[tg114Buffer appendFormat:@"%@\n",line];
}
static void TG114Apply(UITableView *table, NSArray *pair){
    BOOL replyOff=[tg114Mode isEqual:@"A"]||[tg114Mode isEqual:@"C"];
    BOOL pressOff=[tg114Mode isEqual:@"B"]||[tg114Mode isEqual:@"C"];
    UIGestureRecognizer *reply=pair[0]==[NSNull null]?nil:pair[0];
    UIGestureRecognizer *press=pair[1]==[NSNull null]?nil:pair[1];
    if(reply&&reply.enabled==replyOff)reply.enabled=!replyOff;
    if(press&&press.enabled==pressOff)press.enabled=!pressOff;
    if(tg114Trace())TG114Line([NSString stringWithFormat:@"isolation mode=%@ reply=%ld press=%ld native=%d",tg114Mode,reply?(long)reply.enabled:-1L,press?(long)press.enabled:-1L,table.panGestureRecognizer.enabled]);
}
void TG114RegisterTable(UITableView *table,UIGestureRecognizer *reply,UIGestureRecognizer *press){
    if(!tg114Tables)tg114Tables=[NSMapTable weakToStrongObjectsMapTable];
    NSArray *pair=@[reply?:[NSNull null],press?:[NSNull null]];
    [tg114Tables setObject:pair forKey:table];if(tg114Trace())TG114Apply(table,pair);
}
static UITableView *TG114Table(UIView *v){
    for(;v;v=v.superview)if([v isKindOfClass:[UITableView class]]&&[tg114Tables objectForKey:(UITableView *)v])return (UITableView *)v;
    return nil;
}
static void TG114Snapshot(UITouch *touch, UITableView *table, NSString *stage){
    CGPoint p=[touch locationInView:table], prev=[touch previousLocationInView:table];
    NSMutableString *chain=[NSMutableString new];NSUInteger depth=0;
    for(UIView *v=touch.view;v&&depth++<16;v=v.superview){
        [chain appendFormat:@" /%@",NSStringFromClass([v class])];
        if([v isKindOfClass:[UIControl class]]){UIControl *c=(UIControl *)v;[chain appendFormat:@"(enabled=%d tracking=%d)",c.enabled,c.tracking];}
        for(UIGestureRecognizer *g in v.gestureRecognizers){[chain appendFormat:@" [%@:%ld:e%d]",NSStringFromClass([g class]),(long)g.state,g.enabled];}
        if(v==table)break;
    }
    NSArray *pair=[tg114Tables objectForKey:table];
    UIGestureRecognizer *reply=pair[0]==[NSNull null]?nil:pair[0], *press=pair[1]==[NSNull null]?nil:pair[1];
    [chain appendFormat:@" reply=%ld press=%ld",reply?(long)reply.state:-1L,press?(long)press.state:-1L];
    TG114Line([NSString stringWithFormat:@"t=%.3f seq=%lu mode=%@ %@ phase=%ld x=%.1f y=%.1f dx=%.1f dy=%.1f offset=%.1f native=%ld scroll=%d tracking=%d dragging=%d target=%@",touch.timestamp,(unsigned long)tg114Sequence,tg114Mode,stage,(long)touch.phase,p.x,p.y,p.x-prev.x,p.y-prev.y,table.contentOffset.y,(long)table.panGestureRecognizer.state,table.scrollEnabled,table.tracking,table.dragging,chain]);
}
@implementation TG114TraceWindow
- (void)tg114Start {
    NSString *cache=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];
    if(!cache)return;
    tg114Dir=[cache stringByAppendingPathComponent:@"TelegramLegacyPerf53115"];
    [[NSFileManager defaultManager] createDirectoryAtPath:tg114Dir withIntermediateDirectories:YES attributes:nil error:NULL];
    [self tg114Poll:nil];
    NSTimer *timer=[NSTimer timerWithTimeInterval:1 target:self selector:@selector(tg114Poll:) userInfo:nil repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:timer forMode:NSRunLoopCommonModes];
}
- (void)tg114Poll:(NSTimer *)timer {
    (void)timer;
    if(!tg114Dir)return;
    // Do not toggle recognizers in the middle of an active touch sequence.
    NSString *path=[tg114Dir stringByAppendingPathComponent:@"touch-mode"];
    NSDictionary *attrs=[[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];
    NSData *data=([attrs fileSize]<=16&&[attrs[NSFileType] isEqual:NSFileTypeRegular])?[NSData dataWithContentsOfFile:path]:nil;
    NSString *mode=data.length<=16?[[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]:nil;
    if(![@[@"off",@"trace",@"A",@"B",@"C"] containsObject:mode?:@""])mode=@"off";
    if(!tg114Active&&![mode isEqual:tg114Mode]){
        tg114Mode=[mode copy];TG114Line([NSString stringWithFormat:@"mode=%@ applied",mode]);
        for(UITableView *table in tg114Tables.keyEnumerator)TG114Apply(table,[tg114Tables objectForKey:table]);
    }
    if(!tg114Buffer.length)return;
    NSString *log=[tg114Dir stringByAppendingPathComponent:@"TGTouch.log"];
    NSData *batch=[tg114Buffer dataUsingEncoding:NSUTF8StringEncoding];[tg114Buffer setString:@""];
    // Bound the diagnostic file to about 1 MiB; preserve latest batch on rotation.
    unsigned long long size=[[[NSFileManager defaultManager] attributesOfItemAtPath:log error:NULL] fileSize];
    if(size+batch.length>1048576||![[NSFileManager defaultManager] fileExistsAtPath:log]){[batch writeToFile:log atomically:YES];return;}
    NSFileHandle *f=[NSFileHandle fileHandleForWritingAtPath:log];
    @try{[f seekToEndOfFile];[f writeData:batch];[f closeFile];}@catch(NSException *e){(void)e;}
}
- (void)sendEvent:(UIEvent *)event {
    if(event.type!=UIEventTypeTouches){[super sendEvent:event];return;}
    UITouch *touch=event.allTouches.anyObject;
    if(!touch){[super sendEvent:event];return;}
    UITableView *table=TG114Table(touch.view);
    // If an overlay won hit testing over a visible registered table, capture it too.
    if(!table&&tg114Trace()){
        for(UITableView *candidate in tg114Tables.keyEnumerator){
            if(candidate.window!=self||candidate.hidden||candidate.alpha<.01)continue;
            CGPoint point=[touch locationInView:candidate];
            if(CGRectContainsPoint(candidate.bounds,point)){table=candidate;break;}
        }
    }
    BOOL began=touch.phase==UITouchPhaseBegan, ended=touch.phase==UITouchPhaseEnded||touch.phase==UITouchPhaseCancelled;
    // Single-finger diagnostic protocol; no interference with normal dispatch.
    tg114Active=0;
    for(UITouch *item in event.allTouches)if(item.phase!=UITouchPhaseEnded&&item.phase!=UITouchPhaseCancelled)tg114Active++;
    if(began){tg114Sequence++;tg114LastMove=0;}
    BOOL sample=event.allTouches.count==1&&table&&tg114Trace()&&(began||ended||(touch.phase==UITouchPhaseMoved&&touch.timestamp-tg114LastMove>=.05));
    if(sample){tg114LastMove=touch.timestamp;TG114Snapshot(touch,table,@"pre");}
    [super sendEvent:event];
    if(sample)TG114Snapshot(touch,table,@"post");

}
@end

// Native iOS 8 template icon: no SF Symbols or external assets required.
static UIImage *TGSettingsGearIcon(void) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28, 28), NO, 0.0);
    CGContextRef c = UIGraphicsGetCurrentContext();
    if (!c) { UIGraphicsEndImageContext(); return nil; }
    CGContextSetFillColorWithColor(c, [UIColor blackColor].CGColor);
    CGContextBeginPath(c);
    // Eight teeth, with broad flat tips and recessed roots.
    const CGFloat radii[] = {10.0, 13.0, 13.0, 10.0};
    const CGFloat offsets[] = {-0.29, -0.19, 0.19, 0.29};
    for (int tooth = 0; tooth < 8; tooth++) {
        for (int j = 0; j < 4; j++) {
            CGFloat a = (CGFloat)(-1.5707963267948966 + tooth * 0.7853981633974483 + offsets[j]);
            CGFloat x = 14 + radii[j] * cos(a), y = 14 + radii[j] * sin(a);
            if (tooth == 0 && j == 0) CGContextMoveToPoint(c, x, y);
            else CGContextAddLineToPoint(c, x, y);
        }
    }
    CGContextClosePath(c);
    CGContextAddEllipseInRect(c, CGRectMake(8.5, 8.5, 11, 11));
    CGContextEOFillPath(c);
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}



// Original, compact telephone glyph; template tint follows the native tab bar.
static UIImage *TGCallsTabIcon(void) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28,28),NO,0);
    [[UIColor blackColor] setFill];
    UIBezierPath *p=[UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(5,3)];
    [p addQuadCurveToPoint:CGPointMake(9,3) controlPoint:CGPointMake(7,1)];
    [p addLineToPoint:CGPointMake(12,8)];
    [p addQuadCurveToPoint:CGPointMake(11,11) controlPoint:CGPointMake(13,10)];
    [p addLineToPoint:CGPointMake(9,13)];
    [p addQuadCurveToPoint:CGPointMake(15,19) controlPoint:CGPointMake(11,17)];
    [p addLineToPoint:CGPointMake(18,17)];
    [p addQuadCurveToPoint:CGPointMake(20,17) controlPoint:CGPointMake(19,16)];
    [p addLineToPoint:CGPointMake(25,20)];
    [p addQuadCurveToPoint:CGPointMake(25,24) controlPoint:CGPointMake(27,22)];
    [p addQuadCurveToPoint:CGPointMake(19,26) controlPoint:CGPointMake(23,27)];
    [p addQuadCurveToPoint:CGPointMake(2,9) controlPoint:CGPointMake(7,22)];
    [p addQuadCurveToPoint:CGPointMake(5,3) controlPoint:CGPointMake(1,5)];
    [p closePath];[p fill];
    UIImage *i=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();
    return [i imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

static NSString *const TGSlotKey=@"TG35.ActiveSlot";
static NSString *const TGRosterKey=@"TG35.Accounts";
static NSString *const TGLegacySlot=@"production.dc2.v1";
static BOOL ValidSlot(NSString *s){return [s isKindOfClass:[NSString class]]&&([s isEqual:TGLegacySlot]||([s hasPrefix:@"account."]&&[[NSUUID alloc] initWithUUIDString:[s substringFromIndex:8]]!=nil));}
static NSString *CurrentSlot(void){return [NSString stringWithUTF8String:tg_auth_store_slot()];}
static NSDictionary *Roster(void){NSDictionary *r=[[NSUserDefaults standardUserDefaults] dictionaryForKey:TGRosterKey];return r?:@{};}
static void RegisterSlot(NSString *label){NSMutableDictionary *r=[Roster() mutableCopy];if(label.length)r[CurrentSlot()]=label;else if(!r[CurrentSlot()])r[CurrentSlot()]=[CurrentSlot() isEqual:TGLegacySlot]?@"Original account":[NSString stringWithFormat:@"Account %@",[[CurrentSlot() substringFromIndex:8] substringToIndex:8]];[[NSUserDefaults standardUserDefaults] setObject:r forKey:TGRosterKey];[[NSUserDefaults standardUserDefaults] synchronize];}
static BOOL ChooseSlot(NSString *slot){if(!ValidSlot(slot))return NO;NSUserDefaults *d=[NSUserDefaults standardUserDefaults];[d setObject:slot forKey:TGSlotKey];return [d synchronize];}
static bool DecodeLogout(const uint8_t *data,size_t length,void *ctx){(void)ctx;TLReader r;uint32_t kind,flags;tl_reader_init(&r,data,length);if(!tl_read_u32(&r,&kind)||kind!=0xc3a2835fu||!tl_read_u32(&r,&flags)||(flags&~1u))return false;if(flags&1u){const uint8_t *token;size_t size;if(!tl_read_bytes(&r,&token,&size))return false;}return tl_reader_remaining(&r)==0;}
static BOOL RemovePath(NSString *path){NSFileManager *fm=[NSFileManager defaultManager];return ![fm fileExistsAtPath:path]||[fm removeItemAtPath:path error:NULL];}
static BOOL CleanupOwner(NSString *owner,NSString *slot){
    BOOL ok=YES;
    NSString *c=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];
    NSString *a=[NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES) firstObject];
    for(NSString *kind in @[@"Photos",@"Documents"]){NSString *path=[[[c stringByAppendingPathComponent:@"TelegramLegacy"] stringByAppendingPathComponent:kind] stringByAppendingPathComponent:owner];if(!RemovePath(path))ok=NO;}
    NSString *registry=[a stringByAppendingPathComponent:@"TelegramLegacy/MediaRegistry-v1"];
    for(NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:registry error:NULL]){
        NSArray *parts=[[name stringByDeletingPathExtension] componentsSeparatedByString:@"-"];
        if([name hasSuffix:@".plist"]&&parts.count==3&&[parts[1] isEqual:owner]&&!RemovePath([registry stringByAppendingPathComponent:name]))ok=NO;
    }
    if(!RemovePath([[a stringByAppendingPathComponent:@"TelegramLegacy/UploadOutbox"] stringByAppendingPathComponent:slot]))ok=NO;
    NSString *history=[[a stringByAppendingPathComponent:@"TelegramLegacy/History"] stringByAppendingPathComponent:[owner stringByAppendingString:@".sqlite"]];
    for(NSString *suffix in @[@"",@"-wal",@"-shm"])if(!RemovePath([history stringByAppendingString:suffix]))ok=NO;
    if(!RemovePath([[c stringByAppendingPathComponent:@"TelegramLegacy/Picker"] stringByAppendingPathComponent:slot]))ok=NO;
    NSString *raster=[c stringByAppendingPathComponent:@"TelegramLegacy/TGS58"],*prefix=[slot stringByAppendingString:@"-"];
    for(NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:raster error:nil])
        if([name hasPrefix:prefix]&&[name hasSuffix:@".rgba"]&&!RemovePath([raster stringByAppendingPathComponent:name]))ok=NO;

    NSString *avatars=[c stringByAppendingPathComponent:@"TelegramLegacy/ChatAvatars"];
    if(!RemovePath([avatars stringByAppendingPathComponent:slot]))ok=NO;
    // Old unscoped avatar files were only used by the original account.
    if([slot isEqual:TGLegacySlot])for(NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:avatars error:NULL])if([name hasSuffix:@".jpg"]&&!RemovePath([avatars stringByAppendingPathComponent:name]))ok=NO;
    NSString *tmp=NSTemporaryDirectory();if(!RemovePath([[tmp stringByAppendingPathComponent:@"TelegramLegacyAccounts"] stringByAppendingPathComponent:slot]))ok=NO;
    if([slot isEqual:TGLegacySlot])for(NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:tmp error:NULL]){
        if([name hasPrefix:@"tg-prefetch-"]||[name hasPrefix:@"tg-audio-"]||[name hasPrefix:@"tg-stream-"]||[name isEqual:@"TelegramLegacy-stream-duration.log"])if(!RemovePath([tmp stringByAppendingPathComponent:name]))ok=NO;
    }
    NSDictionary *base=@{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,(__bridge id)kSecAttrService:@"com.telegramlegacy.mtproto.media",(__bridge id)kSecAttrAccessGroup:@"com.telegramlegacy"};
    NSMutableDictionary *q=[base mutableCopy];q[(__bridge id)kSecReturnAttributes]=@YES;q[(__bridge id)kSecMatchLimit]=(__bridge id)kSecMatchLimitAll;
    CFTypeRef result=NULL;OSStatus status=SecItemCopyMatching((__bridge CFDictionaryRef)q,&result);
    if(status==errSecSuccess){NSArray *rows=(__bridge NSArray *)result;NSString *prefix=[NSString stringWithFormat:@"production.%@.",owner];for(NSDictionary *row in rows){NSString *account=row[(__bridge id)kSecAttrAccount];if([account hasPrefix:prefix]){NSMutableDictionary *del=[base mutableCopy];del[(__bridge id)kSecAttrAccount]=account;OSStatus e=SecItemDelete((__bridge CFDictionaryRef)del);if(e!=errSecSuccess&&e!=errSecItemNotFound)ok=NO;}}}else if(status!=errSecItemNotFound)ok=NO;if(result)CFRelease(result);return ok;
}
static NSString *const TGCleanupKey=@"TG35.PendingLogout";
// A journal survives a crash after server logout; cleanup repeats on the next launch.
static BOOL FinishPendingLogout(void){
    NSUserDefaults *d=[NSUserDefaults standardUserDefaults];NSDictionary *pending=[d dictionaryForKey:TGCleanupKey];if(!pending)return YES;
    NSString *slot=pending[@"slot"],*owner=pending[@"owner"];if(!ValidSlot(slot)||![owner isKindOfClass:[NSString class]]||owner.length!=16||[owner rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdef"] invertedSet]].location!=NSNotFound)return NO;
    NSDictionary *query=@{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,(__bridge id)kSecAttrService:@"com.telegramlegacy.mtproto",(__bridge id)kSecAttrAccount:slot,(__bridge id)kSecAttrAccessGroup:@"com.telegramlegacy"};
    OSStatus st=SecItemDelete((__bridge CFDictionaryRef)query);if(st!=errSecSuccess&&st!=errSecItemNotFound)return NO;
    TG83RetireAccount(owner,slot);TGMediaDCRetireOwner(owner);
    if(!CleanupOwner(owner,slot))return NO;
    NSMutableDictionary *r=[Roster() mutableCopy];[r removeObjectForKey:slot];[d setObject:r forKey:TGRosterKey];NSMutableDictionary *ids=[[d dictionaryForKey:@"TG103.AuthorizedUserIDs"] mutableCopy];[ids removeObjectForKey:slot];if(ids)[d setObject:ids forKey:@"TG103.AuthorizedUserIDs"];
    if([[d stringForKey:TGSlotKey] isEqual:slot]||![d stringForKey:TGSlotKey]){NSString *next=pending[@"next"];if(!ValidSlot(next)||[next isEqual:slot]||r[next])next=[[r allKeys] firstObject]?:[@"account." stringByAppendingString:[[NSUUID UUID] UUIDString]];[d setObject:next forKey:TGSlotKey];}
    NSString *routePrefix=[NSString stringWithFormat:@"TG35.Route.%@.",slot];
    for(NSString *key in [[d dictionaryRepresentation] allKeys])if([key hasPrefix:routePrefix]||([slot isEqual:TGLegacySlot]&&([key hasPrefix:@"TGMediaRoute."]||[key hasPrefix:@"TGMediaRegularUntil."])))[d removeObjectForKey:key];
    [d removeObjectForKey:[@"TG64.Reactions." stringByAppendingString:slot]];
    [d removeObjectForKey:[@"TG66.Reactions." stringByAppendingString:slot]];
    NSArray *exact=@[[@"TG46.StickerIDs." stringByAppendingString:slot],[@"TG46.PackTypes." stringByAppendingString:slot],[@"TG43.GIFIDs." stringByAppendingString:slot],[@"tg100.background.fetch." stringByAppendingString:slot],[@"TGOrganization.5302." stringByAppendingString:owner]];
    for(NSString *key in exact)[d removeObjectForKey:key];
    NSArray *prefixes=@[[NSString stringWithFormat:@"TG36.AutoPreview.%@.",slot],[NSString stringWithFormat:@"TG88ForumMode:%@:",slot],[NSString stringWithFormat:@"TGComposerDraft.v1.%lu:%@.",(unsigned long)slot.length,slot],[NSString stringWithFormat:@"TGComposerDraft.thread.v1.%lu:%@.",(unsigned long)slot.length,slot]];
    for(NSString *key in [[d dictionaryRepresentation] allKeys])for(NSString *prefix in prefixes)if([key hasPrefix:prefix]){[d removeObjectForKey:key];break;}
    NSMutableDictionary *queued=[[d dictionaryForKey:@"TG36.PendingCacheClear"] mutableCopy];if(queued[slot]){[queued removeObjectForKey:slot];[d setObject:queued forKey:@"TG36.PendingCacheClear"];}
    // Keep the journal durable until all deletions and the next slot have been saved.
    if(![d synchronize])return NO;
    [d removeObjectForKey:TGCleanupKey];if([d synchronize])return YES;
    [d setObject:pending forKey:TGCleanupKey];return NO;
}


@interface TGAppDelegate ()
    <UISplitViewControllerDelegate>
@property(nonatomic,assign) BOOL accountOperation;
@property(nonatomic,copy) NSString *logoutNextSlot;
@property(nonatomic,copy) NSDictionary *logoutJournal;
@property(nonatomic,assign) BOOL logoutCleaning;
@property(nonatomic,strong) NSTimer *presenceTimer;
- (void)showAuthenticatedUIWithProfile:(NSDictionary *)seed;
@end

// One native iPad master/detail container for each tab.
@interface TG93EmptyDetail : UIViewController
@property(nonatomic,copy) NSString *prompt;
@property(nonatomic,strong) UILabel *hint;
@end
@implementation TG93EmptyDetail
- (void)viewDidLoad {
    [super viewDidLoad];
    self.hint=[UILabel new];self.hint.text=self.prompt;
    self.hint.font=[UIFont systemFontOfSize:16];
    self.hint.textAlignment=NSTextAlignmentCenter;self.hint.numberOfLines=0;
    [self.view addSubview:self.hint];[self tgApplyAppearance];
}
- (void)tgApplyAppearance {
    TGThemeApplyChrome(self);self.view.backgroundColor=TGThemeColor(@"chat");
    self.hint.textColor=TGThemeColor(@"secondary");
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w=CGRectGetWidth(self.view.bounds),h=CGRectGetHeight(self.view.bounds);
    CGFloat top=self.topLayoutGuide.length,bottom=self.bottomLayoutGuide.length;
    self.hint.frame=CGRectMake(16,top+MAX(0,h-top-bottom-80)/2,MAX(0,w-32),80);
}
@end
static TG93EmptyDetail *TG93Empty(NSString *title,NSString *prompt) {
    TG93EmptyDetail *empty=[TG93EmptyDetail new];empty.title=title;empty.prompt=prompt;return empty;
}
static UISplitViewController *TG93Split(UIViewController *master,UIViewController *detail,id<UISplitViewControllerDelegate> delegate) {
    UINavigationController *left=[[UINavigationController alloc]initWithRootViewController:master];
    UINavigationController *right=[[UINavigationController alloc]initWithRootViewController:detail];
    UISplitViewController *split=[UISplitViewController new];split.delegate=delegate;
    split.viewControllers=@[left,right];
    split.preferredDisplayMode=UISplitViewControllerDisplayModeAllVisible;
    split.preferredPrimaryColumnWidthFraction=.36;
    split.minimumPrimaryColumnWidth=300;split.maximumPrimaryColumnWidth=390;
    return split;
}

@implementation TGAppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:
        (NSDictionary *)launchOptions
{
    TGPerfInitialize();
    self.window = [[TG114TraceWindow alloc]
        initWithFrame:[UIScreen mainScreen].bounds];

    if(!FinishPendingLogout()){
        UIViewController *blocked=[UIViewController new];blocked.view.backgroundColor=[UIColor whiteColor];UILabel *label=[[UILabel alloc] initWithFrame:CGRectMake(20,80,680,100)];label.numberOfLines=0;label.text=@"Account cleanup incomplete. Unlock the device and reopen Telegram Legacy to retry.";[blocked.view addSubview:label];self.window.rootViewController=blocked;
    }else{
        NSString *slot=[[NSUserDefaults standardUserDefaults] stringForKey:TGSlotKey];if(!ValidSlot(slot))slot=TGLegacySlot;tg_auth_store_select(slot.UTF8String);
        UIViewController *waiting=[UIViewController new];waiting.view.backgroundColor=[UIColor whiteColor];
        UIActivityIndicatorView *spinner=[[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];spinner.center=CGPointMake(CGRectGetMidX(waiting.view.bounds),CGRectGetMidY(waiting.view.bounds));spinner.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin|UIViewAutoresizingFlexibleRightMargin|UIViewAutoresizingFlexibleTopMargin|UIViewAutoresizingFlexibleBottomMargin;[waiting.view addSubview:spinner];[spinner startAnimating];self.window.rootViewController=waiting;
        __weak TGAppDelegate *weakSelf=self;TGStorageApplyPending(^{[weakSelf routeInitialScreen];});
    }
    [(TG114TraceWindow *)self.window tg114Start];
    [self.window makeKeyAndVisible];
    return YES;
}

- (void)tg103UpdatePresence:(BOOL)offline {
    if(self.accountOperation||!self.window||![self.window.rootViewController isKindOfClass:[UITabBarController class]])return;
    NSString *slot=CurrentSlot();if(!TGCMSlotValid(slot))return;
    TG26RPC(@"account.updateStatus",@{@"offline":@(offline)},slot,YES,^(id value,NSString *error){(void)value;(void)error;});
}
- (void)tg103PresenceTick:(NSTimer *)timer {
    (void)timer;if([UIApplication sharedApplication].applicationState==UIApplicationStateActive)[self tg103UpdatePresence:NO];
}
- (void)applicationDidBecomeActive:(UIApplication *)application {
    (void)application;[self.presenceTimer invalidate];self.presenceTimer=[NSTimer scheduledTimerWithTimeInterval:240 target:self selector:@selector(tg103PresenceTick:) userInfo:nil repeats:YES];
    // Let the shared connection reactivate before queuing presence.
    __weak TGAppDelegate *w=self;dispatch_async(dispatch_get_main_queue(),^{if([UIApplication sharedApplication].applicationState==UIApplicationStateActive)[w tg103UpdatePresence:NO];});
}
- (void)applicationWillResignActive:(UIApplication *)application {
    (void)application;[self.presenceTimer invalidate];self.presenceTimer=nil;[self tg103UpdatePresence:YES];
}
- (void)application:(UIApplication *)application performFetchWithCompletionHandler:(void (^)(UIBackgroundFetchResult))completionHandler{
    (void)application;TG100PerformBackgroundFetch(completionHandler);
}
- (void)routeInitialScreen
{
    TGAuthKey auth = {0};
    int64_t offset = 0;
    TGStoreResult state = tg_auth_store_load(&auth, &offset);
    tg_auth_clear(&auth);
    if (state == TG_STORE_OK) {
        [self showAuthenticatedUI];
        return;
    }
    if (state == TG_STORE_ERROR) {
        UIViewController *blocked = [UIViewController new];
        blocked.view.backgroundColor = [UIColor whiteColor];
        UIButton *retry = [UIButton buttonWithType:UIButtonTypeSystem];
        retry.frame = CGRectMake(20, 100, 280, 60);
        [retry setTitle:@"Keychain unavailable — Retry" forState:UIControlStateNormal];
        [retry addTarget:self action:@selector(routeInitialScreen) forControlEvents:UIControlEventTouchUpInside];
        [blocked.view addSubview:retry];
        self.window.rootViewController = blocked;
        return;
    }
    [self showLoginUI];
}

- (void)showLoginUI {
    TGLoginController *login = [TGLoginController new];
    NSDictionary *ids=[[NSUserDefaults standardUserDefaults] dictionaryForKey:@"TG103.AuthorizedUserIDs"];
    NSMutableArray *excluded=[NSMutableArray new];for(NSString *slot in Roster()){NSNumber *uid=ids[slot];if([uid isKindOfClass:[NSNumber class]]&&uid.longLongValue>0&&![excluded containsObject:uid])[excluded addObject:uid];}
    login.excludedUserIDs=excluded;
    __weak TGAppDelegate *weakSelf = self;
    __weak TGLoginController *weakLogin=login;
    NSString *loginSlot=CurrentSlot();
    login.authorized = ^{ TGAppDelegate *app=weakSelf;if(!app||!weakLogin||!tg_auth_store_matches(loginSlot.UTF8String)||![(UINavigationController *)app.window.rootViewController isKindOfClass:[UINavigationController class]]||((UINavigationController *)app.window.rootViewController).viewControllers.firstObject!=weakLogin)return;RegisterSlot(weakLogin.accountLabel);NSNumber *uid=weakLogin.authorizedUserID;
        if(uid.longLongValue>0){NSUserDefaults *d=[NSUserDefaults standardUserDefaults];NSMutableDictionary *map=[[d dictionaryForKey:@"TG103.AuthorizedUserIDs"] mutableCopy]?:[NSMutableDictionary new];map[CurrentSlot()]=uid;[d setObject:map forKey:@"TG103.AuthorizedUserIDs"];}[weakSelf showAuthenticatedUIWithProfile:weakLogin.authorizedProfile]; };
    if(Roster().count)login.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Accounts" style:UIBarButtonItemStylePlain target:self action:@selector(showAccounts)];
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:login];TGThemeApply();
}

- (void)showAuthenticatedUI { [self showAuthenticatedUIWithProfile:nil]; }
- (void)showAuthenticatedUIWithProfile:(NSDictionary *)seed
{
    RegisterSlot(nil);
    UIColor *blue =
        [UIColor colorWithRed:0.16
                        green:0.57
                         blue:0.85
                        alpha:1.0];

    TGChatsController *chats =
        [[TGChatsController alloc]
            initWithStyle:UITableViewStylePlain];

    TGConversationController *conversation =
        [[TGConversationController alloc]
            initWithDialog:nil];

    UISplitViewController *split=TG93Split(chats,conversation,self);
    split.tabBarItem=[[UITabBarItem alloc]initWithTitle:@"Chats" image:[UIImage imageNamed:@"ChatsTab"] tag:0];

    TGProfileController *profile=[[TGProfileController alloc]init];
    if(seed){profile.initialProfile=seed;TGCacheWrite(@"profile:self:v105",@[seed]);}
    UISplitViewController *settings=TG93Split(profile,TG93Empty(@"Settings",@"Select a setting"),self);
    settings.tabBarItem=[[UITabBarItem alloc]initWithTitle:@"Settings" image:TGSettingsGearIcon() tag:1];

    UITabBarController *tabs=[[UITabBarController alloc]init];
    NSString *contactsSlot=TGCMCurrentSlot();
    __weak UITabBarController *weakTabs=tabs;
    // Preserve the selected tab: contacts and call history open the conversation
    // in their own secondary column, never by switching to Chats.
    TGCMRoute openChat=^(NSDictionary *row){
        UITabBarController *t=weakTabs;
        UIViewController *branch=t.selectedViewController;
        if(!t.view.window||!TGCMSlotValid(contactsSlot)||!row[@"peerKey"]||
           ![branch isKindOfClass:[UISplitViewController class]]||
           (branch.tabBarItem.tag!=2&&branch.tabBarItem.tag!=3))return;
        UISplitViewController *s=(UISplitViewController *)branch;
        UINavigationController *left=(id)s.viewControllers.firstObject;
        if(![left isKindOfClass:[UINavigationController class]]||
           left.topViewController!=left.viewControllers.firstObject||left.presentedViewController)return;
        [left.view endEditing:YES];
        if(!s.collapsed){
            UINavigationController *right=(id)s.viewControllers.lastObject;
            if(![right isKindOfClass:[UINavigationController class]])return;
            UIViewController *root=right.viewControllers.firstObject;
            if(right.viewControllers.count==1&&[root isKindOfClass:[TGConversationController class]]&&
               [(TGConversationController *)root tg96MatchesDialog:row])return;
        }
        TGConversationController *chat=[[TGConversationController alloc]initWithDialog:row];
        UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:chat];
        TGThemeApplyChrome(nav);
        [s showDetailViewController:nav sender:left.topViewController];
    };
    UIViewController *contactsRoot=TGCMContactsTabRoot(contactsSlot,openChat);
    UISplitViewController *contacts=TG93Split(contactsRoot,TG93Empty(@"Contacts",@"Select a contact"),self);
    contacts.tabBarItem=[[UITabBarItem alloc]initWithTabBarSystemItem:UITabBarSystemItemContacts tag:2];
    UIViewController *callsRoot=TGCMCallsTabRoot(contactsSlot,openChat);
    UISplitViewController *calls=TG93Split(callsRoot,TG93Empty(@"Calls",@"Select a call"),self);
    calls.tabBarItem=[[UITabBarItem alloc]initWithTitle:@"Calls" image:TGCallsTabIcon() tag:3];
    tabs.viewControllers=@[contacts,calls,split,settings];
    tabs.selectedViewController=split;
    tabs.tabBar.tintColor=blue;

    self.window.rootViewController = tabs;

    [self.window makeKeyAndVisible];
    TGThemeApply();
    TGUpdatesStart();TG100ConfigureBackground();
    NSString *presenceSlot=CurrentSlot();__weak UITabBarController *presenceTabs=tabs;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,3ll*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(self.window.rootViewController==presenceTabs&&TGCMSlotValid(presenceSlot)&&[UIApplication sharedApplication].applicationState==UIApplicationStateActive)[self tg103UpdatePresence:NO];});
    NSString *pickerSlot=CurrentSlot();dispatch_after(dispatch_time(DISPATCH_TIME_NOW,4ll*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(TGCMSlotValid(pickerSlot)&&[[UIApplication sharedApplication] applicationState]==UIApplicationStateActive)TGStickerWarmLibrary(pickerSlot);});

    NSLog(
        @"[TelegramLegacy] v0.0.41.3 launched"
    );

}

- (BOOL)splitViewController:(UISplitViewController *)split collapseSecondaryViewController:(UIViewController *)secondary ontoPrimaryViewController:(UIViewController *)primary {
    (void)split;(void)primary;
    if([secondary isKindOfClass:[UINavigationController class]]){
        NSArray *stack=((UINavigationController *)secondary).viewControllers;
        if(stack.count==1&&[stack.firstObject isKindOfClass:[TG93EmptyDetail class]])return YES;
    }
    return NO;
}

- (UIViewController *)accountPresenter {
    UIViewController *v=self.window.rootViewController;
    while(v.presentedViewController)v=v.presentedViewController;
    return v;
}
- (void)message:(NSString *)title detail:(NSString *)detail {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:detail preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[[self accountPresenter] presentViewController:a animated:YES completion:nil];
}
- (void)showAccountTransitionScreen:(NSString *)title detail:(NSString *)detail {
    NSAssert([NSThread isMainThread], @"Account UI must run on main thread");
    self.accountOperation=YES;
    TGUpdatesPause();
    [TGMessageCell tgStopActiveRound];
    TGAudioStop();
    TG41GIFClearMemory();TG80MediaClearAll();
    TGDocumentsStopForAccountTransition();
    UIViewController *screen=[UIViewController new];
    screen.view.backgroundColor=TGThemeColor(@"group");
    screen.title=title;
    UILabel *label=[UILabel new];label.numberOfLines=0;label.textAlignment=NSTextAlignmentCenter;
    label.font=[UIFont systemFontOfSize:18];label.textColor=TGThemeColor(@"text");label.text=detail;
    label.frame=CGRectInset(screen.view.bounds,32,32);
    label.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    [screen.view addSubview:label];
    self.window.rootViewController=[[UINavigationController alloc] initWithRootViewController:screen];TGThemeApply();
    [self.window makeKeyAndVisible];
}
- (void)restartForSlot:(NSString *)slot {
    if(self.accountOperation||!ValidSlot(slot))return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Switch account" message:@"To isolate existing downloads and sessions, close Telegram Legacy from the app switcher and reopen it after confirming." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Continue" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        (void)action;if(!ChooseSlot(slot)){[self message:@"Settings" detail:@"Could not persist account selection."];return;}
        [self showAccountTransitionScreen:@"Account selected" detail:@"Close Telegram Legacy from the app switcher, then reopen it to use the selected account."];
    }]];
    [[self accountPresenter] presentViewController:a animated:YES completion:nil];
}
- (void)addAccountFromSettings {
    if(self.accountOperation)return;
    if(Roster().count>=8){[self message:@"Accounts" detail:@"Account limit reached."];return;}
    [self restartForSlot:[@"account." stringByAppendingString:[[NSUUID UUID] UUIDString]]];
}
- (void)showAccounts {
    if(self.accountOperation)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Accounts & Settings" message:[NSString stringWithFormat:@"%@\nHome DC: %u",Roster()[CurrentSlot()]?:@"New account",tg_auth_home_dc()] preferredStyle:UIAlertControllerStyleAlert];
    NSDictionary *r=Roster();for(NSString *slot in [[r allKeys] sortedArrayUsingSelector:@selector(compare:)]){if(!ValidSlot(slot)||[slot isEqual:CurrentSlot()])continue;NSString *title=r[slot];[a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){(void)action;[self restartForSlot:slot];}]];}
    if(r.count<8)[a addAction:[UIAlertAction actionWithTitle:@"Add Account" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){(void)action;[self restartForSlot:[@"account." stringByAppendingString:[[NSUUID UUID] UUIDString]]];}]];
    if(r[CurrentSlot()])[a addAction:[UIAlertAction actionWithTitle:@"Log Out" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){(void)action;[self confirmLogout];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[[self accountPresenter] presentViewController:a animated:YES completion:nil];
}
- (void)confirmLogout {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Log out this account?" message:@"The server session will be revoked and its local credentials and cache removed. Other accounts remain signed in." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Log Out" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){(void)action;[self performLogout];}]];[[self accountPresenter] presentViewController:a animated:YES completion:nil];
}
- (void)tg100DeleteAccountForSlot:(NSString *)slot proof:(NSDictionary *)proof {
    if(self.accountOperation||!TGCMSlotValid(slot)||![slot isEqual:CurrentSlot()])return;
    // Never run this from a background sync or retry an uncertain irreversible request.
    self.accountOperation=YES;
    UIViewController *presenter=[self accountPresenter];
    if([presenter isKindOfClass:[UIAlertController class]]){self.accountOperation=NO;return;}
    UIAlertController *progress=[UIAlertController alertControllerWithTitle:@"Deleting account" message:@"Waiting for Telegram confirmation…" preferredStyle:UIAlertControllerStyleAlert];
    [presenter presentViewController:progress animated:YES completion:nil];
    TGNetworkUrgent(^{@autoreleasepool{
        TGAuthKey auth={0};int64_t clock=0;NSMutableString *owner=[NSMutableString string];
        if(TGCMSlotValid(slot)&&tg_auth_store_load(&auth,&clock)==TG_STORE_OK){for(unsigned i=0;i<8;i++)[owner appendFormat:@"%02x",(unsigned)auth.auth_key_id[i]];}
        tg_auth_clear(&auth);
        dispatch_async(dispatch_get_main_queue(), ^{
            if(owner.length!=16||!TGCMSlotValid(slot)){
                self.accountOperation=NO;[progress dismissViewControllerAnimated:YES completion:^{[self message:@"Deletion not sent" detail:@"The current account could not be verified."];}];return;
            }
            NSMutableDictionary *args=[@{@"reason":@"User requested account deletion"} mutableCopy];if(proof)args[@"password"]=proof;
            TG26RPC(@"account.deleteAccount",args,slot,YES,^(id response,NSString *err){
                if(err||![response isKindOfClass:[NSNumber class]]||![response boolValue]){
                    self.accountOperation=NO;NSString *detail=err?:@"The server did not confirm deletion. Local credentials were preserved. Verify account status before trying again.";
                    [progress dismissViewControllerAnimated:YES completion:^{[self message:@"Deletion not confirmed" detail:detail];}];return;
                }
                TGUpdatesPause();
                NSUserDefaults *d=[NSUserDefaults standardUserDefaults];
                [d setObject:@{@"slot":slot,@"owner":owner} forKey:TGCleanupKey];
                BOOL cleanupRecorded=[d synchronize];
                tg_auth_store_delete();
                NSString *detail=cleanupRecorded?@"Telegram confirmed account deletion. Close Telegram Legacy from the app switcher and reopen it to finish local cleanup.":@"Telegram confirmed account deletion, but the local cleanup journal could not be saved. Reopen the app and verify removal.";
                if(progress.presentingViewController)[progress dismissViewControllerAnimated:NO completion:^{[self showAccountTransitionScreen:@"Account deleted" detail:detail];}];else [self showAccountTransitionScreen:@"Account deleted" detail:detail];
            });
        });
    }});
}
- (void)finishLiveLogout {
    if(self.logoutCleaning||!self.logoutNextSlot.length||!self.logoutJournal)return;
    self.logoutCleaning=YES;
    [self showAccountTransitionScreen:@"Logging out" detail:@"Removing local account data…"];
    TG100ConfigureBackground();
    NSString *next=self.logoutNextSlot;NSDictionary *journal=self.logoutJournal;
    dispatch_async(TGNetworkQueue(), ^{@autoreleasepool{
        NSUserDefaults *d=[NSUserDefaults standardUserDefaults];
        [d setObject:journal forKey:TGCleanupKey];
        BOOL ok=[d synchronize];
        if(ok){TGCacheDrainForLogout();ok=FinishPendingLogout();}
        if(ok)ok=[[d stringForKey:TGSlotKey] isEqual:next]&&tg_auth_store_prepare_login(next.UTF8String);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.logoutCleaning=NO;
            if(ok){
                self.logoutJournal=nil;self.logoutNextSlot=nil;self.accountOperation=NO;
                [self showLoginUI];[self.window makeKeyAndVisible];return;
            }
            [self showAccountTransitionScreen:@"Cleanup incomplete" detail:@"Could not remove all local account data. Unlock the device and retry."];
            UINavigationController *nav=(id)self.window.rootViewController;
            nav.topViewController.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Retry" style:UIBarButtonItemStylePlain target:self action:@selector(finishLiveLogout)];
        });
    }});
}
- (void)performLogout {
    if(self.accountOperation)return;self.accountOperation=YES;
    [self beginLogoutRPC];
}
- (void)beginLogoutRPC {
    UIViewController *presenter=[self accountPresenter];
    if([presenter isKindOfClass:[UIAlertController class]]){
        [presenter dismissViewControllerAnimated:YES completion:^{[self beginLogoutRPC];}];return;
    }
    UIAlertController *progress=[UIAlertController alertControllerWithTitle:@"Logging out" message:@"Confirming server session revocation…" preferredStyle:UIAlertControllerStyleAlert];[presenter presentViewController:progress animated:YES completion:nil];
    NSString *logoutSlot=CurrentSlot();NSString *nextSlot=[@"account." stringByAppendingString:[[NSUUID UUID] UUIDString]];
    dispatch_async(TGNetworkQueue(), ^{@autoreleasepool{
        TGAuthKey auth={0};int64_t offset=0;TGRPCClient client={0};int fd=-1;BOOL revoked=NO;NSMutableString *owner=[NSMutableString string];
        if(tg_auth_store_load(&auth,&offset)==TG_STORE_OK){for(unsigned i=0;i<8;i++)[owner appendFormat:@"%02x",(unsigned)auth.auth_key_id[i]];
            fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);
            if(fd>=0&&TGSharedStart(fd)&&TGSharedInit(&client,fd,&auth,offset)){uint8_t request[]={0x19,0xba,0x72,0x3e};revoked=tg_rpc_call(&client,request,sizeof(request),DecodeLogout,NULL);if(!revoked&&(!strcmp(client.last_error,"AUTH_KEY_UNREGISTERED")||!strcmp(client.last_error,"SESSION_REVOKED")))revoked=YES;}
        }
        NSDictionary *journal=nil;
        if(revoked){
            NSUserDefaults *d=[NSUserDefaults standardUserDefaults];
            journal=@{@"slot":logoutSlot,@"owner":owner,@"next":nextSlot};
            [d setObject:journal forKey:TGCleanupKey];
            [d synchronize];
            // Disable credential access and re-persistence immediately, even if deletion fails.
            // Drain account writers and remove caches before login is enabled.
            tg_auth_store_delete();client.usable=false;
        }
        TGSharedClear(&client);if(revoked)TGSharedRetireConnection();if(fd>=0)close(fd);tg_auth_clear(&auth);
        dispatch_async(dispatch_get_main_queue(), ^{
            if(revoked){
                self.logoutJournal=journal;self.logoutNextSlot=nextSlot;
                // Replace the old root immediately; no old profile can be exposed while cleanup runs.
                if(progress.presentingViewController)[progress dismissViewControllerAnimated:NO completion:^{[self finishLiveLogout];}];
                else [self finishLiveLogout];
                return;
            }
            self.accountOperation=NO;
            [progress dismissViewControllerAnimated:YES completion:^{[self message:@"Logout not confirmed" detail:@"The local session was preserved. Check your connection and retry."];}];
        });
    }});
}
@end

// v0.53.1.7: one application FPS/diagnostic display link. Profile independently
// of the UI FPS preference; disabled sentinel switches to minimal FPS-only mode.
// Only fixed event labels and numeric values enter this log, never account data.
static TG17Ring tg17Ring;
static TG17Record tg17Batch[TG17_CAPACITY];
static pthread_mutex_t tg17Lock=PTHREAD_MUTEX_INITIALIZER;
static uint32_t tg17State,tg17Foreground,tg17Lost,tg17Pending; // state bit 0 = mode, upper bits = epoch
static mach_port_t tg17MainThread;
static dispatch_queue_t tg17Queue;
static dispatch_source_t tg17WriterTimer,tg17WatchTimer;
static NSString *tg17Directory;
static __weak id<TGPerfFPSObserver> tg17Observer;
static CADisplayLink *tg17Link;
static double tg17PreviousCallback,tg17PreviousDisplay,tg17SamplerTotal,tg17SamplerMax;
static unsigned tg17SamplerCount,tg17BaselineFrames;
static double tg17BaselineStart;
static uint32_t tg17PreviousEpoch;
static uint32_t tg17PendingEpoch;
static double tg17PendingSince; // accessed only by the writer queue
static inline uint32_t TG17Load(uint32_t *p){return __atomic_load_n(p,__ATOMIC_ACQUIRE);}
static inline void TG17Store(uint32_t *p,uint32_t v){__atomic_store_n(p,v,__ATOMIC_RELEASE);}
static inline uint32_t TG17Epoch(void){return TG17Load(&tg17State)>>1;}
BOOL TGPerfEnabled(void){return (TG17Load(&tg17State)&1)!=0;}
static void TG17AdvanceEpoch(void){__atomic_fetch_add(&tg17State,2,__ATOMIC_ACQ_REL);}
static void TG17SetMode(BOOL enabled){uint32_t old=TG17Load(&tg17State),next;do{next=((old+2)&~1u)|(enabled?1u:0u);}while(!__atomic_compare_exchange_n(&tg17State,&old,next,0,__ATOMIC_ACQ_REL,__ATOMIC_ACQUIRE));}
static void TG17RecordValue(TG17Kind kind,NSString *name,double a,double b,double c){
    uint32_t state=TG17Load(&tg17State),mode=state&1;
    if(!mode&&kind!=TG17FPS)return;
    TG17Record r={0};r.kind=kind;r.mode=mode;r.epoch=state>>1;r.t=CACurrentMediaTime();r.a=a;r.b=b;r.c=c;
    if(name){const char *raw=[name UTF8String];if(raw){size_t n=strnlen(raw,TG17_NAME-1);memcpy(r.name,raw,n);}}
    if(pthread_mutex_trylock(&tg17Lock)!=0){__atomic_fetch_add(&tg17Lost,1,__ATOMIC_RELAXED);return;}
    int ok=TG17Push(&tg17Ring,&r);pthread_mutex_unlock(&tg17Lock);
    if(!ok)__atomic_fetch_add(&tg17Lost,1,__ATOMIC_RELAXED);
}
void TGPerfBegin(NSString *event){TG17RecordValue(TG17Event,event,0,0,0);}
void TGPerfMetric(NSString *event,double value){TG17RecordValue(TG17Metric,event,value,0,0);}
void TGPerfCountReload(void){TG17RecordValue(TG17Reload,nil,1,0,0);}
void TGPerfLayout(double ms){TG17RecordValue(TG17Layout,nil,ms,0,0);}
void TGPerfAttachFPS(id<TGPerfFPSObserver> observer){tg17Observer=observer;}
void TGPerfDetachFPS(id<TGPerfFPSObserver> observer){if(tg17Observer==observer)tg17Observer=nil;}

@interface TGPerf5317Driver : NSObject
- (void)tick:(CADisplayLink *)link;
- (void)active:(NSNotification *)note;
- (void)inactive:(NSNotification *)note;
@end
static TGPerf5317Driver *tg17Driver;
@implementation TGPerf5317Driver
- (void)active:(NSNotification *)note{(void)note;tg17PreviousCallback=tg17PreviousDisplay=0;TG17Store(&tg17Foreground,1);TG17AdvanceEpoch();tg17Link.paused=NO;TGPerfBegin(@"app_active");}
- (void)inactive:(NSNotification *)note{(void)note;TGPerfBegin(@"app_inactive");TG17Store(&tg17Foreground,0);TG17AdvanceEpoch();tg17PreviousCallback=tg17PreviousDisplay=0;tg17Link.paused=YES;}
- (void)tick:(CADisplayLink *)link{
    if(!TG17Load(&tg17Foreground))return;
    uint32_t epoch=TG17Epoch();
    if(epoch!=tg17PreviousEpoch){tg17PreviousEpoch=epoch;tg17PreviousCallback=tg17PreviousDisplay=0;tg17SamplerCount=0;tg17SamplerTotal=tg17SamplerMax=0;tg17BaselineStart=0;tg17BaselineFrames=0;[tg17Observer fpsReset];}
    // Minimal common baseline in both modes, even with the sidebar hidden.
    // Same callback-count / timestamp-elapsed formula as the original label.
    double display=link.timestamp;
    if(!tg17BaselineStart){tg17BaselineStart=display;tg17BaselineFrames=0;}
    else {tg17BaselineFrames++;double elapsed=display-tg17BaselineStart;
        if(elapsed>=1){if(epoch==TG17Epoch())TG17RecordValue(TG17FPS,nil,tg17BaselineFrames/elapsed,tg17BaselineFrames,elapsed*1000);
            tg17BaselineStart=display;tg17BaselineFrames=0;}}
    if(TGPerfEnabled()){
        double now=CACurrentMediaTime();
        if(tg17PreviousCallback&&tg17PreviousDisplay){
            double a=(now-tg17PreviousCallback)*1000,b=(display-tg17PreviousDisplay)*1000;
            if(a>0&&b>0&&epoch==TG17Epoch())TG17RecordValue(TG17Frame,nil,a,b,link.duration*1000);
        }
        tg17PreviousCallback=now;tg17PreviousDisplay=display;
        double cost=(CACurrentMediaTime()-now)*1e6;tg17SamplerTotal+=cost;tg17SamplerMax=MAX(tg17SamplerMax,cost);
        if(++tg17SamplerCount==60){TGPerfMetric(@"sampler_mean_us",tg17SamplerTotal/60);TGPerfMetric(@"sampler_max_us",tg17SamplerMax);tg17SamplerCount=0;tg17SamplerTotal=tg17SamplerMax=0;}
    }
    id<TGPerfFPSObserver> observer=tg17Observer;
    if(observer&&TGThemeFPS())[observer fpsTick:link];
}
@end

// All Mach enumeration, sorting, formatting, rotation and file IO occur here,
// never on the main run loop. CPU is an instantaneous sampled estimate; process
// 100% = one fully occupied core. -1 means unavailable, not zero utilization.
static double TG17ThreadCPU(thread_t thread){
    thread_basic_info_data_t ti;mach_msg_type_number_t n=THREAD_BASIC_INFO_COUNT;
    if(thread_info(thread,THREAD_BASIC_INFO,(thread_info_t)&ti,&n)!=KERN_SUCCESS)return -1;
    return (ti.flags&TH_FLAGS_IDLE)?0:100.0*(double)ti.cpu_usage/TH_USAGE_SCALE;
}
static void TG17WriteMach(FILE *f,double now,uint32_t epoch){
    double process=-1,mainCPU=TG17ThreadCPU(tg17MainThread),system=-1,resident=-1,virtualMB=-1;
    thread_act_array_t threads=NULL;mach_msg_type_number_t count=0;unsigned valid=0;
    if(task_threads(mach_task_self(),&threads,&count)==KERN_SUCCESS){
        double sum=0;for(mach_msg_type_number_t i=0;i<count;i++){double cpu=TG17ThreadCPU(threads[i]);if(cpu>=0){sum+=cpu;valid++;}mach_port_deallocate(mach_task_self(),threads[i]);}
        if(threads)vm_deallocate(mach_task_self(),(vm_address_t)threads,(vm_size_t)(count*sizeof(thread_t)));
        if(valid==count&&count)process=sum;
    }
    task_basic_info_data_t task;mach_msg_type_number_t tc=TASK_BASIC_INFO_COUNT;
    if(task_info(mach_task_self(),TASK_BASIC_INFO,(task_info_t)&task,&tc)==KERN_SUCCESS){resident=(double)task.resident_size/(1024*1024);virtualMB=(double)task.virtual_size/(1024*1024);}
    host_cpu_load_info_data_t host;mach_msg_type_number_t hc=HOST_CPU_LOAD_INFO_COUNT;
    static uint32_t old[CPU_STATE_MAX],lastEpoch;static BOOL haveOld;
    mach_port_t hp=mach_host_self();
    if(host_statistics(hp,HOST_CPU_LOAD_INFO,(host_info_t)&host,&hc)==KERN_SUCCESS){
        uint32_t ticks[CPU_STATE_MAX];for(int i=0;i<CPU_STATE_MAX;i++)ticks[i]=(uint32_t)host.cpu_ticks[i];
        if(haveOld&&lastEpoch==epoch)system=TG17SystemCPU(old,ticks,CPU_STATE_MAX,CPU_STATE_IDLE);
        memcpy(old,ticks,sizeof(old));haveOld=YES;lastEpoch=epoch;
    }
    mach_port_deallocate(mach_task_self(),hp);
    fprintf(f,"mach t=%.6f epoch=%u process_cpu_pct=%.2f main_cpu_pct=%.2f system_cpu_pct=%.2f rss_mib=%.2f virtual_mib=%.2f threads=%u valid_threads=%u\n",now,epoch,process,mainCPU,system,resident,virtualMB,(unsigned)count,valid);
}
static FILE *TG17OpenLog(void){
    NSString *path=[tg17Directory stringByAppendingPathComponent:@"TGPerformance.log"],*old=[tg17Directory stringByAppendingPathComponent:@"TGPerformance.previous.log"];
    struct stat st;
    if(stat(path.fileSystemRepresentation,&st)==0&&st.st_size>=2*1024*1024){
        if(rename(path.fileSystemRepresentation,old.fileSystemRepresentation)!=0)return NULL;
    }
    FILE *f=fopen(path.fileSystemRepresentation,"a");if(f)chmod(path.fileSystemRepresentation,0600);return f;
}
static void TG17WriteStats(FILE *f,double *callback,double *display,size_t count,unsigned dropped,uint32_t epoch,double t){
    if(!count)return;
    TG17Stats a=TG17Summarize(callback,count,0),b=TG17Summarize(display,count,dropped);
    fprintf(f,"summary t=%.6f epoch=%u samples=%zu callback_p95_ms=%.3f callback_p99_ms=%.3f callback_max_ms=%.3f display_p95_ms=%.3f display_p99_ms=%.3f display_max_ms=%.3f display_fps=%.3f dropped_est=%u\n",t,epoch,count,a.p95,a.p99,a.max,b.p95,b.p99,b.max,b.sum>0?1000.0*count/b.sum:0,dropped);
}
static void TG17Flush(void){
    BOOL wanted=![[NSFileManager defaultManager] fileExistsAtPath:[tg17Directory stringByAppendingPathComponent:@"disabled"]];
    BOOL changed=wanted!=TGPerfEnabled();
    if(changed)TG17SetMode(wanted);
    FILE *f=TG17OpenLog();if(!f)return; // retain pending data until the next attempt
    double now=CACurrentMediaTime();uint32_t epoch=TG17Epoch();
    static BOOL first=YES;
    if(first){fprintf(f,"session version=%s pid=%d t=%.6f mode=%u units=ms\n",[[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] UTF8String]?:"unknown",getpid(),now,(unsigned)TGPerfEnabled());first=NO;}
    if(changed)fprintf(f,"mode t=%.6f epoch=%u enabled=%d\n",now,epoch,wanted);
    pthread_mutex_lock(&tg17Lock);size_t n=TG17Drain(&tg17Ring,tg17Batch,TG17_CAPACITY);pthread_mutex_unlock(&tg17Lock);
    uint32_t lost=__atomic_exchange_n(&tg17Lost,0,__ATOMIC_ACQ_REL);
    if(lost)fprintf(f,"loss t=%.6f records=%u\n",now,lost);
    double callbacks[TG17_CAPACITY],displays[TG17_CAPACITY];size_t frames=0;unsigned dropped=0;uint32_t frameEpoch=0;double lastFrame=0;
    for(size_t i=0;i<n;i++){
        TG17Record *r=&tg17Batch[i];
        if(r->kind==TG17Frame){
            if(frames&&r->epoch!=frameEpoch){TG17WriteStats(f,callbacks,displays,frames,dropped,frameEpoch,lastFrame);frames=0;dropped=0;}
            frameEpoch=r->epoch;lastFrame=r->t;callbacks[frames]=r->a;displays[frames++]=r->b;dropped+=TGPerfDropped(r->b,r->c);
            fprintf(f,"frame t=%.6f epoch=%u callback_ms=%.3f display_ms=%.3f period_ms=%.3f\n",r->t,r->epoch,r->a,r->b,r->c);
        }else if(r->kind==TG17FPS){
            fprintf(f,"fps t=%.6f epoch=%u mode=%u value=%.4f callbacks=%.0f elapsed_ms=%.3f\n",r->t,r->epoch,r->mode,r->a,r->b,r->c);
        }else{
            const char *kind=r->kind==TG17Event?"event":r->kind==TG17Metric?"metric":r->kind==TG17Reload?"reload":r->kind==TG17Layout?"layout":"heartbeat";
            fprintf(f,"%s t=%.6f epoch=%u mode=%u name=%s value=%.4f\n",kind,r->t,r->epoch,r->mode,r->name[0]?r->name:"-",r->a);
        }
    }
    TG17WriteStats(f,callbacks,displays,frames,dropped,frameEpoch,lastFrame);
    if(TGPerfEnabled()&&TG17Load(&tg17Foreground)){
        double before=CACurrentMediaTime();TG17WriteMach(f,now,epoch);
        fprintf(f,"writer_sample t=%.6f epoch=%u mach_ms=%.3f\n",now,epoch,(CACurrentMediaTime()-before)*1000);
        if(TG17Load(&tg17Pending)&&tg17PendingEpoch==epoch&&now-tg17PendingSince>.1)fprintf(f,"heartbeat_pending t=%.6f epoch=%u age_ms=%.3f\n",now,epoch,(now-tg17PendingSince)*1000);
    }
    fclose(f);
}
static void TG17Watch(void){
    if(!TGPerfEnabled()||!TG17Load(&tg17Foreground)||TG17Load(&tg17Pending))return;
    double sent=CACurrentMediaTime();uint32_t epoch=TG17Epoch();tg17PendingSince=sent;tg17PendingEpoch=epoch;TG17Store(&tg17Pending,1);
    dispatch_async(dispatch_get_main_queue(),^{
        if(TGPerfEnabled()&&TG17Load(&tg17Foreground)&&epoch==TG17Epoch())TG17RecordValue(TG17Heartbeat,nil,(CACurrentMediaTime()-sent)*1000,0,0);
        TG17Store(&tg17Pending,0);
    });
}
void TGPerfInitialize(void){
    if(tg17Link)return;
    tg17MainThread=mach_thread_self(); // one retained send right for process lifetime
    tg17Driver=[TGPerf5317Driver new];
    NSNotificationCenter *nc=[NSNotificationCenter defaultCenter];
    [nc addObserver:tg17Driver selector:@selector(active:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [nc addObserver:tg17Driver selector:@selector(inactive:) name:UIApplicationWillResignActiveNotification object:nil];
    tg17Link=[CADisplayLink displayLinkWithTarget:tg17Driver selector:@selector(tick:)];tg17Link.frameInterval=1;tg17Link.paused=YES;
    [tg17Link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    tg17Queue=dispatch_queue_create("com.telegramlegacy.perf5317",DISPATCH_QUEUE_SERIAL);
    dispatch_async(tg17Queue,^{@autoreleasepool{
        NSString *cache=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];
        if(!cache.length)return;
        tg17Directory=[cache stringByAppendingPathComponent:@"TelegramLegacyPerf53115"];
        if(![[NSFileManager defaultManager] createDirectoryAtPath:tg17Directory withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:NULL])return;
        TG17Flush();
        tg17WriterTimer=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,tg17Queue);
        dispatch_source_set_timer(tg17WriterTimer,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),NSEC_PER_SEC,NSEC_PER_SEC/10);
        dispatch_source_set_event_handler(tg17WriterTimer,^{@autoreleasepool{TG17Flush();}});dispatch_resume(tg17WriterTimer);
        tg17WatchTimer=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,tg17Queue);
        dispatch_source_set_timer(tg17WatchTimer,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/4),NSEC_PER_SEC/4,NSEC_PER_SEC/20);
        dispatch_source_set_event_handler(tg17WatchTimer,^{TG17Watch();});dispatch_resume(tg17WatchTimer);
    }});
}
