#include "TG103LoginCodePolicy.h"
#import "TGPoll53127.h"
#import "TGManagement53126.h"
#include "TG28Policy.h"
#import "TGChatManagement53119.h"
#import "TGSearch53123.h"
#import "TGPerf5316.h"
#import "TGGesture53113.h"
#import "TGTouch53114.h"
#import "TGForumWire.h"
#import "TGKeyboardWork.h"
#import "TGBotService.h"
#import "TGAdvancedMessaging.h"
#include "TGAdvancedMessagingWire.h"
#include "TGBotUX.h"
#import "TGUploadManager.h"
#import "TGServiceMessage.h"
#import "TGSchemaDecoder.h"
#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#include "rpc.h"
#include "tl.h"
#import "TGPeerProfile.h"
#import "TGStickerPanel.h"
#import "TGVoiceEncoder.h"
#import "TGAdvancedMessage.h"
#import "TGUploadWire.h"
#import "TGAdvancedWire.h"
#include "TG72ReactionIntent.h"
#include "TG74ReactionCommit.h"
#import "TG75ReactionIdentity.h"
#import "TGAppearance.h"
#import "TGContextMenu.h"
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import "TGAudio.h"
#import "TGStorageController.h"
#import "TGVideo.h"
#import "TGLocalCache.h"
#import "TGReadState.h"
#import "TGForward.h"
#import "TGChatCell.h"
#import "TGChatAvatarService.h"
#include "auth_store.h"
#import "TGDocument.h"
#import "TGDialogsService.h"
#import "TGPhotoService.h"
#import "TGPhotoViewer.h"
#import "TGLifecycle.h"
#include <stdint.h>
#import "TGUpdateService.h"
#import "TGConversationController.h"
#import "TGHistoryService.h"
#import "TGSendService.h"
#import "TGMessageCell.h"

#include <openssl/rand.h>
#include <math.h>
#import <AssetsLibrary/AssetsLibrary.h>
#import <AVFoundation/AVFoundation.h>
#import <AVKit/AVKit.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#include <sys/stat.h>
#include <unistd.h>



// The system table pan owns scrolling. Message gestures may never prevent it.
static BOOL TG115IsNativeTablePan(UIGestureRecognizer *g) {
    return [g.view isKindOfClass:[UITableView class]]&&((UITableView *)g.view).panGestureRecognizer==g;
}
static BOOL TG115TableMoving(UITableView *table) {
    UIGestureRecognizerState state=table.panGestureRecognizer.state;
    return table.dragging||state==UIGestureRecognizerStateBegan||state==UIGestureRecognizerStateChanged;
}
@interface TG115ReplyPan : UIPanGestureRecognizer
@end
@implementation TG115ReplyPan
- (BOOL)canPreventGestureRecognizer:(UIGestureRecognizer *)other {
    return !TG115IsNativeTablePan(other)&&[super canPreventGestureRecognizer:other];
}
@end
@interface TG115MessagePress : UILongPressGestureRecognizer
@end
@implementation TG115MessagePress
- (BOOL)canPreventGestureRecognizer:(UIGestureRecognizer *)other {
    return !TG115IsNativeTablePan(other)&&[super canPreventGestureRecognizer:other];
}
- (BOOL)canBePreventedByGestureRecognizer:(UIGestureRecognizer *)other {
    return TG115IsNativeTablePan(other)||[super canBePreventedByGestureRecognizer:other];
}
@end
@interface TG115TextTap : UITapGestureRecognizer
@end
@implementation TG115TextTap
- (BOOL)canPreventGestureRecognizer:(UIGestureRecognizer *)other {
    (void)other;return NO;
}
- (BOOL)canBePreventedByGestureRecognizer:(UIGestureRecognizer *)other {
    return TG115IsNativeTablePan(other)||[super canBePreventedByGestureRecognizer:other];
}
@end

// Separate delegate: do not replace the private UIScrollView pan delegate.
@interface TG115TextRouter : NSObject <UIGestureRecognizerDelegate>
@property(nonatomic,weak) UITableView *table;
@property(nonatomic,weak) TGMessageCell *cell;
@property(nonatomic) uint32_t messageID;
- (void)tap:(UITapGestureRecognizer *)tap;
@end
@implementation TG115TextRouter
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldReceiveTouch:(UITouch *)touch {
    (void)gesture;self.cell=nil;self.messageID=0;
    UITableView *table=self.table;
    if(!table.scrollEnabled||table.decelerating||TG115TableMoving(table))return NO;
    // Native controls own their taps; the cell excludes sender/timeline hit areas.
    TGMessageCell *cell=nil;
    for(UIView *v=touch.view;v&&v!=table;v=v.superview){
        if([v isKindOfClass:[UIControl class]])return NO;
        if([v isKindOfClass:[TGMessageCell class]]){cell=(TGMessageCell *)v;break;}
    }
    if(!cell||![table indexPathForCell:cell]||![cell tgReplyMessageID]||
       ![cell tg115TextAreaContainsPoint:[touch locationInView:cell]])return NO;
    self.cell=cell;self.messageID=[cell tgReplyMessageID];return YES;
}
- (void)tap:(UITapGestureRecognizer *)tap {
    if(tap.state!=UIGestureRecognizerStateRecognized)return;
    UITableView *table=self.table;TGMessageCell *cell=self.cell;uint32_t mid=self.messageID;
    self.cell=nil;self.messageID=0;
    if(!table.scrollEnabled||table.decelerating||TG115TableMoving(table)||!cell||!mid||
       [cell tgReplyMessageID]!=mid||![table indexPathForCell:cell])return;
    CGPoint point=[tap locationInView:table];
    NSIndexPath *path=[table indexPathForRowAtPoint:point];
    if(!path||[table cellForRowAtIndexPath:path]!=cell)return;
    [cell tg115ActivateTextAtPoint:[tap locationInView:cell]];
}
@end

@interface TG113MessageTable : UITableView
@property(nonatomic,strong) TG115TextRouter *tg115TextRouter;
@end
@implementation TG113MessageTable
- (instancetype)initWithFrame:(CGRect)frame style:(UITableViewStyle)style {
    if((self=[super initWithFrame:frame style:style])){
        self.tg115TextRouter=[TG115TextRouter new];self.tg115TextRouter.table=self;
        TG115TextTap *tap=[[TG115TextTap alloc]initWithTarget:self.tg115TextRouter action:@selector(tap:)];
        tap.delegate=self.tg115TextRouter;tap.cancelsTouchesInView=NO;
        tap.delaysTouchesBegan=NO;tap.delaysTouchesEnded=NO;
        [self addGestureRecognizer:tap];
    }
    return self;
}
- (BOOL)touchesShouldCancelInContentView:(UIView *)view {
    for(UIView *v=view;v&&v!=self;v=v.superview)
        if([v isKindOfClass:[UISlider class]])return NO;
    return YES;
}
@end

@interface TGContextAction : NSObject
@property(nonatomic,copy) NSString *title;
@property(nonatomic) UIAlertActionStyle style;
@property(nonatomic,copy) void (^handler)(UIAlertAction *);
+ (instancetype)actionWithTitle:(NSString *)title style:(UIAlertActionStyle)style handler:(void (^)(UIAlertAction *))handler;
@end

@interface TGNativeMessageMenu : UIView
@property(nonatomic,strong) NSMutableArray *actions;
@property(nonatomic,strong) UIView *preview,*panel,*reactionPanel;
@property(nonatomic,strong) UIButton *roundControl;
@property(nonatomic,copy) void (^roundTap)(void);
@property(nonatomic,copy) void (^roundRefresh)(BOOL);
@property(nonatomic,copy) NSString *roundControlState;
@property(nonatomic,strong) UIScrollView *list,*reactionGrid;
@property(nonatomic,strong) UIButton *reactionMore;
@property(nonatomic,strong) NSMutableArray *reactionButtons;
@property(nonatomic) BOOL reactionsExpanded,roundPreview;
@property(nonatomic) NSUInteger quickCount;
@property(nonatomic,copy) void (^displace)(CGRect);
@property(nonatomic) BOOL displacementReady;
- (void)refreshReactionButtons;
- (void)updateRoundControl:(NSString *)state;
@property(nonatomic,copy) NSSet *chosenReactions;
@property(nonatomic,strong) UIButton *shade;
@property(nonatomic,copy) NSArray *emojis;
@property(nonatomic,copy) void (^react)(NSString *);
@property(nonatomic,copy) void (^closed)(TGNativeMessageMenu *,void (^)(void));
@property(nonatomic) BOOL outgoing,closing;
@property(nonatomic) CGRect anchor,safe;
@property(nonatomic) NSUInteger themeRevision;
- (void)addAction:(TGContextAction *)action;
- (void)open;
- (void)finish:(void (^)(void))action animated:(BOOL)animated;
@end

// Shared pure/data preparation helpers; callers retain their own thread and UI lifecycle.
static NSData *TGSharedPreparePhoto(UIImage *image, UIImage **preview) {
    if(preview)*preview=nil;
    if(!image||image.size.width<=0||image.size.height<=0)return nil;
    CGSize sz=image.size;CGFloat scale=MIN(1,1600.0/MAX(1,MAX(sz.width,sz.height)));CGSize dims=CGSizeMake(MAX(1,floor(sz.width*scale)),MAX(1,floor(sz.height*scale)));UIGraphicsBeginImageContextWithOptions(dims,YES,1);[[UIColor whiteColor] setFill];UIRectFill(CGRectMake(0,0,dims.width,dims.height));[image drawInRect:CGRectMake(0,0,dims.width,dims.height)];UIImage *small=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();NSData *jpeg=UIImageJPEGRepresentation(small,.84);if(jpeg.length>TGU_MAX_PHOTO)jpeg=UIImageJPEGRepresentation(small,.65);if(jpeg.length>TGU_MAX_PHOTO)jpeg=UIImageJPEGRepresentation(small,.45);
    if(preview)*preview=small;
    return jpeg;
}
static NSArray *TGSharedReactionPolicy(NSDictionary *value) {
    NSDictionary *policy=value[@"full_chat"][@"available_reactions"];
    NSMutableOrderedSet *allowed=[NSMutableOrderedSet orderedSet];
    if([policy[@"_"] isEqual:@"chatReactionsSome"]){for(NSDictionary *r in policy[@"reactions"])if([r[@"_"] isEqual:@"reactionEmoji"]&&[r[@"emoticon"] length])[allowed addObject:r[@"emoticon"]];}else if([policy[@"_"] isEqual:@"chatReactionsAll"]){for(NSDictionary *r in value[@"tgReactionCatalog"])if(![r[@"inactive"] boolValue]&&![r[@"premium"] boolValue]&&[r[@"reaction"] length])[allowed addObject:r[@"reaction"]];}
    return allowed.array;
}
static NSDictionary *TGSharedRefreshPeer(NSDictionary *dialog, NSDictionary *value) {
    for(NSDictionary *peer in value[@"chats"])if([peer[@"id"] isEqual:dialog[@"peer"][@"id"]]&&[peer[@"_"] isEqual:dialog[@"peer"][@"_"]]&&![peer[@"min"] boolValue]){NSMutableDictionary *d=[dialog mutableCopy];d[@"peer"]=peer;return d;}
    return dialog;
}
// Reactions are a separate permission, not a media or plain-text permission.
static BOOL TGSharedCanReact(NSDictionary *dialog) {
    NSDictionary *p=dialog[@"peer"];if(![p isKindOfClass:[NSDictionary class]]||[p[@"min"] boolValue]||[p[@"kicked"] boolValue]||[p[@"deactivated"] boolValue])return NO;
    NSDictionary *personal=p[@"banned_rights"],*defaults=p[@"default_banned_rights"];
    if([personal[@"view_messages"] boolValue]||[personal[@"send_reactions"] boolValue])return NO;
    if([p[@"creator"] boolValue]||[p[@"admin_rights"] isKindOfClass:[NSDictionary class]])return YES;
    return ![defaults[@"view_messages"] boolValue]&&![defaults[@"send_reactions"] boolValue];
}
static BOOL TGSharedReactionAllowed(NSArray *allowed, NSString *emoji) {
    return allowed.count>0&&(!emoji.length||[allowed containsObject:emoji]);
}
static NSDictionary *TG75FindCustomReaction(NSDictionary *row,id identity){
    if(!TG75IsCustom(identity))return nil;
    for(NSDictionary *r in row[@"tgReactions"])if([TG75RowReaction(r) isEqual:identity])return r;
    return nil;
}
static BOOL TG75CanToggleCustom(NSDictionary *dialog,NSDictionary *policy,NSDictionary *row,id identity){
    NSDictionary *existing=TG75FindCustomReaction(row,identity);
    // Restrict to an actual reaction on this message. Server still decides account entitlement.
    if(!existing||!TGSharedCanReact(dialog))return NO;
    if([existing[@"chosen"] boolValue])return YES;
    if([dialog[@"peerKey"] hasPrefix:@"user:"])return YES;
    return TG75CustomPolicyAllows(policy,identity);
}
static NSDictionary *TGSharedReactionRow(NSDictionary *row, NSDictionary *reactions) {
    NSArray *items=TGAdvancedReactionRows(reactions);
    if([items isEqualToArray:(row[@"tgReactions"]?:@[])]&&!row[@"tgReactionMin"]&&[row[@"tgReactionListVisible"] boolValue]==[reactions[@"can_see_list"] boolValue])return row;
    NSMutableDictionary *next=[row mutableCopy];
    if(items.count)next[@"tgReactions"]=items;else [next removeObjectForKey:@"tgReactions"];
    next[@"tgReactionListVisible"]=@([reactions[@"can_see_list"] boolValue]);
    [next removeObjectForKey:@"tgReactionMin"];return next;
}
// Presentation-only intent. Server rows remain authoritative and are the only
// rows written to history. messages.sendReaction replaces the non-paid vector.
static NSDictionary *TG72OptimisticReactionRow(NSDictionary *row,NSDictionary *intent){
    if(!intent||![row[@"id"] isEqual:intent[@"id"]])return row;
    id emoji=intent[@"emoji"]?:@"";NSMutableArray *items=[NSMutableArray new];BOOL found=NO;
    for(NSDictionary *item in row[@"tgReactions"]){
        BOOL paid=[item[@"kind"] isEqual:@"reactionPaid"],was=[item[@"chosen"] boolValue];
        BOOL chosen=!paid&&TG75HasReaction(emoji)&&[TG75RowReaction(item) isEqual:emoji];
        if(paid){[items addObject:item];continue;}if(chosen)found=YES;
        int64_t count=TG72ReactionCount([item[@"count"] longLongValue],was,chosen);
        if(count<=0)continue;
        if(chosen==was){[items addObject:item];continue;}
        NSMutableDictionary *next=[item mutableCopy];next[@"chosen"]=@(chosen);next[@"count"]=@(count);[items addObject:next];
    }
    if(TG75HasReaction(emoji)&&!found){
        if(TG75IsCustom(emoji))[items addObject:@{@"kind":@"reactionCustomEmoji",@"emoji":@"Custom",@"document_id":emoji,@"chosen":@YES,@"count":@1}];
        else [items addObject:@{@"kind":@"reactionEmoji",@"emoji":emoji,@"chosen":@YES,@"count":@1}];
    }
    NSMutableDictionary *next=[row mutableCopy];next[@"tgReactions"]=items;next[@"tg72IntentEmoji"]=emoji;return next;
}
static NSDictionary *TG74PresentationReactionRow(NSDictionary *row,NSDictionary *intent){
    // Do not expose any predicted count or geometry until assets have a start decision.
    return [intent[@"tg74Committed"] boolValue]?TG72OptimisticReactionRow(row,intent):row;
}
static NSDictionary *TG72ConfirmedReaction(NSArray *events,NSString *peer,uint32_t mid){
    NSDictionary *result=nil;
    for(NSDictionary *e in events){
        if(![e[@"_"] isEqual:@"updateMessageReactions"]||[e[@"msg_id"] unsignedIntValue]!=mid||e[@"saved_peer_id"]||[e[@"reactions"][@"min"] boolValue])continue;
        NSString *key=e[@"channel_id"]?[NSString stringWithFormat:@"channel:%@",e[@"channel_id"]]:TGAdvancedPeerKey(e[@"peer"]);
        if([key isEqual:peer]&&[e[@"reactions"] isKindOfClass:[NSDictionary class]])result=e[@"reactions"];
    }return result;
}
// A successful send can omit the authoritative reaction list. Fetch it before
// discarding the committed visual intent, so an old row is not flashed back.
static void TG101ResolveReactionAck(NSDictionary *dialog,NSString *slot,uint32_t mid,NSArray *events,NSString *error,void (^done)(NSArray *,NSString *)){
    NSDictionary *peer=TG26Peer(dialog);
    if(error||TG72ConfirmedReaction(events,dialog[@"peerKey"],mid)||!peer||!slot.length){done(events,error);return;}
    TG26RPC(@"messages.getMessagesReactions",@{@"peer":peer,@"id":@[@(mid)]},slot,NO,^(NSDictionary *reply,NSString *fetchError){
        NSArray *fresh=[reply[@"updates"] isKindOfClass:[NSArray class]]?reply[@"updates"]:reply[@"update"]?@[reply[@"update"]]:@[];
        done(fetchError?events:[(events?:@[]) arrayByAddingObjectsFromArray:fresh],error);
    });
}
// Do not reload the row while the local visual group is pending/playing.
static void TG72AfterVisual(UITableView *table,CFTimeInterval deadline,void (^done)(void)){
    if(!table.window||!TG72ReactionVisualBusy(table)||CACurrentMediaTime()>=deadline){done();return;}
    __weak UITableView *weak=table;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.10*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TG72AfterVisual(weak,deadline,done);});
}
static BOOL TG73SameConfirmedReaction(NSDictionary *old,NSDictionary *intent,NSDictionary *confirmed){
    if(!old||!confirmed)return NO;
    return [(TG72OptimisticReactionRow(old,intent)[@"tgReactions"]?:@[]) isEqual:TGAdvancedReactionRows(confirmed)];
}
static void TG73AfterVisual(UITableView *table,CFTimeInterval deadline,BOOL identical,void (^done)(void)){
    if(TG74AckMaySettle(identical,TG74ReactionPreparing(table))){done();return;}
    if(identical&&CACurrentMediaTime()<deadline){
        __weak UITableView *weak=table;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.05*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TG73AfterVisual(weak,deadline,identical,done);});return;
    }
    TG72AfterVisual(table,deadline,done);
}
static void TG72RefreshVisibleRow(UITableView *table,NSIndexPath *path,NSDictionary *row,CGFloat (^height)(void),NSUInteger count){
    if(!table.window||path.row>=(NSInteger)count||[table numberOfRowsInSection:0]!=(NSInteger)count)return;
    TGMessageCell *cell=(TGMessageCell *)[table cellForRowAtIndexPath:path];
    [UIView performWithoutAnimation:^{
        NSUInteger change=cell?[cell tg73ApplyReactionRow:row]:2;
        if(change==2){
            CGFloat oldHeight=CGRectGetHeight([table rectForRowAtIndexPath:path]);
            if(fabs(oldHeight-height())>.5){
                NSIndexPath *anchor=[[table indexPathsForVisibleRows] firstObject];CGFloat before=anchor?CGRectGetMinY([table rectForRowAtIndexPath:anchor]):0;
                CGPoint offset=table.contentOffset;[table beginUpdates];[table endUpdates];
                if(anchor&&!table.dragging&&!table.decelerating){
                    CGFloat delta=CGRectGetMinY([table rectForRowAtIndexPath:anchor])-before;
                    if(fabs(delta)>.5){offset.y+=delta;offset.y=MAX(-table.contentInset.top,MIN(offset.y,MAX(-table.contentInset.top,table.contentSize.height-table.bounds.size.height+table.contentInset.bottom)));[table setContentOffset:offset animated:NO];}
                }
            }
            [cell setNeedsLayout];[cell layoutIfNeeded];
        }
    }];
    [cell tg73StartPendingReaction];
}
static NSSet *TGSharedChosenReactions(NSDictionary *row) {
    NSMutableSet *chosen=[NSMutableSet set];
    for(NSDictionary *r in row[@"tgReactions"])if([r[@"chosen"] boolValue]&&[r[@"emoji"] length])[chosen addObject:r[@"emoji"]];
    return chosen;
}
static NSURL *TGSharedValidatedURL(NSString *raw) {
    if(!raw.length||raw.length>4096)return nil;
    NSString *lower=[raw lowercaseString];if([lower hasPrefix:@"www."]||[lower hasPrefix:@"t.me/"])raw=[@"https://" stringByAppendingString:raw];
    NSURL *url=[NSURL URLWithString:raw];NSString *scheme=[url.scheme lowercaseString];
    if(!url||!scheme||![@[@"https",@"http",@"mailto"] containsObject:scheme])return nil;
    if(![scheme isEqual:@"mailto"]&&(!url.host.length||url.user.length||url.password.length))return nil;
    return url;
}
// Old confirmed text sends omitted tgPlainEditable; require the local send
// signature and no attachment/service/forwarded content. Server rejects expired edits.
static BOOL TG47CanEditText(NSDictionary *row){
    if(![row[@"id"] unsignedIntValue]||![row[@"outgoing"] boolValue]||[row[@"forwarded"] boolValue]||[row[@"tgService"] boolValue]||[row[@"document"] count]||[row[@"photo"] count]||[row[@"tgPoll"] count]||row[@"tgUploadToken"])return NO;
    NSString *text=row[@"tgEditSource"]?:row[@"text"];
    if(![text isKindOfClass:[NSString class]]||!text.length)return NO;
    if(row[@"tgPlainEditable"])return [row[@"tgPlainEditable"] boolValue];
    return [row[@"state"] isEqual:@"sent"]&&[row[@"randomID"] unsignedLongLongValue]&&[row[@"sender"] isEqual:@"You"]&&![row[@"tg97Entities"] count];
}
static NSDictionary *TGSharedEditedRow(NSDictionary *row, NSString *text, NSArray *entities) {
    NSMutableDictionary *next=[row mutableCopy];next[@"text"]=text;next[@"tgEditSource"]=text;next[@"tg97Entities"]=entities;if(![row[@"text"] isEqual:text])[next removeObjectForKey:@"tgWebPreview"];return next;
}

// Thread-scoped controller: only verified discussion history is admitted.
@class TG97Composer, TGAttachmentPanel;
static dispatch_queue_t TGSharedMediaPreparationQueue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("tg.media.preparation",DISPATCH_QUEUE_SERIAL);});return q;}
static void TGSharedMountStickerPanel(UIViewController *owner,TGStickerPanel *panel,void (^layout)(void)){CFTimeInterval started=CACurrentMediaTime();[owner addChildViewController:panel];[panel beginAppearanceTransition:YES animated:NO];[owner.view addSubview:panel.view];[panel didMoveToParentViewController:owner];if(layout)layout();[panel endAppearanceTransition];TGPerfMetric(@"picker_mount_ms",(CACurrentMediaTime()-started)*1000);}
static void TGSharedUnmountStickerPanel(TGStickerPanel *panel){if(!panel)return;[panel stop];[panel willMoveToParentViewController:nil];[panel beginAppearanceTransition:NO animated:NO];[panel.view removeFromSuperview];[panel endAppearanceTransition];[panel removeFromParentViewController];}
// Shared original chat-bar views. Each conversation owns its own instance and callbacks.
@interface TGSharedChatBar : NSObject
@property(nonatomic,strong) UIView *composer,*tgReplyPanel,*tgReplyLine;
@property(nonatomic,strong) TG97Composer *input;
@property(nonatomic,strong) UILabel *placeholder,*tgReplyTitleLabel,*tgReplyBodyLabel;
@property(nonatomic,strong) UIButton *sendButton,*tgReplyJump,*tgReplyClose,*tgAttachButton,*tgStickerButton;
- (instancetype)initWithOwner:(UIViewController<UITextViewDelegate> *)owner send:(SEL)send attach:(SEL)attach sticker:(SEL)sticker jump:(SEL)jump cancel:(SEL)cancel;
- (void)applyThemeEditing:(BOOL)editing;
- (void)applyReplyTheme;
- (void)setSendVisible:(BOOL)visible previously:(BOOL)previously onScreen:(BOOL)onScreen;
- (void)previewEditing:(BOOL)editing replying:(BOOL)replying author:(NSString *)author body:(NSString *)body;
- (void)layoutWidth:(CGFloat)width height:(CGFloat)composerHeight inputWidth:(CGFloat)inputWidth inputHeight:(CGFloat)inputHeight replyHeight:(CGFloat)replyHeight tagsHeight:(CGFloat)tagsHeight;
@end

// Main-thread-only, account-scoped ephemeral cache. No persistent private data.
static NSCache *TG94DiscussionCache(void){static NSCache *cache;static dispatch_once_t once;dispatch_once(&once,^{cache=[NSCache new];cache.countLimit=4;cache.totalCostLimit=2*1024*1024;[[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidReceiveMemoryWarningNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n){(void)n;[cache removeAllObjects];}];});return cache;}
@interface TG93DiscussionController : UIViewController <UITableViewDataSource,UITableViewDelegate,UITextViewDelegate>
@property(nonatomic) BOOL tg24RemovedThread;
@property(nonatomic,strong) TGSharedChatBar *sharedBar;
@property(nonatomic,strong) TGStickerPanel *tg523Stickers;
@property(nonatomic,strong) TGAttachmentPanel *tg523Attachments;
@property(nonatomic) NSUInteger tg523PolicyGeneration;
@property(nonatomic) BOOL tg523PolicyKnown;
- (void)tgSharedJump;
- (void)tgSharedRefreshBar;
@property(nonatomic,copy) NSDictionary *channel,*dialog,*post;
@property(nonatomic,copy) NSDictionary *forumTopic;
@property(nonatomic) BOOL forumHistoryReady;
@property(nonatomic) uint32_t tg23SearchTarget;
@property(nonatomic) NSUInteger tg23SearchPages;
- (void)tg23ContinueForumSearch;
@property(nonatomic) BOOL tg5315Started;
@property(nonatomic) CFTimeInterval tg5315OpenAt;
- (instancetype)initWithForum:(NSDictionary *)dialog topic:(NSDictionary *)topic;
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) TG97Composer *input;
@property(nonatomic,strong) UILabel *placeholder;
@property(nonatomic,strong) UIButton *attach;
@property(nonatomic,copy) NSArray *tg99Allowed;
@property(nonatomic,copy) NSDictionary *tg75CustomPolicy;
@property(nonatomic,strong) NSDictionary *tg72Intent;
@property(nonatomic,strong) TGNativeMessageMenu *tg52Menu;
@property(nonatomic,weak) TGMessageCell *tg52Source;
@property(nonatomic) uint32_t tg52SourceID;
@property(nonatomic) BOOL tg52ScrollEnabled,tg52Leaving;
- (void)tg52LayoutMenu;
@property(nonatomic) BOOL tg99PolicyBusy,tg99Dirty,tg53116Resync,tg27PollBusy;
@property(nonatomic) NSTimeInterval tg99PolicyAt,tg99LastRefresh;
@property(nonatomic,strong) NSMutableSet *tg99Deleted;
@property(nonatomic) uint32_t tg99Edit;
@property(nonatomic,copy) NSAttributedString *tg99SavedDraft;
@property(nonatomic,copy) NSDictionary *tg99Original,*tg99Attempt;
@property(nonatomic) uint64_t tg99Random;
@property(nonatomic) uint32_t tg99SavedReply;
@property(nonatomic,strong) UIButton *send,*older;
@property(nonatomic,strong) UILabel *status,*original;
@property(nonatomic,strong) NSMutableArray *rows;
@property(nonatomic) uint32_t root,reply;
@property(nonatomic,copy) NSString *tg524DraftKey;
- (void)tg524RestoreDraft;
- (void)tg524SaveDraft;
@property(nonatomic) BOOL loading,sending,more;
@property(nonatomic) CGFloat keyboard;
@property(nonatomic) BOOL tg532KeyboardTransition;
@property(nonatomic) NSUInteger tg532KeyboardGeneration;
@property(nonatomic,copy) NSString *tg532MeasuredText;
@property(nonatomic) CGFloat tg532MeasuredWidth,tg532MeasuredHeight;
@property(nonatomic) NSUInteger tg532MeasuredRevision;
@property(nonatomic,strong) NSCache *heights;
@property(nonatomic) BOOL paginationFailed,updatingRows,autoEnabled;
@property(nonatomic) NSUInteger themeRevision;
@property(nonatomic) CGFloat heightWidth;
@property(nonatomic,strong) NSCache *replyRows;
@property(nonatomic,strong) NSMutableSet *replyAttempts;
@property(nonatomic) BOOL replyLookupBusy;
- (void)resolveReplyPreviews;
- (void)tg99Policy;
- (BOOL)tg99Writable:(NSString *)kind;
- (void)tg99Update:(NSNotification *)note;
- (void)tg99SetReaction:(id)emoji row:(NSDictionary *)row;
- (void)tg99Menu:(NSDictionary *)row anchor:(UIView *)anchor;
- (NSDictionary *)tg99Row:(uint32_t)mid;
- (void)tg27PollRow:(NSDictionary *)row options:(NSArray *)options;
- (void)tg99EditRow:(NSDictionary *)row;
- (void)tg99Delete:(NSDictionary *)row;
- (BOOL)tg523CanDelete:(NSDictionary *)row;
- (void)tg99Jump:(NSDictionary *)row;
- (void)tg99Accept:(NSDictionary *)message target:(NSDictionary *)target entities:(NSArray *)entities;
- (void)setThreadStatus:(NSString *)status;

- (NSString *)cacheKey;
- (void)saveSnapshot;
- (NSArray *)preparedRows:(NSArray *)rows;
- (void)applyRows:(NSArray *)rows before:(uint32_t)before more:(BOOL)more;
- (void)maybePrefetch;
- (instancetype)initWithChannel:(NSDictionary *)channel post:(NSDictionary *)post;
- (void)refresh;
- (void)loadOlder;
- (void)loadBefore:(uint32_t)before;
- (void)sendComment;
@end
static NSArray *TG98Kinds(void){return @[@"messageEntityBold",@"messageEntityItalic",@"messageEntityUnderline",@"messageEntityStrike",@"messageEntityCode",@"messageEntitySpoiler",@"messageEntityTextUrl",@"messageEntityBlockquote",@"messageEntityPre"];}
static NSAttributedString *TG98Draft(NSString *text,NSArray *entities){
    NSMutableAttributedString *a=[[NSMutableAttributedString alloc]initWithString:text?:@"" attributes:@{NSFontAttributeName:[UIFont systemFontOfSize:TGThemeFontSize()],NSForegroundColorAttributeName:TGThemeColor(@"text")}];
    for(NSDictionary *e in entities){if(![e isKindOfClass:[NSDictionary class]])continue;NSUInteger o=[e[@"offset"] unsignedIntegerValue],n=[e[@"length"] unsignedIntegerValue];if(!n||o>a.length||n>a.length-o)continue;NSString *k=e[@"_"];if(![TG98Kinds() containsObject:k])continue;NSRange r=NSMakeRange(o,n);[a addAttribute:k value:[k isEqual:@"messageEntityTextUrl"]?(e[@"url"]?:@""):[k isEqual:@"messageEntityPre"]?(e[@"language"]?:@""):@YES range:r];}
    // Rebuild appearance from semantic attributes, not from inherited font state.
    NSMutableArray *runs=[NSMutableArray array];[a enumerateAttributesInRange:NSMakeRange(0,a.length) options:0 usingBlock:^(NSDictionary *attrs,NSRange r,BOOL *stop){[runs addObject:@[[NSValue valueWithRange:r],attrs]];}];
    for(NSArray *run in runs){NSRange r=[run[0] rangeValue];NSDictionary *d=run[1];CGFloat size=TGThemeFontSize();UIFont *f=(d[@"messageEntityCode"]||d[@"messageEntityPre"])?([UIFont fontWithName:@"Menlo-Regular" size:size]?:[UIFont systemFontOfSize:size]):[UIFont systemFontOfSize:size];UIFontDescriptorSymbolicTraits traits=f.fontDescriptor.symbolicTraits|(d[@"messageEntityBold"]?UIFontDescriptorTraitBold:0)|(d[@"messageEntityItalic"]?UIFontDescriptorTraitItalic:0);UIFontDescriptor *desc=[f.fontDescriptor fontDescriptorWithSymbolicTraits:traits];if(desc)f=[UIFont fontWithDescriptor:desc size:size]?:f;[a addAttribute:NSFontAttributeName value:f range:r];if(d[@"messageEntityUnderline"]||d[@"messageEntityTextUrl"])[a addAttribute:NSUnderlineStyleAttributeName value:@(NSUnderlineStyleSingle) range:r];if(d[@"messageEntityStrike"])[a addAttribute:NSStrikethroughStyleAttributeName value:@(NSUnderlineStyleSingle) range:r];if(d[@"messageEntityTextUrl"])[a addAttribute:NSForegroundColorAttributeName value:TGThemeColor(@"accent") range:r];if(d[@"messageEntitySpoiler"]||d[@"messageEntityBlockquote"]||d[@"messageEntityPre"])[a addAttribute:NSBackgroundColorAttributeName value:[TGThemeColor(@"accent") colorWithAlphaComponent:.18] range:r];}
    return a;
}
static NSArray *TG97Outgoing(NSAttributedString *a){if(!a.length)return @[];NSMutableArray *out=[NSMutableArray array];for(NSString *k in TG98Kinds()){[a enumerateAttribute:k inRange:NSMakeRange(0,a.length) options:0 usingBlock:^(id value,NSRange r,BOOL *stop){if(!value||!r.length)return;NSMutableDictionary *e=[@{@"_":k,@"offset":@(r.location),@"length":@(r.length)} mutableCopy];if([k isEqual:@"messageEntityTextUrl"])e[@"url"]=value;if([k isEqual:@"messageEntityPre"])e[@"language"]=value;[out addObject:e];}];}return [out sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *x,NSDictionary *y){NSComparisonResult result=[x[@"offset"] compare:y[@"offset"]];return result==NSOrderedSame?[y[@"length"] compare:x[@"length"]]:result;}];}
// Shared local draft storage. Root zero preserves the existing Main Chat key.
static NSString *TG524DraftKey(NSString *slot, NSString *peer, uint32_t root) {
    if(!slot.length||![peer isKindOfClass:[NSString class]]||!peer.length||tg_auth_store_disabled()||![slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]])return nil;
    if(root)return [NSString stringWithFormat:@"TGComposerDraft.thread.v1.%lu:%@.%lu:%@.%u",(unsigned long)slot.length,slot,(unsigned long)peer.length,peer,root];
    return [NSString stringWithFormat:@"TGComposerDraft.v1.%lu:%@.%@",(unsigned long)slot.length,slot,peer];
}
static NSAttributedString *TG524ReadDraft(NSString *key) {
    NSUserDefaults *d=[NSUserDefaults standardUserDefaults];NSString *text=[d stringForKey:key]?:@"";
    NSDictionary *rich=[d dictionaryForKey:[key stringByAppendingString:@".rich"]];
    return TG98Draft(text,[rich[@"text"] isEqual:text]?rich[@"entities"]:@[]);
}
static void TG524SaveDraft(NSString *key, NSAttributedString *draft, NSDictionary *reply) {
    if(!key.length)return;NSUserDefaults *d=[NSUserDefaults standardUserDefaults];NSString *text=draft.string?:@"";
    NSString *richKey=[key stringByAppendingString:@".rich"],*replyKey=[key stringByAppendingString:@".reply"];
    NSArray *formats=TG97Outgoing(draft);
    NSDictionary *rich=text.length&&formats.count&&formats.count<=128?@{@"text":text,@"entities":formats}:nil;
    NSArray *keys=@[key,richKey,replyKey],*values=@[text.length?text:[NSNull null],rich?:[NSNull null],reply?:[NSNull null]];
    for(NSUInteger i=0;i<keys.count;i++){id old=[d objectForKey:keys[i]],value=values[i];if(value==[NSNull null]){if(old)[d removeObjectForKey:keys[i]];}else if(![old isEqual:value])[d setObject:value forKey:keys[i]];}
}
static CGFloat TG524KeyboardOverlap(UIView *view, NSNotification *note) {
    if([note.name isEqual:UIKeyboardWillHideNotification])return 0;
    CGRect local=[view convertRect:[note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
    CGRect overlap=CGRectIntersection(view.bounds,local);
    return !CGRectIsNull(overlap)&&CGRectGetMaxY(overlap)>=CGRectGetMaxY(view.bounds)-2?CGRectGetHeight(overlap):0;
}
static void TGRenderLogKeyboard(NSDictionary *before) {
    if(!before||!TGPerfEnabled())return;
    NSDictionary *after=TGRenderCounters();
    TGPerfMetric(@"keyboard_text_hits",[after[@"textHit"] unsignedIntegerValue]-[before[@"textHit"] unsignedIntegerValue]);
    TGPerfMetric(@"keyboard_text_misses",[after[@"textMiss"] unsignedIntegerValue]-[before[@"textMiss"] unsignedIntegerValue]);
    TGPerfMetric(@"keyboard_bubble_hits",[after[@"bubbleHit"] unsignedIntegerValue]-[before[@"bubbleHit"] unsignedIntegerValue]);
    TGPerfMetric(@"keyboard_bubble_misses",[after[@"bubbleMiss"] unsignedIntegerValue]-[before[@"bubbleMiss"] unsignedIntegerValue]);
    TGPerfMetric(@"keyboard_cell_layouts",[after[@"cellLayout"] unsignedIntegerValue]-[before[@"cellLayout"] unsignedIntegerValue]);
}
static void TG524KeyboardLayout(UIView *view, UITableView *table, CGPoint oldOffset, BOOL keepLatest) {
    [view setNeedsLayout];[view layoutIfNeeded];
    CGFloat targetY=TGKeyboardTargetY(oldOffset.y,table.contentSize.height,CGRectGetHeight(table.bounds),table.contentInset.top,table.contentInset.bottom,keepLatest);
    CGPoint target=CGPointMake(oldOffset.x,targetY);
    if(!table.dragging&&!table.tracking&&!table.decelerating&&!CGPointEqualToPoint(target,table.contentOffset))[table setContentOffset:target animated:NO];
}
@interface TG97Composer : UITextView
@end
@implementation TG97Composer
- (BOOL)becomeFirstResponder {BOOL ok=[super becomeFirstResponder];if(ok)[UIMenuController sharedMenuController].menuItems=@[[[UIMenuItem alloc]initWithTitle:@"Bold" action:@selector(tg97Bold:)],[[UIMenuItem alloc]initWithTitle:@"Italic" action:@selector(tg97Italic:)],[[UIMenuItem alloc]initWithTitle:@"Underline" action:@selector(tg97Underline:)],[[UIMenuItem alloc]initWithTitle:@"Strike" action:@selector(tg97Strike:)],[[UIMenuItem alloc]initWithTitle:@"Monospace" action:@selector(tg98Code:)],[[UIMenuItem alloc]initWithTitle:@"Spoiler" action:@selector(tg98Spoiler:)],[[UIMenuItem alloc]initWithTitle:@"Link" action:@selector(tg98Link:)],[[UIMenuItem alloc]initWithTitle:@"Quote" action:@selector(tg98Quote:)],[[UIMenuItem alloc]initWithTitle:@"Code Block" action:@selector(tg98Pre:)],[[UIMenuItem alloc]initWithTitle:@"Clear Format" action:@selector(tg97Clear:)]];return ok;}
- (BOOL)resignFirstResponder {BOOL ok=[super resignFirstResponder];if(ok)[UIMenuController sharedMenuController].menuItems=nil;return ok;}
- (BOOL)canPerformAction:(SEL)action withSender:(id)sender {NSString *sel=NSStringFromSelector(action);if([sel hasPrefix:@"tg97"]||[sel hasPrefix:@"tg98"])return self.selectedRange.length>0&&self.editable;return [super canPerformAction:action withSender:sender];}
- (void)tg98Set:(NSString *)kind value:(id)value range:(NSRange)r {if(!r.length||NSMaxRange(r)>self.attributedText.length)return;NSMutableAttributedString *a=[self.attributedText mutableCopy];if(!kind){for(NSString *key in TG98Kinds())[a removeAttribute:key range:r];}else if(value)[a addAttribute:kind value:value range:r];else [a removeAttribute:kind range:r];self.attributedText=TG98Draft(a.string,TG97Outgoing(a));self.selectedRange=r;self.typingAttributes=@{NSFontAttributeName:[UIFont systemFontOfSize:TGThemeFontSize()],NSForegroundColorAttributeName:TGThemeColor(@"text")};if([self.delegate respondsToSelector:@selector(textViewDidChange:)])[self.delegate textViewDidChange:self];}
- (void)tg98Toggle:(NSUInteger)i {NSRange r=self.selectedRange;if(!r.length||NSMaxRange(r)>self.attributedText.length)return;NSString *k=TG98Kinds()[i];if(i==7||i==8)r=[self.text paragraphRangeForRange:r];id existing=[self.attributedText attribute:k atIndex:r.location effectiveRange:NULL];[self tg98Set:k value:existing?nil:(i==8?@"":@YES) range:r];}
- (void)tg97Bold:(id)sender {[self tg98Toggle:0];}
- (void)tg97Italic:(id)sender {[self tg98Toggle:1];}
- (void)tg97Underline:(id)sender {[self tg98Toggle:2];}
- (void)tg97Strike:(id)sender {[self tg98Toggle:3];}
- (void)tg98Code:(id)sender {[self tg98Toggle:4];}
- (void)tg98Spoiler:(id)sender {[self tg98Toggle:5];}
- (void)tg98Quote:(id)sender {[self tg98Toggle:7];}
- (void)tg98Pre:(id)sender {[self tg98Toggle:8];}
- (void)tg97Clear:(id)sender {[self tg98Set:nil value:nil range:self.selectedRange];}
- (void)tg98Link:(id)sender {NSRange r=self.selectedRange;NSString *original=[self.text copy];if(!r.length||NSMaxRange(r)>original.length)return;UIResponder *res=self;while(res&&![res isKindOfClass:[UIViewController class]])res=[res nextResponder];UIViewController *vc=(UIViewController *)res;if(!vc||vc.presentedViewController)return;UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Text Link" message:@"Enter an HTTP or HTTPS URL" preferredStyle:UIAlertControllerStyleAlert];[alert addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"https://";f.keyboardType=UIKeyboardTypeURL;f.autocapitalizationType=UITextAutocapitalizationTypeNone;f.text=[self.attributedText attribute:@"messageEntityTextUrl" atIndex:r.location effectiveRange:NULL];}];[alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];__weak TG97Composer *weakSelf=self;[alert addAction:[UIAlertAction actionWithTitle:@"Apply" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){TG97Composer *c=weakSelf;NSString *url=alert.textFields.firstObject.text;NSURL *u=[NSURL URLWithString:url];if(!c||![c.text isEqual:original]||!u.host.length||!([u.scheme.lowercaseString isEqual:@"http"]||[u.scheme.lowercaseString isEqual:@"https"])||[url lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>2048)return;[c tg98Set:@"messageEntityTextUrl" value:url range:r];}]];[vc presentViewController:alert animated:YES completion:nil];}
@end
@interface TG93DiscussionController (TG523Media)
- (void)tg524UploadsChanged:(NSNotification *)note;
- (void)tg524ShowUploads;
- (void)tg523Attach;
- (void)tg523CloseMedia;
- (void)tg523StickerTap;
- (void)tg523Gallery:(NSArray *)assets;
- (void)tg523SendSticker:(NSDictionary *)document;
- (BOOL)tg523MediaAllowed:(NSString *)kind;
- (NSDictionary *)tg523Target;
@end
@implementation TG93DiscussionController
- (instancetype)initWithChannel:(NSDictionary *)channel post:(NSDictionary *)post {if((self=[super init])){self.channel=channel;self.post=post;self.slot=[NSString stringWithUTF8String:tg_auth_store_slot()];self.rows=[NSMutableArray new];self.heights=[NSCache new];self.heights.countLimit=512;self.replyRows=[NSCache new];self.replyRows.countLimit=128;self.replyAttempts=[NSMutableSet new];self.tg99Deleted=[NSMutableSet new];}return self;}
- (instancetype)initWithForum:(NSDictionary *)dialog topic:(NSDictionary *)topic {
    if((self=[self initWithChannel:dialog post:topic])){self.forumTopic=[topic copy];self.dialog=[dialog copy];self.root=[topic[@"id"] unsignedIntValue];}return self;
}
- (BOOL)valid {return !self.tg24RemovedThread&&!tg_auth_store_disabled()&&[self.slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]];}
- (void)viewDidLoad {
    [super viewDidLoad];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg24ThreadChanged:) name:TG24DialogChanged object:nil];TGPerfBegin(@"conversation_load");self.tg5315OpenAt=CACurrentMediaTime();self.title=self.forumTopic?(self.forumTopic[@"title"]?:@"Topic"):@"Comments";self.view.backgroundColor=TGThemeColor(@"surface");TGThemeApplyChrome(self);self.automaticallyAdjustsScrollViewInsets=NO;
    self.original=[UILabel new];self.original.font=[UIFont boldSystemFontOfSize:13];self.original.textColor=TGThemeColor(@"accent");self.original.numberOfLines=2;self.original.text=[NSString stringWithFormat:@"Original post · %@ — %@",self.channel[@"name"]?:@"Channel",self.post[@"text"]?:@""];[self.view addSubview:self.original];if(self.forumTopic){self.original.hidden=YES;}
    self.status=[UILabel new];self.status.font=[UIFont systemFontOfSize:12];self.status.textColor=TGThemeColor(@"secondary");self.status.numberOfLines=2;self.status.userInteractionEnabled=NO;[self.view addSubview:self.status];
    self.table=[[TG113MessageTable alloc]initWithFrame:CGRectZero style:UITableViewStylePlain];self.table.canCancelContentTouches=YES;self.table.delaysContentTouches=NO;self.table.dataSource=self;self.table.delegate=self;self.table.separatorStyle=UITableViewCellSeparatorStyleNone;self.table.estimatedRowHeight=0;self.table.alwaysBounceVertical=YES;self.table.opaque=YES;self.table.allowsSelection=NO;[self.table registerClass:[TGMessageCell class] forCellReuseIdentifier:@"ThreadBubble"];TGThemeConversationCanvas(self.view,self.table,self.channel[@"peerKey"]);[self.view addSubview:self.table];
    self.older=[UIButton buttonWithType:UIButtonTypeSystem];[self.older setTitle:self.forumTopic?@"Load older messages":@"Load older comments" forState:UIControlStateNormal];[self.older addTarget:self action:@selector(loadOlder) forControlEvents:UIControlEventTouchUpInside];self.older.hidden=YES;[self.view addSubview:self.older];
    self.sharedBar=[[TGSharedChatBar alloc] initWithOwner:self send:@selector(sendComment) attach:@selector(tg523Attach) sticker:@selector(tg523StickerTap) jump:@selector(tgSharedJump) cancel:@selector(clearReply)];
    self.input=self.sharedBar.input;self.placeholder=self.sharedBar.placeholder;self.attach=self.sharedBar.tgAttachButton;self.send=self.sharedBar.sendButton;
    self.input.font=[UIFont systemFontOfSize:TGThemeFontSize()];self.placeholder.font=self.input.font;self.placeholder.text=self.forumTopic?([self.forumTopic[@"closed"] boolValue]?@"Topic closed":([self.forumTopic[@"hidden"] boolValue]?@"Topic hidden":@"Message...")):@"Write a comment...";self.input.accessibilityLabel=self.forumTopic?@"Message":@"Comment";self.attach.accessibilityLabel=@"Attach media";
    [self.sharedBar applyThemeEditing:NO];[self.view addSubview:self.sharedBar.composer];[self updateControls];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];
    UILongPressGestureRecognizer *press=[[TG115MessagePress alloc]initWithTarget:self action:@selector(replyPress:)];[self.table addGestureRecognizer:press];press.minimumPressDuration=.45;press.allowableMovement=5;press.cancelsTouchesInView=YES;press.delaysTouchesBegan=NO;press.delaysTouchesEnded=NO;TG114RegisterTable(self.table,nil,press);
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg99Update:) name:TGUpdateNotification object:nil];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardChanged:) name:UIKeyboardWillChangeFrameNotification object:nil];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardChanged:) name:UIKeyboardWillHideNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg524UploadsChanged:) name:@"TGInlineUploadChanged" object:nil];
    TGPerfMetric(@"thread_setup_ms",(CACurrentMediaTime()-self.tg5315OpenAt)*1000);
}
- (void)tg5315StartThread {
    if(self.tg5315Started||![self valid])return;
    self.tg5315Started=YES;
    CFTimeInterval start=CACurrentMediaTime();
    NSDictionary *snapshot=[TG94DiscussionCache() objectForKey:[self cacheKey]];
    if(snapshot&&[self valid]&&CACurrentMediaTime()-[snapshot[@"stamp"] doubleValue]<120){if(!self.forumTopic){self.dialog=snapshot[@"dialog"];self.root=[snapshot[@"root"] unsignedIntValue];}if(!self.forumTopic)[self tg524RestoreDraft];self.rows=[snapshot[@"rows"] mutableCopy];self.tg53116Resync=YES;self.more=[snapshot[@"more"] boolValue];[self updateControls];(TGPerfCountReload(),[self.table reloadData]);[self.view layoutIfNeeded];if(self.rows.count)[self.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:self.rows.count-1 inSection:0] atScrollPosition:UITableViewScrollPositionBottom animated:NO];}
    if(self.root)[self tg524RestoreDraft];[self tg524UploadsChanged:nil];[self refresh];
    TGPerfMetric(@"thread_populate_ms",(CACurrentMediaTime()-start)*1000);
}
- (void)tg24ThreadChanged:(NSNotification *)note{
    if(![self valid]||![note.userInfo[@"slot"] isEqual:self.slot]||![note.userInfo[@"removed"] boolValue]||(![note.object isEqual:self.dialog[@"peerKey"]]&&![note.object isEqual:self.channel[@"peerKey"]]))return;
    self.tg24RemovedThread=YES;[self.rows removeAllObjects];[self.table reloadData];
    UINavigationController *nav=self.navigationController;NSUInteger index=[nav.viewControllers indexOfObjectIdenticalTo:self];if(!nav||index==NSNotFound)return;
    if(index)[nav setViewControllers:[nav.viewControllers subarrayWithRange:NSMakeRange(0,index)] animated:NO];else [nav setViewControllers:@[[[TGConversationController alloc]initWithDialog:nil]] animated:NO];
}
- (void)viewWillAppear:(BOOL)animated {[super viewWillAppear:animated];self.tg52Leaving=NO;if(self.forumTopic&&![self valid]){[self.rows removeAllObjects];(TGPerfCountReload(),[self.table reloadData]);self.input.text=@"";[self setThreadStatus:@"Account changed"];}[self.sharedBar applyThemeEditing:self.tg99Edit!=0];self.input.keyboardAppearance=TGThemeIsDark()?UIKeyboardAppearanceDark:UIKeyboardAppearanceDefault;self.input.autocorrectionType=[[NSUserDefaults standardUserDefaults] boolForKey:@"TGComposerAutoCorrection"]?UITextAutocorrectionTypeDefault:UITextAutocorrectionTypeNo;[self updateControls];}
- (void)tgApplyAppearance {TGThemeApplyChrome(self);self.view.backgroundColor=TGThemeColor(@"surface");TGThemeConversationCanvas(self.view,self.table,self.channel[@"peerKey"]);self.status.textColor=TGThemeColor(@"secondary");self.original.textColor=TGThemeColor(@"accent");self.input.font=[UIFont systemFontOfSize:TGThemeFontSize()];self.placeholder.font=self.input.font;self.tg532MeasuredText=nil;[self.sharedBar applyThemeEditing:self.tg99Edit!=0];[self.heights removeAllObjects];(TGPerfCountReload(),[self.table reloadData]);[self.view setNeedsLayout];}
- (void)viewWillDisappear:(BOOL)animated {TGUpdatesWatchChannel(self.dialog,NO);self.tg52Leaving=YES;self.tg532KeyboardGeneration++;self.tg532KeyboardTransition=NO;self.keyboard=0;[self.view setNeedsLayout];[self tg524SaveDraft];[self tg523CloseMedia];[self.tg52Menu finish:nil animated:NO];[super viewWillDisappear:animated];}
- (void)viewDidAppear:(BOOL)animated {[super viewDidAppear:animated];if(!self.tg5315Started){[self tg5315StartThread];TGUpdatesWatchChannel(self.dialog,YES);return;}TGUpdatesWatchChannel(self.dialog,YES);if(self.root){[self tg99Policy];if(self.tg99Dirty)[self refresh];}}
- (void)didReceiveMemoryWarning {[super didReceiveMemoryWarning];[self.heights removeAllObjects];[self.replyRows removeAllObjects];TGPhotoClearMemory();[self tg523CloseMedia];}
- (void)dealloc {[[NSNotificationCenter defaultCenter] removeObserver:self];[self.tg523Stickers stop];[self.tg52Menu removeFromSuperview];}
- (void)keyboardChanged:(NSNotification *)note {
    if(self.tg52Leaving||!self.view.window)return;
    CGFloat next=TG524KeyboardOverlap(self.view,note);if(fabs(next-self.keyboard)<.5)return;TGPerfBegin(@"thread_keyboard");
    CGPoint offset=self.table.contentOffset;BOOL latest=self.table.contentSize.height-offset.y-CGRectGetHeight(self.table.bounds)<=2;
    self.keyboard=next;NSDictionary *info=note.userInfo;
    NSUInteger generation=++self.tg532KeyboardGeneration;self.tg532KeyboardTransition=YES;
    NSDictionary *renderBefore=TGPerfEnabled()?TGRenderCounters():nil;
    CFTimeInterval started=CACurrentMediaTime();__block double layoutMS=0;
    [UIView animateWithDuration:TGThemeMotion()?[info[UIKeyboardAnimationDurationUserInfoKey] doubleValue]:0 delay:0 options:([info[UIKeyboardAnimationCurveUserInfoKey] unsignedIntegerValue]<<16)|UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{CFTimeInterval t=CACurrentMediaTime();TG524KeyboardLayout(self.view,self.table,offset,latest);layoutMS=(CACurrentMediaTime()-t)*1000;TGPerfLayout(layoutMS);TGPerfMetric(@"keyboard_sync_layout_ms",layoutMS);} completion:^(BOOL finished){
        if(generation!=self.tg532KeyboardGeneration)return;self.tg532KeyboardTransition=NO;
        TGRenderLogKeyboard(renderBefore);
        TGPerfMetric(@"thread_keyboard_elapsed_ms",(CACurrentMediaTime()-started)*1000);TGPerfMetric(@"thread_keyboard_finished",finished);
        if(!self.tg52Leaving&&self.view.window&&self.navigationController.topViewController==self&&self.tg99Dirty&&!self.tg52Menu&&!self.tg523Attachments&&!self.tg523Stickers&&!self.presentedViewController&&!self.table.dragging&&!self.table.decelerating)[self refresh];
    }];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];CGFloat w=self.view.bounds.size.width,h=self.view.bounds.size.height,top=self.topLayoutGuide.length,bottom=MAX(self.bottomLayoutGuide.length,self.keyboard);
    if(self.tg523Stickers){CGFloat panelHeight=MIN(300,MAX(0,floor((h-top-self.bottomLayoutGuide.length)*.42)));CGFloat base=bottom;panelHeight=base>self.bottomLayoutGuide.length+1?MIN(300,MAX(86,h-top-base-48)):MIN(panelHeight,MAX(86,h-top-base-48));bottom=base+panelHeight;self.tg523Stickers.view.frame=CGRectMake(0,h-bottom,w,panelHeight);}
    CGFloat originalHeight=self.forumTopic?0:30;self.original.frame=CGRectMake(12,top,MAX(0,w-24),originalHeight);CGFloat statusHeight=self.status.text.length?32:0;self.status.hidden=statusHeight==0;self.status.frame=CGRectMake(12,top+originalHeight,MAX(0,w-24),statusHeight);CGFloat y=top+originalHeight+statusHeight;self.older.frame=CGRectMake(0,y,w,44);if(!self.older.hidden)y+=44;
    CGFloat inputWidth=MAX(80,w-110),cap=MIN(132,MAX(40,floor((h-y-bottom)*.30)));
    NSString *text=self.input.text?:@"";NSUInteger revision=TGThemeRevision();
    if(!self.tg532MeasuredText||![self.tg532MeasuredText isEqual:text]||fabs(self.tg532MeasuredWidth-inputWidth)>.5||self.tg532MeasuredRevision!=revision){self.tg532MeasuredText=[text copy];self.tg532MeasuredWidth=inputWidth;self.tg532MeasuredRevision=revision;self.tg532MeasuredHeight=[self.input sizeThatFits:CGSizeMake(inputWidth,CGFLOAT_MAX)].height;}
    CGFloat measured=self.tg532MeasuredHeight;BOOL overflow=measured>cap+.5;CGFloat inputHeight=MIN(cap,MAX(40,ceil(measured)));if(self.input.scrollEnabled!=overflow)self.input.scrollEnabled=overflow;
    CGFloat replyHeight=(self.reply||self.tg99Edit)?50:0,composerHeight=inputHeight+12+replyHeight,composerY=MAX(y,h-bottom-composerHeight);
    CGRect tableFrame=CGRectMake(0,y,w,MAX(0,composerY-y)),composerFrame=CGRectMake(0,composerY,w,composerHeight);
    if(!CGRectEqualToRect(self.table.frame,tableFrame))self.table.frame=tableFrame;
    if(!CGRectEqualToRect(self.sharedBar.composer.frame,composerFrame))self.sharedBar.composer.frame=composerFrame;
    [self.sharedBar layoutWidth:w height:composerHeight inputWidth:inputWidth inputHeight:inputHeight replyHeight:replyHeight tagsHeight:0];[self tg52LayoutMenu];
}
- (void)setThreadStatus:(NSString *)status {BOOL changed=(self.status.text.length>0)!=(status.length>0);if(![self.status.text isEqualToString:status])self.status.text=status;if(changed)[self.view setNeedsLayout];}
- (void)tgSharedRefreshBar {
    if(!self.sharedBar)return;
    NSDictionary *row=self.tg99Edit?self.tg99Original:[self tg99Row:self.reply];
    [self.sharedBar previewEditing:self.tg99Edit!=0 replying:self.reply!=0 author:row[@"sender"] body:(self.tg99Edit?(row[@"tgEditSource"]?:row[@"text"]):row[@"text"])?:@"Original comment"];
    self.sharedBar.tgReplyPanel.hidden=!self.reply&&!self.tg99Edit;self.sharedBar.tgReplyClose.enabled=!self.sending;self.sharedBar.tgReplyJump.enabled=!self.sending;
    self.placeholder.hidden=self.input.text.length>0;BOOL visible=[[self.input.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] length]>0;
    BOOL wasVisible=!self.send.hidden;self.send.enabled=visible&&self.root&&[self valid]&&!self.sending&&!self.loading&&[self tg99Writable:@"plain"];
    [self.sharedBar setSendVisible:visible previously:wasVisible onScreen:self.view.window!=nil];self.send.alpha=self.send.enabled?1:.45;
    [self.view setNeedsLayout];
}
- (void)tgSharedJump {uint32_t mid=self.tg99Edit?:self.reply;if(mid)[self tg99Jump:@{@"replyID":@(mid)}];}
- (void)updateControls {BOOL ready=self.root&&[self valid]&&!self.sending;BOOL writable=ready&&[self tg99Writable:@"plain"];self.input.editable=writable;self.attach.enabled=ready&&!self.loading&&!self.tg99Edit&&([self tg99Writable:@"send_photos"]||[self tg99Writable:@"send_videos"]);self.sharedBar.tgStickerButton.enabled=ready&&!self.loading&&!self.tg99Edit&&([self tg99Writable:@"send_stickers"]||[self tg99Writable:@"send_gifs"]);self.sharedBar.tgStickerButton.alpha=self.sharedBar.tgStickerButton.enabled?1:.4;self.attach.alpha=self.attach.enabled?1:.4;self.older.hidden=!(self.more&&self.paginationFailed);self.older.enabled=!self.loading&&!self.sending;[self tgSharedRefreshBar];}
- (void)refresh {if(!self.tg5315Started){self.tg99Dirty=YES;return;}if(self.tg52Menu||self.tg532KeyboardTransition){self.tg99Dirty=YES;return;}if(!self.replyLookupBusy)[self.replyAttempts removeAllObjects];if(self.loading||self.sending||self.tg72Intent||TG72ReactionVisualBusy(self.table)||![self valid])return;if(self.root){self.tg99Dirty=NO;self.tg99LastRefresh=CACurrentMediaTime();[self loadBefore:0];[self tg99Policy];return;}self.loading=YES;[self setThreadStatus:@"Opening discussion…"];[self updateControls];__weak TG93DiscussionController *weak=self;[TGHistoryService resolveDiscussion:self.channel post:[self.post[@"id"] unsignedIntValue] group:[self.post[@"tg93DiscussionGroup"] unsignedLongLongValue] completion:^(NSDictionary *dialog,uint32_t root,NSString *error){TG93DiscussionController *c=weak;if(!c||![c valid])return;c.loading=NO;if(error){[c setThreadStatus:error];[c updateControls];return;}c.dialog=dialog;c.root=root;if(c.view.window&&!c.tg52Leaving)TGUpdatesWatchChannel(c.dialog,YES);[c tg524UploadsChanged:nil];[c tg524RestoreDraft];[c loadBefore:0];[c tg99Policy];}];}
- (NSString *)cacheKey {if(self.forumTopic)return [NSString stringWithFormat:@"forum|%@|%@|%u",self.slot?:@"",self.dialog[@"peerKey"]?:@"",self.root];return [NSString stringWithFormat:@"%@|%@|%@|%@",self.slot?:@"",self.channel[@"peerKey"]?:@"",self.post[@"id"]?:@0,self.post[@"tg93DiscussionGroup"]?:@0];}
- (NSArray *)preparedRows:(NSArray *)rows {NSMutableArray *out=[NSMutableArray arrayWithCapacity:rows.count];for(NSDictionary *row in rows){if(![row[@"id"] unsignedIntValue])continue;NSMutableDictionary *r=[row mutableCopy];r[@"tgGroupPresentation"]=@YES;[r removeObjectForKey:@"tg93Comments"];r[@"tg95Discussion"]=@YES;if([r[@"replyID"] unsignedIntValue]==self.root&&(![r[@"replyPeerKey"] length]||[r[@"replyPeerKey"] isEqual:self.dialog[@"peerKey"]]))[r removeObjectsForKeys:@[@"replyID",@"replyPeerKey",@"replyName",@"replyPreview"]];[out addObject:[r copy]];}return out;}
- (void)saveSnapshot {if(!self.root||!self.dialog||![self valid])return;NSUInteger count=MIN((NSUInteger)30,self.rows.count);NSArray *latest=[self.rows subarrayWithRange:NSMakeRange(self.rows.count-count,count)];NSDictionary *snapshot=@{@"dialog":self.dialog,@"root":@(self.root),@"rows":latest,@"more":@(self.more||self.rows.count>count),@"stamp":@(CACurrentMediaTime())};
    NSString *key=[self cacheKey];dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW,0),^{@autoreleasepool{if(![NSPropertyListSerialization propertyList:snapshot isValidForFormat:NSPropertyListBinaryFormat_v1_0])return;NSData *data=[NSPropertyListSerialization dataWithPropertyList:snapshot format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];if(!data||data.length>512*1024)return;NSUInteger cost=data.length;dispatch_async(dispatch_get_main_queue(),^{NSDictionary *previous=[TG94DiscussionCache() objectForKey:key];if(!previous||[previous[@"stamp"] doubleValue]<[snapshot[@"stamp"] doubleValue])[TG94DiscussionCache() setObject:snapshot forKey:key cost:cost];});}});}
- (void)loadOlder {if(!self.tg52Menu&&self.more&&self.rows.count&&!self.loading&&!self.sending){self.paginationFailed=NO;[self loadBefore:[self.rows.firstObject[@"id"] unsignedIntValue]];}}
- (void)maybePrefetch {if(!self.autoEnabled||self.updatingRows||self.paginationFailed||self.loading||self.sending||!self.more||!self.rows.count||!self.view.window||![self valid])return;if(self.table.contentOffset.y<=MAX(180,self.table.bounds.size.height*.45))[self loadOlder];}
- (void)scrollViewDidScroll:(UIScrollView *)scrollView {if(scrollView==self.table&&(scrollView.dragging||scrollView.decelerating))[self maybePrefetch];}
- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView {if(scrollView==self.table)[self maybePrefetch];}
- (void)applyRows:(NSArray *)rows before:(uint32_t)before more:(BOOL)more {
    NSArray *prepared=[self preparedRows:rows];NSMutableDictionary *unique=[NSMutableDictionary new];for(NSDictionary *r in prepared)if(![self.tg99Deleted containsObject:r[@"id"]])unique[r[@"id"]]=r;
    NSArray *sorted=[[unique allValues] sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"id"] compare:b[@"id"]];}];
    self.updatingRows=YES;CGFloat oldY=self.table.contentOffset.y,oldHeight=self.table.contentSize.height;BOOL nearBottom=oldY+self.table.bounds.size.height>=oldHeight-80;NSIndexPath *anchor=[[self.table indexPathsForVisibleRows] firstObject];NSNumber *anchorID=anchor&&anchor.row<self.rows.count?self.rows[anchor.row][@"id"]:nil;CGFloat anchorDelta=anchor?oldY-[self.table rectForRowAtIndexPath:anchor].origin.y:0;
    if(before){NSMutableSet *ids=[NSMutableSet set];for(NSDictionary *r in self.rows)[ids addObject:r[@"id"]];NSMutableArray *added=[NSMutableArray new];for(NSDictionary *r in sorted)if([r[@"id"] unsignedIntValue]<before&&![ids containsObject:r[@"id"]])[added addObject:r];self.more=more&&added.count>0;if(added.count){NSMutableArray *paths=[NSMutableArray new];for(NSUInteger i=0;i<added.count;i++)[paths addObject:[NSIndexPath indexPathForRow:i inSection:0]];[self.rows insertObjects:added atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(0,added.count)]];[UIView performWithoutAnimation:^{[self.table beginUpdates];[self.table insertRowsAtIndexPaths:paths withRowAnimation:UITableViewRowAnimationNone];[self.table endUpdates];[self.table layoutIfNeeded];}];}}
    else {BOOL reset=self.tg53116Resync;self.tg53116Resync=NO;if(!reset&&more&&sorted.count&&self.rows.count){NSNumber *cut=sorted.firstObject[@"id"];NSMutableArray *merged=[NSMutableArray new];for(NSDictionary *old in self.rows)if([old[@"id"] compare:cut]==NSOrderedAscending&&![self.tg99Deleted containsObject:old[@"id"]])[merged addObject:old];BOOL kept=merged.count>0;[merged addObjectsFromArray:sorted];sorted=merged;self.more=kept?self.more:more;}else self.more=more;[self.tg99Deleted removeAllObjects];if(![self.rows isEqualToArray:sorted]){self.rows=[sorted mutableCopy];[self.heights removeAllObjects];[self.replyRows removeAllObjects];(TGPerfCountReload(),[self.table reloadData]);[self.table layoutIfNeeded];}}
    [self updateControls];[self.view layoutIfNeeded];[self.table layoutIfNeeded];
    if(anchorID&&(before||!nearBottom)){NSUInteger idx=[self.rows indexOfObjectPassingTest:^BOOL(NSDictionary *r,NSUInteger i,BOOL *stop){(void)i;(void)stop;return [r[@"id"] isEqual:anchorID];}];if(idx!=NSNotFound){CGFloat y=[self.table rectForRowAtIndexPath:[NSIndexPath indexPathForRow:idx inSection:0]].origin.y+anchorDelta;self.table.contentOffset=CGPointMake(0,MAX(0,MIN(y,MAX(0,self.table.contentSize.height-self.table.bounds.size.height))));}}
    else if(!before&&self.rows.count)[self.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:self.rows.count-1 inSection:0] atScrollPosition:UITableViewScrollPositionBottom animated:NO];
    self.updatingRows=NO;self.autoEnabled=YES;[self saveSnapshot];[self resolveReplyPreviews];
}
- (void)resolveReplyPreviews {
    if(self.forumTopic||self.tg52Menu||![self valid]||!self.root||self.updatingRows||self.loading||self.sending||!self.view.window)return;
    NSMutableDictionary *local=[NSMutableDictionary new];for(NSDictionary *r in self.rows)if(r[@"id"])local[r[@"id"]]=r;
    NSMutableArray *reload=[NSMutableArray new],*missing=[NSMutableArray new];NSIndexPath *anchor=[[self.table indexPathsForVisibleRows] firstObject];CGFloat delta=anchor?self.table.contentOffset.y-[self.table rectForRowAtIndexPath:anchor].origin.y:0;
    for(NSUInteger i=0;i<self.rows.count;i++){NSDictionary *r=self.rows[i];NSNumber *mid=r[@"replyID"];if(!mid.unsignedIntValue||mid.unsignedIntValue==self.root||([r[@"replyPeerKey"] length]&&![r[@"replyPeerKey"] isEqual:self.dialog[@"peerKey"]]))continue;
        if([r[@"replyPreview"] length]&&![r[@"replyPreview"] isEqual:@"Original message unavailable"]&&![r[@"replyPreview"] isEqual:@"Original comment"])continue;
        NSDictionary *original=local[mid]?:[self.replyRows objectForKey:mid];if(original){NSMutableDictionary *next=[r mutableCopy];NSString *name=original[@"authorName"]?:original[@"sender"];NSString *text=original[@"text"];if(!text.length)text=[original[@"photo"] count]?@"Photo":([original[@"document"] count]?(original[@"document"][@"name"]?:@"Media attachment"):@"Message");if(text.length>160)text=[[text substringWithRange:[text rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,160)]] stringByAppendingString:@"…"];next[@"replyName"]=name.length?name:@"Reply";next[@"replyPreview"]=text;self.rows[i]=next;[self.heights removeObjectForKey:r[@"id"]];[reload addObject:[NSIndexPath indexPathForRow:i inSection:0]];}
        else if(missing.count<30&&![self.replyAttempts containsObject:mid]&&![missing containsObject:mid])[missing addObject:mid];
    }
    if(reload.count){self.updatingRows=YES;[UIView performWithoutAnimation:^{[self.table reloadRowsAtIndexPaths:reload withRowAnimation:UITableViewRowAnimationNone];[self.table layoutIfNeeded];if(anchor&&anchor.row<self.rows.count){CGFloat y=[self.table rectForRowAtIndexPath:anchor].origin.y+delta;self.table.contentOffset=CGPointMake(0,MAX(0,MIN(y,MAX(0,self.table.contentSize.height-self.table.bounds.size.height))));}}];self.updatingRows=NO;[self saveSnapshot];}
    if(self.replyLookupBusy||!missing.count)return;if(self.replyAttempts.count>=256)return;[self.replyAttempts addObjectsFromArray:missing];self.replyLookupBusy=YES;__weak TG93DiscussionController *weak=self;[TGHistoryService fetchDiscussionReplyRows:self.dialog ids:missing completion:^(NSArray *rows,BOOL more,NSString *error){(void)more;TG93DiscussionController *c=weak;if(!c||![c valid])return;c.replyLookupBusy=NO;if(error)return;for(NSDictionary *r in rows)if(r[@"id"])[c.replyRows setObject:r forKey:r[@"id"]];[c resolveReplyPreviews];}];
}
- (void)loadBefore:(uint32_t)before {if(self.tg52Menu||self.loading||!self.root||![self valid])return;self.loading=YES;if(!self.reply)[self setThreadStatus:self.rows.count?@"":(self.forumTopic?@"Loading messages…":@"Loading comments…")];[self updateControls];__weak TG93DiscussionController *weak=self;NSMutableDictionary *historyDialog=[self.dialog mutableCopy];if(self.forumTopic)historyDialog[@"tgForumThread"]=@YES;[TGHistoryService fetchDiscussion:historyDialog root:self.root before:before completion:^(NSArray *rows,BOOL more,NSString *error){TGKeyboardApplyWhenQuiet(^BOOL{TG93DiscussionController *c=weak;return c&&c.tg532KeyboardTransition&&!c.tg52Leaving&&[c valid];}, ^{TG93DiscussionController *c=weak;if(!c||![c valid])return;c.loading=NO;if(error){c.paginationFailed=before!=0;[c setThreadStatus:error];[c updateControls];return;}c.paginationFailed=NO;if(c.forumTopic)c.forumHistoryReady=YES;[c applyRows:rows before:before more:more];if(c.tg99Edit){[c setThreadStatus:@"Editing comment · tap to cancel"];return;}[c setThreadStatus:c.reply?[NSString stringWithFormat:@"Replying to #%u · tap to clear",c.reply]:(c.rows.count?@"":(c.forumTopic?@"No messages yet":@"No comments yet"))];[c tg23ContinueForumSearch];},CACurrentMediaTime()+2.0);}];}
- (void)tg23ContinueForumSearch {
    uint32_t target=self.tg23SearchTarget;
    if(!target||!self.forumTopic||![self valid]||!self.view.window||self.tg52Leaving)return;
    NSDictionary *found=[self tg99Row:target];
    if(found){self.tg23SearchTarget=0;NSUInteger i=[self.rows indexOfObjectIdenticalTo:found];if(i!=NSNotFound){[self.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0] atScrollPosition:UITableViewScrollPositionMiddle animated:NO];TGMessageCell *cell=(TGMessageCell *)[self.table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0]];[cell tgShowReplyJumpHighlightRemaining:.8];}return;}
    uint32_t oldest=[self.rows.firstObject[@"id"] unsignedIntValue];
    if(self.more&&oldest>target&&self.tg23SearchPages<8){self.tg23SearchPages++;__weak TG93DiscussionController *weak=self;dispatch_async(dispatch_get_main_queue(),^{TG93DiscussionController *c=weak;if(c&&c.tg23SearchTarget==target&&!c.tg52Leaving&&c.view.window&&!c.loading)[c loadBefore:oldest];});return;}
    self.tg23SearchTarget=0;[self setThreadStatus:@"Search result not in loaded topic history"];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section {(void)t;(void)section;return self.forumTopic&&![self valid]?0:self.rows.count;}
- (NSDictionary *)rowAt:(NSUInteger)i {return TG74PresentationReactionRow(self.rows[i],self.tg72Intent);}
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)p {CGFloat w=t.bounds.size.width;NSUInteger rev=TGThemeRevision();if(w!=self.heightWidth||rev!=self.themeRevision){self.heightWidth=w;self.themeRevision=rev;[self.heights removeAllObjects];}NSDictionary *r=[self rowAt:p.row];NSNumber *key=r[@"id"];NSNumber *cached=[self.heights objectForKey:key];if(cached)return cached.doubleValue;CGFloat height=[TGMessageCell heightForMessage:r width:w];if(key)[self.heights setObject:@(height) forKey:key];return height;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {TGMessageCell *cell=[t dequeueReusableCellWithIdentifier:@"ThreadBubble" forIndexPath:p];NSDictionary *r=[self rowAt:p.row];[cell configureMessage:r];__weak TG93DiscussionController *weak=self;__weak TGMessageCell *weakCell=cell;NSDictionary *peer=r[@"tgSenderPeer"];NSString *key=[TGChatAvatarService keyForRow:peer];if(key&&![TGChatAvatarService cachedAvatarForRow:peer])[TGChatAvatarService fetchAvatarForRow:peer completion:^(UIImage *im){if([weak valid])[weakCell tgSetGroupAvatar:im key:key];}];cell.tgOpenSender=^(NSDictionary *peer){TG93DiscussionController *c=weak;if(!c||![c valid]||!c.view.window||c.presentedViewController||c.navigationController.topViewController!=c||![peer[@"peerKey"] length])return;[c.navigationController pushViewController:[[TGPeerProfile alloc]initWithDialog:peer jump:nil] animated:TGThemeMotion()];};cell.tgOpenPhoto=^(NSDictionary *photo){TG93DiscussionController *c=weak;if(c.view.window&&[c valid]&&!c.presentedViewController)[c presentViewController:[[TGPhotoViewer alloc]initWithPhoto:photo] animated:YES completion:nil];};cell.tgOpenDocument=^(NSDictionary *doc){TG93DiscussionController *c=weak;if(c.view.window&&[c valid])TGOpenDocument(TGDocumentExportOrigin(doc,r,c.dialog),c);};cell.tgOpenReply=^(NSDictionary *row){[weak tg99Jump:row];};cell.tgOpenForwardOrigin=^(NSDictionary *row){TG93DiscussionController *c=weak;if([c valid]&&!c.tg52Menu)TG36OpenForward(c,c.dialog,row,c.slot);};cell.tgPollVoters=^(NSDictionary *row){TG93DiscussionController *c=weak;NSDictionary *fresh=[c tg99Row:[row[@"id"] unsignedIntValue]];if([c valid]&&[fresh[@"tgPoll"][@"public"] boolValue]&&[fresh[@"tgPoll"][@"id"] isEqual:row[@"tgPoll"][@"id"]])TG28OpenPollVotes(c,c.dialog,[row[@"id"] unsignedIntValue],c.slot);};cell.tgPollAction=^(NSDictionary *row,NSArray *options){[weak tg27PollRow:row options:options];};cell.tgToggleReaction=^(NSDictionary *row,id emoji){[weak tg99SetReaction:emoji row:row];};cell.tgOpenMention=^(NSString *name){if(![weak valid]||![name hasPrefix:@"url:"])return;NSString *raw=[name substringFromIndex:4];if(TG26OpenLink(weak,raw))return;NSURL *url=TGSharedValidatedURL(raw);if(url)[[UIApplication sharedApplication] openURL:url];};return cell;}
- (void)tableView:(UITableView *)t willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)p {(void)t;(void)p;[(TGMessageCell *)cell tgLoadPhoto];}
- (void)tg27PollRow:(NSDictionary *)row options:(NSArray *)options {
 uint32_t mid=[row[@"id"] unsignedIntValue];NSDictionary *fresh=[self tg99Row:mid],*poll=fresh[@"tgPoll"];
 if(!mid||!poll[@"id"]||![poll[@"id"] isEqual:row[@"tgPoll"][@"id"]]||![self valid]||!self.view.window||self.navigationController.topViewController!=self||self.tg52Menu||self.tg27PollBusy||self.presentedViewController)return;
 if(options&&!TG27PollOptionsValid(poll,options)){[self setThreadStatus:@"Poll changed or voting unavailable"];return;}
 self.tg27PollBusy=YES;NSString *slot=[self.slot copy],*peer=[self.dialog[@"peerKey"] copy];__weak TG93DiscussionController *weak=self;
 NSMutableDictionary *params=[@{@"id":@(mid),@"pollID":poll[@"id"]} mutableCopy];if(options)params[@"options"]=options;
 TGAMRequest(self.dialog,slot,options?@"vote":@"results",params,^(NSDictionary *result,NSString *error){
  TG93DiscussionController *c=weak;if(!c)return;c.tg27PollBusy=NO;if(![c valid]||![slot isEqual:c.slot]||![peer isEqual:c.dialog[@"peerKey"]])return;
  if(error||!result){[c setThreadStatus:error?:@"Vote unconfirmed. Refresh results before retrying."];return;}
  NSDictionary *r=[c tg99Row:mid];NSDictionary *value=r[@"tgPoll"];if(![value[@"id"] isEqual:poll[@"id"]])return;
  NSArray *events=result[@"updates"]?:(result[@"update"]?@[result[@"update"]]:@[]);for(NSDictionary *e in events){if(e[@"peer"]&&![TGAdvancedPeerKey(e[@"peer"]) isEqual:peer])continue;if(e[@"msg_id"]&&[e[@"msg_id"] unsignedIntValue]!=mid)continue;value=TGAMPollApplyEvent(value,e);}
  if(![value isEqual:r[@"tgPoll"]]){NSUInteger i=[c.rows indexOfObjectIdenticalTo:r];if(i!=NSNotFound){NSMutableDictionary *next=[r mutableCopy];next[@"tgPoll"]=value;next[@"text"]=TGAMPollSummary(value);c.rows[i]=next;[c.heights removeObjectForKey:@(mid)];[c saveSnapshot];if(!c.table.dragging&&!c.table.decelerating&&!c.loading&&!c.tg52Menu&&[c.table numberOfRowsInSection:0]==(NSInteger)c.rows.count){[UIView performWithoutAnimation:^{[c.table reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:i inSection:0]] withRowAnimation:UITableViewRowAnimationNone];}];}else c.tg99Dirty=YES;}}
 });
}
- (NSDictionary *)tg99Row:(uint32_t)mid {for(NSDictionary *r in self.rows)if([r[@"id"] unsignedIntValue]==mid)return r;return nil;}
- (BOOL)tg99Writable:(NSString *)kind {if(!self.tg523PolicyKnown||![self valid])return NO;NSDictionary *peer=self.dialog[@"peer"];if(self.forumTopic&&(!self.forumHistoryReady||![kind isEqual:@"plain"]||![peer[@"forum"] boolValue]||[peer[@"left"] boolValue]||[self.forumTopic[@"closed"] boolValue]||[self.forumTopic[@"hidden"] boolValue]))return NO;NSMutableDictionary *target=[self.dialog mutableCopy];if([peer[@"megagroup"] boolValue]&&[peer[@"left"] boolValue]&&![peer[@"join_to_send"] boolValue]&&![peer[@"kicked"] boolValue]){NSMutableDictionary *p=[peer mutableCopy];[p removeObjectForKey:@"left"];target[@"peer"]=p;}return TGForwardWritable(target,[NSSet setWithObject:kind]);}
- (void)tg99Policy {if(!self.dialog||self.tg99PolicyBusy||![self valid]||!self.view.window||CACurrentMediaTime()-self.tg99PolicyAt<60&&self.tg99PolicyAt>0)return;self.tg99PolicyBusy=YES;NSUInteger generation=self.tg523PolicyGeneration;__weak TG93DiscussionController *weak=self;TGFetchChatPolicy(self.dialog,self.slot,^(NSDictionary *value,NSString *error){TG93DiscussionController *c=weak;if(!c||![c valid])return;c.tg99PolicyBusy=NO;if(generation!=c.tg523PolicyGeneration){[c tg99Policy];return;}if(c.tg52Menu)[c.tg52Menu finish:nil animated:NO];if(error||!value[@"full_chat"]){c.tg99PolicyAt=CACurrentMediaTime()-50;c.tg99Allowed=nil;c.tg75CustomPolicy=nil;c.tg523PolicyKnown=NO;[c tg523CloseMedia];[c updateControls];return;}BOOL found=NO;for(NSDictionary *p in value[@"chats"])if([p[@"id"] isEqual:c.dialog[@"peer"][@"id"]]&&[p[@"_"] isEqual:c.dialog[@"peer"][@"_"]]&&![p[@"min"] boolValue]){found=YES;break;}c.tg523PolicyKnown=found;if(!found){c.tg99PolicyAt=CACurrentMediaTime()-50;c.tg99Allowed=nil;c.tg75CustomPolicy=nil;[c tg523CloseMedia];[c updateControls];return;}c.tg99PolicyAt=CACurrentMediaTime();c.tg99Allowed=TGSharedReactionPolicy(value);c.tg75CustomPolicy=value[@"full_chat"][@"available_reactions"];c.dialog=TGSharedRefreshPeer(c.dialog,value);if(!TGSharedCanReact(c.dialog)){c.tg99Allowed=nil;c.tg75CustomPolicy=nil;}if(![c tg99Writable:@"send_stickers"]&&c.tg523Stickers)[c tg523CloseMedia];[c updateControls];});}
- (void)tg99Update:(NSNotification *)note {if(![self valid]||!self.root)return;NSString *peer=self.dialog[@"peerKey"];BOOL relevant=[peer isEqual:note.userInfo[@"channelKey"]]||[note.userInfo[@"globalResync"] boolValue];if(relevant&&([note.userInfo[@"channelResync"] boolValue]||[note.userInfo[@"globalResync"] boolValue]))self.tg53116Resync=YES;for(NSDictionary *e in note.userInfo[@"events"]){if(![e isKindOfClass:[NSDictionary class]])continue;NSDictionary *msg=[e[@"message"] isKindOfClass:[NSDictionary class]]?e[@"message"]:nil;NSDictionary *raw=[e[@"peer"] isKindOfClass:[NSDictionary class]]?e[@"peer"]:msg[@"peer_id"];NSString *key=e[@"channel_id"]?[NSString stringWithFormat:@"channel:%@",e[@"channel_id"]]:TGAdvancedPeerKey(raw);if(![key isEqual:peer])continue;relevant=YES;if([e[@"_"] isEqual:@"updateChannel"]){self.tg99Allowed=nil;self.tg75CustomPolicy=nil;self.tg99PolicyAt=0;self.tg523PolicyKnown=NO;self.tg523PolicyGeneration++;[self tg523CloseMedia];[self updateControls];[self.tg52Menu finish:nil animated:NO];[self tg99Policy];}if([e[@"_"] isEqual:@"updateDeleteChannelMessages"]&&[e[@"messages"] isKindOfClass:[NSArray class]])[self.tg99Deleted addObjectsFromArray:e[@"messages"]];}BOOL periodic=CACurrentMediaTime()-self.tg99LastRefresh>=25;if(!relevant&&!periodic&&!self.tg99Dirty)return;self.tg99Dirty=YES;[TG94DiscussionCache() removeObjectForKey:[self cacheKey]];if(self.tg532KeyboardTransition||self.tg52Menu||self.tg523Attachments||self.tg523Stickers||self.loading||self.sending||!self.view.window||self.navigationController.topViewController!=self||self.presentedViewController||self.table.dragging||self.table.decelerating)return;[self refresh];}

- (void)tg72RefreshThreadReaction:(uint32_t)mid {
    NSDictionary *row=[self tg99Row:mid];NSUInteger i=[self.rows indexOfObjectIdenticalTo:row];if(!row||i==NSNotFound)return;
    [self.heights removeObjectForKey:@(mid)];NSDictionary *display=[self rowAt:i];
    TG72RefreshVisibleRow(self.table,[NSIndexPath indexPathForRow:i inSection:0],display,^CGFloat{return [TGMessageCell heightForMessage:display width:CGRectGetWidth(self.table.bounds)];},self.rows.count);
}
- (void)tg99SetReaction:(id)emoji row:(NSDictionary *)row {
    uint32_t mid=[row[@"id"] unsignedIntValue];NSDictionary *fresh=[self tg99Row:mid];
    if(!fresh||!self.tg523PolicyKnown||!TGSharedCanReact(self.dialog)||![fresh[@"tgReactable"] boolValue]||![self valid]||self.sending||self.loading||self.tg72Intent||!TGAdvancedLayerSupported())return;
    if(TG75IsCustom(emoji)){
        if(!TG75CanToggleCustom(self.dialog,self.tg75CustomPolicy,fresh,emoji)){[self setThreadStatus:@"Custom reaction unavailable"];return;}
        if([TG75FindCustomReaction(fresh,emoji)[@"chosen"] boolValue])emoji=@"";
    }else{
        if(![emoji isKindOfClass:[NSString class]]||!TGSharedReactionAllowed(self.tg99Allowed,emoji))return;
        for(NSDictionary *r in fresh[@"tgReactions"])if([TG75RowReaction(r) isEqual:emoji]&&[r[@"chosen"] boolValue]){emoji=@"";break;}
    }
    NSMutableDictionary *intent=[@{@"id":@(mid),@"emoji":emoji?:@""} mutableCopy];self.tg72Intent=intent;
    __weak TG93DiscussionController *weak=self;
    TG74PrepareReactionTap(self.table,mid,emoji,^{
        TG93DiscussionController *owner=weak;if(!owner||![owner valid]||owner.tg72Intent!=intent)return;
        intent[@"tg74Committed"]=@YES;[owner tg72RefreshThreadReaction:mid];
    });
    TGAdvancedSetReaction(self.dialog,mid,emoji,^(NSArray *events,NSString *error){
        TG93DiscussionController *c=weak;if(!c||![c valid]||c.tg72Intent!=intent)return;
        if(error)TG72CancelReactionVisual(c.table);
        TG101ResolveReactionAck(c.dialog,c.slot,mid,events,error,^(NSArray *events,NSString *error){
        NSDictionary *ack=error?nil:TG72ConfirmedReaction(events,c.dialog[@"peerKey"],mid);
        TG73AfterVisual(c.table,CACurrentMediaTime()+7,TG73SameConfirmedReaction([c tg99Row:mid],intent,ack),^{
            TG93DiscussionController *owner=weak;if(!owner||![owner valid]||owner.tg72Intent!=intent)return;
            NSDictionary *confirmed=error?nil:TG72ConfirmedReaction(events,owner.dialog[@"peerKey"],mid);
            NSDictionary *old=[owner tg99Row:mid];NSUInteger i=[owner.rows indexOfObjectIdenticalTo:old];
            if(confirmed&&old&&i!=NSNotFound)owner.rows[i]=TGSharedReactionRow(old,confirmed);
            owner.tg72Intent=nil;[owner tg72RefreshThreadReaction:mid];if(confirmed)[owner saveSnapshot];if(error)[owner setThreadStatus:error];if(!confirmed)[owner refresh];
        });
        });
    });
}
// Reuse the chat's exact native menu renderer, icons, expansion and animations.
// Discussion actions remain thread-scoped and are revalidated after dismissal.
- (void)tg99Menu:(NSDictionary *)row anchor:(UIView *)anchor {
    uint32_t mid=[row[@"id"] unsignedIntValue];NSDictionary *fresh=[self tg99Row:mid];
    TGMessageCell *cell=[anchor isKindOfClass:[TGMessageCell class]]?(TGMessageCell *)anchor:nil;
    UIWindow *host=self.view.window;
    if(!mid||!fresh||[fresh[@"tgService"] boolValue]||![self valid]||self.sending||self.loading||self.tg52Menu||self.tg52Leaving||self.presentedViewController||!host||self.navigationController.topViewController!=self||!cell||[cell tgReplyMessageID]!=mid)return;
    TGNativeMessageMenu *menu=[[TGNativeMessageMenu alloc]initWithFrame:host.bounds];
    __weak TG93DiscussionController *weak=self;
    BOOL writable=[self tg99Writable:@"plain"];
    if(!self.forumTopic&&self.root&&TGAdvancedLayerSupported())[menu addAction:[TGContextAction actionWithTitle:@"Mark discussion read through here" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TG93DiscussionController *c=weak;if(!c||![c valid]||![c tg99Row:mid])return;NSDictionary *peer=TG26Peer(c.dialog);if(!peer)return;uint32_t root=c.root;NSString *slot=[c.slot copy];TG26RPC(@"messages.readDiscussion",@{@"peer":peer,@"msg_id":@(root),@"read_max_id":@(mid)},slot,YES,^(id response,NSString *error){TG93DiscussionController *owner=weak;if(!owner||![owner valid]||owner.root!=root)return;[owner setThreadStatus:error?:([response boolValue]?@"Discussion marked read.":@"Read not confirmed.")];});}]];
    if(writable&&!self.tg99Edit)[menu addAction:[TGContextAction actionWithTitle:@"Reply" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TG93DiscussionController *c=weak;NSDictionary *r=[c tg99Row:mid];if(!r||![c tg99Writable:@"plain"]||c.tg99Edit)return;c.reply=mid;[c tg524SaveDraft];[c setThreadStatus:@""];[c updateControls];[c.input becomeFirstResponder];}]];
    if(![fresh[@"tgNoForward"] boolValue]&&![self.dialog[@"peer"][@"noforwards"] boolValue]&&[fresh[@"text"] length])[menu addAction:[TGContextAction actionWithTitle:@"Copy" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;NSDictionary *r=[weak tg99Row:mid];if([r[@"text"] length])[UIPasteboard generalPasteboard].string=r[@"text"];}]];
    if(writable&&!self.tg99Edit&&[fresh[@"outgoing"] boolValue]&&TG47CanEditText(fresh))[menu addAction:[TGContextAction actionWithTitle:@"Edit" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[weak tg99EditRow:[weak tg99Row:mid]];}]];
    NSDictionary *doc=TGDocumentExportOrigin(fresh[@"document"],fresh,self.dialog);
    if(TGDocumentCanExport(doc)){
        [menu addAction:[TGContextAction actionWithTitle:TGVideoIsVideo(doc)?@"Share video":@"Share file" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGDocumentExport(doc,weak,NO);}]];
        [menu addAction:[TGContextAction actionWithTitle:@"Save to file" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGDocumentExport(doc,weak,YES);}]];
    }
    if(!self.tg99Edit&&[self tg523CanDelete:fresh])[menu addAction:[TGContextAction actionWithTitle:@"Delete..." style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a){(void)a;[weak tg99Delete:[weak tg99Row:mid]];}]];
    if(TGAdvancedLayerSupported()&&[fresh[@"tgReactable"] boolValue]&&self.tg99Allowed.count){
        menu.emojis=[self.tg99Allowed copy];menu.chosenReactions=TGSharedChosenReactions(fresh);
        menu.react=^(NSString *emoji){TG93DiscussionController *c=weak;[c tg99SetReaction:emoji row:[c tg99Row:mid]];};
    }
    if(!menu.actions.count&&!menu.emojis.count)return;
    // Keep the keyboard's current state: the shared layout uses the visible table as its safe rect.
    // No extra menu/window, blur view or media decoder is created.
    CGRect rect=CGRectZero;menu.preview=[cell tgContextSnapshotInView:host rect:&rect];
    menu.anchor=CGRectIsEmpty(rect)?[cell convertRect:cell.bounds toView:host]:rect;
    menu.safe=[self.table convertRect:self.table.bounds toView:host];menu.outgoing=[fresh[@"outgoing"] boolValue];
    self.tg52Menu=menu;self.tg52Source=cell;self.tg52SourceID=mid;self.tg52ScrollEnabled=self.table.scrollEnabled;self.table.scrollEnabled=NO;
    if(menu.preview)[cell tgContextSetBubbleHidden:YES];menu.accessibilityViewIsModal=YES;
    menu.closed=^(TGNativeMessageMenu *closed,void (^action)(void)){
        TG93DiscussionController *c=weak;if(!c||c.tg52Menu!=closed)return;
        if([c.tg52Source tgReplyMessageID]==mid)[c.tg52Source tgContextSetBubbleHidden:NO];
        c.tg52Source=nil;c.tg52SourceID=0;c.table.scrollEnabled=c.tg52ScrollEnabled;c.tg52Menu=nil;
        if(c.tg52Leaving||![c valid]||!c.view.window||c.navigationController.topViewController!=c)return;
        if(action&&!c.presentedViewController&&![c.tg99Deleted containsObject:@(mid)]&&[c tg99Row:mid])action();
        [c resolveReplyPreviews];if(c.tg99Dirty&&!c.presentedViewController)[c refresh];
    };
    [host addSubview:menu];[menu open];
}
- (void)tg52LayoutMenu {
    TGNativeMessageMenu *menu=self.tg52Menu;if(!menu||menu.closing)return;
    UIWindow *host=self.view.window;TGMessageCell *cell=self.tg52Source;
    if(!host||![self valid]||menu.themeRevision!=TGThemeRevision()||[cell tgReplyMessageID]!=self.tg52SourceID){[menu finish:nil animated:NO];return;}
    menu.frame=host.bounds;menu.safe=[self.table convertRect:self.table.bounds toView:host];
    CGRect rect=[cell tgContextRectInView:host];if(!CGRectIsEmpty(rect))menu.anchor=rect;[menu setNeedsLayout];
}

- (void)replyPress:(UILongPressGestureRecognizer *)g {if(g.state!=UIGestureRecognizerStateBegan||TG115TableMoving(self.table)||self.table.decelerating||!self.table.scrollEnabled)return;NSIndexPath *p=[self.table indexPathForRowAtPoint:[g locationInView:self.table]];if(!p||p.row>=self.rows.count)return;TGMessageCell *cell=(TGMessageCell *)[self.table cellForRowAtIndexPath:p];if(![cell isKindOfClass:[TGMessageCell class]])return;CGPoint hit=[g locationInView:cell];if([cell tgTimelineHit:hit]||[cell tg93CommentsHit:hit]||[cell tgBotHit:hit]||[cell tgPollHit:hit]||[cell tg76ReactionHit:hit])return;[self tg99Menu:self.rows[p.row] anchor:cell];}
- (void)tg99Jump:(NSDictionary *)row {uint32_t mid=[row[@"replyID"] unsignedIntValue];if(!mid||mid==self.root||![self valid])return;NSDictionary *r=[self tg99Row:mid];if(!r){[self setThreadStatus:@"Load older comments to locate the reply"];return;}NSUInteger i=[self.rows indexOfObjectIdenticalTo:r];if(i==NSNotFound)return;NSIndexPath *p=[NSIndexPath indexPathForRow:i inSection:0];[self.table scrollToRowAtIndexPath:p atScrollPosition:UITableViewScrollPositionMiddle animated:NO];TGMessageCell *cell=(TGMessageCell *)[self.table cellForRowAtIndexPath:p];[cell tgShowReplyJumpHighlightRemaining:.8];}
- (void)tg99EditRow:(NSDictionary *)row {NSDictionary *fresh=[self tg99Row:[row[@"id"] unsignedIntValue]];if(!fresh||self.tg99Edit||self.sending||self.loading||![self tg99Writable:@"plain"]||![fresh[@"outgoing"] boolValue]||!TG47CanEditText(fresh))return;self.tg99SavedDraft=[self.input.attributedText copy];self.tg99SavedReply=self.reply;self.reply=0;self.tg99Edit=[fresh[@"id"] unsignedIntValue];self.tg99Original=fresh;self.tg532MeasuredText=nil;self.input.attributedText=TG98Draft(fresh[@"tgEditSource"]?:fresh[@"text"],fresh[@"tg97Entities"]);[self setThreadStatus:@""];[self updateControls];[self.input becomeFirstResponder];}
- (void)clearReply {if(self.sending)return;if(self.tg99Edit){self.tg532MeasuredText=nil;self.input.attributedText=self.tg99SavedDraft?:TG98Draft(@"",@[]);self.reply=self.tg99SavedReply;self.tg99SavedDraft=nil;self.tg99Edit=0;self.tg99Original=nil;}else self.reply=0;[self tg524SaveDraft];[self setThreadStatus:@""];[self updateControls];}
- (void)tg524RestoreDraft {
    if(self.tg524DraftKey||!self.root||![self valid])return;
    self.tg524DraftKey=TG524DraftKey(self.slot,self.dialog[@"peerKey"],self.root);
    if(!self.tg524DraftKey)return;
    self.tg532MeasuredText=nil;self.input.attributedText=TG524ReadDraft(self.tg524DraftKey);
    NSDictionary *reply=[[NSUserDefaults standardUserDefaults] dictionaryForKey:[self.tg524DraftKey stringByAppendingString:@".reply"]];
    self.reply=[reply[@"id"] unsignedIntValue];
}
- (void)tg524SaveDraft {
    if(![self valid]||!self.tg524DraftKey||![self.tg524DraftKey isEqual:TG524DraftKey(self.slot,self.dialog[@"peerKey"],self.root)])return;
    uint32_t reply=self.tg99Edit?self.tg99SavedReply:self.reply;
    TG524SaveDraft(self.tg524DraftKey,self.tg99Edit?self.tg99SavedDraft:self.input.attributedText,reply?@{@"id":@(reply)}:nil);
}
- (void)textViewDidChange:(UITextView *)view {if(view==self.input){self.tg532MeasuredText=nil;[self tg524SaveDraft];[self tgSharedRefreshBar];}}
- (BOOL)tg523CanDelete:(NSDictionary *)row {return !self.forumTopic&&self.tg523PolicyKnown&&[self valid]&&![self.dialog[@"peer"][@"banned_rights"][@"view_messages"] boolValue]&&![self.dialog[@"peer"][@"kicked"] boolValue]&&[row[@"id"] unsignedIntValue]&&[row[@"id"] unsignedIntValue]!=self.root&&([row[@"outgoing"] boolValue]||[self.dialog[@"peer"][@"creator"] boolValue]||[self.dialog[@"peer"][@"admin_rights"][@"delete_messages"] boolValue]);}
- (void)tg99Delete:(NSDictionary *)row {uint32_t mid=[row[@"id"] unsignedIntValue];NSDictionary *fresh=[self tg99Row:mid];if(!fresh||self.sending||self.loading||![self valid]||self.presentedViewController||![self tg523CanDelete:fresh])return;__weak TG93DiscussionController *weak=self;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Delete comment?" message:@"This removes the comment for everyone." preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Delete" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){TG93DiscussionController *c=weak;if(!c||![c valid]||c.sending||c.loading||![c tg523CanDelete:[c tg99Row:mid]])return;c.sending=YES;[c updateControls];NSMutableDictionary *target=[c.dialog mutableCopy];target[@"tg93Slot"]=c.slot;TGLifecycleDeleteBatch(target,@[@(mid)],YES,^(NSString *error){TG93DiscussionController *owner=weak;if(!owner||![owner valid])return;owner.sending=NO;[owner updateControls];if(error){[owner setThreadStatus:error];return;}NSDictionary *r=[owner tg99Row:mid];if(r){NSUInteger i=[owner.rows indexOfObjectIdenticalTo:r];[owner.rows removeObjectAtIndex:i];[owner.heights removeObjectForKey:@(mid)];[owner.replyRows removeObjectForKey:@(mid)];[owner.table deleteRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:i inSection:0]] withRowAnimation:UITableViewRowAnimationNone];}if(owner.reply==mid)[owner clearReply];[owner saveSnapshot];[owner refresh];});}]];[self presentViewController:a animated:YES completion:nil];}
- (void)tg99Accept:(NSDictionary *)message target:(NSDictionary *)target entities:(NSArray *)entities {NSMutableDictionary *confirmed=[message mutableCopy];if(entities.count)confirmed[@"tg97Entities"]=entities;if([target[@"tgReplyID"] unsignedIntValue]&&[target[@"tgReplyID"] unsignedIntValue]!=self.root){confirmed[@"replyID"]=target[@"tgReplyID"];confirmed[@"replyName"]=@"Reply";confirmed[@"replyPreview"]=@"Original comment";}NSDictionary *row=[[self preparedRows:@[confirmed]] firstObject];if(row){NSUInteger i=0;while(i<self.rows.count&&[self.rows[i][@"id"] unsignedIntValue]<[row[@"id"] unsignedIntValue])i++;if(i==self.rows.count||![self.rows[i][@"id"] isEqual:row[@"id"]]){self.updatingRows=YES;[self.rows insertObject:row atIndex:i];[self.table insertRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:i inSection:0]] withRowAnimation:UITableViewRowAnimationNone];[self.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0] atScrollPosition:UITableViewScrollPositionBottom animated:NO];self.updatingRows=NO;}}[self saveSnapshot];[self resolveReplyPreviews];[self refresh];}
- (void)sendComment {if(!self.root||self.sending||self.loading||![self valid]||![self tg99Writable:@"plain"])return;NSString *text=[self.input.text copy]?:@"";if(![[text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] length])return;NSArray *entities=TG97Outgoing(self.input.attributedText);if(entities.count>128||[text lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096){[self setThreadStatus:@"Message or formatting too large"];return;}NSMutableDictionary *target=[self.dialog mutableCopy];target[@"tg97Entities"]=entities;target[@"tg93Slot"]=self.slot;__weak TG93DiscussionController *weak=self;if(self.tg99Edit){uint32_t mid=self.tg99Edit;NSDictionary *fresh=[self tg99Row:mid];if(!fresh||!TG47CanEditText(fresh)||![(fresh[@"tgEditSource"]?:fresh[@"text"]) isEqual:(self.tg99Original[@"tgEditSource"]?:self.tg99Original[@"text"])]||![(fresh[@"tg97Entities"]?:@[]) isEqual:(self.tg99Original[@"tg97Entities"]?:@[])]){[self setThreadStatus:@"Comment changed · cancel edit"];return;}if([text isEqual:(fresh[@"tgEditSource"]?:fresh[@"text"])]&&[entities isEqual:(fresh[@"tg97Entities"]?:@[])]){[self clearReply];return;}self.sending=YES;[self updateControls];TGLifecycleChange(target,mid,text,NO,^(NSString *error){TG93DiscussionController *c=weak;if(!c||![c valid])return;c.sending=NO;if(error){[c updateControls];[c setThreadStatus:error];return;}NSDictionary *r=[c tg99Row:mid];if(r){NSDictionary *next=TGSharedEditedRow(r,text,entities);NSUInteger i=[c.rows indexOfObjectIdenticalTo:r];c.rows[i]=next;[c.heights removeObjectForKey:@(mid)];[c.replyRows removeObjectForKey:@(mid)];[c.table reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:i inSection:0]] withRowAnimation:UITableViewRowAnimationNone];}[c clearReply];[c saveSnapshot];[c refresh];});return;}
    if(self.forumTopic){if(self.reply&&![self tg99Row:self.reply]){[self setThreadStatus:@"Reply is not loaded in this topic · clear reply or load older messages"];return;}uint32_t replyID=0,topID=0;if(!TGForumReplyTarget(self.root,self.reply,&replyID,&topID))return;[target removeObjectsForKeys:@[@"tgReplyID",@"tg93Top"]];if(replyID)target[@"tgReplyID"]=@(replyID);if(topID)target[@"tg93Top"]=@(topID);}else{target[@"tgReplyID"]=@(self.reply?:self.root);if(self.reply)target[@"tg93Top"]=@(self.root);}NSDictionary *attempt=@{@"text":text,@"entities":entities,@"reply":target[@"tgReplyID"]?:@0};if(![attempt isEqual:self.tg99Attempt]||!self.tg99Random){uint64_t randomID=0;if(RAND_bytes((unsigned char *)&randomID,sizeof(randomID))!=1||!randomID){[self setThreadStatus:@"Random ID unavailable"];return;}self.tg99Random=randomID;self.tg99Attempt=attempt;}self.sending=YES;[self setThreadStatus:self.forumTopic?@"Sending message…":@"Sending comment…"];[self updateControls];[TGSendService sendText:text toDialog:target randomID:self.tg99Random completion:^(NSDictionary *message,NSString *error){TG93DiscussionController *c=weak;if(!c||![c valid])return;c.sending=NO;[c updateControls];if(error||!message){[c setThreadStatus:error?:@"Delivery unconfirmed — same draft can retry"];return;}c.tg99Random=0;c.tg99Attempt=nil;c.tg532MeasuredText=nil;c.input.attributedText=TG98Draft(@"",@[]);c.reply=0;[c tg524SaveDraft];[c setThreadStatus:@""];[c updateControls];[c tg99Accept:message target:target entities:entities];}];}

@end

static NSRegularExpression *TG90HashtagRegex(void){
    static NSRegularExpression *regex;static dispatch_once_t once;
    dispatch_once(&once,^{regex=[NSRegularExpression regularExpressionWithPattern:@"(?<![\\p{L}\\p{M}\\p{N}_#@/])#[\\p{L}\\p{M}\\p{N}_]+" options:0 error:nil];});return regex;
}

static BOOL TG90IsHashtagQuery(NSString *query){
    if(![query hasPrefix:@"#"]||query.length<2)return NO;
    NSRange full=NSMakeRange(0,query.length);NSTextCheckingResult *match=[TG90HashtagRegex() firstMatchInString:query options:0 range:full];
    return match&&NSEqualRanges(match.range,full);
}
static BOOL TG92RangeInURL(NSString *text,NSRange range){
    static NSRegularExpression *links;static dispatch_once_t once;dispatch_once(&once,^{links=[NSRegularExpression regularExpressionWithPattern:@"(?<![\\p{L}\\p{N}_@])(?:(?:https?://|www\\.|t\\.me/|mailto:)[^\\s<>\"\\u201c\\u201d]+(?<![.,!?;:)\\]}]))" options:NSRegularExpressionCaseInsensitive error:nil];});
    for(NSTextCheckingResult *r in [links matchesInString:text options:0 range:NSMakeRange(0,text.length)])if(NSIntersectionRange(r.range,range).length)return YES;return NO;
}
static BOOL TG90TextContainsTag(NSString *text,NSString *tag){
    if(![text isKindOfClass:[NSString class]]||!text.length)return NO;
    if([text rangeOfString:tag options:NSCaseInsensitiveSearch].location==NSNotFound)return NO;
    for(NSTextCheckingResult *match in [TG90HashtagRegex() matchesInString:text options:0 range:NSMakeRange(0,text.length)]){
        if([[text substringWithRange:match.range] caseInsensitiveCompare:tag]==NSOrderedSame&&!TG92RangeInURL(text,match.range))return YES;
    }
    return NO;
}

@interface TGMentionReply : NSObject
@property(nonatomic,strong) NSDictionary *value;
@end
@implementation TGMentionReply
@end
static bool TGMentionDecode(const uint8_t *bytes,size_t size,void *ctx){
    TGMentionReply *r=(__bridge TGMentionReply *)ctx;TGSchemaDecoder *d=[TGSchemaDecoder new];id value=[d decodeData:[NSData dataWithBytes:bytes length:size] type:@"contacts.ResolvedPeer"];
    if(![value isKindOfClass:[NSDictionary class]])return false;r.value=value;return true;
}
static BOOL TGMentionScope(NSString *slot){return slot.length&&!tg_auth_store_disabled()&&tg_auth_store_matches(slot.UTF8String);}
static NSDictionary *TGMentionDialog(NSDictionary *result){
    NSDictionary *peer=result[@"peer"];NSString *kind=peer[@"_"];BOOL user=[kind isEqual:@"peerUser"],channel=[kind isEqual:@"peerChannel"];
    if(!user&&!channel&&![kind isEqual:@"peerChat"])return nil;
    NSNumber *pid=peer[user?@"user_id":channel?@"channel_id":@"chat_id"];if(!pid.unsignedLongLongValue)return nil;
    for(NSDictionary *p in result[user?@"users":@"chats"]){
        if(![p[@"id"] isEqual:pid]||[p[@"min"] boolValue]||[p[@"deleted"] boolValue])continue;
        if(![p[@"_"] isEqual:user?@"user":channel?@"channel":@"chat"])continue;
        if((user||channel)&&!p[@"access_hash"]&&![p[@"self"] boolValue])continue;
        NSString *name=user?[[NSString stringWithFormat:@"%@ %@",p[@"first_name"]?:@"",p[@"last_name"]?:@""] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]:p[@"title"];
        return @{@"peerKey":[NSString stringWithFormat:@"%@:%@",user?@"user":channel?@"channel":@"chat",pid],@"peer":p,@"name":name.length?name:(p[@"username"]?:@"Profile")};
    }return nil;
}
static void TGMentionResolve(NSString *name,NSString *slot,void (^done)(NSDictionary *,NSString *)){
    dispatch_async(TGNetworkQueue(),^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient c={0};int64_t clock=0;int fd=-1;uint8_t body[256];TLWriter w;tl_writer_init(&w,body,sizeof(body));
        TGMentionReply *reply=[TGMentionReply new];NSDictionary *dialog=nil;NSString *error=nil;
        if(!TGMentionScope(slot)||!TGAdvancedLayerSupported()){error=@"Account or API layer unavailable";goto end;}
        if(!tl_write_u32(&w,0x725afbbcu)||!tl_write_u32(&w,0)||!tl_write_string(&w,name.UTF8String)||tg_auth_store_load(&auth,&clock)!=TG_STORE_OK){error=@"Unable to resolve username";goto end;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&c,fd,&auth,clock)||!TGMentionScope(slot)){error=@"Connection unavailable";goto end;}tg_auth_clear(&auth);
        if(tg_rpc_call(&c,body,w.offset,TGMentionDecode,(__bridge void *)reply))dialog=TGMentionDialog(reply.value);
        if(!dialog)error=@"Username unavailable or could not be resolved";
        if(c.usable&&TGMentionScope(slot))tg_rpc_persist(&c);
    end: TGSharedClear(&c);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(),^{if(done)done(TGMentionScope(slot)?dialog:nil,error);});
    }});
}

static NSString *TG5191PinPreview(NSDictionary *row) {
    if([row[@"document"][@"tgRoundVideo"] boolValue])return @"Video message";
    NSString *text=[row[@"text"] isKindOfClass:[NSString class]]?row[@"text"]:nil;
    return text.length?text:@"Message";
}

// Native, bounded destination browser; uses the existing account-scoped caches.
static NSString *TGForwardSlot(void) { return [NSString stringWithUTF8String:tg_auth_store_slot()] ?: @""; }
// Named fields are decoded from the installed TL schema, not hardcoded constructor IDs.
@interface TGForwardLightCell : UITableViewCell
@property(nonatomic,strong) UIImageView *portrait;
@property(nonatomic,strong) UILabel *initial;
@property(nonatomic,copy) NSString *avatarKey;
@property(nonatomic,strong) UILabel *nameLabel;
@property(nonatomic,strong) UILabel *mark;
- (void)setChosen:(BOOL)chosen;
- (void)setPortraitImage:(UIImage *)image;
@end
@implementation TGForwardLightCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    if((self=[super initWithStyle:style reuseIdentifier:identifier])){
        self.opaque=YES;self.contentView.opaque=YES;self.selectionStyle=UITableViewCellSelectionStyleNone;
        self.portrait=[[UIImageView alloc]initWithFrame:CGRectMake(12,0,36,36)];self.portrait.contentMode=UIViewContentModeScaleAspectFill;self.portrait.layer.cornerRadius=TGThemeSquareAvatar()?8:18;self.portrait.clipsToBounds=YES;
        self.initial=[[UILabel alloc]initWithFrame:CGRectMake(0,0,36,36)];self.initial.textAlignment=NSTextAlignmentCenter;self.initial.font=[UIFont boldSystemFontOfSize:16];self.initial.textColor=TGThemeColor(@"text");self.initial.backgroundColor=TGThemeColor(@"pressed");[self.portrait addSubview:self.initial];
        self.nameLabel=[UILabel new];self.nameLabel.font=[UIFont systemFontOfSize:17*TGThemeInterfaceScale()];self.nameLabel.textColor=TGThemeColor(@"text");self.nameLabel.lineBreakMode=NSLineBreakByTruncatingTail;
        self.mark=[UILabel new];self.mark.font=[UIFont systemFontOfSize:24];self.mark.textAlignment=NSTextAlignmentCenter;self.mark.textColor=TGThemeColor(@"accent");self.mark.accessibilityElementsHidden=YES;
        [self.contentView addSubview:self.portrait];[self.contentView addSubview:self.nameLabel];[self.contentView addSubview:self.mark];
    }return self;
}
- (void)layoutSubviews {[super layoutSubviews];CGFloat h=self.contentView.bounds.size.height,w=self.contentView.bounds.size.width;self.portrait.frame=CGRectMake(12,floor((h-36)/2),36,36);self.nameLabel.frame=CGRectMake(60,0,MAX(0,w-110),h);self.mark.frame=CGRectMake(MAX(0,w-44),0,36,h);}
- (void)setChosen:(BOOL)chosen {self.mark.text=chosen?@"✓":@"○";self.accessibilityTraits=UIAccessibilityTraitButton|(chosen?UIAccessibilityTraitSelected:0);}
- (void)setPortraitImage:(UIImage *)image {if(self.portrait.image!=image)self.portrait.image=image;self.initial.hidden=image!=nil;}
@end
@interface TGForwardDestinationController : UITableViewController <UISearchBarDelegate>
@property(nonatomic,copy) void (^choice)(NSArray *);
@property(nonatomic,copy) void (^onClose)(void);
@property(nonatomic,strong) NSMutableDictionary *selectedTargets;
@property(nonatomic,strong) NSMutableArray *selectedKeys;
@property(nonatomic,strong) UIBarButtonItem *sendItem;
@property(nonatomic,strong) dispatch_queue_t filterQueue;
@property(nonatomic) NSUInteger filterGeneration;
@property(nonatomic,strong) NSArray *deferredRows;
@property(nonatomic) BOOL ready;
@property(nonatomic) BOOL avatarScheduled;
@property(nonatomic) BOOL searchEditing;
@property(nonatomic) BOOL deferredScheduled;
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) NSMutableDictionary *known;
@property(nonatomic,strong) NSArray *rows;
@property(nonatomic,strong) UISearchBar *search;
@property(nonatomic,strong) UIButton *moreButton;
@property(nonatomic,strong) NSMutableSet *pending;
@property(nonatomic) BOOL diskScheduled;
@property(nonatomic,strong) NSMutableSet *diskPending;
@property(nonatomic,strong) NSMutableSet *diskMisses;
@property(nonatomic,copy) NSSet *contentKinds;
@property(nonatomic,strong) NSMutableSet *failed;
@property(nonatomic,strong) NSMutableSet *cursors;
@property(nonatomic,strong) NSDictionary *cursor;
@property(nonatomic) NSInteger folder;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL finished;
@property(nonatomic) BOOL closed;
@end
@implementation TGForwardDestinationController
- (BOOL)valid {return !self.closed && !tg_auth_store_disabled() && [self.slot isEqualToString:TGForwardSlot()];}
- (void)viewDidLoad {
    [super viewDidLoad]; self.title=@"Forward to";self.selectedTargets=[NSMutableDictionary new];self.selectedKeys=[NSMutableArray new];self.filterQueue=dispatch_queue_create("legacy.forward.filter",DISPATCH_QUEUE_SERIAL);dispatch_set_target_queue(self.filterQueue,dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW,0));self.slot=TGForwardSlot();self.known=[NSMutableDictionary new];self.pending=[NSMutableSet new];self.diskPending=[NSMutableSet new];self.diskMisses=[NSMutableSet new];self.failed=[NSMutableSet new];self.cursors=[NSMutableSet new];
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancel)];
    self.sendItem=[[UIBarButtonItem alloc]initWithTitle:@"Send" style:UIBarButtonItemStyleDone target:self action:@selector(sendSelected)];self.navigationItem.rightBarButtonItem=self.sendItem;self.sendItem.enabled=NO;
    self.tableView.rowHeight=MAX(52,TGThemeDensity());self.tableView.estimatedRowHeight=0;self.tableView.opaque=YES;self.tableView.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    self.search=[[UISearchBar alloc]initWithFrame:CGRectMake(0,0,320,44)];self.search.placeholder=@"Search chats";self.search.delegate=self;self.tableView.tableHeaderView=self.search;
    self.moreButton=[UIButton buttonWithType:UIButtonTypeSystem];self.moreButton.frame=CGRectMake(0,0,320,48);[self.moreButton addTarget:self action:@selector(loadNext) forControlEvents:UIControlEventTouchUpInside];self.tableView.tableFooterView=self.moreButton;
    [self tgApplyAppearance];self.rows=@[];
    [self updateFooter:nil];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];if(self.ready||![self valid])return;self.ready=YES;
    __weak TGForwardDestinationController *weakSelf=self;
    TGCacheRead(@"dialogs:main",^(NSArray *main){TGForwardDestinationController *c=weakSelf;if(![c valid])return;
        TGCacheRead(@"dialogs:known",^(NSArray *known){TGForwardDestinationController *v=weakSelf;if(![v valid])return;
            [v merge:main replace:NO refresh:NO];[v merge:known replace:NO refresh:YES];
            if(!v.known.count)[v loadNext];
        });
    });
}
- (void)tgApplyAppearance {TGThemeApplyChrome(self);TGThemeTable(self.tableView);TGThemeSearch(self.search);self.moreButton.tintColor=TGThemeColor(@"accent");self.navigationController.navigationBar.translucent=NO;}
- (void)cancel {self.closed=YES;self.choice=nil;[self.search resignFirstResponder];[self dismissViewControllerAnimated:TGThemeMotion() completion:self.onClose];}
- (void)merge:(NSArray *)rows replace:(BOOL)replace refresh:(BOOL)refresh {
    for(NSDictionary *r in rows){NSString *key=r[@"peerKey"];if(key.length&&r[@"name"]&&r[@"peer"]&&(replace||!self.known[key])){self.known[key]=r;if(self.selectedTargets[key]){if(TGForwardWritable(r,self.contentKinds))self.selectedTargets[key]=r;else{[self.selectedTargets removeObjectForKey:key];[self.selectedKeys removeObject:key];}}}}if(refresh){[self updateSend];[self refreshRows];}
}
- (BOOL)scrollBusy {return self.tableView.tracking||self.tableView.dragging||self.tableView.decelerating;}
- (void)applyRows:(NSArray *)rows {
    if(![self valid])return;
    if([self scrollBusy]){self.deferredRows=rows;[self scheduleDeferredRows];return;}
    self.deferredRows=nil;if(![self.rows isEqualToArray:rows]){self.rows=rows;[UIView performWithoutAnimation:^{[self.tableView reloadData];}];}
    [self requestCachedAvatars];[self scheduleAvatars];
}
- (void)scheduleDeferredRows {
    if(self.deferredScheduled)return;self.deferredScheduled=YES;__weak TGForwardDestinationController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,200*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TGForwardDestinationController *c=weakSelf;if(![c valid])return;c.deferredScheduled=NO;if(c.deferredRows)[c applyRows:c.deferredRows];});
}
- (void)refreshRows {
    NSUInteger generation=++self.filterGeneration;self.deferredRows=nil;
    NSString *q=[self.search.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]?:@"";
    NSArray *snapshot=self.known.allValues;NSSet *kinds=self.contentKinds;__weak TGForwardDestinationController *weakSelf=self;
    dispatch_async(self.filterQueue,^{@autoreleasepool{
        NSMutableArray *found=[NSMutableArray new];for(NSDictionary *r in snapshot){if(!TGForwardWritable(r,kinds))continue;NSString *name=r[@"name"]?:@"";NSString *username=r[@"peer"][@"username"];if(![username isKindOfClass:[NSString class]])username=@"";if(!q.length||[name rangeOfString:q options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound||[username rangeOfString:q options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound)[found addObject:r];}
        [found sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){BOOL sa=[a[@"peer"][@"self"] boolValue],sb=[b[@"peer"][@"self"] boolValue];if(sa!=sb)return sa?NSOrderedAscending:NSOrderedDescending;NSComparisonResult d=[(b[@"date"]?:@0) compare:(a[@"date"]?:@0)];return d==NSOrderedSame?[a[@"peerKey"] compare:b[@"peerKey"]]:d;}];
        dispatch_async(dispatch_get_main_queue(),^{TGForwardDestinationController *c=weakSelf;if([c valid]&&c.filterGeneration==generation)[c applyRows:found];});
    }});
}
- (void)updateFooter:(NSString *)error {NSString *title=self.busy?@"Loading chats…":self.finished?@"All available chats loaded":error?@"Retry loading chats":@"Load more chats";[self.moreButton setTitle:title forState:UIControlStateNormal];self.moreButton.enabled=!self.busy&&!self.finished;}
- (void)loadNext {
    if(![self valid]||!self.ready||self.busy||self.finished)return;self.busy=YES;[self updateFooter:nil];__weak TGForwardDestinationController *weakSelf=self;
    [TGDialogsService fetchPageAfter:self.cursor folder:self.folder completion:^(NSArray *rows,NSDictionary *cursor,BOOL more,NSUInteger total,NSString *error){(void)total;TGForwardDestinationController *c=weakSelf;if(![c valid])return;c.busy=NO;if(error){[c updateFooter:error];return;}[c merge:rows replace:YES refresh:YES];if(more&&cursor&&![c.cursors containsObject:cursor]){[c.cursors addObject:cursor];c.cursor=cursor;}else if(more){[c updateFooter:@"Pagination stalled"];return;}else if(c.folder==0){c.folder=1;c.cursor=nil;[c.cursors removeAllObjects];}else c.finished=YES;[c updateFooter:nil];}];
}
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text {
    (void)bar;(void)text;NSUInteger generation=++self.filterGeneration;self.deferredRows=nil;__weak TGForwardDestinationController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,180*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TGForwardDestinationController *c=weakSelf;if([c valid]&&c.filterGeneration==generation)[c refreshRows];});
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar {[bar resignFirstResponder];}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section {(void)t;(void)section;return self.rows.count;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    TGForwardLightCell *cell=(TGForwardLightCell *)[t dequeueReusableCellWithIdentifier:@"ForwardLight"];
    if(!cell){cell=[[TGForwardLightCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"ForwardLight"];TGThemeCell(cell);cell.selectionStyle=UITableViewCellSelectionStyleNone;cell.contentView.backgroundColor=TGThemeColor(@"surface");}
    NSDictionary *r=self.rows[p.row];NSString *name=r[@"name"]?:@"";cell.nameLabel.text=name;cell.initial.text=name.length?[name substringWithRange:[name rangeOfComposedCharacterSequenceAtIndex:0]]:@"?";cell.avatarKey=[TGChatAvatarService keyForRow:r];[cell setChosen:self.selectedTargets[r[@"peerKey"]]!=nil];cell.accessibilityLabel=name;
    // RAM lookup only: disk-only work is scheduled after cell configuration.
    [cell setPortraitImage:[TGChatAvatarService cachedAvatarForRow:r]];return cell;
}
- (void)tableView:(UITableView *)table willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)path {
    (void)table;(void)cell;(void)path;if(self.diskScheduled)return;self.diskScheduled=YES;
    __weak TGForwardDestinationController *weakSelf=self;
    dispatch_async(dispatch_get_main_queue(),^{TGForwardDestinationController *c=weakSelf;if(![c valid])return;c.diskScheduled=NO;[c requestCachedAvatars];});
}
- (void)requestCachedAvatars {
    if(![self valid]||!self.ready||self.diskPending.count>=4)return;
    for(NSIndexPath *p in self.tableView.indexPathsForVisibleRows){
        if(self.diskPending.count>=4)break;if(p.row>=(NSInteger)self.rows.count)continue;
        NSDictionary *row=self.rows[p.row];NSString *key=[TGChatAvatarService keyForRow:row];
        if(!key||[self.diskPending containsObject:key]||[self.diskMisses containsObject:key]||[self.pending containsObject:key])continue;
        UIImage *hit=[TGChatAvatarService cachedAvatarForRow:row];
        if(hit){TGForwardLightCell *cell=(TGForwardLightCell *)[self.tableView cellForRowAtIndexPath:p];if([cell.avatarKey isEqual:key])[cell setPortraitImage:hit];continue;}
        [self.diskPending addObject:key];__weak TGForwardDestinationController *weakSelf=self;
        [TGChatAvatarService readCachedAvatarForRow:row completion:^(UIImage *image){TGForwardDestinationController *c=weakSelf;if(![c valid])return;[c.diskPending removeObject:key];if(!image)[c.diskMisses addObject:key];else for(TGForwardLightCell *cell in c.tableView.visibleCells)if([cell.avatarKey isEqual:key])[cell setPortraitImage:image];[c requestCachedAvatars];[c scheduleAvatars];}];
    }
}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)s {(void)s;[self finishScroll];}
- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d {(void)s;if(!d)[self finishScroll];}
- (void)finishScroll {if(self.deferredRows)[self applyRows:self.deferredRows];else {[self requestCachedAvatars];[self scheduleAvatars];}}
- (void)scheduleAvatars {
    if(![self valid]||!self.ready||self.avatarScheduled||self.pending.count||[self scrollBusy])return;
    self.avatarScheduled=YES;__weak TGForwardDestinationController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,300*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TGForwardDestinationController *c=weakSelf;if(![c valid])return;c.avatarScheduled=NO;[c requestIdleAvatar];});
}
- (void)requestIdleAvatar {
    if(![self valid]||[self scrollBusy]||self.pending.count)return;
    // Start network requests only while search and scrolling are idle.
    if(self.searchEditing)return;
    for(NSIndexPath *p in self.tableView.indexPathsForVisibleRows){
        if(p.row>=(NSInteger)self.rows.count)continue;NSDictionary *row=self.rows[p.row];TGForwardLightCell *cell=(TGForwardLightCell *)[self.tableView cellForRowAtIndexPath:p];NSString *key=cell.avatarKey;if(!key||[self.failed containsObject:key])continue;
        UIImage *hit=[TGChatAvatarService cachedAvatarForRow:row];if(hit){[cell setPortraitImage:hit];continue;}
        if(![self.diskMisses containsObject:key])continue;[self.pending addObject:key];__weak TGForwardDestinationController *weakSelf=self;
        [TGChatAvatarService fetchAvatarForRow:row completion:^(UIImage *image){TGForwardDestinationController *c=weakSelf;if(![c valid])return;[c.pending removeObject:key];if(!image)[c.failed addObject:key];if(image)for(TGForwardLightCell *visible in c.tableView.visibleCells)if([visible.avatarKey isEqualToString:key])[visible setPortraitImage:image];[c scheduleAvatars];}];break;
    }
}
- (void)searchBarTextDidBeginEditing:(UISearchBar *)searchBar {(void)searchBar;self.searchEditing=YES;}
- (void)searchBarTextDidEndEditing:(UISearchBar *)searchBar {(void)searchBar;self.searchEditing=NO;[self scheduleAvatars];}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    if(![self valid]||p.row>=(NSInteger)self.rows.count)return;
    NSDictionary *target=self.rows[p.row];NSString *key=target[@"peerKey"];if(!key.length)return;target=self.known[key];if(!TGForwardWritable(target,self.contentKinds))return;
    if(self.selectedTargets[key]){[self.selectedTargets removeObjectForKey:key];[self.selectedKeys removeObject:key];}else{self.selectedTargets[key]=target;[self.selectedKeys addObject:key];}
    [(TGForwardLightCell *)[t cellForRowAtIndexPath:p] setChosen:self.selectedTargets[key]!=nil];[t deselectRowAtIndexPath:p animated:NO];
    [self updateSend];
    if(self.deferredRows&&!([self scrollBusy]))[self applyRows:self.deferredRows];
}
- (void)updateSend {
    self.sendItem.enabled=self.selectedKeys.count>0;self.sendItem.title=self.selectedKeys.count?[NSString stringWithFormat:@"Send (%lu)",(unsigned long)self.selectedKeys.count]:@"Send";
}
- (void)sendSelected {
    if(![self valid]||!self.selectedKeys.count)return;
    NSMutableArray *targets=[NSMutableArray new];for(NSString *key in self.selectedKeys){NSDictionary *r=self.selectedTargets[key];if(r&&TGForwardWritable(r,self.contentKinds))[targets addObject:r];}
    if(!targets.count||targets.count!=self.selectedKeys.count){[self refreshRows];return;}
    void (^callback)(NSArray *)=[self.choice copy];self.choice=nil;self.closed=YES;self.sendItem.enabled=NO;[self.search resignFirstResponder];
    [self dismissViewControllerAnimated:TGThemeMotion() completion:^{if(self.onClose)self.onClose();if(callback)callback([targets copy]);}];
}

@end


@interface TGAdvancedChoiceController : UITableViewController
@property(nonatomic,copy) NSArray *choices;
@property(nonatomic,copy) NSString *footerText;
@property(nonatomic,copy) void (^choose)(NSDictionary *);
@property(nonatomic,copy) void (^more)(void);
@property(nonatomic) BOOL hasMore,waiting;
@end
@implementation TGAdvancedChoiceController
- (void)viewDidLoad {[super viewDidLoad];self.tableView.rowHeight=48;self.tableView.estimatedRowHeight=0;self.tableView.opaque=YES;self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancel)];[self tgApplyAppearance];}
- (void)tgApplyAppearance {TGThemeApplyChrome(self);self.navigationController.navigationBar.translucent=NO;TGThemeTable(self.tableView);[self.tableView reloadData];}
- (void)cancel {self.choose=nil;self.more=nil;[self dismissViewControllerAnimated:TGThemeMotion() completion:nil];}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section {(void)t;(void)section;return self.choices.count+(self.hasMore?1:0);}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)section {(void)t;(void)section;return self.footerText;}
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)section {(void)t;(void)section;TGThemeHeader(v);}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"AdvancedChoice"];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"AdvancedChoice"];TGThemeCell(c);c.accessoryType=UITableViewCellAccessoryNone;c.textLabel.numberOfLines=1;c.detailTextLabel.numberOfLines=1;[[c.imageView viewWithTag:690] removeFromSuperview];c.imageView.image=nil;c.accessibilityLabel=nil;
    if(p.row<(NSInteger)self.choices.count){NSDictionary *r=self.choices[p.row];c.textLabel.text=r[@"title"];c.detailTextLabel.text=r[@"detail"];if([r[@"tg69Reaction"] boolValue]&&[r[@"emoji"] length]){static UIImage *space;static dispatch_once_t once;dispatch_once(&once,^{UIGraphicsBeginImageContextWithOptions(CGSizeMake(32,32),NO,0);space=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();});c.imageView.image=space;UIImageView *art=TG69NewReactionPreview(r[@"emoji"]);art.tag=690;[c.imageView addSubview:art];c.textLabel.text=r[@"detail"];c.detailTextLabel.text=nil;c.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",r[@"emoji"],r[@"detail"]?:@""];}if([r[@"chosen"] boolValue])c.accessoryType=UITableViewCellAccessoryCheckmark;}
    else{c.textLabel.text=self.waiting?@"Loading…":@"Load more";c.detailTextLabel.text=nil;c.textLabel.textColor=TGThemeColor(@"accent");}return c;}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {[t deselectRowAtIndexPath:p animated:NO];if(p.row>=(NSInteger)self.choices.count){if(!self.waiting&&self.more)self.more();return;}NSDictionary *r=self.choices[p.row];if([r[@"disabled"] boolValue])return;void (^block)(NSDictionary *)=[self.choose copy];if(!block)return;self.choose=nil;self.more=nil;t.userInteractionEnabled=NO;[self dismissViewControllerAnimated:TGThemeMotion() completion:^{block(r);}];}
@end


// iOS 8-compatible scheduled-message editor. Uses the existing draft and one date picker.
@interface TG89ScheduleEditor : UITableViewController <UITextViewDelegate>
@property(nonatomic,copy) NSAttributedString *initial;
@property(nonatomic,strong) UITextView *message;
@property(nonatomic,strong) UIDatePicker *datePicker;
@property(nonatomic,copy) void (^submit)(NSString *,NSArray *,uint32_t);
@property(nonatomic) BOOL dateOnly;
@property(nonatomic) uint32_t initialDate;
@end
@implementation TG89ScheduleEditor
- (void)viewDidLoad{
    [super viewDidLoad];TGThemeApplyChrome(self);TGThemeTable(self.tableView);
    self.title=self.dateOnly?@"Change scheduled time":@"Schedule message";
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(close)];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:self.dateOnly?@"Save":@"Schedule" style:UIBarButtonItemStyleDone target:self action:@selector(save)];
    self.message=[[UITextView alloc]initWithFrame:CGRectZero];self.message.backgroundColor=TGThemeColor(@"surface");self.message.textColor=TGThemeColor(@"text");self.message.font=[UIFont systemFontOfSize:17];self.message.delegate=self;self.message.keyboardAppearance=TGThemeIsDark()?UIKeyboardAppearanceDark:UIKeyboardAppearanceDefault;
    if(self.initial.length)self.message.attributedText=self.initial;
    self.datePicker=[[UIDatePicker alloc]initWithFrame:CGRectZero];self.datePicker.backgroundColor=[UIColor whiteColor];self.datePicker.datePickerMode=UIDatePickerModeDateAndTime;self.datePicker.minuteInterval=1;self.datePicker.timeZone=[NSTimeZone localTimeZone];self.datePicker.minimumDate=[NSDate dateWithTimeIntervalSinceNow:120];self.datePicker.maximumDate=[NSDate dateWithTimeIntervalSinceNow:365*86400];self.datePicker.date=self.initialDate&&self.initialDate<0x7ffffffdu&&self.initialDate>[[self.datePicker minimumDate] timeIntervalSince1970]?[NSDate dateWithTimeIntervalSince1970:self.initialDate]:[NSDate dateWithTimeIntervalSinceNow:300];
    [self.datePicker addTarget:self action:@selector(validate) forControlEvents:UIControlEventValueChanged];[self validate];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView{(void)tableView;return self.dateOnly?1:2;}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{(void)tableView;(void)section;return 1;}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section{(void)tableView;return !self.dateOnly&&section==0?@"Message":@"Send date and time";}
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)p{(void)tableView;return !self.dateOnly&&p.section==0?104:216;}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)p{(void)tableView;UITableViewCell *c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];TGThemeCell(c);c.selectionStyle=UITableViewCellSelectionStyleNone;UIView *v=(!self.dateOnly&&p.section==0)?(UIView *)self.message:(UIView *)self.datePicker;v.frame=CGRectInset(c.contentView.bounds,8,0);v.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[c.contentView addSubview:v];return c;}
- (void)textViewDidChange:(UITextView *)v{(void)v;[self validate];}
- (void)validate{NSString *t=self.message.text?:@"";self.navigationItem.rightBarButtonItem.enabled=(self.dateOnly||([[t stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] length]&&[t lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=4096))&&TGAMDateValid((uint64_t)[[NSDate date] timeIntervalSince1970],(uint64_t)[self.datePicker.date timeIntervalSince1970]);}
- (void)close{self.submit=nil;[self dismissViewControllerAnimated:TGThemeMotion() completion:nil];}
- (void)save{[self validate];if(!self.navigationItem.rightBarButtonItem.enabled)return;NSString *text=[self.message.text copy]?:@"";NSArray *entities=TG97Outgoing(self.message.attributedText);if(entities.count>128)return;uint32_t date=(uint32_t)[self.datePicker.date timeIntervalSince1970];void (^done)(NSString *,NSArray *,uint32_t)=[self.submit copy];self.submit=nil;[self dismissViewControllerAnimated:TGThemeMotion() completion:^{if(done)done(text,entities,date);}];}
@end

// Themed poll editor: no system alert text fields, no private UIKit appearance APIs.
@interface TGAMPollEditor : UITableViewController <UITextFieldDelegate>
@property(nonatomic,copy) void (^submit)(NSDictionary *);
@property(nonatomic,strong) UITextField *questionField;
@property(nonatomic,strong) NSMutableArray *answerFields;
@property(nonatomic,weak) UITextField *activeField;
@property(nonatomic) BOOL publicVotes,multiple,quiz;
@property(nonatomic) NSUInteger correctIndex;
@end
@implementation TGAMPollEditor
- (UITextField *)newField:(NSString *)placeholder {
    UITextField *f=[[UITextField alloc]initWithFrame:CGRectZero];f.placeholder=placeholder;f.font=[UIFont systemFontOfSize:17];f.borderStyle=UITextBorderStyleNone;f.clearButtonMode=UITextFieldViewModeWhileEditing;f.autocapitalizationType=UITextAutocapitalizationTypeSentences;f.delegate=self;f.returnKeyType=UIReturnKeyDone;TGThemeField(f);return f;
}
- (void)viewDidLoad {
    [super viewDidLoad];self.title=@"New Poll";self.questionField=[self newField:@"Ask a question"];self.answerFields=[NSMutableArray arrayWithObjects:[self newField:@"Option 1"],[self newField:@"Option 2"],nil];
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancel)];self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Create" style:UIBarButtonItemStyleDone target:self action:@selector(create)];
    self.tableView.rowHeight=52;self.tableView.estimatedRowHeight=0;self.tableView.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;self.tableView.alwaysBounceVertical=YES;[self tgApplyAppearance];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardChanged:) name:UIKeyboardWillChangeFrameNotification object:nil];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardChanged:) name:UIKeyboardWillHideNotification object:nil];
}
- (void)dealloc {[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)tgApplyAppearance {TGThemeApplyChrome(self);self.navigationController.navigationBar.translucent=NO;TGThemeTable(self.tableView);TGThemeField(self.questionField);for(UITextField *f in self.answerFields)TGThemeField(f);[self.tableView reloadData];}
- (void)keyboardChanged:(NSNotification *)note {
    if(!self.view.window)return;CGRect frame=[note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];CGRect local=[self.tableView convertRect:frame fromView:nil];CGRect overlap=CGRectIntersection(self.tableView.bounds,local);CGFloat bottom=CGRectIsNull(overlap)?0:CGRectGetHeight(overlap);if([note.name isEqual:UIKeyboardWillHideNotification])bottom=0;
    NSTimeInterval duration=[note.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];UIViewAnimationOptions options=(UIViewAnimationOptions)([note.userInfo[UIKeyboardAnimationCurveUserInfoKey] unsignedIntegerValue]<<16);[UIView animateWithDuration:duration delay:0 options:options animations:^{UIEdgeInsets inset=UIEdgeInsetsMake(0,0,bottom,0);self.tableView.contentInset=inset;self.tableView.scrollIndicatorInsets=inset;if(self.activeField&&bottom>0){CGRect r=[self.activeField convertRect:self.activeField.bounds toView:self.tableView];[self.tableView scrollRectToVisible:CGRectInset(r,0,-12) animated:NO];}} completion:nil];
}
- (void)textFieldDidBeginEditing:(UITextField *)field {self.activeField=field;}
- (void)textFieldDidEndEditing:(UITextField *)field {if(self.activeField==field)self.activeField=nil;}
- (BOOL)textFieldShouldReturn:(UITextField *)field {[field resignFirstResponder];return YES;}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)table {(void)table;return self.quiz?4:3;}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {(void)table;if(section==0)return 1;if(section==1)return self.answerFields.count+(self.answerFields.count<10?1:0)+(self.answerFields.count>2?1:0);if(section==2)return 3;return self.answerFields.count;}
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section {(void)table;return @[@"QUESTION",@"POLL OPTIONS",@"SETTINGS",@"CORRECT ANSWER"][section];}
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {(void)table;if(section==0)return @"Up to 300 UTF-8 bytes.";if(section==1)return @"Add 2–10 unique options (up to 100 UTF-8 bytes each).";if(section==2)return self.quiz?@"Select the correct answer below.":@"Your current chat draft will not change.";return @"Only the selected answer is correct.";}
- (void)tableView:(UITableView *)table willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {(void)table;(void)section;TGThemeHeader(view);}
- (void)tableView:(UITableView *)table willDisplayFooterView:(UIView *)view forSection:(NSInteger)section {(void)table;(void)section;TGThemeHeader(view);}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    (void)table;UITableViewCell *cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];TGThemeCell(cell);NSInteger row=path.row,section=path.section;
    if(section==0||(section==1&&row<(NSInteger)self.answerFields.count)){UITextField *field=section==0?self.questionField:self.answerFields[row];[field removeFromSuperview];field.frame=CGRectInset(cell.contentView.bounds,16,0);field.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[cell.contentView addSubview:field];cell.selectionStyle=UITableViewCellSelectionStyleNone;return cell;}
    if(section==1){BOOL adding=self.answerFields.count<10&&row==(NSInteger)self.answerFields.count;cell.textLabel.text=adding?@"+ Add option":@"Remove last option";cell.textLabel.textColor=TGThemeColor(adding?@"accent":@"danger");return cell;}
    if(section==2){cell.textLabel.text=@[@"Anonymous voting",@"Multiple answers",@"Quiz mode"][row];UISwitch *toggle=[UISwitch new];toggle.tag=row;toggle.onTintColor=TGThemeColor(@"accent");toggle.on=row==0?!self.publicVotes:(row==1?self.multiple:self.quiz);toggle.enabled=!(row==1&&self.quiz);[toggle addTarget:self action:@selector(setting:) forControlEvents:UIControlEventValueChanged];cell.accessoryView=toggle;cell.selectionStyle=UITableViewCellSelectionStyleNone;return cell;}
    UITextField *field=self.answerFields[row];cell.textLabel.text=field.text.length?field.text:[NSString stringWithFormat:@"Option %ld",(long)row+1];cell.accessoryType=(NSUInteger)row==self.correctIndex?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;return cell;
}
- (void)setting:(UISwitch *)sender {
    [self.view endEditing:YES];if(sender.tag==0)self.publicVotes=!sender.on;else if(sender.tag==1){self.multiple=sender.on;if(self.multiple)self.quiz=NO;}else{self.quiz=sender.on;if(self.quiz)self.multiple=NO;}[self.tableView reloadData];
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:NO];if(path.section==1&&path.row>=(NSInteger)self.answerFields.count){[self.view endEditing:YES];if(self.answerFields.count<10&&path.row==(NSInteger)self.answerFields.count){[self.answerFields addObject:[self newField:[NSString stringWithFormat:@"Option %lu",(unsigned long)self.answerFields.count+1]]];}else if(self.answerFields.count>2){[self.answerFields removeLastObject];if(self.correctIndex>=self.answerFields.count)self.correctIndex=0;}[table reloadData];}else if(path.section==3&&path.row<(NSInteger)self.answerFields.count){[self.view endEditing:YES];self.correctIndex=(NSUInteger)path.row;[table reloadData];}
}
- (void)cancel {self.submit=nil;[self.view endEditing:YES];[self dismissViewControllerAnimated:TGThemeMotion() completion:nil];}
- (void)create {
    NSString *(^trim)(NSString *)=^NSString *(NSString *text){return [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]?:@"";};NSString *question=trim(self.questionField.text);NSMutableArray *answers=[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];BOOL valid=TGAMTextValid(question.UTF8String,300)&&self.answerFields.count>=2&&self.answerFields.count<=10;
    for(UITextField *field in self.answerFields){NSString *answer=trim(field.text);if(!TGAMTextValid(answer.UTF8String,100)||[seen containsObject:answer])valid=NO;[seen addObject:answer];[answers addObject:answer];}if(self.quiz&&self.correctIndex>=answers.count)valid=NO;
    if(!valid){[self.view endEditing:YES];UIAlertController *error=[UIAlertController alertControllerWithTitle:@"Check poll" message:@"Enter a question and 2–10 unique, non-empty options within the size limits." preferredStyle:UIAlertControllerStyleAlert];[error addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:error animated:TGThemeMotion() completion:nil];return;}
    uint32_t flags=(self.publicVotes?2u:0u)|(self.multiple?4u:0u)|(self.quiz?8u:0u);NSInteger correct=self.quiz?(NSInteger)self.correctIndex:-1;NSDictionary *parameters=@{@"question":question,@"answers":[answers copy],@"flags":@(flags),@"correct":@(correct)};void (^submit)(NSDictionary *)=[self.submit copy];if(!submit)return;self.submit=nil;self.navigationItem.rightBarButtonItem.enabled=NO;[self.view endEditing:YES];[self dismissViewControllerAnimated:TGThemeMotion() completion:^{submit(parameters);}];
}
@end

// Native message menu; no blur, no live background capture or private APIs.
@implementation TGContextAction
+ (instancetype)actionWithTitle:(NSString *)title style:(UIAlertActionStyle)style handler:(void (^)(UIAlertAction *))handler {
    TGContextAction *a=[self new];a.title=title;a.style=style;a.handler=handler;return a;
}
@end

// Cached 20pt template artwork: no emoji or font-dependent controls.
static UIImage *TGMediaBarSymbol(NSInteger kind) {
    static NSMutableDictionary *images;
    static dispatch_once_t once;
    dispatch_once(&once, ^{images=[NSMutableDictionary new];});
    NSNumber *key=@(kind); UIImage *image=images[key]; if(image)return image;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(20,20),NO,0);
    CGContextRef c=UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(c,[UIColor blackColor].CGColor);
    CGContextSetFillColorWithColor(c,[UIColor blackColor].CGColor);
    CGContextSetLineWidth(c,1.8); CGContextSetLineCap(c,kCGLineCapRound);
    if(kind==0){CGContextMoveToPoint(c,5,3);CGContextAddLineToPoint(c,17,10);CGContextAddLineToPoint(c,5,17);CGContextClosePath(c);CGContextFillPath(c);}
    else if(kind==1){CGContextFillRect(c,CGRectMake(5,3,3.5,14));CGContextFillRect(c,CGRectMake(11.5,3,3.5,14));}
    else if(kind==2){CGContextStrokeEllipseInRect(c,CGRectMake(4,4,12,12));CGContextFillEllipseInRect(c,CGRectMake(8,8,4,4));CGContextMoveToPoint(c,10,1.5);CGContextAddLineToPoint(c,10,4);CGContextMoveToPoint(c,10,16);CGContextAddLineToPoint(c,10,18.5);CGContextMoveToPoint(c,1.5,10);CGContextAddLineToPoint(c,4,10);CGContextMoveToPoint(c,16,10);CGContextAddLineToPoint(c,18.5,10);CGContextStrokePath(c);}
    else {CGContextMoveToPoint(c,4,4);CGContextAddLineToPoint(c,16,16);CGContextMoveToPoint(c,16,4);CGContextAddLineToPoint(c,4,16);CGContextStrokePath(c);}
    image=[UIGraphicsGetImageFromCurrentImageContext() imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    UIGraphicsEndImageContext(); if(image)images[key]=image;return image;
}

static UIImage *TGContextIcon(NSString *title) {
    NSString *key=title.lowercaseString;
    BOOL white=[key hasPrefix:@"white:"];NSString *cacheKey=key;if(white)key=[key substringFromIndex:6];
    static NSCache *cache;static dispatch_once_t once;dispatch_once(&once,^{cache=[NSCache new];cache.countLimit=32;});
    UIImage *image=[cache objectForKey:cacheKey];if(image)return image;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(22,22),NO,0);
    CGContextRef c=UIGraphicsGetCurrentContext();
    if(c){CGContextSetStrokeColorWithColor(c,(white?[UIColor whiteColor]:[UIColor blackColor]).CGColor);CGContextSetLineWidth(c,1.8);CGContextSetLineCap(c,kCGLineCapRound);CGContextSetLineJoin(c,kCGLineJoinRound);
#define M(x,y) CGContextMoveToPoint(c,x,y)
#define L(x,y) CGContextAddLineToPoint(c,x,y)
#define R(x,y,w,h) CGContextAddRect(c,CGRectMake(x,y,w,h))
        if([key hasPrefix:@"reply"]||[key hasPrefix:@"forward"]){BOOL f=[key hasPrefix:@"forward"];if(f){CGContextTranslateCTM(c,22,0);CGContextScaleCTM(c,-1,1);}M(9,4);L(3,10);L(9,16);M(3,10);L(13,10);CGContextAddQuadCurveToPoint(c,19,10,19,18);}
        else if([key isEqual:@"header search"]){CGContextAddEllipseInRect(c,CGRectMake(3,3,12,12));M(14,14);L(19,19);}
        else if([key isEqual:@"reaction more"]||[key isEqual:@"more…"]){for(int i=5;i<=17;i+=6)CGContextAddEllipseInRect(c,CGRectMake(i-1,10,2,2));}
        else if([key isEqual:@"search older"]){M(4,14);L(11,7);L(18,14);}
        else if([key isEqual:@"search newer"]){M(4,8);L(11,15);L(18,8);}
        else if([key isEqual:@"composer keyboard"]){M(2,5);L(20,5);L(20,17);L(2,17);L(2,5);for(int i=5;i<=17;i+=4){M(i,8);L(i+1,8);M(i,11);L(i+1,11);}M(6,14);L(16,14);}
        else if([key isEqual:@"composer sticker"]){M(4,3);L(18,3);L(18,12);L(11,19);L(4,19);L(4,3);M(11,19);L(11,12);L(18,12);M(7,7);L(8,7);M(13,7);L(14,7);M(7,10);CGContextAddQuadCurveToPoint(c,9,13,11,10);}
        else if([key isEqual:@"composer attach"]){CGContextSetLineWidth(c,1.65);CGContextTranslateCTM(c,11,11);CGContextRotateCTM(c,M_PI/4);M(5,-8);L(5,5);CGContextAddArc(c,0,5,5,0,M_PI,0);L(-5,-6);CGContextAddArc(c,-1,-6,4,M_PI,2*M_PI,0);L(3,5);CGContextAddArc(c,0,5,3,0,M_PI,0);L(-3,-4);}
        else if([key isEqual:@"voice mic"]){M(8,11);L(8,5);CGContextAddArc(c,11,5,3,M_PI,0,0);L(14,11);CGContextAddArc(c,11,11,3,0,M_PI,0);M(5,10);CGContextAddArc(c,11,10,6,M_PI,0,1);M(11,16);L(11,20);M(7,20);L(15,20);}
        else if([key isEqual:@"voice stop"]){CGContextAddRect(c,CGRectMake(6,6,10,10));}
        else if([key isEqual:@"composer send"]){M(11,19);L(11,3);M(4,10);L(11,3);L(18,10);}
        else if([key isEqual:@"composer check"]){M(4,11);L(9,16);L(18,6);}
        else if([key isEqual:@"composer close"]){M(5,5);L(17,17);M(17,5);L(5,17);}
        else if([key isEqual:@"attach gallery"]){R(2,3,18,16);CGContextAddEllipseInRect(c,CGRectMake(5,6,4,4));M(3,17);L(10,11);L(14,15);L(17,12);L(20,16);}
        else if([key isEqual:@"attach camera"]){M(2,6);L(7,6);L(9,3);L(14,3);L(16,6);L(20,6);L(20,19);L(2,19);L(2,6);CGContextAddEllipseInRect(c,CGRectMake(7,8,8,8));}
        else if([key isEqual:@"switch camera"]){M(3,10);CGContextAddQuadCurveToPoint(c,5,3,11,3);CGContextAddQuadCurveToPoint(c,17,3,19,8);M(15,8);L(19,8);L(19,4);M(19,12);CGContextAddQuadCurveToPoint(c,17,19,11,19);CGContextAddQuadCurveToPoint(c,5,19,3,14);M(7,14);L(3,14);L(3,18);CGContextAddEllipseInRect(c,CGRectMake(8,8,6,6));}
        else if([key isEqual:@"attach video"]){R(2,5,13,12);M(15,9);L(20,6);L(20,16);L(15,13);}
        else if([key isEqual:@"folder"]){M(2,5);L(9,5);L(11,8);L(20,8);L(20,19);L(2,19);L(2,5);}
        else if([key isEqual:@"document"]){M(5,2);L(13,2);L(18,7);L(18,20);L(5,20);L(5,2);M(13,2);L(13,7);L(18,7);M(8,11);L(15,11);M(8,15);L(15,15);}
        else if([key hasPrefix:@"copy"]){R(7,7,11,12);M(14,4);L(4,4);L(4,15);}
        else if([key hasPrefix:@"edit"]){M(4,14);L(15,3);L(19,7);L(8,18);L(3,19);L(4,14);M(13,5);L(17,9);}
        else if([key containsString:@"pin"]){M(7,3);L(15,3);L(14,9);L(18,13);L(4,13);L(8,9);L(7,3);M(11,13);L(11,20);if([key hasPrefix:@"unpin"]){M(3,3);L(19,19);}}
        else if([key hasPrefix:@"select"]){CGContextAddEllipseInRect(c,CGRectMake(2,2,18,18));M(6,11);L(10,15);L(16,7);}
        else if([key isEqual:@"delete cache"]){R(3,4,16,14);M(3,12);L(19,12);M(6,15);L(8,15);M(12,15);L(15,15);}
        else if([key hasPrefix:@"delete"]){M(3,6);L(19,6);M(8,6);L(8,3);L(14,3);L(14,6);M(5,6);L(6,19);L(16,19);L(17,6);M(9,9);L(9,16);M(13,9);L(13,16);}
        else if([key hasPrefix:@"cancel"]){CGContextAddEllipseInRect(c,CGRectMake(2,2,18,18));M(7,7);L(15,15);M(15,7);L(7,15);}
        else if([key hasPrefix:@"share"]){M(7,8);L(4,8);L(4,20);L(18,20);L(18,8);L(15,8);M(11,13);L(11,2);M(7,6);L(11,2);L(15,6);}
        else if([key hasPrefix:@"save to file"]){M(2,5);L(9,5);L(11,8);L(20,8);L(20,20);L(2,20);L(2,5);M(11,10);L(11,17);M(8,14);L(11,17);L(14,14);}
        else if([key hasPrefix:@"download"]){M(11,2);L(11,14);M(6,9);L(11,14);L(16,9);M(3,15);L(3,19);L(19,19);L(19,15);}
        else {CGContextAddEllipseInRect(c,CGRectMake(2,2,18,18));M(6,9);L(7,9);M(15,9);L(16,9);M(6,13);CGContextAddQuadCurveToPoint(c,11,19,16,13);}
        CGContextStrokePath(c);
#undef M
#undef L
#undef R
    }
    image=[UIGraphicsGetImageFromCurrentImageContext() imageWithRenderingMode:white?UIImageRenderingModeAlwaysOriginal:UIImageRenderingModeAlwaysTemplate];UIGraphicsEndImageContext();if(image)[cache setObject:image forKey:cacheKey];return image;
}

// Draw the circle and opaque glyph into ONE cached, non-template bitmap.
// A custom UIButton owns the image; no competing background sublayers or tint.
static void TGComposerStyledCircle(UIButton *button, UIColor *accent, CGFloat diameter, NSString *symbol, BOOL secondary) {
    if(!button||!accent||!symbol)return;
    static NSCache *cache;static dispatch_once_t once;dispatch_once(&once,^{cache=[NSCache new];cache.countLimit=32;});
    CGFloat scale=[UIScreen mainScreen].scale;
    NSArray *key=@[accent,@(diameter),symbol,@(scale),@(secondary),@(TGThemeIsDark())];
    UIImage *image=[cache objectForKey:key];
    if(!image){
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(44,44),NO,scale);
        CGContextRef c=UIGraphicsGetCurrentContext();
        if(c){
            CGContextSetFillColorWithColor(c,(secondary?[accent colorWithAlphaComponent:TGThemeIsDark()?.20:.10]:accent).CGColor);
            CGFloat inset=(44-diameter)*.5;
            CGContextFillEllipseInRect(c,CGRectMake(inset,inset,diameter,diameter));
            UIImage *glyph=TGContextIcon([@"white:" stringByAppendingString:symbol]);
            if(secondary&&glyph){
                // Tint in an isolated transparent context: source-in must never touch the circle.
                UIGraphicsBeginImageContextWithOptions(CGSizeMake(22,22),NO,scale);
                [glyph drawInRect:CGRectMake(0,0,22,22)];
                [accent setFill];
                UIRectFillUsingBlendMode(CGRectMake(0,0,22,22),kCGBlendModeSourceIn);
                glyph=UIGraphicsGetImageFromCurrentImageContext();
                UIGraphicsEndImageContext();
            }
            [glyph drawInRect:CGRectMake(11,11,22,22)];
        }
        image=[UIGraphicsGetImageFromCurrentImageContext() imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
        UIGraphicsEndImageContext();if(image)[cache setObject:image forKey:key];
    }
    if(image&&[button imageForState:UIControlStateNormal]!=image){
        [button setImage:image forState:UIControlStateNormal];
        [button setImage:image forState:UIControlStateHighlighted];
        [button setImage:image forState:UIControlStateDisabled];
    }
}

static void TGComposerCircle(UIButton *button, UIColor *accent, CGFloat diameter, NSString *symbol) {
    TGComposerStyledCircle(button,accent,diameter,symbol,NO);
}
static UIColor *TGComposerDestructiveColor(void) {
    return TGThemeIsDark()?[UIColor colorWithRed:1 green:.40 blue:.40 alpha:1]:[UIColor colorWithRed:.86 green:.27 blue:.27 alpha:1];
}

@implementation TGSharedChatBar
- (instancetype)initWithOwner:(UIViewController<UITextViewDelegate> *)owner send:(SEL)send attach:(SEL)attach sticker:(SEL)sticker jump:(SEL)jump cancel:(SEL)cancel {
    if(!(self=[super init]))return nil;
    self.composer = [[UIView alloc] init];

    self.composer.backgroundColor =
        [UIColor colorWithWhite:.97 alpha:1];

    self.input = [[TG97Composer alloc] init];

    self.input.delegate = owner;

    self.input.font =
        [UIFont systemFontOfSize:16];

    self.input.backgroundColor =
        [UIColor whiteColor];

    self.input.textContainerInset =
        UIEdgeInsetsMake(9, 8, 9, 8);

    self.input.layer.cornerRadius=19;
    self.input.clipsToBounds=YES;
    self.input.scrollEnabled=NO;
    self.input.accessibilityLabel =
        @"Message";

    self.placeholder =
        [[UILabel alloc] init];

    self.placeholder.text =
        @"Message...";

    self.placeholder.font =
        [UIFont systemFontOfSize:16];

    self.placeholder.textColor =
        [UIColor lightGrayColor];

    self.placeholder.userInteractionEnabled = NO;

    self.sendButton =
        [UIButton buttonWithType:UIButtonTypeCustom];

    self.sendButton.titleLabel.font =
        [UIFont boldSystemFontOfSize:16];

    self.sendButton.accessibilityLabel=@"Send message";
    TGComposerCircle(self.sendButton,TGThemeColor(@"accent"),32,@"composer send");
    self.sendButton.tintColor=[UIColor whiteColor];
    self.sendButton.hidden=YES;

    [self.sendButton
        addTarget:owner
        action:send
        forControlEvents:UIControlEventTouchUpInside];

    self.tgReplyPanel=[UIView new];self.tgReplyPanel.hidden=YES;self.tgReplyPanel.opaque=YES;
    self.tgReplyLine=[UIView new];self.tgReplyLine.layer.cornerRadius=1.5;
    self.tgReplyTitleLabel=[UILabel new];self.tgReplyTitleLabel.font=[UIFont boldSystemFontOfSize:14];self.tgReplyTitleLabel.lineBreakMode=NSLineBreakByTruncatingTail;
    self.tgReplyBodyLabel=[UILabel new];self.tgReplyBodyLabel.font=[UIFont systemFontOfSize:14];self.tgReplyBodyLabel.lineBreakMode=NSLineBreakByTruncatingTail;
    for(UIView *v in @[self.tgReplyLine,self.tgReplyTitleLabel,self.tgReplyBodyLabel]){v.userInteractionEnabled=NO;[self.tgReplyPanel addSubview:v];}
    self.tgReplyJump=[UIButton buttonWithType:UIButtonTypeCustom];self.tgReplyJump.accessibilityLabel=@"Go to original message";[self.tgReplyJump addTarget:owner action:jump forControlEvents:UIControlEventTouchUpInside];[self.tgReplyPanel addSubview:self.tgReplyJump];
    self.tgReplyClose=[UIButton buttonWithType:UIButtonTypeSystem];self.tgReplyClose.titleLabel.font=[UIFont systemFontOfSize:26];[self.tgReplyClose setImage:TGContextIcon(@"composer close") forState:UIControlStateNormal];self.tgReplyClose.accessibilityLabel=@"Cancel reply";[self.tgReplyClose addTarget:owner action:cancel forControlEvents:UIControlEventTouchUpInside];[self.tgReplyPanel addSubview:self.tgReplyClose];
    [self.composer addSubview:self.tgReplyPanel];[self applyReplyTheme];
    self.tgAttachButton=[UIButton buttonWithType:UIButtonTypeCustom];TGComposerStyledCircle(self.tgAttachButton,TGThemeColor(@"accent"),32,@"composer attach",YES);self.tgAttachButton.accessibilityLabel=@"Attach media";[self.tgAttachButton addTarget:owner action:attach forControlEvents:UIControlEventTouchUpInside];[self.composer addSubview:self.tgAttachButton];
    self.tgStickerButton=[UIButton buttonWithType:UIButtonTypeCustom];TGComposerStyledCircle(self.tgStickerButton,TGThemeColor(@"accent"),32,@"composer sticker",YES);self.tgStickerButton.accessibilityLabel=@"Stickers";if(sticker)[self.tgStickerButton addTarget:owner action:sticker forControlEvents:UIControlEventTouchUpInside];else self.tgStickerButton.hidden=YES;[self.composer addSubview:self.tgStickerButton];
    [self.composer addSubview:self.input];
    [self.input addSubview:self.placeholder];
    [self.composer addSubview:self.sendButton];

    return self;
}
- (void)applyThemeEditing:(BOOL)editing {
    self.composer.backgroundColor=TGThemeColor(@"surface");self.input.backgroundColor=TGThemeColor(@"pressed");self.input.tintColor=TGThemeColor(@"accent");
    TGComposerCircle(self.sendButton,TGThemeColor(@"accent"),32,editing?@"composer check":@"composer send");
    TGComposerStyledCircle(self.tgAttachButton,TGThemeColor(@"accent"),32,@"composer attach",YES);TGComposerStyledCircle(self.tgStickerButton,TGThemeColor(@"accent"),32,@"composer sticker",YES);
    self.input.textColor=TGThemeColor(@"text");self.placeholder.textColor=TGThemeColor(@"secondary");[self applyReplyTheme];
}
- (void)applyReplyTheme {
    self.tgReplyPanel.backgroundColor=TGThemeColor(@"surface");self.tgReplyLine.backgroundColor=TGThemeColor(@"accent");
    self.tgReplyTitleLabel.textColor=TGThemeColor(@"accent");self.tgReplyBodyLabel.textColor=TGThemeColor(@"text");self.tgReplyClose.tintColor=TGThemeColor(@"secondary");
}
- (void)previewEditing:(BOOL)editing replying:(BOOL)replying author:(NSString *)author body:(NSString *)body {
    self.tgReplyTitleLabel.text=editing?@"Editing message":(replying?[@"Reply to " stringByAppendingString:author?:@"Message"]:nil);
    self.tgReplyBodyLabel.text=body;
    self.tgReplyClose.accessibilityLabel=editing?@"Cancel edit":@"Cancel reply";
    self.tgReplyJump.accessibilityLabel=editing?@"Go to edited message":@"Go to original message";
    TGComposerCircle(self.sendButton,TGThemeColor(@"accent"),32,editing?@"composer check":@"composer send");
    self.sendButton.accessibilityLabel=editing?@"Save edit":@"Send message";
}
- (void)setSendVisible:(BOOL)visible previously:(BOOL)previously onScreen:(BOOL)onScreen {
    if(visible!=previously){
        self.sendButton.hidden=!visible;
        [self.sendButton.layer removeAllAnimations];
        self.sendButton.alpha=visible?1:0;
        if(visible&&TGThemeMotion()&&onScreen){self.sendButton.transform=CGAffineTransformMakeScale(.82,.82);[UIView animateWithDuration:.15 animations:^{self.sendButton.transform=CGAffineTransformIdentity;}];}
        else self.sendButton.transform=CGAffineTransformIdentity;
    }
}
- (void)layoutWidth:(CGFloat)width height:(CGFloat)composerHeight inputWidth:(CGFloat)inputWidth inputHeight:(CGFloat)inputHeight replyHeight:(CGFloat)replyHeight tagsHeight:(CGFloat)tagsHeight {
    if(replyHeight){
        CGFloat panelWidth=MAX(0,width-16);
        TGKeyboardSetFrame(self.tgReplyPanel,CGRectMake(8,2,panelWidth,48));
        TGKeyboardSetFrame(self.tgReplyLine,CGRectMake(2,5,3,38));
        TGKeyboardSetFrame(self.tgReplyTitleLabel,CGRectMake(12,4,MAX(0,panelWidth-62),19));
        TGKeyboardSetFrame(self.tgReplyBodyLabel,CGRectMake(12,24,MAX(0,panelWidth-62),19));
        TGKeyboardSetFrame(self.tgReplyJump,CGRectMake(0,0,MAX(0,panelWidth-44),48));
        TGKeyboardSetFrame(self.tgReplyClose,CGRectMake(MAX(0,panelWidth-44),2,44,44));
    }
    TGKeyboardSetFrame(self.input,CGRectMake(
            52, 6+replyHeight+tagsHeight, inputWidth, inputHeight
        ));

    TGKeyboardSetFrame(self.placeholder,CGRectMake(
            13, 9, inputWidth - 24, 20
        ));

    TGKeyboardSetFrame(self.tgAttachButton,CGRectMake(4,composerHeight-48,44,44));
    TGKeyboardSetFrame(self.tgStickerButton,CGRectMake(width-94,composerHeight-48,44,44));
    TGKeyboardSetFrame(self.sendButton,CGRectMake(
            width - 50,
            composerHeight - 48,
            44, 44
        ));

}
@end

static BOOL TGConversationIsSaved(NSDictionary *dialog) {
    return [dialog[@"peer"][ @"self"] boolValue] && [dialog[@"peerKey"] hasPrefix:@"user:"];
}


@interface TGContextScroll : UIScrollView
@end
@implementation TGContextScroll
- (BOOL)touchesShouldCancelInContentView:(UIView *)view {return YES;}
@end

// A single live player layer follows the preview bounds during menu animations.
@interface TGRoundMenuPreview : UIView
@end
@implementation TGRoundMenuPreview
- (void)layoutSubviews {
    [super layoutSubviews];
    self.layer.cornerRadius=MIN(CGRectGetWidth(self.bounds),CGRectGetHeight(self.bounds))/2;
    [CATransaction begin];[CATransaction setDisableActions:YES];
    for(CALayer *layer in self.layer.sublayers)if([layer isKindOfClass:[AVPlayerLayer class]])layer.frame=self.bounds;
    [CATransaction commit];
}
@end
@implementation TGNativeMessageMenu
- (instancetype)initWithFrame:(CGRect)frame {if((self=[super initWithFrame:frame])){self.actions=[NSMutableArray array];self.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;}return self;}
- (void)addAction:(TGContextAction *)action {if(action&&action.style!=UIAlertActionStyleCancel)[self.actions addObject:action];}
- (void)layoutSubviews {
    [super layoutSubviews];if(!self.panel)return;
    CGRect safe=CGRectIntersection(self.bounds,self.safe);if(CGRectIsNull(safe)||CGRectGetWidth(safe)<90||CGRectGetHeight(safe)<90)safe=self.bounds;
    safe=CGRectInset(safe,10,8);CGFloat w=MAX(1,CGRectGetWidth(safe)),h=MAX(1,CGRectGetHeight(safe));
    CGFloat mw=MIN(270,w),gap=8;
    NSUInteger columns=MAX(2,MIN(8,(NSUInteger)floor(w/44.0)));
    BOOL overflow=self.emojis.count>MIN(7,columns);
    self.quickCount=overflow?MIN(7,columns-1):MIN(columns,self.emojis.count);
    CGFloat rw=MIN(w,44.0*(overflow?columns:self.quickCount));
    NSUInteger remaining=self.emojis.count-self.quickCount;
    CGFloat extra=self.reactionsExpanded&&overflow?MIN(220.0,44.0*ceil((double)remaining/columns)):0;
    CGFloat rh=self.emojis.count?44+extra:0;
    if(h<140)rh=0;
    CGFloat full=44*self.actions.count;
    CGFloat requestedW=CGRectGetWidth(self.anchor),requestedH=CGRectGetHeight(self.anchor);
    if(self.roundPreview){requestedW=MAX(1,CGRectGetWidth(self.anchor)*1.7);requestedH=requestedW;}
    // Reserve a useful preview; scroll menu actions instead of squeezing the circle.
    CGFloat menuReserve=MIN(full,MIN(132,MAX(44,h*.24)));
    CGFloat previewBudget=self.preview?MIN(MIN(requestedH,w),MAX(0,h-rh-menuReserve-2*gap)):0;
    if(self.roundPreview&&self.preview){CGFloat minPreview=MIN(160.0,MAX(0,h-44-menuReserve-2*gap));if(extra>0&&previewBudget<minPreview){extra=MAX(0,extra-(minPreview-previewBudget));rh=44+extra;previewBudget=MIN(MIN(requestedH,w),MAX(0,h-rh-menuReserve-2*gap));}}
    CGFloat reserve=self.roundPreview?previewBudget:(self.preview?MIN(CGRectGetHeight(self.anchor),MIN(70,h*.15)):0);
    if(!self.roundPreview&&full+rh+2*gap<=h)reserve=0;
    CGFloat ph=MIN(full,MAX(44,h-rh-2*gap-reserve));ph=MIN(ph,MAX(1,h-rh-2*gap));
    CGFloat maxPreview=self.preview?MAX(0,h-ph-rh-2*gap):0;
    CGFloat scale=MIN(1,MIN(w/MAX(1,requestedW),maxPreview/MAX(1,requestedH)));
    CGFloat pw=requestedW*scale,pv=requestedH*scale;
    if(!self.preview||pw<=0||pv<22){pv=0;self.preview.hidden=YES;}else self.preview.hidden=NO;
    CGFloat total=ph+(pv?pv+gap:0)+(rh?rh+gap:0);
    CGFloat top=CGRectGetMinY(safe),bottom=CGRectGetMaxY(safe);
    BOOL below=self.roundPreview||bottom-CGRectGetMaxY(self.anchor)>=ph+gap||CGRectGetMinY(self.anchor)-top<bottom-CGRectGetMaxY(self.anchor);
    CGFloat desired=below?CGRectGetMinY(self.anchor)-(rh?rh+gap:0):CGRectGetMaxY(self.anchor)-total;
    CGFloat y=MAX(top,MIN(bottom-total,desired));
    CGFloat edge=self.outgoing?CGRectGetMaxX(self.anchor):CGRectGetMinX(self.anchor);
    CGFloat (^xFor)(CGFloat)=^CGFloat(CGFloat width){return MAX(CGRectGetMinX(safe),MIN(CGRectGetMaxX(safe)-width,self.outgoing?edge-width:edge));};
    if(below){if(rh){self.reactionPanel.frame=CGRectMake(xFor(rw),y,rw,rh);y+=rh+gap;}if(pv){self.preview.frame=CGRectMake(xFor(pw),y,pw,pv);y+=pv+gap;}self.panel.frame=CGRectMake(xFor(mw),y,mw,ph);}
    else {self.panel.frame=CGRectMake(xFor(mw),y,mw,ph);y+=ph+gap;if(rh){self.reactionPanel.frame=CGRectMake(xFor(rw),y,rw,rh);y+=rh+gap;}if(pv)self.preview.frame=CGRectMake(xFor(pw),y,pw,pv);}
    self.reactionPanel.hidden=!rh;self.list.frame=self.panel.bounds;self.list.contentSize=CGSizeMake(mw,full);self.list.showsVerticalScrollIndicator=full>ph;self.list.scrollEnabled=full>ph;
    CGFloat ew=rw/MAX(1,overflow?columns:self.quickCount);
    self.reactionGrid.frame=CGRectMake(0,44,rw,MAX(0,rh-44));self.reactionGrid.contentSize=CGSizeMake(rw,44*ceil((double)remaining/columns));self.reactionGrid.hidden=!self.reactionsExpanded||!overflow;
    self.reactionMore.hidden=!overflow;self.reactionMore.frame=CGRectMake(self.quickCount*ew,0,ew,44);
    for(NSUInteger i=0;i<self.reactionButtons.count;i++){UIButton *b=self.reactionButtons[i];if(i<self.quickCount){if(b.superview!=self.reactionPanel)[self.reactionPanel addSubview:b];b.frame=CGRectMake(i*ew,0,ew,44);}else{if(b.superview!=self.reactionGrid)[self.reactionGrid addSubview:b];NSUInteger j=i-self.quickCount;b.frame=CGRectMake((j%columns)*ew,(j/columns)*44,ew,44);}CGFloat side=MIN(32,MAX(1,ew-6));[b viewWithTag:690].frame=CGRectMake((CGRectGetWidth(b.bounds)-side)/2,(44-side)/2,side,side);}
    [self.reactionPanel bringSubviewToFront:self.reactionMore];
    if(self.roundPreview&&self.displacementReady&&self.displace){CGRect reserved=self.panel.frame;if(rh)reserved=CGRectUnion(reserved,self.reactionPanel.frame);if(pv)reserved=CGRectUnion(reserved,self.preview.frame);self.displace(reserved);}
    for(UIView *v in self.list.subviews)if([v isKindOfClass:[UIButton class]]){UIButton *b=(UIButton *)v;NSUInteger i=(NSUInteger)b.tag-1;b.frame=CGRectMake(0,44*i,mw,44);[b viewWithTag:901].frame=CGRectMake(16,0,MAX(0,mw-58),44);[b viewWithTag:902].frame=CGRectMake(mw-38,11,22,22);[b viewWithTag:903].frame=CGRectMake(16,43.5,MAX(0,mw-16),.5);}

}
- (void)open {
    self.themeRevision=TGThemeRevision();self.shade=[UIButton buttonWithType:UIButtonTypeCustom];self.shade.frame=self.bounds;self.shade.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.shade.backgroundColor=[UIColor colorWithWhite:0 alpha:.35];self.shade.accessibilityLabel=@"Dismiss message menu";[self.shade addTarget:self action:@selector(cancelMenu) forControlEvents:UIControlEventTouchUpInside];[self addSubview:self.shade];
    if(self.preview){self.preview.userInteractionEnabled=self.roundPreview;[self addSubview:self.preview];
        if(self.roundPreview){self.roundControl=[UIButton buttonWithType:UIButtonTypeCustom];self.roundControl.backgroundColor=[UIColor colorWithWhite:0 alpha:.65];self.roundControl.layer.cornerRadius=22;self.roundControl.frame=CGRectMake((CGRectGetWidth(self.preview.bounds)-44)/2,(CGRectGetHeight(self.preview.bounds)-44)/2,44,44);self.roundControl.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin|UIViewAutoresizingFlexibleRightMargin|UIViewAutoresizingFlexibleTopMargin|UIViewAutoresizingFlexibleBottomMargin;[self.roundControl addTarget:self action:@selector(tapRoundControl) forControlEvents:UIControlEventTouchUpInside];[self.preview addSubview:self.roundControl];}
    }
    UIColor *surface=TGThemeColor(@"surface"),*text=TGThemeColor(@"text");self.panel=[UIView new];self.panel.backgroundColor=surface;self.panel.layer.cornerRadius=14;self.panel.clipsToBounds=YES;[self addSubview:self.panel];
    self.list=[TGContextScroll new];self.list.backgroundColor=surface;self.list.alwaysBounceVertical=NO;self.list.delaysContentTouches=YES;self.list.canCancelContentTouches=YES;[self.panel addSubview:self.list];
    for(NSUInteger i=0;i<self.actions.count;i++){TGContextAction *a=self.actions[i];UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.tag=i+1;b.accessibilityLabel=a.title;UIColor *ink=a.style==UIAlertActionStyleDestructive?[UIColor colorWithRed:.88 green:.23 blue:.26 alpha:1]:text;if(TGThemeIsDark()&&a.style==UIAlertActionStyleDestructive)ink=[UIColor colorWithRed:1 green:.39 blue:.39 alpha:1];
        UILabel *label=[UILabel new];label.tag=901;label.text=a.title;label.textColor=ink;label.font=[UIFont systemFontOfSize:16];label.adjustsFontSizeToFitWidth=YES;label.minimumScaleFactor=.8;label.userInteractionEnabled=NO;[b addSubview:label];UIImageView *icon=[[UIImageView alloc]initWithImage:TGContextIcon(a.title)];icon.tag=902;icon.tintColor=ink;icon.userInteractionEnabled=NO;[b addSubview:icon];if(i+1<self.actions.count){UIView *line=[UIView new];line.tag=903;line.backgroundColor=[text colorWithAlphaComponent:.12];line.userInteractionEnabled=NO;[b addSubview:line];}[b addTarget:self action:@selector(pick:) forControlEvents:UIControlEventTouchUpInside];[b addTarget:self action:@selector(press:) forControlEvents:UIControlEventTouchDown|UIControlEventTouchDragEnter];[b addTarget:self action:@selector(unpress:) forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel|UIControlEventTouchDragExit];[self.list addSubview:b];}
    if(self.emojis.count){
        self.reactionPanel=[UIView new];self.reactionPanel.backgroundColor=surface;self.reactionPanel.layer.cornerRadius=20;self.reactionPanel.clipsToBounds=YES;[self addSubview:self.reactionPanel];
        self.reactionGrid=[TGContextScroll new];self.reactionGrid.canCancelContentTouches=YES;self.reactionGrid.delaysContentTouches=YES;[self.reactionPanel addSubview:self.reactionGrid];self.reactionButtons=[NSMutableArray array];
        [self refreshReactionButtons];
        self.reactionMore=[UIButton buttonWithType:UIButtonTypeSystem];self.reactionMore.tintColor=text;[self.reactionMore setImage:TGContextIcon(@"reaction more") forState:UIControlStateNormal];self.reactionMore.accessibilityLabel=@"More reactions";[self.reactionMore addTarget:self action:@selector(toggleReactions) forControlEvents:UIControlEventTouchUpInside];[self.reactionPanel addSubview:self.reactionMore];
    }
    [self setNeedsLayout];[self layoutIfNeeded];self.alpha=1;self.displacementReady=YES;
    if(TGThemeMotion()){
        CGRect target=self.preview.frame;if(self.roundPreview&&self.preview&&!self.preview.hidden)self.preview.frame=self.anchor;
        self.shade.alpha=0;self.panel.alpha=0;self.panel.transform=CGAffineTransformMakeScale(.97,.97);self.reactionPanel.alpha=0;
        [UIView animateWithDuration:self.roundPreview?.28:.15 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction|UIViewAnimationOptionCurveEaseOut animations:^{self.shade.alpha=1;self.panel.alpha=1;self.panel.transform=CGAffineTransformIdentity;self.reactionPanel.alpha=1;if(self.roundPreview&&self.preview&&!self.preview.hidden)self.preview.frame=target;[self setNeedsLayout];[self layoutIfNeeded];} completion:nil];
    }
    if(!TGThemeMotion()){[self setNeedsLayout];[self layoutIfNeeded];}
    if(self.roundRefresh)self.roundRefresh(YES);
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,self.panel);
}
- (void)tapRoundControl {if(!self.closing&&self.roundTap)self.roundTap();}
- (void)updateRoundControl:(NSString *)state {
    if(!self.roundControl||[self.roundControlState isEqualToString:state])return;
    self.roundControlState=[state copy];BOOL loading=[state isEqual:@"loading"],playing=[state isEqual:@"playing"];
    UIImage *glyph=([state isEqual:@"download"]||loading)?TGContextIcon(@"white:download"):TGAudioControlIcon(playing,[UIColor whiteColor]);
    [self.roundControl setImage:glyph forState:UIControlStateNormal];self.roundControl.enabled=!loading;self.roundControl.alpha=loading?.65:1;
    self.roundControl.accessibilityLabel=loading?@"Downloading video note":playing?@"Pause video note":[state isEqual:@"download"]?@"Download video note":@"Play video note";
}
- (void)refreshReactionButtons {
    if(!self.reactionGrid)return;
    BOOL unchanged=self.reactionButtons.count==self.emojis.count;
    if(unchanged)for(NSUInteger i=0;i<self.emojis.count;i++){UIButton *b=self.reactionButtons[i];if(![b.accessibilityLabel isEqual:self.emojis[i]]){unchanged=NO;break;}}
    if(unchanged){for(UIButton *b in self.reactionButtons){BOOL chosen=[self.chosenReactions containsObject:b.accessibilityLabel];b.backgroundColor=chosen?[TGThemeColor(@"accent") colorWithAlphaComponent:.18]:[UIColor clearColor];b.layer.cornerRadius=12;b.accessibilityTraits=UIAccessibilityTraitButton|(chosen?UIAccessibilityTraitSelected:0);}return;}
    for(UIButton *b in self.reactionButtons)[b removeFromSuperview];[self.reactionButtons removeAllObjects];
    for(NSUInteger i=0;i<self.emojis.count;i++){UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.tag=i+1;NSString *emoji=self.emojis[i];if([self.chosenReactions containsObject:emoji]){b.backgroundColor=[TGThemeColor(@"accent") colorWithAlphaComponent:.18];b.layer.cornerRadius=12;}b.accessibilityLabel=emoji;b.accessibilityTraits=UIAccessibilityTraitButton|([self.chosenReactions containsObject:emoji]?UIAccessibilityTraitSelected:0);UIImageView *art=TG69NewReactionPreview(emoji);art.tag=690;[b addSubview:art];[b addTarget:self action:@selector(pickReaction:) forControlEvents:UIControlEventTouchUpInside];[self.reactionButtons addObject:b];[self.reactionGrid addSubview:b];}
    [self setNeedsLayout];
}
- (void)toggleReactions {
    if(self.closing||self.reactionMore.hidden)return;
    self.reactionsExpanded=!self.reactionsExpanded;
    [self.reactionMore setImage:TGContextIcon(self.reactionsExpanded?@"search older":@"reaction more") forState:UIControlStateNormal];self.reactionMore.accessibilityLabel=self.reactionsExpanded?@"Fewer reactions":@"More reactions";
    if(self.reactionsExpanded)self.reactionGrid.contentOffset=CGPointZero;
    [self setNeedsLayout];
    if(TGThemeMotion())[UIView animateWithDuration:self.reactionsExpanded?.25:.22 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction|UIViewAnimationOptionCurveEaseInOut animations:^{[self layoutIfNeeded];} completion:nil];else [self layoutIfNeeded];
}
- (void)press:(UIButton *)b {b.backgroundColor=TGThemeColor(@"pressed");}
- (void)unpress:(UIButton *)b {b.backgroundColor=[UIColor clearColor];}
- (void)pick:(UIButton *)b {if(b.tag<1||b.tag>(NSInteger)self.actions.count)return;TGContextAction *a=self.actions[b.tag-1];[self finish:^{if(a.handler)a.handler(nil);} animated:YES];}
- (void)pickReaction:(UIButton *)b {if(b.tag<1||b.tag>(NSInteger)self.emojis.count)return;NSString *e=self.emojis[b.tag-1];void (^react)(NSString *)=[self.react copy];[self finish:^{if(react)react(e);} animated:NO];}
- (void)cancelMenu {[self finish:nil animated:YES];}
- (BOOL)accessibilityPerformEscape {[self cancelMenu];return YES;}
- (void)finish:(void (^)(void))action animated:(BOOL)animated {if(self.closing)return;self.closing=YES;self.preview.userInteractionEnabled=NO;self.roundTap=nil;self.roundRefresh=nil;self.panel.userInteractionEnabled=NO;self.reactionPanel.userInteractionEnabled=NO;self.shade.enabled=NO;self.displacementReady=NO;void (^done)(void)=^{if(self.displace)self.displace(CGRectNull);self.displace=nil;void (^closed)(TGNativeMessageMenu *,void (^)(void))=self.closed;self.closed=nil;[self removeFromSuperview];if(closed)closed(self,action);};if(animated&&TGThemeMotion()){[UIView animateWithDuration:self.roundPreview?.24:.15 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionCurveEaseInOut animations:^{if(self.displace)self.displace(CGRectNull);self.shade.alpha=0;self.panel.alpha=0;if(self.roundPreview&&self.preview&&!self.preview.hidden)self.preview.frame=self.anchor;else self.preview.alpha=0;self.reactionPanel.alpha=0;self.panel.transform=CGAffineTransformMakeScale(.97,.97);} completion:^(BOOL finished){(void)finished;done();}];}else done();}
@end


// Only user media/document roots; do not expose account stores or follow symlinks.
static NSArray *TGFileRoots(void) {
    NSMutableArray *roots=[NSMutableArray arrayWithObjects:@"/var/mobile/Media",@"/var/mobile/Documents",nil];
    NSString *docs=[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES) firstObject];
    if(docs.length&&![roots containsObject:docs])[roots addObject:docs];
    return roots;
}
static BOOL TGFileAllowed(NSString *path) {
    if(!path.length)return NO;
    NSString *resolved=[[path stringByStandardizingPath] stringByResolvingSymlinksInPath];
    for(NSString *root in TGFileRoots()){
        NSString *base=[[root stringByStandardizingPath] stringByResolvingSymlinksInPath];
        if([resolved isEqualToString:base]||[resolved hasPrefix:[base stringByAppendingString:@"/"]])return YES;
    }return NO;
}
static NSDictionary *TGFileEntry(NSString *path) {
    struct stat st;if(!TGFileAllowed(path)||lstat(path.fileSystemRepresentation,&st)||S_ISLNK(st.st_mode))return nil;
    BOOL dir=S_ISDIR(st.st_mode);if(!dir&&!S_ISREG(st.st_mode))return nil;
    if(access(path.fileSystemRepresentation,dir?(R_OK|X_OK):R_OK)!=0)return nil;
    return @{@"path":path,@"name":path.lastPathComponent?:path,@"dir":@(dir),@"size":@((unsigned long long)MAX(0,st.st_size))};
}
@interface TGNativeFileBrowser : UITableViewController <UISearchBarDelegate>
@property(nonatomic,copy) NSString *directory;
@property(nonatomic,copy) NSArray *entries,*visibleEntries;
@property(nonatomic,strong) UISearchBar *search;
@property(nonatomic,copy) void (^picked)(NSURL *,NSUInteger);
@property(nonatomic) BOOL loading,choosing;
@end
@implementation TGNativeFileBrowser
- (void)viewDidLoad {
    [super viewDidLoad];self.title=self.directory.lastPathComponent?:@"Browse Files";self.tableView.rowHeight=58;TGThemeApplyChrome(self);TGThemeTable(self.tableView);
    self.navigationController.navigationBar.translucent=NO;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(close)];
    self.search=[[UISearchBar alloc]initWithFrame:CGRectMake(0,0,320,44)];self.search.placeholder=@"Search files";self.search.delegate=self;self.search.autocorrectionType=UITextAutocorrectionTypeNo;TGThemeSearch(self.search);self.tableView.tableHeaderView=self.search;
    self.tableView.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;[self loadEntries];
}
- (void)close {[self.search resignFirstResponder];[self.navigationController dismissViewControllerAnimated:YES completion:nil];}
- (void)loadEntries {
    self.loading=YES;[self updateEmpty:@"Loading files…"];NSString *dir=[self.directory copy];__weak TGNativeFileBrowser *weakSelf=self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{
        NSMutableArray *items=[NSMutableArray array];NSError *error=nil;BOOL truncated=NO;
        if(dir){if(TGFileAllowed(dir)){NSArray *names=[[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:&error];for(NSString *name in names){if([name hasPrefix:@"."])continue;NSDictionary *entry=TGFileEntry([dir stringByAppendingPathComponent:name]);if(entry)[items addObject:entry];if(items.count>=5000){truncated=YES;break;}}}}
        else {for(NSString *root in TGFileRoots()){NSDictionary *entry=TGFileEntry(root);if(entry)[items addObject:entry];}}
        [items sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){BOOL ad=[a[@"dir"] boolValue],bd=[b[@"dir"] boolValue];if(ad!=bd)return ad?NSOrderedAscending:NSOrderedDescending;return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];}];
        dispatch_async(dispatch_get_main_queue(),^{TGNativeFileBrowser *c=weakSelf;if(!c)return;c.loading=NO;c.entries=items;[c filter];if(error)[c updateEmpty:@"Folder unavailable or permission denied"];if(truncated){UILabel *footer=[[UILabel alloc]initWithFrame:CGRectMake(0,0,320,38)];footer.text=@"Showing first 5,000 entries";footer.textAlignment=NSTextAlignmentCenter;footer.textColor=TGThemeColor(@"secondary");footer.font=[UIFont systemFontOfSize:13];c.tableView.tableFooterView=footer;}});
    }});
}
- (void)updateEmpty:(NSString *)message {UILabel *label=[UILabel new];label.text=message;label.textColor=TGThemeColor(@"secondary");label.textAlignment=NSTextAlignmentCenter;label.numberOfLines=0;label.font=[UIFont systemFontOfSize:15];self.tableView.backgroundView=message.length?label:nil;}
- (void)filter {NSString *q=self.search.text?:@"";if(!q.length)self.visibleEntries=self.entries;else{NSMutableArray *found=[NSMutableArray array];for(NSDictionary *entry in self.entries)if([entry[@"name"] rangeOfString:q options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound)[found addObject:entry];self.visibleEntries=found;}[self updateEmpty:self.visibleEntries.count?nil:(self.loading?@"Loading files…":q.length?@"No matching files":@"No accessible files")];[self.tableView reloadData];}
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {(void)searchBar;(void)searchText;[self filter];}
- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {[searchBar resignFirstResponder];}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {(void)tableView;(void)section;return self.visibleEntries.count;}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"file"];if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"file"];TGThemeCell(cell);
    NSDictionary *item=self.visibleEntries[indexPath.row];BOOL dir=[item[@"dir"] boolValue];unsigned long long n=[item[@"size"] unsignedLongLongValue];BOOL valid=dir||(n>0&&n<=TGU_MAX_FILE);
    cell.textLabel.text=item[@"name"];cell.textLabel.textColor=TGThemeColor(valid?@"text":@"secondary");cell.detailTextLabel.text=dir?(self.directory?@"Folder":item[@"path"]):[NSString stringWithFormat:@"%.2f MiB%@",n/1048576.0,valid?(n>(uint64_t)TGU_DEFAULT_PARTS*TGU_PART_SIZE?@" · Account limit checked on send":@""):@" · Outside client limit (1 byte–4000 MiB)"];cell.detailTextLabel.textColor=TGThemeColor(@"secondary");cell.imageView.image=TGContextIcon(dir?@"folder":@"document");cell.imageView.tintColor=TGThemeColor(valid?@"accent":@"secondary");cell.accessoryType=dir?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;cell.selectionStyle=valid?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];if(self.choosing||indexPath.row>=self.visibleEntries.count)return;NSDictionary *item=TGFileEntry(self.visibleEntries[indexPath.row][@"path"]);if(!item)return;
    if([item[@"dir"] boolValue]){[self.search resignFirstResponder];TGNativeFileBrowser *next=[TGNativeFileBrowser new];next.directory=item[@"path"];next.picked=self.picked;[self.navigationController pushViewController:next animated:YES];return;}
    unsigned long long n=[item[@"size"] unsignedLongLongValue];if(!n||n>TGU_MAX_FILE)return;self.choosing=YES;[self.search resignFirstResponder];NSURL *url=[NSURL fileURLWithPath:item[@"path"]];void (^picked)(NSURL *,NSUInteger)=self.picked;[self.navigationController dismissViewControllerAnimated:YES completion:^{if(picked)picked(url,(NSUInteger)n);}];
}
@end

// The system picker is intentionally single-photo in this foundation release.

// Album preparation is serial and disk-backed; one decoded photo or video export at a time.
static NSDictionary *TGAlbumPrepare(ALAsset *asset,NSString *dir,NSUInteger index,NSProgress *job,NSString **error){
    ALAssetRepresentation *rep=[asset defaultRepresentation];if(!rep){*error=@"Media unavailable";return nil;}
    BOOL video=[[asset valueForProperty:ALAssetPropertyType] isEqual:ALAssetTypeVideo];
    NSURL *out=[NSURL fileURLWithPath:[dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%lu.%@",(unsigned long)index,video?@"mp4":@"jpg"]]];
    if(!video){CGImageRef cg=[rep fullScreenImage];if(!cg){*error=@"Photo unavailable";return nil;}UIImage *source=[UIImage imageWithCGImage:cg];NSData *jpeg=TGSharedPreparePhoto(source,NULL);if(job.cancelled||!jpeg.length||jpeg.length>TGU_MAX_PHOTO||![jpeg writeToURL:out options:NSDataWritingAtomic error:nil]){*error=@"Photo preparation interrupted or failed";return nil;}return @{@"url":out};}
    // Use asset-library URL with AVFoundation; export to a private local MP4 before upload.
    NSURL *sourceURL=rep.url;if(!sourceURL){*error=@"Video source unavailable";return nil;}AVURLAsset *source=[AVURLAsset URLAssetWithURL:sourceURL options:nil];NSArray *presets=[AVAssetExportSession exportPresetsCompatibleWithAsset:source];NSString *preset=[presets containsObject:AVAssetExportPresetMediumQuality]?AVAssetExportPresetMediumQuality:nil;AVAssetExportSession *exporter=preset?[[AVAssetExportSession alloc]initWithAsset:source presetName:preset]:nil;
    if(!exporter||![exporter.supportedFileTypes containsObject:AVFileTypeMPEG4]){*error=@"Video export unsupported";return nil;}
    exporter.outputURL=out;exporter.outputFileType=AVFileTypeMPEG4;exporter.shouldOptimizeForNetworkUse=YES;dispatch_semaphore_t finished=dispatch_semaphore_create(0);[exporter exportAsynchronouslyWithCompletionHandler:^{dispatch_semaphore_signal(finished);}];BOOL cancelled=NO;while(dispatch_semaphore_wait(finished,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/5))){if(job.cancelled&&!cancelled){cancelled=YES;[exporter cancelExport];}}
    if(job.cancelled||exporter.status!=AVAssetExportSessionStatusCompleted){*error=job.cancelled?@"Album cancelled":(exporter.error.localizedDescription?:@"Video export failed");return nil;}
    struct stat st;if(stat(out.path.fileSystemRepresentation,&st)||st.st_size<=0||st.st_size>TGU_MAX_NATIVE_FILE){*error=@"Video exceeds 512 MiB";return nil;}AVURLAsset *result=[AVURLAsset URLAssetWithURL:out options:nil];AVAssetTrack *track=[[result tracksWithMediaType:AVMediaTypeVideo] firstObject];if(!track){*error=@"Video track unavailable";return nil;}CGRect bounds=CGRectApplyAffineTransform(CGRectMake(0,0,track.naturalSize.width,track.naturalSize.height),track.preferredTransform);double duration=CMTimeGetSeconds(result.duration),width=fabs(bounds.size.width),height=fabs(bounds.size.height);BOOL h264=NO;for(id desc in track.formatDescriptions)if(CMFormatDescriptionGetMediaSubType((__bridge CMFormatDescriptionRef)desc)==kCMVideoCodecType_H264){h264=YES;break;}if(!h264||!(duration>0&&duration<=86400)||!(width>=1&&width<=8192&&height>=1&&height<=8192)){*error=@"Unsupported video metadata";return nil;}return @{@"url":out,@"video":@{@"duration":@(duration),@"width":@((NSUInteger)round(width)),@"height":@((NSUInteger)round(height))}};
}
// Attachment overlay is confined to the conversation, never to the whole split view.
@interface TGAttachmentTile : UICollectionViewCell
@property(nonatomic,strong) UIImageView *thumb;
@property(nonatomic,strong) UILabel *badge,*duration;
@end
@implementation TGAttachmentTile
- (instancetype)initWithFrame:(CGRect)frame {if((self=[super initWithFrame:frame])){self.contentView.clipsToBounds=YES;self.contentView.layer.cornerRadius=5;self.thumb=[UIImageView new];self.thumb.contentMode=UIViewContentModeScaleAspectFill;self.thumb.clipsToBounds=YES;[self.contentView addSubview:self.thumb];self.badge=[UILabel new];self.badge.textAlignment=NSTextAlignmentCenter;self.badge.font=[UIFont boldSystemFontOfSize:12];self.badge.textColor=[UIColor whiteColor];self.badge.layer.cornerRadius=11;self.badge.layer.masksToBounds=YES;self.badge.layer.borderWidth=1.5;self.badge.layer.borderColor=[UIColor whiteColor].CGColor;[self.contentView addSubview:self.badge];self.duration=[UILabel new];self.duration.font=[UIFont systemFontOfSize:11];self.duration.textAlignment=NSTextAlignmentCenter;self.duration.textColor=[UIColor whiteColor];self.duration.backgroundColor=[UIColor colorWithWhite:0 alpha:.65];self.duration.layer.cornerRadius=4;self.duration.layer.masksToBounds=YES;[self.contentView addSubview:self.duration];}return self;}
- (void)layoutSubviews{[super layoutSubviews];CGFloat w=self.bounds.size.width,h=self.bounds.size.height;self.thumb.frame=self.contentView.bounds;self.badge.frame=CGRectMake(w-27,5,22,22);self.duration.frame=CGRectMake(MAX(0,w-53),MAX(0,h-22),48,17);}
- (void)prepareForReuse{[super prepareForReuse];self.thumb.image=nil;self.badge.text=nil;self.duration.text=nil;}
@end
@interface TGAttachmentPanel : UIView <UICollectionViewDataSource,UICollectionViewDelegateFlowLayout>
@property(nonatomic,strong) UIView *panel;
@property(nonatomic,strong) UIButton *shade,*closeButton;
@property(nonatomic,strong) UILabel *heading,*hint;
@property(nonatomic,strong) NSMutableArray *buttons,*selectedURLs;
@property(nonatomic,strong) UICollectionView *grid;
@property(nonatomic,strong) UIButton *sendSelection;
@property(nonatomic,strong) NSCache *thumbnailCache;
@property(nonatomic) CGFloat tileSize;
@property(nonatomic,copy) void (^chooseSelection)(NSArray *);
@property(nonatomic,strong) ALAssetsLibrary *library;
@property(nonatomic,strong) NSArray *assets;
@property(nonatomic,copy) void (^choose)(NSInteger,NSURL *);
@property(nonatomic,copy) void (^closed)(void);
@property(nonatomic) BOOL photos,videos,docs,cameraPhoto,cameraVideo,closing;
@property(nonatomic) CGFloat bottom,top;
@property(nonatomic) NSInteger page;
- (void)open;
- (void)dismiss:(BOOL)animated action:(NSInteger)action asset:(NSURL *)asset;
@end
@implementation TGAttachmentPanel
- (UIButton *)action:(NSString *)title icon:(NSString *)icon tag:(NSInteger)tag {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.tag=tag;b.tintColor=TGThemeColor(@"accent");b.accessibilityLabel=title;
    if(tag==10){b.backgroundColor=TGThemeColor(@"pressed");b.layer.cornerRadius=10;}
    UIImageView *iv=[[UIImageView alloc]initWithImage:TGContextIcon(icon)];iv.tag=91;iv.tintColor=TGThemeColor(@"accent");iv.contentMode=UIViewContentModeCenter;iv.userInteractionEnabled=NO;[b addSubview:iv];
    UILabel *label=[UILabel new];label.tag=92;label.text=title;label.font=[UIFont systemFontOfSize:14];label.textColor=TGThemeColor(@"text");label.textAlignment=NSTextAlignmentCenter;label.adjustsFontSizeToFitWidth=YES;label.minimumScaleFactor=.75;label.userInteractionEnabled=NO;[b addSubview:label];
    [b addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];[self.panel addSubview:b];[self.buttons addObject:b];return b;
}
- (void)buildPage:(NSInteger)page {
    self.page=page;for(UIView *b in self.buttons)[b removeFromSuperview];[self.buttons removeAllObjects];
    self.heading.text=page==1?@"Camera":page==2?@"Files":@"Recent";
    if(page==0){if(self.photos||self.videos)[self action:@"Gallery" icon:@"attach gallery" tag:10];if(self.cameraPhoto||self.cameraVideo)[self action:@"Camera" icon:@"attach camera" tag:11];if(self.docs)[self action:@"Files" icon:@"folder" tag:12];}
    else if(page==1){if(self.cameraPhoto)[self action:@"Photo" icon:@"attach camera" tag:21];if(self.cameraVideo)[self action:@"Video" icon:@"attach video" tag:22];[self action:@"Back" icon:@"reply" tag:13];}
    else {if(self.docs){[self action:@"Browse files" icon:@"folder" tag:23];[self action:@"Photo as file" icon:@"document" tag:24];}[self action:@"Back" icon:@"reply" tag:13];}
    self.hint.text=page==0?@"Select photos or videos":@"Choose an option";[self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];CGFloat w=self.bounds.size.width,h=self.bounds.size.height;CGFloat available=MAX(1,h-self.top-self.bottom-16);CGFloat pw=MIN(480,MAX(1,w-20));NSUInteger columns=pw>=340?4:3;CGFloat tile=floor(MAX(1,(pw-24-(columns-1)*4)/columns));BOOL show=self.page==0&&(self.photos||self.videos)&&available>=225;CGFloat ph=MIN(available,show?64+tile*2+4+48+64:146);self.panel.frame=CGRectMake(10,MAX(self.top+8,h-self.bottom-ph-8),pw,ph);
    self.heading.frame=CGRectMake(16,8,MAX(0,pw-70),30);self.closeButton.frame=CGRectMake(MAX(0,pw-48),4,44,44);self.hint.frame=CGRectMake(16,40,MAX(0,pw-32),20);self.hint.hidden=ph<105;
    self.grid.hidden=!show;self.sendSelection.hidden=!show;CGFloat footer=64;self.grid.frame=CGRectMake(12,64,MAX(1,pw-24),MAX(1,ph-64-footer-48));self.sendSelection.frame=CGRectMake(12,MAX(0,ph-footer-44),MAX(1,pw-24),40);if(self.tileSize!=tile){self.tileSize=tile;[self.grid.collectionViewLayout invalidateLayout];}
    CGFloat bw=pw/MAX((NSUInteger)1,self.buttons.count),bh=MIN(footer,MAX(1,ph-48));for(NSUInteger i=0;i<self.buttons.count;i++){UIButton *b=self.buttons[i];b.frame=CGRectMake(i*bw,ph-bh,bw,bh);[b viewWithTag:91].frame=CGRectMake((bw-28)/2,4,28,28);[b viewWithTag:92].frame=CGRectMake(3,MAX(0,bh-27),MAX(0,bw-6),23);}
}
- (NSInteger)collectionView:(UICollectionView *)v numberOfItemsInSection:(NSInteger)section{return self.assets.count;}
- (CGSize)collectionView:(UICollectionView *)v layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)path{return CGSizeMake(MAX(1,self.tileSize),MAX(1,self.tileSize));}
- (void)updateTile:(TGAttachmentTile *)cell index:(NSUInteger)i {ALAsset *asset=self.assets[i];NSUInteger order=[self.selectedURLs indexOfObject:asset.defaultRepresentation.url];cell.badge.text=order==NSNotFound?@" ":[NSString stringWithFormat:@"%lu",(unsigned long)order+1];cell.badge.backgroundColor=order==NSNotFound?[UIColor colorWithWhite:0 alpha:.25]:TGThemeColor(@"accent");}
- (UICollectionViewCell *)collectionView:(UICollectionView *)v cellForItemAtIndexPath:(NSIndexPath *)path {TGAttachmentTile *cell=[v dequeueReusableCellWithReuseIdentifier:@"tile" forIndexPath:path];ALAsset *a=self.assets[path.item];NSURL *url=a.defaultRepresentation.url;UIImage *image=url?[self.thumbnailCache objectForKey:url]:nil;if(!image){CGImageRef cg=[a thumbnail];if(cg){image=[UIImage imageWithCGImage:cg];if(url)[self.thumbnailCache setObject:image forKey:url cost:CGImageGetBytesPerRow(cg)*CGImageGetHeight(cg)];}}cell.thumb.image=image;BOOL video=[[a valueForProperty:ALAssetPropertyType] isEqual:ALAssetTypeVideo];NSUInteger seconds=(NSUInteger)MAX(0,[[a valueForProperty:ALAssetPropertyDuration] doubleValue]);cell.duration.hidden=!video;cell.duration.text=video?[NSString stringWithFormat:@"%lu:%02lu",(unsigned long)(seconds/60),(unsigned long)(seconds%60)]:nil;[self updateTile:cell index:path.item];return cell;}
- (void)collectionView:(UICollectionView *)v didSelectItemAtIndexPath:(NSIndexPath *)path {if(self.closing||path.item>=self.assets.count)return;NSURL *url=[self.assets[path.item] defaultRepresentation].url;if(!url)return;if([self.selectedURLs containsObject:url])[self.selectedURLs removeObject:url];else if(self.selectedURLs.count<10)[self.selectedURLs addObject:url];for(NSIndexPath *p in v.indexPathsForVisibleItems)[self updateTile:(TGAttachmentTile *)[v cellForItemAtIndexPath:p] index:p.item];[self updateSend];}
- (void)updateSend {NSUInteger n=self.selectedURLs.count;self.sendSelection.enabled=n>0;self.sendSelection.alpha=n?1:.55;[self.sendSelection setTitle:n?[NSString stringWithFormat:@"Continue · %lu selected",(unsigned long)n]:@"Select media" forState:UIControlStateNormal];}
- (void)continueSelection {if(!self.selectedURLs.count||self.closing)return;NSArray *urls=[self.selectedURLs copy];void (^choose)(NSArray *)=self.chooseSelection;[self dismiss:NO action:0 asset:nil];if(choose)choose(urls);}
- (void)open {
    self.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.buttons=[NSMutableArray array];self.selectedURLs=[NSMutableArray array];self.thumbnailCache=[NSCache new];self.thumbnailCache.countLimit=40;self.thumbnailCache.totalCostLimit=6*1024*1024;self.assets=@[];
    self.shade=[UIButton buttonWithType:UIButtonTypeCustom];self.shade.frame=self.bounds;self.shade.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.shade.backgroundColor=[UIColor colorWithWhite:0 alpha:.25];self.shade.accessibilityLabel=@"Dismiss attachments";[self.shade addTarget:self action:@selector(cancel) forControlEvents:UIControlEventTouchUpInside];[self addSubview:self.shade];
    self.panel=[UIView new];self.panel.backgroundColor=TGThemeColor(@"surface");self.panel.layer.cornerRadius=16;self.panel.clipsToBounds=YES;[self addSubview:self.panel];self.heading=[UILabel new];self.heading.font=[UIFont boldSystemFontOfSize:19];self.heading.textColor=TGThemeColor(@"text");[self.panel addSubview:self.heading];self.hint=[UILabel new];self.hint.font=[UIFont systemFontOfSize:12];self.hint.textColor=TGThemeColor(@"secondary");[self.panel addSubview:self.hint];
    self.closeButton=[UIButton buttonWithType:UIButtonTypeSystem];[self.closeButton setImage:TGContextIcon(@"composer close") forState:UIControlStateNormal];self.closeButton.tintColor=TGThemeColor(@"secondary");self.closeButton.accessibilityLabel=@"Close";[self.closeButton addTarget:self action:@selector(cancel) forControlEvents:UIControlEventTouchUpInside];[self.panel addSubview:self.closeButton];UICollectionViewFlowLayout *flow=[UICollectionViewFlowLayout new];flow.minimumInteritemSpacing=4;flow.minimumLineSpacing=4;self.grid=[[UICollectionView alloc]initWithFrame:CGRectZero collectionViewLayout:flow];self.grid.backgroundColor=[UIColor clearColor];self.grid.dataSource=self;self.grid.delegate=self;[self.grid registerClass:[TGAttachmentTile class] forCellWithReuseIdentifier:@"tile"];[self.panel addSubview:self.grid];self.sendSelection=[UIButton buttonWithType:UIButtonTypeSystem];self.sendSelection.backgroundColor=TGThemeColor(@"accent");self.sendSelection.layer.cornerRadius=12;[self.sendSelection setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];[self.sendSelection addTarget:self action:@selector(continueSelection) forControlEvents:UIControlEventTouchUpInside];[self.panel addSubview:self.sendSelection];[self updateSend];[self buildPage:0];[self layoutIfNeeded];
    if(TGThemeMotion()){self.shade.alpha=0;self.panel.alpha=0;self.panel.transform=CGAffineTransformMakeTranslation(0,12);[UIView animateWithDuration:.20 animations:^{self.shade.alpha=1;self.panel.alpha=1;self.panel.transform=CGAffineTransformIdentity;}];}
    if(!self.photos&&!self.videos)return;self.library=[ALAssetsLibrary new];__weak TGAttachmentPanel *weakSelf=self;
    [self.library enumerateGroupsWithTypes:ALAssetsGroupSavedPhotos usingBlock:^(ALAssetsGroup *group,BOOL *stop){(void)stop;TGAttachmentPanel *p=weakSelf;if(!p||!group||p.closing)return;[group setAssetsFilter:[ALAssetsFilter allAssets]];NSMutableArray *items=[NSMutableArray array];[group enumerateAssetsWithOptions:NSEnumerationReverse usingBlock:^(ALAsset *a,NSUInteger idx,BOOL *halt){(void)idx;if(!a)return;BOOL video=[[a valueForProperty:ALAssetPropertyType] isEqual:ALAssetTypeVideo];if((video&&!p.videos)||(!video&&!p.photos))return;if(a.defaultRepresentation.url)[items addObject:a];if(items.count>=500)*halt=YES;}];dispatch_async(dispatch_get_main_queue(),^{TGAttachmentPanel *v=weakSelf;if(!v||v.closing)return;v.assets=[items copy];[v.grid reloadData];});} failureBlock:^(NSError *error){(void)error;dispatch_async(dispatch_get_main_queue(),^{TGAttachmentPanel *v=weakSelf;if(v&&v.page==0)v.hint.text=@"Gallery access unavailable";});}];
}
- (void)tapped:(UIButton *)b {if(self.closing)return;if(b.tag==11){[self buildPage:1];return;}if(b.tag==12){[self buildPage:2];return;}if(b.tag==13){[self buildPage:0];return;}[self dismiss:YES action:b.tag asset:nil];}
- (void)cancel {[self dismiss:YES action:0 asset:nil];}
- (void)dismiss:(BOOL)animated action:(NSInteger)action asset:(NSURL *)asset {if(self.closing)return;self.closing=YES;self.userInteractionEnabled=NO;void (^done)(void)=^{void (^closed)(void)=self.closed;void (^choose)(NSInteger,NSURL *)=self.choose;self.closed=nil;self.choose=nil;[self removeFromSuperview];if(closed)closed();if(action&&choose)choose(action,asset);};if(animated&&TGThemeMotion())[UIView animateWithDuration:.15 animations:^{self.panel.alpha=0;self.shade.alpha=0;self.panel.transform=CGAffineTransformMakeTranslation(0,10);} completion:^(BOOL finished){(void)finished;done();}];else done();}
@end
static TGAttachmentPanel *TGSharedAttachmentPanel(UIViewController *owner,BOOL photos,BOOL videos,BOOL docs,BOOL cameraAllowed,CGFloat keyboard){
    TGAttachmentPanel *panel=[[TGAttachmentPanel alloc]initWithFrame:owner.view.bounds];panel.photos=photos;panel.videos=videos;panel.docs=docs;
    BOOL camera=cameraAllowed&&[UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera];panel.cameraPhoto=photos&&camera;panel.cameraVideo=videos&&camera&&[[UIImagePickerController availableMediaTypesForSourceType:UIImagePickerControllerSourceTypeCamera] containsObject:@"public.movie"];
    panel.top=owner.topLayoutGuide.length;panel.bottom=MAX(owner.bottomLayoutGuide.length,keyboard)+48;return panel;
}
@interface TGAlbumPicker : UITableViewController <UITextFieldDelegate>
@property(nonatomic,strong) ALAssetsLibrary *library;
@property(nonatomic,strong) NSMutableArray *assets,*selected;
@property(nonatomic,strong) NSArray *initialAssets;
@property(nonatomic,copy) void (^qualityVideo)(void);
@property(nonatomic,copy) void (^photoPreview)(void);
@property(nonatomic,strong) TG97Composer *caption;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,strong) UIProgressView *bar;
@property(nonatomic,strong) UIBarButtonItem *sendItem,*cancelItem;
@property(nonatomic,strong) NSProgress *job;
@property(nonatomic,copy) NSString *folder;
@property(nonatomic) BOOL photos,videos,busy,committed,loaded;
@property(nonatomic,copy) void (^submit)(TGAlbumPicker *,NSArray *,NSString *);
@property(nonatomic,copy) void (^closed)(void);
- (void)finish:(NSString *)error;
@end
@implementation TGAlbumPicker
- (void)viewDidLoad{[super viewDidLoad];self.title=@"Gallery";TGThemeApplyChrome(self);self.tableView.backgroundColor=TGThemeColor(@"surface");self.tableView.separatorColor=TGThemeColor(@"pressed");self.tableView.rowHeight=76;self.assets=[NSMutableArray array];self.selected=[NSMutableArray array];self.cancelItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(close)];self.navigationItem.leftBarButtonItem=self.cancelItem;self.sendItem=[[UIBarButtonItem alloc]initWithImage:TGContextIcon(@"composer send") style:UIBarButtonItemStyleDone target:self action:@selector(send)];self.sendItem.accessibilityLabel=@"Send selected media";self.sendItem.enabled=NO;self.navigationItem.rightBarButtonItem=self.sendItem;
    NSMutableArray *tools=[NSMutableArray array];if(self.photos&&self.photoPreview)[tools addObject:[[UIBarButtonItem alloc]initWithTitle:@"Photo preview" style:UIBarButtonItemStylePlain target:self action:@selector(openPhotoPreview)]];if(self.photos&&self.videos&&self.photoPreview&&self.qualityVideo)[tools addObject:[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil]];if(self.videos&&self.qualityVideo)[tools addObject:[[UIBarButtonItem alloc]initWithTitle:@"Video quality" style:UIBarButtonItemStylePlain target:self action:@selector(openVideoQuality)]];self.toolbarItems=tools;[self.navigationController setToolbarHidden:!tools.count animated:NO];
    UIView *header=[[UIView alloc]initWithFrame:CGRectMake(0,0,320,110)];header.autoresizingMask=UIViewAutoresizingFlexibleWidth;self.caption=[[TG97Composer alloc]initWithFrame:CGRectMake(16,8,288,40)];self.caption.autoresizingMask=UIViewAutoresizingFlexibleWidth;self.caption.accessibilityLabel=@"Add a caption";self.caption.font=[UIFont systemFontOfSize:TGThemeFontSize()];self.caption.layer.cornerRadius=7;self.caption.textColor=TGThemeColor(@"text");self.caption.backgroundColor=TGThemeColor(@"pressed");self.caption.keyboardAppearance=TGThemeIsDark()?UIKeyboardAppearanceDark:UIKeyboardAppearanceDefault;self.caption.autocorrectionType=[[NSUserDefaults standardUserDefaults] boolForKey:@"TGComposerAutoCorrection"]?UITextAutocorrectionTypeDefault:UITextAutocorrectionTypeNo;[header addSubview:self.caption];self.status=[[UILabel alloc]initWithFrame:CGRectMake(16,52,288,40)];self.status.autoresizingMask=UIViewAutoresizingFlexibleWidth;self.status.numberOfLines=2;self.status.font=[UIFont systemFontOfSize:13];self.status.textColor=TGThemeColor(@"secondary");self.status.text=@"Loading Camera Roll…";[header addSubview:self.status];self.bar=[[UIProgressView alloc]initWithFrame:CGRectMake(16,98,288,4)];self.bar.autoresizingMask=UIViewAutoresizingFlexibleWidth;self.bar.hidden=YES;[header addSubview:self.bar];self.tableView.tableHeaderView=header;
    self.library=[ALAssetsLibrary new];__weak TGAlbumPicker *weakSelf=self;[self.library enumerateGroupsWithTypes:ALAssetsGroupSavedPhotos usingBlock:^(ALAssetsGroup *group,BOOL *stop){(void)stop;TGAlbumPicker *c=weakSelf;if(!c)return;if(group){[group setAssetsFilter:[ALAssetsFilter allAssets]];NSMutableArray *batch=[NSMutableArray array];[group enumerateAssetsWithOptions:NSEnumerationReverse usingBlock:^(ALAsset *asset,NSUInteger index,BOOL *halt){(void)index;if(!asset)return;NSString *type=[asset valueForProperty:ALAssetPropertyType];if((c.photos&&[type isEqual:ALAssetTypePhoto])||(c.videos&&[type isEqual:ALAssetTypeVideo]))[batch addObject:asset];if(batch.count>=500)*halt=YES;}];dispatch_async(dispatch_get_main_queue(),^{TGAlbumPicker *v=weakSelf;if(v){[v.assets addObjectsFromArray:batch];if(v.initialAssets){for(NSURL *url in v.initialAssets)for(ALAsset *a in batch)if([a.defaultRepresentation.url isEqual:url]){[v.selected addObject:a];break;}v.initialAssets=nil;}[v.tableView reloadData];}});}else dispatch_async(dispatch_get_main_queue(),^{TGAlbumPicker *v=weakSelf;if(v){v.loaded=YES;[v updateSelection];}});} failureBlock:^(NSError *error){dispatch_async(dispatch_get_main_queue(),^{TGAlbumPicker *v=weakSelf;v.status.text=error.localizedDescription?:@"Camera Roll unavailable";});}];
}
- (BOOL)textFieldShouldReturn:(UITextField *)field{[field resignFirstResponder];return YES;}
- (void)openPhotoPreview{if(self.busy||!self.photoPreview)return;void (^action)(void)=self.photoPreview;[self dismissViewControllerAnimated:TGThemeMotion() completion:action];}
- (void)openVideoQuality{if(self.busy||!self.qualityVideo)return;void (^action)(void)=self.qualityVideo;[self dismissViewControllerAnimated:TGThemeMotion() completion:action];}
- (void)updateSelection{self.sendItem.enabled=self.loaded&&!self.busy&&self.selected.count>=1;self.status.text=self.assets.count?[NSString stringWithFormat:@"%lu / 10 selected · select one or an album",(unsigned long)self.selected.count]:@"No accessible photos or videos";}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{(void)tableView;(void)section;return self.assets.count;}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path{UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"album"];if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"album"];ALAsset *a=self.assets[path.row];BOOL video=[[a valueForProperty:ALAssetPropertyType] isEqual:ALAssetTypeVideo];CGImageRef thumb=[a thumbnail];cell.imageView.image=thumb?[UIImage imageWithCGImage:thumb]:nil;cell.backgroundColor=TGThemeColor(@"surface");cell.textLabel.textColor=TGThemeColor(@"text");cell.detailTextLabel.textColor=TGThemeColor(@"secondary");cell.textLabel.text=[a defaultRepresentation].filename?: (video?@"Video":@"Photo");NSUInteger order=[self.selected indexOfObject:a];cell.detailTextLabel.text=video?[NSString stringWithFormat:@"Video · %.0f s",[[a valueForProperty:ALAssetPropertyDuration] doubleValue]]:@"Photo";UILabel *badge=[[UILabel alloc]initWithFrame:CGRectMake(0,0,30,30)];badge.textAlignment=NSTextAlignmentCenter;badge.font=[UIFont boldSystemFontOfSize:15];badge.layer.cornerRadius=15;badge.layer.masksToBounds=YES;badge.layer.borderWidth=1;badge.layer.borderColor=TGThemeColor(@"accent").CGColor;badge.backgroundColor=order==NSNotFound?[UIColor clearColor]:TGThemeColor(@"accent");badge.textColor=[UIColor whiteColor];badge.text=order==NSNotFound?@"":[NSString stringWithFormat:@"%lu",(unsigned long)order+1];cell.accessoryView=badge;return cell;}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path{[tableView deselectRowAtIndexPath:path animated:NO];if(self.busy||!self.loaded)return;ALAsset *asset=self.assets[path.row];if([self.selected containsObject:asset])[self.selected removeObject:asset];else if(self.selected.count<10)[self.selected addObject:asset];else return;[self updateSelection];for(NSIndexPath *visible in [tableView indexPathsForVisibleRows]){UITableViewCell *cell=[tableView cellForRowAtIndexPath:visible];NSUInteger order=[self.selected indexOfObject:self.assets[visible.row]];UILabel *badge=(UILabel *)cell.accessoryView;badge.backgroundColor=order==NSNotFound?[UIColor clearColor]:TGThemeColor(@"accent");badge.text=order==NSNotFound?@"":[NSString stringWithFormat:@"%lu",(unsigned long)order+1];}}
- (void)send{if(self.busy||!self.selected.count||!self.submit)return;NSString *caption=[self.caption.text copy]?:@"";if([caption lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096){self.status.text=@"Caption exceeds 4096 bytes";return;}[self.caption resignFirstResponder];self.busy=YES;self.sendItem.enabled=NO;self.caption.editable=NO;self.job=[NSProgress progressWithTotalUnitCount:self.selected.count*1000];self.bar.hidden=NO;self.bar.progress=0;NSArray *assets=[self.selected copy];self.folder=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"TGAlbum-" stringByAppendingString:[[NSUUID UUID] UUIDString]]];NSString *folder=self.folder;NSProgress *job=self.job;self.status.text=@"Preparing media…";__weak TGAlbumPicker *weakSelf=self;
    dispatch_async(TGSharedMediaPreparationQueue(),^{@autoreleasepool{NSString *failure=nil;NSMutableArray *items=[NSMutableArray array];NSUInteger stagedBytes=0;if(![[NSFileManager defaultManager] createDirectoryAtPath:folder withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil])failure=@"Unable to create album staging directory";for(NSUInteger i=0;!failure&&i<assets.count;i++){@autoreleasepool{if(job.cancelled){failure=@"Album cancelled";break;}dispatch_async(dispatch_get_main_queue(),^{TGAlbumPicker *c=weakSelf;if(c)c.status.text=[NSString stringWithFormat:@"Preparing %lu of %lu…",(unsigned long)i+1,(unsigned long)assets.count];});NSDictionary *item=TGAlbumPrepare(assets[i],folder,i,job,&failure);if(item){NSURL *url=item[@"url"];struct stat st;if(stat(url.path.fileSystemRepresentation,&st)||st.st_size<=0||(uint64_t)stagedBytes+(uint64_t)st.st_size>TGU_MAX_JOB)failure=@"Album exceeds 512 MiB staging limit";else{stagedBytes+=(NSUInteger)st.st_size;[items addObject:item];}}else if(!failure)failure=@"Media preparation failed";}}dispatch_async(dispatch_get_main_queue(),^{TGAlbumPicker *c=weakSelf;if(!c){[[NSFileManager defaultManager] removeItemAtPath:folder error:nil];return;}if(failure||job.cancelled){[c finish:failure?:@"Album cancelled"];return;}c.submit(c,[items copy],caption);});}});
}
- (void)close{if(self.busy){if(!self.committed){[self.job cancel];self.cancelItem.enabled=NO;self.status.text=@"Cancelling…";}return;}void (^closed)(void)=self.closed;self.closed=nil;[self dismissViewControllerAnimated:YES completion:closed];}
- (void)finish:(NSString *)error{self.busy=NO;self.cancelItem.enabled=YES;self.bar.hidden=YES;if(self.folder){[[NSFileManager defaultManager] removeItemAtPath:self.folder error:nil];self.folder=nil;}if(!error){[self close];return;}self.status.text=error;self.sendItem.enabled=NO;}
@end

// Discussion adapter for the original gallery and sticker components. No second picker or encoder.
@implementation TG93DiscussionController (TG523Media)
- (NSArray *)tg524ThreadJobs {
    if(self.forumTopic||!self.root||![self valid])return @[];NSMutableArray *out=[NSMutableArray array];for(NSDictionary *j in TGInlineJobs())if([j[@"slot"] isEqual:self.slot]&&[j[@"peer"] isEqual:self.dialog[@"peerKey"]]&&[j[@"threadRoot"] unsignedIntValue]==self.root)[out addObject:j];return out;
}
- (void)tg524UploadsChanged:(NSNotification *)note {
    (void)note;if(!self.isViewLoaded)return;NSUInteger n=[self tg524ThreadJobs].count;UIBarButtonItem *refresh=self.navigationItem.rightBarButtonItems.firstObject?:self.navigationItem.rightBarButtonItem;
    if(!refresh)return;if(!n){if(self.navigationItem.rightBarButtonItems.count>1)self.navigationItem.rightBarButtonItems=@[refresh];return;}
    NSString *title=[NSString stringWithFormat:@"Uploads (%lu)",(unsigned long)n];if(self.navigationItem.rightBarButtonItems.count>1){self.navigationItem.rightBarButtonItems[1].title=title;return;}
    UIBarButtonItem *uploads=[[UIBarButtonItem alloc]initWithTitle:title style:UIBarButtonItemStylePlain target:self action:@selector(tg524ShowUploads)];self.navigationItem.rightBarButtonItems=@[refresh,uploads];
}
- (void)tg524ShowUploads {
    if(self.presentedViewController||![self valid])return;UIAlertController *list=[UIAlertController alertControllerWithTitle:@"Discussion uploads" message:nil preferredStyle:UIAlertControllerStyleAlert];__weak TG93DiscussionController *weak=self;
    for(NSMutableDictionary *job in [self tg524ThreadJobs]){NSDictionary *row=job[@"row"];NSString *title=[NSString stringWithFormat:@"%@ — %@",row[@"tgUploadTitle"]?:@"Media",row[@"tgUploadStatus"]?:@"Queued"];
        [list addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TG93DiscussionController *c=weak;if(![[c tg524ThreadJobs] containsObject:job])return;
            BOOL uncertain=[row[@"tgUploadUncertain"] boolValue]||[job[@"committing"] boolValue];UIAlertController *actions=[UIAlertController alertControllerWithTitle:row[@"tgUploadTitle"] message:job[@"error"] preferredStyle:UIAlertControllerStyleAlert];
            if(job[@"error"]&&!job[@"checkingPolicy"]){if(!uncertain)[actions addAction:[UIAlertAction actionWithTitle:@"Resume" style:UIAlertActionStyleDefault handler:^(UIAlertAction *b){(void)b;if([[weak tg524ThreadJobs] containsObject:job])TGOutboxRun(job,^{[weak refresh];});}]];[actions addAction:[UIAlertAction actionWithTitle:@"Discard" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *b){(void)b;if(![[weak tg524ThreadJobs] containsObject:job])return;NSString *path=TGOutboxPath(job);[TGInlineJobs() removeObjectIdenticalTo:job];TGInlineNotify();if(path)dispatch_async(TGOutboxIO(),^{[[NSFileManager defaultManager] removeItemAtPath:path error:nil];});}]];}
            else if([job[@"running"] boolValue]&&!uncertain)[actions addAction:[UIAlertAction actionWithTitle:@"Pause" style:UIAlertActionStyleDefault handler:^(UIAlertAction *b){(void)b;if([[weak tg524ThreadJobs] containsObject:job]&&![job[@"committing"] boolValue])[(NSProgress *)job[@"progress"] cancel];}]];
            [actions addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];dispatch_async(dispatch_get_main_queue(),^{if(c.view.window&&!c.presentedViewController)[c presentViewController:actions animated:YES completion:nil];});
        }]];
    }[list addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:list animated:YES completion:nil];
}
- (void)tg523CloseMedia {
    TGAttachmentPanel *a=self.tg523Attachments;self.tg523Attachments=nil;if(a)[a dismiss:NO action:0 asset:nil];
    TGStickerPanel *p=self.tg523Stickers;self.tg523Stickers=nil;TGSharedUnmountStickerPanel(p);
    if(p)[self.view setNeedsLayout];
}
- (BOOL)tg523MediaAllowed:(NSString *)kind {return self.root&&[self valid]&&self.navigationController.topViewController==self&&!self.loading&&!self.sending&&!self.tg99Edit&&[self tg99Writable:kind];}
- (NSDictionary *)tg523Target {
    if(!self.root||![self valid]||!self.dialog)return nil;
    if(self.reply&&![self tg99Row:self.reply])return nil;
    NSMutableDictionary *target=[self.dialog mutableCopy];target[@"tg93Slot"]=self.slot;target[@"tgReplyID"]=@(self.reply?:self.root);if(self.reply)target[@"tg93Top"]=@(self.root);return target;
}
- (void)tg523Attach {
    if(self.tg523Attachments){[self tg523CloseMedia];return;}
    BOOL photos=[self tg523MediaAllowed:@"send_photos"],videos=[self tg523MediaAllowed:@"send_videos"];
    if((!photos&&!videos)||self.presentedViewController||self.tg52Menu)return;
    [self tg523CloseMedia];[self.input resignFirstResponder];
    TGAttachmentPanel *panel=TGSharedAttachmentPanel(self,photos,videos,NO,NO,self.keyboard);self.tg523Attachments=panel;
    __weak TG93DiscussionController *weak=self;
    panel.closed=^{weak.tg523Attachments=nil;};panel.choose=^(NSInteger action,NSURL *asset){if(action==10)[weak tg523Gallery:asset?@[asset]:@[]];};panel.chooseSelection=^(NSArray *urls){[weak tg523Gallery:urls];};
    [self.view addSubview:panel];[panel open];
}
- (void)tg523Gallery:(NSArray *)assets {
    __weak TG93DiscussionController *weak=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.35*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        TG93DiscussionController *c=weak;if(!c.view.window||c.tg52Leaving||c.presentedViewController)return;
        BOOL photos=[c tg523MediaAllowed:@"send_photos"],videos=[c tg523MediaAllowed:@"send_videos"];if(!photos&&!videos)return;
        TGAlbumPicker *picker=[TGAlbumPicker new];picker.photos=photos;picker.videos=videos;picker.initialAssets=assets;
        picker.submit=^(TGAlbumPicker *p,NSArray *items,NSString *caption){
            TG93DiscussionController *o=weak;if(!o||!items.count||items.count>10){[p finish:@"Discussion unavailable"];return;}
            for(NSDictionary *item in items)if(![o tg523MediaAllowed:item[@"video"]?@"send_videos":@"send_photos"]){[p finish:@"Media permission changed"];return;}
            NSMutableDictionary *target=[[o tg523Target] mutableCopy];NSArray *entities=TG97Outgoing(p.caption.attributedText);
            if(!target||entities.count>128){[p finish:@"Invalid discussion or caption"];return;}if(entities.count)target[@"tg97Entities"]=entities;
            NSString *slot=[o.slot copy];uint32_t reply=o.reply,root=o.root;NSString *folder=[p.folder copy];
            NSMutableDictionary *job=TGInlineBeginScoped(slot,target[@"peerKey"],items.count>1?@"Media album":(items.firstObject[@"video"]?@"Video":@"Photo"),caption,p.job,items.count>1,nil,CGSizeZero,0,NO,0,root);
            if(!job){[p finish:@"Too many upload jobs"];return;}
            NSMutableArray *sources=[NSMutableArray array];for(NSDictionary *item in items){NSMutableDictionary *entry=[item mutableCopy];entry[@"kind"]=item[@"video"]?@"video":@"photo";[sources addObject:entry];}
            TGOutboxPrepare(job,target,sources,nil,^(BOOL ok){TG93DiscussionController *x=weak;
                if(!ok||p.job.cancelled||![slot isEqual:TGForwardSlot()]||tg_auth_store_disabled()){TGOutboxRemove(job);[TGInlineJobs() removeObjectIdenticalTo:job];TGInlineNotify();[p finish:@"Unable to save upload or cancelled"];return;}
                if(folder)dispatch_async(TGOutboxIO(),^{[[NSFileManager defaultManager] removeItemAtPath:folder error:nil];});p.folder=nil;
                if(x.root==root&&x.reply==reply){x.reply=0;[x tg524SaveDraft];[x updateControls];}
                void (^closed)(void)=p.closed;p.closed=nil;[p dismissViewControllerAnimated:TGThemeMotion() completion:closed];
                TGOutboxRun(job,^{TG93DiscussionController *c=weak;if([c valid]&&c.root==root)[c refresh];});
            });
        };
        UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:picker];nav.modalPresentationStyle=UIModalPresentationFormSheet;[c presentViewController:nav animated:YES completion:nil];
    });
}
- (void)tg523StickerTap {
    if(self.tg523Stickers){[self tg523CloseMedia];[self.input becomeFirstResponder];return;}
    if((![self tg523MediaAllowed:@"send_stickers"]&&![self tg523MediaAllowed:@"send_gifs"])||self.presentedViewController||self.tg52Menu)return;
    [self tg523CloseMedia];[self.input resignFirstResponder];TGStickerPanel *panel=[TGStickerPanel new];panel.slot=self.slot;panel.dialog=self.dialog;panel.canStickers=[self tg523MediaAllowed:@"send_stickers"];panel.canGIFs=[self tg523MediaAllowed:@"send_gifs"];__weak TG93DiscussionController *weak=self;
    panel.selected=^(NSDictionary *doc){[weak tg523SendSticker:doc];};panel.closed=^{[weak tg523CloseMedia];};self.tg523Stickers=panel;TGSharedMountStickerPanel(self,panel,^{[self.view setNeedsLayout];[self.view layoutIfNeeded];});
}
- (void)tg523SendSticker:(NSDictionary *)document {
    if(![self tg523MediaAllowed:document[@"tg37GIFKind"]?@"send_gifs":@"send_stickers"])return;NSDictionary *target=[self tg523Target];if(!target)return;
    uint32_t reply=self.reply;self.sending=YES;[self updateControls];__weak TG93DiscussionController *weak=self;
    TGStickerSend(document,target,[target[@"tgReplyID"] unsignedIntValue],self.slot,^(NSString *error){TG93DiscussionController *c=weak;if(!c||![c valid])return;c.sending=NO;if(!error&&c.reply==reply)c.reply=0;[c updateControls];if(error)[c setThreadStatus:error];else{[c setThreadStatus:@""];[c tg523CloseMedia];[c refresh];}});
}
@end

@interface TGPhotoComposeController : UIViewController <UITextFieldDelegate>
@property(nonatomic,strong) UIImage *photo;
@property(nonatomic,strong) NSURL *fileURL;
@property(nonatomic) NSUInteger fileSize;
@property(nonatomic,copy) NSDictionary *videoInfo;
@property(nonatomic,strong) UIImage *videoThumbnail;
@property(nonatomic,strong) UIButton *videoPlay;
@property(nonatomic,strong) NSData *jpeg;
@property(nonatomic,strong) UIImageView *preview;
@property(nonatomic,strong) TG97Composer *caption;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,strong) UIProgressView *bar;
@property(nonatomic,strong) UIBarButtonItem *sendItem,*closeItem;
@property(nonatomic,strong) NSProgress *job;
@property(nonatomic) BOOL committed,busy;
@property(nonatomic,copy) void (^sendPhoto)(TGPhotoComposeController *);
@property(nonatomic,copy) void (^closed)(void);
- (void)finish:(NSString *)error;
@end
@implementation TGPhotoComposeController
- (void)viewDidLoad {
    [super viewDidLoad];self.title=self.videoInfo?@"Send video":self.fileURL?@"Send file":@"Send photo";TGThemeApplyChrome(self);self.view.backgroundColor=TGThemeColor(@"surface");
    self.closeItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(close)];self.navigationItem.leftBarButtonItem=self.closeItem;
    self.sendItem=[[UIBarButtonItem alloc]initWithImage:TGContextIcon(@"composer send") style:UIBarButtonItemStyleDone target:self action:@selector(send)];self.sendItem.accessibilityLabel=self.title;self.sendItem.enabled=NO;self.navigationItem.rightBarButtonItem=self.sendItem;
    self.caption=[TG97Composer new];self.caption.layer.cornerRadius=7;self.caption.accessibilityLabel=@"Add a caption";self.caption.font=[UIFont systemFontOfSize:TGThemeFontSize()];self.caption.textColor=TGThemeColor(@"text");self.caption.backgroundColor=TGThemeColor(@"pressed");self.caption.autocorrectionType=[[NSUserDefaults standardUserDefaults] boolForKey:@"TGComposerAutoCorrection"]?UITextAutocorrectionTypeDefault:UITextAutocorrectionTypeNo;self.caption.keyboardAppearance=TGThemeIsDark()?UIKeyboardAppearanceDark:UIKeyboardAppearanceDefault;self.caption.returnKeyType=UIReturnKeyDone;[self.view addSubview:self.caption];
    self.preview=[UIImageView new];self.preview.contentMode=UIViewContentModeScaleAspectFit;self.preview.clipsToBounds=YES;[self.view addSubview:self.preview];
    self.status=[UILabel new];self.status.font=[UIFont systemFontOfSize:13];self.status.textColor=TGThemeColor(@"secondary");self.status.textAlignment=NSTextAlignmentCenter;self.status.numberOfLines=2;self.status.text=@"Preparing photo…";[self.view addSubview:self.status];
    self.bar=[[UIProgressView alloc]initWithProgressViewStyle:UIProgressViewStyleDefault];self.bar.hidden=YES;[self.view addSubview:self.bar];
    if(self.videoInfo){if([self.videoInfo[@"round"] boolValue]){self.title=@"Send video note";self.caption.hidden=YES;}self.preview.image=self.videoThumbnail;self.videoThumbnail=nil;self.videoPlay=[UIButton buttonWithType:UIButtonTypeSystem];[self.videoPlay setTitle:@"Play video" forState:UIControlStateNormal];self.videoPlay.backgroundColor=TGThemeColor(@"surface");self.videoPlay.layer.cornerRadius=18;[self.videoPlay addTarget:self action:@selector(playVideo) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:self.videoPlay];self.status.text=[NSString stringWithFormat:@"%.1f s · %@ × %@ · %.2f MiB",[self.videoInfo[@"duration"] doubleValue],self.videoInfo[@"width"],self.videoInfo[@"height"],self.fileSize/1048576.0];self.sendItem.enabled=self.fileSize>0;return;}
    if(self.fileURL){self.preview.image=TGContextIcon(@"document");self.preview.tintColor=TGThemeColor(@"accent");self.preview.contentMode=UIViewContentModeCenter;self.status.text=[NSString stringWithFormat:@"%@ · %.2f MiB",self.fileURL.lastPathComponent,self.fileSize/1048576.0];self.sendItem.enabled=self.fileSize>0;return;}
    UIImage *source=self.photo;self.photo=nil;__weak TGPhotoComposeController *weakSelf=self;
    dispatch_async(TGSharedMediaPreparationQueue(),^{@autoreleasepool{
        UIImage *small=nil;NSData *jpeg=TGSharedPreparePhoto(source,&small);
        dispatch_async(dispatch_get_main_queue(),^{TGPhotoComposeController *c=weakSelf;if(!c)return;if(!jpeg.length||jpeg.length>TGU_MAX_PHOTO){c.status.text=@"Photo preparation failed or image too large";return;}c.jpeg=jpeg;c.preview.image=small;c.status.text=[NSString stringWithFormat:@"JPEG · %.0f KiB",jpeg.length/1024.0];c.sendItem.enabled=YES;});
    }});
}
- (void)viewDidLayoutSubviews {[super viewDidLayoutSubviews];CGFloat w=self.view.bounds.size.width,h=self.view.bounds.size.height,t=self.topLayoutGuide.length+12;self.caption.frame=CGRectMake(16,t,MAX(0,w-32),40);self.preview.frame=CGRectMake(16,t+52,MAX(0,w-32),MAX(0,h-t-118));self.videoPlay.frame=CGRectMake(MAX(0,(w-120)/2),MAX(t+52,CGRectGetMidY(self.preview.frame)-18),120,36);if([self.videoInfo[@"round"] boolValue]){CGFloat side=MIN(self.preview.bounds.size.width,self.preview.bounds.size.height);self.preview.frame=CGRectMake((w-side)/2,t+52,side,side);self.preview.layer.cornerRadius=side/2;}self.status.frame=CGRectMake(16,MAX(t+52,h-60),MAX(0,w-32),36);self.bar.frame=CGRectMake(24,MAX(t+52,h-18),MAX(0,w-48),4);}
- (void)playVideo {if(self.busy||self.presentedViewController||!self.fileURL)return;AVPlayerViewController *player=[AVPlayerViewController new];player.player=[AVPlayer playerWithURL:self.fileURL];[self presentViewController:player animated:YES completion:^{[player.player play];}];}
- (BOOL)textFieldShouldReturn:(UITextField *)field{[field resignFirstResponder];return YES;}
- (void)send {if(self.busy||(!self.jpeg.length&&!self.fileSize))return;if([self.caption.text lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096){self.status.text=@"Caption exceeds 4096 bytes";return;}[self.caption resignFirstResponder];self.busy=YES;self.videoPlay.enabled=NO;self.caption.editable=NO;self.sendItem.enabled=NO;self.bar.hidden=NO;self.job=[NSProgress progressWithTotalUnitCount:(self.fileURL?self.fileSize:self.jpeg.length)];self.status.text=@"Uploading…";if(self.sendPhoto)self.sendPhoto(self);else [self finish:@"Chat unavailable"];}
- (void)close {if(self.busy){if(!self.committed){[self.job cancel];self.closeItem.enabled=NO;self.status.text=@"Cancelling…";}return;}[self dismiss];}
- (void)dealloc {NSString *dir=[self.fileURL.path stringByDeletingLastPathComponent];if(([dir.lastPathComponent hasPrefix:@"TGOriginal-"]||[dir.lastPathComponent hasPrefix:@"TGVideoUpload-"])&&[[dir.stringByDeletingLastPathComponent stringByStandardizingPath] isEqualToString:[NSTemporaryDirectory() stringByStandardizingPath]])[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];}
- (void)dismiss {void (^done)(void)=self.closed;self.closed=nil;[self dismissViewControllerAnimated:YES completion:done];}
- (void)finish:(NSString *)error {self.busy=NO;self.closeItem.enabled=YES;self.caption.editable=YES;if(!error){[self dismiss];return;}self.status.text=error;self.sendItem.enabled=NO; // no automatic retry, especially after uncertain commit
    self.bar.hidden=YES;}
@end

@interface TGAMCommandPanel : UIView <UITableViewDataSource,UITableViewDelegate>
@property(nonatomic,strong) UITableView *list;
@property(nonatomic,copy) NSArray *items;
@property(nonatomic,copy) void (^choose)(NSDictionary *);
- (void)applyItems:(NSArray *)items;
- (void)applyTheme;
@end
@implementation TGAMCommandPanel
- (instancetype)initWithFrame:(CGRect)frame {if((self=[super initWithFrame:frame])){self.clipsToBounds=YES;_list=[[UITableView alloc]initWithFrame:self.bounds style:UITableViewStylePlain];_list.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;_list.rowHeight=48;_list.estimatedRowHeight=0;_list.dataSource=self;_list.delegate=self;_list.keyboardDismissMode=UIScrollViewKeyboardDismissModeNone;_list.scrollsToTop=NO;_list.tableFooterView=[UIView new];[self addSubview:_list];[self applyTheme];}return self;}
- (void)applyTheme {self.backgroundColor=TGThemeColor(@"surface");TGThemeTable(self.list);self.list.backgroundColor=TGThemeColor(@"surface");[self.list reloadData];}
- (void)applyItems:(NSArray *)items {if([self.items isEqualToArray:items])return;self.items=[items copy];[self.list reloadData];[self.list setContentOffset:CGPointZero animated:NO];}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section {(void)t;(void)section;return self.items.count;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"TGAMCommand"];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"TGAMCommand"];TGThemeCell(c);NSDictionary *r=self.items[p.row];c.textLabel.text=[@"/" stringByAppendingString:r[@"command"]];c.textLabel.textColor=TGThemeColor(@"accent");c.textLabel.font=[UIFont systemFontOfSize:15];c.detailTextLabel.text=r[@"description"];c.detailTextLabel.font=[UIFont systemFontOfSize:12];c.detailTextLabel.textColor=TGThemeColor(@"secondary");return c;}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {[t deselectRowAtIndexPath:p animated:NO];if(p.row<(NSInteger)self.items.count&&self.choose)self.choose(self.items[p.row]);}
@end

@interface TGAMMultiVoteController : UITableViewController
@property(nonatomic,copy) NSArray *items;
@property(nonatomic,strong) NSMutableIndexSet *selected;
@property(nonatomic,copy) void (^submit)(NSArray *);
@end
@implementation TGAMMultiVoteController
- (void)viewDidLoad {[super viewDidLoad];self.selected=[NSMutableIndexSet indexSet];for(NSUInteger i=0;i<self.items.count;i++)if([self.items[i][@"chosen"] boolValue])[self.selected addIndex:i];self.tableView.rowHeight=48;TGThemeApplyChrome(self.navigationController);TGThemeTable(self.tableView);self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancel)];self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Vote" style:UIBarButtonItemStyleDone target:self action:@selector(vote)];self.navigationItem.rightBarButtonItem.enabled=self.selected.count>0;}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section {(void)t;(void)section;return self.items.count;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"TGAMMulti"];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"TGAMMulti"];TGThemeCell(c);NSDictionary *r=self.items[p.row];c.textLabel.text=r[@"text"];c.detailTextLabel.text=r[@"voters"]?[NSString stringWithFormat:@"%@ votes",r[@"voters"]]:@"";c.accessoryType=[self.selected containsIndex:p.row]?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;return c;}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {[t deselectRowAtIndexPath:p animated:NO];if(p.row>=(NSInteger)self.items.count)return;if([self.selected containsIndex:p.row])[self.selected removeIndex:p.row];else [self.selected addIndex:p.row];self.navigationItem.rightBarButtonItem.enabled=self.selected.count>0;[t reloadRowsAtIndexPaths:@[p] withRowAnimation:UITableViewRowAnimationNone];}
- (void)cancel {self.submit=nil;[self dismissViewControllerAnimated:YES completion:nil];}
- (void)vote {if(!self.selected.count)return;NSMutableArray *options=[NSMutableArray new];[self.selected enumerateIndexesUsingBlock:^(NSUInteger idx,BOOL *stop){(void)stop;[options addObject:self.items[idx][@"option"]];}];void (^done)(NSArray *)=[self.submit copy];self.submit=nil;[self dismissViewControllerAnimated:YES completion:^{if(done)done(options);}];}
@end

@interface TGConversationController ()
    <UITableViewDataSource,
     UITableViewDelegate,
     UITextViewDelegate, UISearchBarDelegate, UIGestureRecognizerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate, AVCaptureFileOutputRecordingDelegate>
@property(nonatomic) BOOL tg5315HistoryStarted;
@property(nonatomic) NSUInteger tg110HistoryGeneration;
@property(nonatomic) uint32_t tg53119ClearFloor;
@property(nonatomic) CFTimeInterval tg110HistoryRequestedAt;
@property(nonatomic) BOOL tg110InitialPresentation;
- (NSRange)tg110AlbumRangeAt:(NSUInteger)index rows:(NSArray *)source;
- (NSDictionary *)tg110DisplayRowAt:(NSUInteger)index rows:(NSArray *)rows;
- (CGFloat)tg110HeightForDisplayRow:(NSDictionary *)message width:(CGFloat)width;
- (void)tg111CommitCachedHistory:(NSArray *)rows;

@property(nonatomic) CFTimeInterval tg5315OpenAt;
@property(nonatomic,strong) TGSharedChatBar *sharedBar;
@property(nonatomic,copy) NSString *tgHeaderAvatarKey;
@property(nonatomic,strong) UIImage *tgHeaderAvatarImage;
@property(nonatomic,strong) NSDictionary *tgHeaderFull;
@property(nonatomic,strong) UIBarButtonItem *tgHeaderMoreItem;
@property(nonatomic) BOOL tg91ScreenshotNotice,tg91EditChecking;
@property(nonatomic,weak) TGContextMenu *tgHeaderContextMenu;
@property(nonatomic,strong) UIBarButtonItem *tgHeaderProfileItem;
@property(nonatomic,strong) UIView *tgHeaderProfileView;
@property(nonatomic,strong) UIView *tgHashtagStrip;
@property(nonatomic,strong) TGAMCommandPanel *tgAMCommandsPanel;
@property(nonatomic) BOOL tgAMBusy,tg89Scheduling;
@property(nonatomic,strong) NSMutableArray *tgAMDeferredPollEvents;
- (void)tgAMApplyPollEvents:(NSArray *)events;
- (void)tgAMReschedule:(uint32_t)mid;
- (void)tgAMScheduleComposer;
- (void)tg89SendPress:(UILongPressGestureRecognizer *)gesture;
- (void)tg89SendOptions;
- (BOOL)tg89AccessibleSendOptions:(UIAccessibilityCustomAction *)action;
- (void)tg89ScheduleEditorForID:(uint32_t)mid date:(uint32_t)date;
- (void)tgAMPollComposer;
- (void)tgAMScheduledQueue;
- (void)tgAMPollMenu:(uint32_t)mid;
- (void)tgAMPerform:(NSString *)operation parameters:(NSDictionary *)parameters;
- (BOOL)tgAMCanSend:(NSString *)kind;
- (void)tgAMScheduleAction:(NSDictionary *)row;
- (void)tg88ScheduleVerified:(NSDictionary *)row;
- (TGAdvancedChoiceController *)tgPresentChoices:(NSString *)title rows:(NSArray *)rows footer:(NSString *)footer choose:(void (^)(NSDictionary *))choose;
@property(nonatomic,copy) NSArray *tgHashtagButtons,*tgHashtagChoices,*tgHashtagRecent;
@property(nonatomic,copy) NSString *tgHashtagSlot;
@property(nonatomic) NSRange tgHashtagPrefixRange;
- (void)tgHeaderLayout;
- (void)tgHeaderSuspend;
- (void)tgHashtagOpen:(NSString *)tag;
- (void)tgHashtagRememberText:(NSString *)text;
- (void)tgHashtagUpdateSuggestions;
- (void)tgSearchMessages;
- (void)tgSearchBeginWithTag:(NSString *)tag;
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text;
- (void)tgHeaderMenu;
- (void)tg33SendMessageSilent:(BOOL)silent;
- (void)tgUpdateTypingTitle;
- (void)tgForwardTargets:(NSArray *)targets index:(NSUInteger)index source:(NSDictionary *)source ids:(NSArray *)ids slot:(NSString *)slot successes:(NSUInteger)successes failures:(NSMutableArray *)failures;
@property(nonatomic) BOOL tgSearchActive,tgSearchRunning,tgSearchQueued,tgSearchMore,tgSearchFailed,tgSearchDebouncing,tgSearchHashtag;
@property(nonatomic) NSUInteger tgSearchGeneration,tgSearchTotal;
@property(nonatomic) NSInteger tgSearchIndex;
@property(nonatomic) BOOL tg91OlderPending;
@property(nonatomic) NSUInteger tg91EmptyPages;
@property(nonatomic,strong) NSCache *tg91MatchCache;
@property(nonatomic) uint32_t tgSearchCursor,tgSearchJumpID;
@property(nonatomic,copy) NSString *tgSearchQuery;
@property(nonatomic,strong) NSMutableArray *tgSearchIDs;
@property(nonatomic,strong) UISearchBar *tgSearchBar;
@property(nonatomic,strong) UIView *tgSearchControls;
@property(nonatomic,strong) UIButton *tgSearchOlder,*tgSearchNewer,*tgSearchRetry;
@property(nonatomic,strong) UILabel *tgSearchCount;
@property(nonatomic,copy) NSArray *tgSearchSavedItems;
- (void)tgSearchClose;
- (void)tgSearchUpdateControls;
- (void)tgSearchFetch:(BOOL)more;
- (void)tg91SeedLocal;
- (BOOL)tg91Matches:(NSString *)text;
- (void)tgSearchGo:(NSInteger)index;
- (void)tgSearchRefreshVisible;
- (void)tgSearchTheme;
@property(nonatomic) BOOL tgForwardPickerActive;
@property(nonatomic,strong) UIButton *tgLatestButton;
@property(nonatomic,strong) UILabel *tgLatestBadge;
@property(nonatomic,strong) CAShapeLayer *tgLatestArrow;
@property(nonatomic,strong) UIView *tgPinnedBar;
@property(nonatomic,strong) UIButton *tgPinnedPreview;
@property(nonatomic,strong) UILabel *tgPinnedTitle,*tgPinnedText;
@property(nonatomic,copy) NSArray *tgPins;
@property(nonatomic) NSUInteger tgPinIndex,tgPinsGeneration;
@property(nonatomic) BOOL tgHistoryFailed,tgHistoryApplying,tgPinAdvance,tgPinNextPage,tgOlderIntent;
@property(nonatomic,weak) UIView *tgPinFlash;
@property(nonatomic) BOOL tgReplyNavigation;
@property(nonatomic) uint32_t tgReplyFlashID;
@property(nonatomic) CFTimeInterval tgReplyFlashUntil;
@property(nonatomic) NSUInteger tgReplyFlashGeneration;
- (void)tgOpenReplyMessage:(NSDictionary *)row;
- (void)tgClearReplyFlash;
- (void)tgApplyReplyFlash:(TGMessageCell *)cell atRow:(NSUInteger)row;
- (void)tgStartReplyFlash:(uint32_t)mid;
- (void)tgAutoOlder;
- (void)tgFinishPinAtRow:(NSUInteger)row;
@property(nonatomic) uint32_t tgPinJumpID;
@property(nonatomic) BOOL tgDetachedHistory,tgNewerMore,tgNewerFailed;
@property(nonatomic) CGFloat tgLastScrollY;
@property(nonatomic,copy) NSArray *tgDetachedPending;
@property(nonatomic) NSUInteger tgWindowGeneration;
- (void)tgReturnToLatest;
- (void)tgReturnToLatestThenSend:(BOOL)send;
- (void)tgAutoNewer;
- (void)tgInstallWindow:(NSArray *)rows detached:(BOOL)detached older:(BOOL)older;
@property(nonatomic) BOOL tgPinsBusy,tgPinsDirty,tgPinsMore,tgPinsFromServer;
@property(nonatomic) NSTimeInterval tgPinsLastFetch;
@property(nonatomic) NSTimeInterval tgPinsRetryAfter;
@property(nonatomic,weak) TGAdvancedChoiceController *tgPinnedPicker;
@property(nonatomic,strong) NSMutableDictionary *tgDeferredReactions;
@property(nonatomic) BOOL tg71FlushScheduled;
@property(nonatomic,strong) NSDictionary *tg72Intent;
@property(nonatomic,copy) NSString *tgReactionAvatarRequestedKey;
@property(nonatomic,copy) NSString *tgAdvancedSlot;
@property(nonatomic) BOOL tg24Removed;
@property(nonatomic) BOOL tgMentionBusy;
@property(nonatomic) uint32_t tg92PendingPost;
@property(nonatomic,strong) UIView *tg23PreviewPanel;
@property(nonatomic,strong) UILabel *tg23PreviewTitle,*tg23PreviewDetail;
@property(nonatomic,strong) UIButton *tg23PreviewClose;
@property(nonatomic,copy) NSString *tg23Candidate,*tg23Suppressed;
@property(nonatomic) NSUInteger tg23PreviewGeneration;
@property(nonatomic) BOOL tg23PreviewBusy,tg23PreviewPending;
@property(nonatomic) NSUInteger tg23PreviewRetries;
- (void)tg23PreviewChanged;
- (void)tg23SchedulePreview;
- (void)tg23StartPreview;
- (void)tg23CancelPreview;
- (BOOL)tg23PreviewVisible;
- (void)tg23PreviewTheme;
- (void)tg23InvalidatePreview;
- (void)tg92OpenURL:(NSString *)raw;
- (void)tg92ResolveName:(NSString *)name post:(uint32_t)post;
@property(nonatomic,strong) NSCache *tgMentionCache;
- (void)tgSyncInlineUploads:(NSNotification *)note;
- (NSRange)tgAlbumRangeAt:(NSUInteger)index;
- (NSUInteger)tgAlbumHead:(NSUInteger)index;
- (NSDictionary *)tgDisplayRowAt:(NSUInteger)index;
- (void)tgReloadAlbumPresentationAt:(NSUInteger)index;
- (void)tgInlineAction:(NSDictionary *)row;
- (void)tgUpdateLatestButton;
- (void)tgApplyAdvancedAppearance;
- (void)tgMaybeRefreshPins;
- (void)tgApplyAdvancedEvents:(NSArray *)events;
- (void)tgContinuePinJump;
@property(nonatomic,copy) NSArray *tgAllowedReactions;
@property(nonatomic,copy) NSDictionary *tg75CustomPolicy;
@property(nonatomic) BOOL tgPolicyBusy,tgMuteBusy;
@property(nonatomic) NSTimeInterval tgPolicyAt;
@property(nonatomic) NSUInteger tgPolicyGeneration;
@property(nonatomic) BOOL tg523PolicyPending;
@property(nonatomic,strong) NSNumber *tgMuteUntil;
@property(nonatomic,strong) UIButton *tgChannelAction;
- (BOOL)tgReadOnlyComposer;
- (BOOL)tgBroadcastReadOnly;
- (NSArray *)tgReactionOptions;
- (void)tgRefreshChatPolicy;
- (void)tgChannelMuteTap;
- (void)tgShowReactionPicker:(NSDictionary *)row;
- (void)tgSetReaction:(id)emoji message:(uint32_t)mid;
- (void)tgSetPin:(uint32_t)mid unpin:(BOOL)unpin local:(BOOL)local;
- (BOOL)tgMergeAdvancedOnly:(NSArray *)rows;
@property(nonatomic,strong) NSTimer *tgPhotoTimer;
@property(nonatomic,strong) NSMutableSet *tgSelectedIDs;
@property(nonatomic,copy) NSArray *tgSavedRightItems;
@property(nonatomic,strong) UIView *tgSelectionBar;
@property(nonatomic,strong) UIButton *tgSelectionForward;
@property(nonatomic,strong) UIButton *tgSelectionDelete;
@property(nonatomic,strong) UILabel *tgSelectionCount;
@property(nonatomic,strong) UIView *tgAudioBar;
@property(nonatomic,copy) NSNumber *tgExpandedRoundID;
@property(nonatomic) BOOL tgRoundGeometryApplying;
@property(nonatomic) BOOL tgRoundBarMode;
@property(nonatomic) BOOL tgAudioBarVisible;
@property(nonatomic) BOOL tgRoundRefreshPending;
@property(nonatomic,strong) UILabel *tgAudioLabel;
@property(nonatomic,strong) UILabel *tgAudioDetail;
@property(nonatomic,strong) UIView *tgAudioProgressTrack;
@property(nonatomic,strong) UIView *tgAudioProgressFill;
@property(nonatomic,strong) UIButton *tgAudioToggleButton;
@property(nonatomic,strong) UIButton *tgAudioRateButton;
@property(nonatomic) CGFloat tgAudioProgressFraction;
@property(nonatomic,assign) double tgTypingAt;
@property(nonatomic,assign) BOOL tgTypingActive;
@property(nonatomic,assign) BOOL tgReadVisibleNow;
@property(nonatomic,assign) BOOL tgServerHistory;
@property(nonatomic,assign) BOOL tg53116Resync;
@property(nonatomic,assign) uint32_t tgReadCandidate;
@property(nonatomic,assign) double tgReadCandidateAt;
@property(nonatomic,assign) double tgReadAttemptAt;
@property(nonatomic,assign) uint32_t tgReplyID;
@property(nonatomic,copy) NSString *tgReplyText;
@property(nonatomic,copy) NSString *tgReplyAuthor;
@property(nonatomic,strong) UIView *tgReplyPanel,*tgReplyLine;
@property(nonatomic,strong) UILabel *tgReplyTitleLabel,*tgReplyBodyLabel;
@property(nonatomic,strong) UIButton *tgReplyClose,*tgReplyJump;
@property(nonatomic,strong) UIPanGestureRecognizer *tgReplyPan;
@property(nonatomic,strong) TGNativeMessageMenu *tgNativeMenu;
@property(nonatomic) BOOL tgBotBusy,tgBotBlocked,tgBotUnblockBusy;
- (NSRange)tgBotCommandPrefix;
- (void)tgBotUnblockTap;
@property(nonatomic,copy) NSArray *tgBotCommands;
@property(nonatomic,strong) UIView *tgBotReplyPanel;
@property(nonatomic,copy) NSArray *tgBotReplyItems;
@property(nonatomic) uint32_t tgBotReplyID,tgBotUsedReplyID;
@property(nonatomic,copy) NSDictionary *tgBotReplyMarkup;
- (NSDictionary *)tgBotLatestReply;
- (void)tgBotShowReply;
- (void)tgBotCloseReply;
- (void)tgBotValidateReply;
- (void)tgBotReplyTap:(UIButton *)sender;
- (void)tgBotCommandsMenu;
- (void)tgBotInsertCommand:(NSString *)command;
- (void)tgBotSetBusy:(BOOL)busy;
- (void)tgBotMenu:(uint32_t)mid;
- (void)tgBotChoose:(NSDictionary *)button message:(uint32_t)mid;
- (void)tgBotConfirmURL:(NSString *)raw;
@property(nonatomic) BOOL tgMenuScrollEnabled;
@property(nonatomic) BOOL tg112MenuOwnsScroll;
@property(nonatomic) NSUInteger tg112LastScrollFlags;
@property(nonatomic) BOOL tg112HasScrollSample;
- (void)tg112SavedScrollState;
- (void)tg112SavedPan:(UIPanGestureRecognizer *)pan;
@property(nonatomic) BOOL tgKeyboardTransition,tgMenuRestoreKeyboard,tgLeaving;
@property(nonatomic) NSUInteger tgKeyboardGeneration;
@property(nonatomic) CGFloat tgMeasuredInputWidth;
@property(nonatomic,copy) NSString *tgMeasuredInputText;
@property(nonatomic,weak) TGMessageCell *tgMenuSourceCell;
@property(nonatomic) uint32_t tgMenuSourceID;
- (void)tgOpenPendingMenu;
- (void)tgApplyCorrectionPreference;
@property(nonatomic) CGPoint tgMenuOffset;
@property(nonatomic) CGRect tgMenuTableFrame;
@property(nonatomic,strong) NSMutableArray *tgMenuDeferredEvents;
@property(nonatomic,weak) TGMessageCell *tgReplyDragCell;
@property(nonatomic) uint32_t tgReplyDragID;
@property(nonatomic,weak) TGMessageCell *tgReplyTouchCell;
@property(nonatomic) uint32_t tgReplyTouchID;
@property(nonatomic) uint32_t tgReplyTouchTargetID,tgReplyDragTargetID;
- (void)tgReplyApply:(NSDictionary *)row focus:(BOOL)focus;
- (void)tgReplyClear;
- (void)tgReplyTheme;
- (void)tgReplyStopDrag:(BOOL)animated;

@property(nonatomic, strong) NSDictionary *dialog;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) UILabel *stateLabel;
@property(nonatomic, strong) NSMutableArray *messages;
@property(nonatomic, strong) NSMutableSet *seenMessages;
@property(nonatomic, strong) NSCache *heightCache;

@property(nonatomic, strong) UIButton *olderButton;
@property(nonatomic, strong) UIView *composer;
@property(nonatomic, strong) UITextView *input;
@property(nonatomic, strong) UIButton *sendButton;
@property(nonatomic,strong) UIButton *voiceMic,*voiceDelete,*voiceStop,*voiceSend;
@property(nonatomic,strong) UIView *voicePanel;
@property(nonatomic,strong) UILabel *voiceTime,*voiceHint,*voiceLock;
@property(nonatomic,strong) TGAudioWave *voiceWave;
@property(nonatomic,strong) AVAudioRecorder *voiceRecorder;
@property(nonatomic,strong) AVAudioPlayer *voicePlayer;
@property(nonatomic,strong) NSTimer *voiceTimer;
@property(nonatomic,copy) NSString *voiceDir,*voiceSlot;
@property(nonatomic,strong) NSDictionary *voiceTarget;
@property(nonatomic,strong) NSMutableData *voiceLevels;
@property(nonatomic) NSInteger voiceState;
@property(nonatomic) BOOL tgRoundMode;
@property(nonatomic,copy) NSDictionary *roundPendingPlayback;
@property(nonatomic,strong) AVCaptureSession *roundCapture;
@property(nonatomic,strong) AVCaptureMovieFileOutput *roundMovie;
@property(nonatomic,strong) AVCaptureVideoPreviewLayer *roundPreviewLayer;
@property(nonatomic,strong) UIView *roundPreview;
@property(nonatomic,strong) AVPlayer *roundReviewPlayer;
@property(nonatomic,strong) AVPlayerLayer *roundReviewLayer;
@property(nonatomic,strong) id roundReviewEnd;
@property(nonatomic,strong) NSURL *roundSource,*roundCurrentURL;
@property(nonatomic,strong) NSMutableArray *roundSegments;
@property(nonatomic,strong) UIImageView *roundFreeze;
@property(nonatomic,strong) UIButton *roundSwitchButton;
@property(nonatomic,strong) NSMutableDictionary *roundSentThumbs;
@property(nonatomic,strong) NSProgress *roundEncodingProgress;
@property(nonatomic) BOOL roundSwitching,roundFinalizing,roundStarted;
@property(nonatomic) NSUInteger roundSwitchCount;
@property(nonatomic) NSTimeInterval roundCompletedDuration;
@property(nonatomic) UIInterfaceOrientation roundOrientation;
@property(nonatomic,strong) dispatch_queue_t roundQueue;
@property(nonatomic) BOOL roundActive,roundCancelled,roundFinishRequested,roundSendRequested;
@property(nonatomic) NSUInteger roundExportGeneration;
@property(nonatomic,strong) CAShapeLayer *roundRecordRing;
- (void)tgRoundCancel;
- (void)tgRoundReset:(BOOL)removeFile;
- (void)tgOpenRoundCamera;
- (void)tgRoundFinish:(BOOL)send;
- (void)tgRoundLayout;
- (void)tgExportRound:(NSURL *)source segments:(NSArray *)segments thumb:(UIImage *)thumb slot:(NSString *)slot;
- (void)tgRoundSwitch;
- (void)tgRoundFinalizeCapture;
- (void)tgRoundSendCaptured;
- (void)tgRoundRevealReview:(NSUInteger)attempt player:(AVPlayer *)player;
- (void)tgRoundPruneConfirmed:(NSArray *)rows;

@property(nonatomic) CGPoint voiceStart;
@property(nonatomic) NSUInteger voiceGeneration;
@property(nonatomic) NSTimeInterval voiceDuration;
- (void)tgVoiceCancel;
- (void)tgVoiceRefresh;
- (void)tgVoiceLayout;

@property(nonatomic,strong) UIButton *tgAttachButton;
@property(nonatomic,strong) UIButton *tgStickerButton;
@property(nonatomic,strong) TGStickerPanel *tgInlineStickers;
- (void)tgStickerTap;
- (void)tgCloseStickers;
- (void)tgStickerRelayout;
- (void)tgSendSticker:(NSDictionary *)document;
@property(nonatomic,strong) TGAttachmentPanel *tgAttachmentPanel;
- (void)tgPickAlbumAsset:(NSURL *)asset;
- (void)tgPickAlbumAssets:(NSArray *)assets;
- (void)tgPickPhoto:(UIImagePickerControllerSourceType)type;
- (void)tgPickVideo:(UIImagePickerControllerSourceType)type;
@property(nonatomic) BOOL tgOriginalPhoto;
- (void)tgAttachTap;
- (BOOL)tgCanAttach;
- (BOOL)tgCanAttachKind:(NSString *)kind;
- (void)tgExportOriginalPhoto:(NSURL *)assetURL;
- (void)tgPickLocalFile;
- (void)tgPickOriginalPhoto;
- (void)tgPreviewAttachment:(UIImage *)photo file:(NSURL *)url size:(NSUInteger)size;
@property(nonatomic, strong) UILabel *placeholder;
@property(nonatomic,copy) NSString *tgDraftKey;
@property(nonatomic,copy) NSString *tgDraftSlot;
@property(nonatomic) NSUInteger tg28DraftRevision;
@property(nonatomic) BOOL tg28DraftReady,tg28DraftFetching,tg28DraftDirty,tg28DraftSending,tg28DraftApplying,tg28DraftTimerPending;
@property(nonatomic) CFTimeInterval tg28DraftDeadline;
- (void)tg28DraftTimer;
- (void)tg28FetchDraft;
- (void)tg28QueueDraft;
- (void)tg28WriteDraft;
- (void)tg28ReceiveDraft:(NSDictionary *)draft;

@property(nonatomic) CGFloat tgComposerMeasuredHeight;
@property(nonatomic) BOOL tgComposerSendVisible;
@property(nonatomic) uint32_t tgEditID;
@property(nonatomic,copy) NSString *tgEditOriginal,*tgEditSavedDraft;
@property(nonatomic,copy) NSAttributedString *tg98SavedRichDraft;
@property(nonatomic,copy) NSArray *tg98EditOriginalEntities;
@property(nonatomic) BOOL tgEditSubmitting;
- (void)tgBeginEdit:(NSDictionary *)row;
- (void)tg91CheckEdit:(NSDictionary *)row;
- (void)tg91ScreenshotTaken:(NSNotification *)note;
- (void)tgEndEdit;
- (void)tgSubmitEdit;
- (void)tgComposerCancel;
- (void)tgComposerPreview;

@property(nonatomic, assign) BOOL loading;
@property(nonatomic, assign) BOOL sending;
@property(nonatomic,assign) BOOL updateBusy;
@property(nonatomic,assign) BOOL updateDirty;
@property(nonatomic,assign) NSUInteger updateTicks;
@property(nonatomic, assign) BOOL hasMore;
@property(nonatomic, assign) BOOL initialHistoryReady;

@property(nonatomic, assign) uint32_t oldestID;
@property(nonatomic, assign) CGFloat keyboardOverlap;
@property(nonatomic) NSUInteger tgAppearanceRevision;
@property(nonatomic) CGFloat tgAppearanceFont, tgAppearanceSpacing;
@property(nonatomic, assign) CGFloat lastTableWidth;

@end

static inline void TG111ConversationReload(UITableView *table) { double start=TGPerfEnabled()?CACurrentMediaTime():0; TGPerfCountReload(); [table reloadData]; if(start)TGPerfMetric(@"conversation_table_reload_ms",(CACurrentMediaTime()-start)*1000); }
@implementation TGConversationController

- (void)tgApplyAppearance {TGThemeApplyChrome(self);NSUInteger revision=TGThemeRevision();if(self.tgAppearanceRevision==revision)return;[self tgCloseStickers];BOOL geometryChanged=self.tgAppearanceRevision==0||self.tgAppearanceFont!=TGThemeFontSize()||self.tgAppearanceSpacing!=TGThemeSpacing();self.tgAppearanceRevision=revision;self.tgMeasuredInputText=nil;self.tgAppearanceFont=TGThemeFontSize();self.tgAppearanceSpacing=TGThemeSpacing();self.table.indicatorStyle=TGThemeIsDark()?UIScrollViewIndicatorStyleWhite:UIScrollViewIndicatorStyleDefault;UIKeyboardAppearance keyboardStyle=TGThemeIsDark()?UIKeyboardAppearanceDark:UIKeyboardAppearanceDefault;if(self.input.keyboardAppearance!=keyboardStyle){self.input.keyboardAppearance=keyboardStyle;if(self.input.isFirstResponder)[self.input reloadInputViews];}[self.sendButton setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];[self.sendButton setTitleColor:TGThemeColor(@"disabled") forState:UIControlStateDisabled];self.tgAudioBar.backgroundColor=TGThemeColor(@"surface");[self tgMediaBarTheme];TGThemeConversationCanvas(self.view,self.table,self.dialog[@"peerKey"]);[self.sharedBar applyThemeEditing:self.tgEditID!=0];self.stateLabel.textColor=TGThemeColor(@"secondary");if(geometryChanged)[self.heightCache removeAllObjects];if(self.messages.count||[self.table numberOfRowsInSection:0]>0){double reloadStart=CACurrentMediaTime();TG111ConversationReload(self.table);TGPerfMetric(@"conversation_theme_reload_ms",(CACurrentMediaTime()-reloadStart)*1000);}[self tgUpdateSelection];[self tgApplyAdvancedAppearance];[self tgReplyTheme];[self tgVoiceRefresh];[self tgSearchTheme];self.tgHashtagStrip.backgroundColor=TGThemeColor(@"surface");for(UIButton *b in self.tgHashtagButtons)[b setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];[self.tgAMCommandsPanel applyTheme];[self tgUpdateTypingTitle];}


- (void)tg107RecoverVisibleHistory {
    if(self.tgLeaving||!self.view.window||![self tgAdvancedValid]||self.loading||self.updateBusy)return;
    if(!self.initialHistoryReady){self.hasMore=YES;self.tg5315HistoryStarted=NO;[self tg5315StartHistory];}
    else if(!self.tgServerHistory){self.updateDirty=YES;[self tgUpdate:nil];}
}
- (BOOL)tg96MatchesDialog:(NSDictionary *)dialog {return [self tgAdvancedValid]&&[self.dialog[@"peerKey"] isEqual:dialog[@"peerKey"]];}
- (void)tgWallpaper{TGThemeChooseChatWallpaper(self,self.dialog[@"peerKey"]);}
- (instancetype)initWithDialog:
    (NSDictionary *)dialog
{
    self = [super init];

    if (self)
        self.dialog = dialog;

    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    TGPerfBegin(@"conversation_load");self.tg5315OpenAt=CACurrentMediaTime();
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg91ScreenshotTaken:) name:UIApplicationUserDidTakeScreenshotNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgAudioChanged:) name:TGAudioChanged object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgRoundPlaybackChanged:) name:TGRoundPlaybackChanged object:nil];

    self.navigationItem.title =
        self.dialog[@"name"] ?: @"Telegram";

    self.view.backgroundColor =
        [UIColor colorWithRed:.90
                        green:.93
                         blue:.95
                        alpha:1];

    self.automaticallyAdjustsScrollViewInsets = NO;

    self.messages = [NSMutableArray array];
    self.seenMessages = [NSMutableSet set];
    self.heightCache = [NSCache new];
    self.heightCache.countLimit = 2048;

    self.stateLabel = [[UILabel alloc] init];

    self.stateLabel.textAlignment =
        NSTextAlignmentCenter;

    self.stateLabel.numberOfLines = 0;

    self.stateLabel.textColor =
        [UIColor grayColor];

    self.stateLabel.font =
        [UIFont systemFontOfSize:16];

    self.stateLabel.userInteractionEnabled = NO;

    if (!self.dialog) {

        self.stateLabel.text =
            @"Select a conversation";

        [self.view addSubview:self.stateLabel];

        return;
    }

    self.table = [[TG113MessageTable alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.canCancelContentTouches=YES;
    self.table.delaysContentTouches=NO;
    self.table.directionalLockEnabled=NO;
    self.table.alwaysBounceVertical=YES;self.table.scrollEnabled=YES;
    [self.table.panGestureRecognizer addTarget:self action:@selector(tg112SavedPan:)];

    self.table.dataSource = self;
    self.table.delegate = self;

    self.table.backgroundColor =
        self.view.backgroundColor;

    self.table.separatorStyle =
        UITableViewCellSeparatorStyleNone;

    self.table.allowsSelection = NO;
    self.table.estimatedRowHeight = 0;
    self.table.opaque = YES;

    self.table.keyboardDismissMode =
        UIScrollViewKeyboardDismissModeInteractive;

    [self.table
        registerClass:[TGMessageCell class]
        forCellReuseIdentifier:@"Bubble"];

    self.olderButton =
        [UIButton buttonWithType:UIButtonTypeSystem];

    self.olderButton.frame =
        CGRectMake(0, 0, 300, 44);

    [self.olderButton
        setTitle:@"Older messages"
        forState:UIControlStateNormal];

    [self.olderButton
        addTarget:self
        action:@selector(loadHistory)
        forControlEvents:UIControlEventTouchUpInside];

    self.table.tableHeaderView =
        self.olderButton;

    self.table.tableFooterView =
        [[UIView alloc] init];

    [self.view addSubview:self.table];
    [self.view addSubview:self.stateLabel];

    UIButton *more=[UIButton buttonWithType:UIButtonTypeSystem];more.frame=CGRectMake(0,0,44,44);[more setImage:TGContextIcon(@"reaction more") forState:UIControlStateNormal];more.accessibilityLabel=@"More chat actions";[more addTarget:self action:@selector(tgHeaderMenu) forControlEvents:UIControlEventTouchUpInside];
    self.tgHeaderMoreItem=[[UIBarButtonItem alloc]initWithCustomView:more];
    UIButton *search=[UIButton buttonWithType:UIButtonTypeSystem];search.frame=CGRectMake(0,0,44,44);[search setImage:TGContextIcon(@"header search") forState:UIControlStateNormal];search.accessibilityLabel=@"Search this chat";[search addTarget:self action:@selector(tgSearchMessages) forControlEvents:UIControlEventTouchUpInside];
    self.navigationItem.rightBarButtonItems=@[self.tgHeaderMoreItem,[[UIBarButtonItem alloc]initWithCustomView:search]];
    self.hasMore = YES;

    [self setupComposer];
    [self tgSetupAdvanced];
    double draftStart=CACurrentMediaTime();[self tgRestoreDraft];
    TGPerfMetric(@"conversation_draft_restore_ms",(CACurrentMediaTime()-draftStart)*1000);
    UILongPressGestureRecognizer *press=[[TG115MessagePress alloc] initWithTarget:self action:@selector(tgMessagePress:)];
    press.delegate=self;press.minimumPressDuration=.45;press.allowableMovement=5;press.cancelsTouchesInView=YES;press.delaysTouchesBegan=NO;press.delaysTouchesEnded=NO;
    [self.table addGestureRecognizer:press];
    self.tgReplyPan=[[TG115ReplyPan alloc]initWithTarget:self action:@selector(tgReplySwipe:)];
    self.tgReplyPan.delegate=self;self.tgReplyPan.maximumNumberOfTouches=1;self.tgReplyPan.cancelsTouchesInView=YES;self.tgReplyPan.delaysTouchesBegan=NO;self.tgReplyPan.delaysTouchesEnded=NO;
    [self.table addGestureRecognizer:self.tgReplyPan];
    TG114RegisterTable(self.table,self.tgReplyPan,press);
    // Native scroll must never wait for a message-only recognizer to fail.
    // Only this pair may recognize together; reply remains direction-gated.
    // A stationary long press must not wait for a pan to fail on touch-up.
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgUpdate:) name:TGUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg53119HistoryCleared:) name:TGCMHistoryCleared object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg24DialogChanged:) name:TG24DialogChanged object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgReadChanged:) name:TGReadStateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgVoiceReceiptChanged:) name:TGVoiceReceiptNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgSyncInlineUploads:) name:TGInlineUploadChanged object:nil];
    TGReadSeed(self.dialog);
    self.stateLabel.text=@"Loading messages...";
    TGPerfMetric(@"conversation_setup_ms",(CACurrentMediaTime()-self.tg5315OpenAt)*1000);
}
// Present cached rows immediately; UIKit requests exact heights using the shared geometry cache.
- (void)tg5315StartHistory {
    if(self.tg5315HistoryStarted||!self.dialog||![self tgAdvancedValid])return;
    self.tg5315HistoryStarted=YES;
    NSUInteger generation=++self.tg110HistoryGeneration;self.tg110HistoryRequestedAt=CACurrentMediaTime();
    TGPerfMetric(@"conversation_appear_ms",(CACurrentMediaTime()-self.tg5315OpenAt)*1000);
    __weak TGConversationController *cacheSelf=self;
    TGCacheRead([([self.dialog[@"peerKey"] hasPrefix:@"channel:"]&&![self.dialog[@"peer"][@"megagroup"] boolValue]?@"history:v5198-comments:":@"history:v5198:") stringByAppendingString:self.dialog[@"peerKey"]?:@""],^(NSArray *rows){
        TGConversationController *c=cacheSelf;
        if(!c||generation!=c.tg110HistoryGeneration||c.tgLeaving||![c tgAdvancedValid]||c.initialHistoryReady||c.loading)return;
        if(!c.view.window){c.tg5315HistoryStarted=NO;return;}
        if(!rows.count){[c loadHistory];return;}
        NSMutableArray *valid=[NSMutableArray arrayWithCapacity:rows.count];NSMutableSet *seen=[c.seenMessages mutableCopy];
        for(NSDictionary *r in rows){NSNumber *mid=r[@"id"];if(!mid.unsignedIntValue||mid.unsignedIntValue<=c.tg53119ClearFloor||[seen containsObject:mid])continue;[seen addObject:mid];[valid addObject:r];}
        if(!valid.count){[c loadHistory];return;}
        [c tg111CommitCachedHistory:[valid copy]];
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,1000*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        TGConversationController *c=cacheSelf;if(c&&generation==c.tg110HistoryGeneration&&!c.tgLeaving&&c.view.window&&[c tgAdvancedValid]&&!c.initialHistoryReady&&!c.loading)[c loadHistory];
    });
}
- (void)tg111CommitCachedHistory:(NSArray *)rows {
    if(self.tgLeaving||!self.view.window||![self tgAdvancedValid]||self.initialHistoryReady||self.loading)return;
    double cacheStart=CACurrentMediaTime();
    for(NSDictionary *r in rows){NSNumber *mid=r[@"id"];if(!mid.unsignedIntValue||[self.seenMessages containsObject:mid])continue;[self.messages addObject:r];[self.seenMessages addObject:mid];if(!self.oldestID||mid.unsignedIntValue<self.oldestID)self.oldestID=mid.unsignedIntValue;}
    self.initialHistoryReady=YES;self.hasMore=YES;self.stateLabel.text=self.messages.count?@"":@"No cached messages";
    self.tg110InitialPresentation=YES;[self updateComposer];
    double reloadStart=CACurrentMediaTime();TG111ConversationReload(self.table);TGPerfMetric(@"conversation_cache_reload_ms",(CACurrentMediaTime()-reloadStart)*1000);
    double scrollStart=CACurrentMediaTime();[self scrollToLatest:NO];
    self.tg110InitialPresentation=NO;[self tgUpdateLatestButton];[self tg112SavedScrollState];
    TGPerfMetric(@"conversation_cache_scroll_ms",(CACurrentMediaTime()-scrollStart)*1000);
    self.updateDirty=YES;[self tgReadTick];[self tgUpdate:nil];[self tgMaybeRefreshPins];TGPerfMetric(@"conversation_cache_commit_ms",(CACurrentMediaTime()-cacheStart)*1000);TGPerfMetric(@"conversation_cache_end_to_end_ms",(CACurrentMediaTime()-self.tg110HistoryRequestedAt)*1000);
}

#pragma mark - Composer

- (void)setupComposer
{
    self.sharedBar=[[TGSharedChatBar alloc] initWithOwner:self send:@selector(sendMessage) attach:@selector(tgAttachTap) sticker:@selector(tgStickerTap) jump:@selector(tgReplyJumpTap) cancel:@selector(tgComposerCancel)];
    self.composer=self.sharedBar.composer;
    self.input=self.sharedBar.input;
    self.placeholder=self.sharedBar.placeholder;
    self.sendButton=self.sharedBar.sendButton;
    UILongPressGestureRecognizer *sendPress=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(tg89SendPress:)];sendPress.minimumPressDuration=.35;sendPress.cancelsTouchesInView=YES;[self.sendButton addGestureRecognizer:sendPress];
    self.sendButton.accessibilityHint=@"Touch and hold for send options.";
    self.sendButton.accessibilityCustomActions=@[[[UIAccessibilityCustomAction alloc]initWithName:@"Send options" target:self selector:@selector(tg89AccessibleSendOptions:)]];
    self.tgReplyPanel=self.sharedBar.tgReplyPanel;
    self.tgReplyLine=self.sharedBar.tgReplyLine;
    self.tgReplyTitleLabel=self.sharedBar.tgReplyTitleLabel;
    self.tgReplyBodyLabel=self.sharedBar.tgReplyBodyLabel;
    self.tgReplyJump=self.sharedBar.tgReplyJump;
    self.tgReplyClose=self.sharedBar.tgReplyClose;
    self.tgAttachButton=self.sharedBar.tgAttachButton;
    self.tgStickerButton=self.sharedBar.tgStickerButton;
    [self tgApplyCorrectionPreference];[self tgVoiceSetup];
    [self.view addSubview:self.composer];
    self.tg23PreviewPanel=[UIView new];self.tg23PreviewPanel.hidden=YES;
    self.tg23PreviewTitle=[UILabel new];self.tg23PreviewTitle.font=[UIFont boldSystemFontOfSize:13];self.tg23PreviewTitle.lineBreakMode=NSLineBreakByTruncatingTail;
    self.tg23PreviewDetail=[UILabel new];self.tg23PreviewDetail.font=[UIFont systemFontOfSize:13];self.tg23PreviewDetail.lineBreakMode=NSLineBreakByTruncatingTail;
    self.tg23PreviewClose=[UIButton buttonWithType:UIButtonTypeSystem];[self.tg23PreviewClose setImage:TGContextIcon(@"composer close") forState:UIControlStateNormal];
    self.tg23PreviewClose.accessibilityLabel=@"Remove link preview";
    [self.tg23PreviewClose addTarget:self action:@selector(tg23CancelPreview) forControlEvents:UIControlEventTouchUpInside];
    for(UIView *v in @[self.tg23PreviewTitle,self.tg23PreviewDetail,self.tg23PreviewClose])[self.tg23PreviewPanel addSubview:v];
    [self.composer addSubview:self.tg23PreviewPanel];[self tg23PreviewTheme];
    [self updateComposer];
}

// Local drafts: captured account namespace prevents cross-account writes.
// Cloud sync of supported main-chat text/reply drafts. Local draft is authoritative
// while edited offline; opening an existing unsynced draft never uploads it silently.
static NSDictionary *TG28LocalDraft(NSString *key){
 if(!key.length)return @{};NSUserDefaults *d=[NSUserDefaults standardUserDefaults];NSString *text=[d stringForKey:key]?:@"";
 NSDictionary *rich=[d dictionaryForKey:[key stringByAppendingString:@".rich"]],*reply=[d dictionaryForKey:[key stringByAppendingString:@".reply"]];
 return @{@"message":text,@"entities":[rich[@"text"] isEqual:text]?(rich[@"entities"]?:@[]):@[],@"reply":reply[@"id"]?:@0};
}
static NSDictionary *TG28RemoteDraft(NSDictionary *d){
 if(d&&![d isKindOfClass:[NSDictionary class]])return nil;
 if(!d||[d[@"_"] isEqual:@"draftMessageEmpty"])return @{@"message":@"",@"entities":@[],@"reply":@0};
 if(![d[@"_"] isEqual:@"draftMessage"]||![d[@"message"] isKindOfClass:[NSString class]]||d[@"media"]||d[@"effect"]||d[@"suggested_post"]||[d[@"no_webpage"] boolValue]||[d[@"invert_media"] boolValue])return nil;
 NSDictionary *reply=d[@"reply_to"];if(reply&&(![reply[@"_"] isEqual:@"inputReplyToMessage"]||reply[@"top_msg_id"]||reply[@"reply_to_peer_id"]||reply[@"quote_text"]||reply[@"monoforum_peer_id"]||reply[@"todo_item_id"]||reply[@"poll_option"]))return nil;
 NSMutableArray *entities=[NSMutableArray new];for(NSDictionary *e in d[@"entities"]?:@[]){if(![TG98Kinds() containsObject:e[@"_"]])return nil;NSMutableDictionary *copy=[e mutableCopy];[copy removeObjectForKey:@"flags"];[entities addObject:copy];}
 return @{@"message":d[@"message"],@"entities":entities,@"reply":reply[@"reply_to_msg_id"]?:@0};
}
- (void)tg28ReceiveDraft:(NSDictionary *)draft {
 if(!self.tgDraftKey.length||self.tgLeaving||self.tgNativeMenu||self.tgKeyboardTransition||self.navigationController.topViewController!=self||self.tg28DraftDirty||self.tg28DraftSending||self.sending||self.tgEditID||![self tgAdvancedValid])return;
 NSDictionary *remote=TG28RemoteDraft(draft);self.tg28DraftReady=remote!=nil;if(!remote)return;
 NSDictionary *local=TG28LocalDraft(self.tgDraftKey);NSString *key=[self.tgDraftKey stringByAppendingString:@".cloud"];NSDictionary *synced=[[NSUserDefaults standardUserDefaults] dictionaryForKey:key];
 BOOL empty=![local[@"message"] length]&&![local[@"reply"] unsignedIntValue];
 if(!TG28DraftMayApply(empty,[local isEqual:synced],[local isEqual:remote],NO))return; // preserve legacy/unsynced local data
 if(![local isEqual:remote]){
    self.tg28DraftApplying=YES;self.tgMeasuredInputText=nil;self.input.attributedText=TG98Draft(remote[@"message"],remote[@"entities"]);self.tgReplyID=[remote[@"reply"] unsignedIntValue];self.tgReplyAuthor=self.tgReplyID?@"Reply":nil;self.tgReplyText=self.tgReplyID?@"":nil;
    [self tgSaveDraft];self.tg28DraftApplying=NO;[self tg23PreviewChanged];[self tgComposerPreview];[self updateComposer];[self.view setNeedsLayout];
 }
 [[NSUserDefaults standardUserDefaults] setObject:TG28LocalDraft(self.tgDraftKey) forKey:key];
}
- (void)tg28FetchDraft{
 if(self.tg28DraftFetching||self.tg28DraftSending||self.tgLeaving||!self.view.window||!self.tgDraftKey.length||![self tgAdvancedValid]||!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]))return;
 NSDictionary *peer=TG26Peer(self.dialog);if(!peer)return;
 self.tg28DraftFetching=YES;NSString *slot=self.tgDraftSlot,*peerKey=self.dialog[@"peerKey"];NSUInteger revision=self.tg28DraftRevision;__weak TGConversationController *weak=self;
 TG26RPC(@"messages.getPeerDialogs",@{@"peers":@[@{@"_":@"inputDialogPeer",@"peer":peer}]},slot,NO,^(NSDictionary *result,NSString *error){
    TGConversationController *c=weak;if(!c)return;c.tg28DraftFetching=NO;if(error||!TGCMSlotValid(slot)||![c tgAdvancedValid]||c.tgLeaving||![c.dialog[@"peerKey"] isEqual:peerKey])return;
    for(NSDictionary *d in result[@"dialogs"]?:@[])if([TGAdvancedPeerKey(d[@"peer"]) isEqual:peerKey]){
       NSDictionary *remote=TG28RemoteDraft(d[@"draft"]);c.tg28DraftReady=remote!=nil;
       if(c.tg28DraftDirty){if(c.tg28DraftReady)[c tg28QueueDraft];}else if(revision==c.tg28DraftRevision)[c tg28ReceiveDraft:d[@"draft"]];return;
    }
 });
}
- (void)tg28DraftTimer{
 if(self.tg28DraftTimerPending)return;self.tg28DraftTimerPending=YES;double delay=MAX(.05,self.tg28DraftDeadline-CACurrentMediaTime());
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay*NSEC_PER_SEC)),dispatch_get_main_queue(),^{self.tg28DraftTimerPending=NO;if(CACurrentMediaTime()+.02<self.tg28DraftDeadline)[self tg28DraftTimer];else [self tg28WriteDraft];});
}
- (void)tg28QueueDraft{
 if(self.tg28DraftApplying||!self.tgDraftKey.length||!TGCMSlotValid(self.tgDraftSlot))return;
 self.tg28DraftDirty=YES;self.tg28DraftRevision++;self.tg28DraftDeadline=CACurrentMediaTime()+1.2;
 // Single outstanding timer, no per-keystroke RPC or dispatch backlog.
 [self tg28DraftTimer];
}
- (void)tg28WriteDraft{
 // A new user edit can retry an unavailable initial snapshot, without background retry loops.
 if(!self.tg28DraftReady&&self.tg28DraftDirty&&!self.tg28DraftFetching&&self.view.window&&!self.tgLeaving){[self tg28FetchDraft];return;}
 if(!self.tg28DraftReady||!self.tg28DraftDirty||self.tg28DraftSending||self.sending||self.tgEditID||!TGCMSlotValid(self.tgDraftSlot)||!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]))return;
 NSDictionary *peer=TG26Peer(self.dialog),*local=TG28LocalDraft(self.tgDraftKey);if(!peer||[local[@"message"] lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096||[local[@"entities"] count]>128)return;
 // A second controller for this chat may already have edited the shared draft.
 NSString *text=self.input.text?:@"";if(![local[@"message"] isEqual:text]||[local[@"reply"] unsignedIntValue]!=self.tgReplyID)return;
 NSMutableDictionary *args=[@{@"peer":peer,@"message":local[@"message"]} mutableCopy];if([local[@"entities"] count])args[@"entities"]=local[@"entities"];if([local[@"reply"] unsignedIntValue])args[@"reply_to"]=@{@"_":@"inputReplyToMessage",@"reply_to_msg_id":local[@"reply"]};
 self.tg28DraftSending=YES;NSUInteger revision=self.tg28DraftRevision;NSString *key=self.tgDraftKey,*slot=self.tgDraftSlot;
 TG26RPC(@"messages.saveDraft",args,slot,YES,^(id result,NSString *error){
    self.tg28DraftSending=NO;if(!TGCMSlotValid(slot))return;
    if(!error&&[result boolValue]){[[NSUserDefaults standardUserDefaults] setObject:local forKey:[key stringByAppendingString:@".cloud"]];if(revision==self.tg28DraftRevision&&[local isEqual:TG28LocalDraft(key)])self.tg28DraftDirty=NO;}
    else NSLog(@"[CloudDraft] save unconfirmed: %@",error);
    if(revision!=self.tg28DraftRevision&&self.tg28DraftDirty)[self tg28QueueDraft];
 });
}
- (void)tgRestoreDraft {
    NSString *slot=TGForwardSlot(),*peer=self.dialog[@"peerKey"];
    if(!slot.length||![peer isKindOfClass:[NSString class]]||!peer.length||tg_auth_store_disabled())return;
    self.tgDraftSlot=slot;
    self.tgDraftKey=TG524DraftKey(slot,peer,0);if(!self.tgDraftKey)return;
    self.input.attributedText=TG524ReadDraft(self.tgDraftKey);
    NSDictionary *reply=[[NSUserDefaults standardUserDefaults] dictionaryForKey:[self.tgDraftKey stringByAppendingString:@".reply"]];
    if([reply[@"id"] isKindOfClass:[NSNumber class]]&&[reply[@"id"] unsignedIntValue]&&[reply[@"name"] isKindOfClass:[NSString class]]&&[reply[@"text"] isKindOfClass:[NSString class]]){
        self.tgReplyID=[reply[@"id"] unsignedIntValue];self.tgReplyAuthor=reply[@"name"];self.tgReplyText=reply[@"text"];
    }
    [self tgComposerPreview];[self updateComposer];[self.view setNeedsLayout];
}
- (void)tgSaveDraft {
    if(!self.tgDraftKey.length||tg_auth_store_disabled()||![self.tgDraftSlot isEqualToString:TGForwardSlot()])return;
    NSDictionary *reply=self.tgReplyID?@{@"id":@(self.tgReplyID),@"name":self.tgReplyAuthor?:@"Reply",@"text":self.tgReplyText?:@""}:nil;
    NSAttributedString *draft=self.tgEditID?(self.tg98SavedRichDraft?:TG98Draft(self.tgEditSavedDraft,@[])):self.input.attributedText;
    NSDictionary *before=TG28LocalDraft(self.tgDraftKey);
    TG524SaveDraft(self.tgDraftKey,draft,reply);
    if(!self.sending&&!self.tgEditID&&!self.tg28DraftApplying&&![before isEqual:TG28LocalDraft(self.tgDraftKey)])[self tg28QueueDraft];
}
- (BOOL)tgReadOnlyComposer {
    if(!self.dialog)return NO;
    return self.tgBotBlocked||([self.dialog[@"peerKey"] hasPrefix:@"channel:"]&&![self.dialog[@"peer"][@"megagroup"] boolValue]&&!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]));
}
- (BOOL)tgBroadcastReadOnly {
    return [self.dialog[@"peerKey"] hasPrefix:@"channel:"]&&![self.dialog[@"peer"][@"megagroup"] boolValue]&&[self tgReadOnlyComposer];
}
- (NSArray *)tgReactionOptions {
    if([self.dialog[@"peerKey"] hasPrefix:@"user:"])return self.tgAllowedReactions?:@[@"👍",@"❤️",@"🔥",@"😂",@"👏",@"😮",@"👎"];
    return self.tgAllowedReactions?:@[];
}
- (void)tgRefreshChatPolicy {
    if([self.dialog[@"peerKey"] hasPrefix:@"channel:"]&&![self.dialog[@"peer"][@"megagroup"] boolValue]&&!self.tgServerHistory)return;
    NSString *key=self.dialog[@"peerKey"];
    if(!([key hasPrefix:@"channel:"]||[key hasPrefix:@"chat:"]||[key hasPrefix:@"user:"])||self.tgPolicyBusy||![self tgAdvancedValid]||self.tgLeaving||!self.view.window)return;
    NSTimeInterval now=[NSDate timeIntervalSinceReferenceDate];if(self.tgPolicyAt>0&&now-self.tgPolicyAt<120)return;
    self.tgPolicyBusy=YES;self.tgPolicyAt=now;NSUInteger generation=self.tgPolicyGeneration;
    __weak TGConversationController *weak=self;
    TGFetchChatPolicy(self.dialog,self.tgAdvancedSlot,^(NSDictionary *value,NSString *error){
        TGConversationController *c=weak;if(!c||![c tgAdvancedValid]||![key isEqual:c.dialog[@"peerKey"]])return;c.tgPolicyBusy=NO;if(generation!=c.tgPolicyGeneration){[c tgRefreshChatPolicy];return;}
        if([key hasPrefix:@"user:"]){
            if(!error&&[c.dialog[@"peer"][@"bot"] boolValue]&&[value[@"full_user"][@"id"] isEqual:c.dialog[@"peer"][@"id"]]){
                NSDictionary *info=value[@"full_user"][@"bot_info"];NSMutableArray *commands=[NSMutableArray new];
                for(NSDictionary *entry in info[@"commands"]){NSString *cmd=entry[@"command"],*desc=entry[@"description"];if(![cmd isKindOfClass:[NSString class]]||cmd.length<1||cmd.length>32||[cmd rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz0123456789_"] invertedSet]].location!=NSNotFound)continue;
                    [commands addObject:@{@"command":cmd,@"description":[desc isKindOfClass:[NSString class]]?desc:@""}];}
                c.tgBotCommands=commands;
                if(!c.tgBotUnblockBusy){c.tgBotBlocked=[value[@"full_user"][@"blocked"] boolValue];if(c.tgBotBlocked){[c.input resignFirstResponder];[c tgCloseStickers];if(c.voiceState)[c tgVoiceCancel];}[c updateComposer];[c.view setNeedsLayout];}
                [c tgHashtagUpdateSuggestions];
            }
            NSArray *catalog=value[@"tgReactionCatalog"];if(error||!catalog.count){c.tgPolicyAt=[NSDate timeIntervalSinceReferenceDate]-105;return;}
            NSMutableOrderedSet *active=[NSMutableOrderedSet orderedSet];for(NSDictionary *r in catalog)if(![r[@"inactive"] boolValue]&&![r[@"premium"] boolValue]&&[r[@"reaction"] isKindOfClass:[NSString class]]&&[r[@"reaction"] length])[active addObject:r[@"reaction"]];
            NSMutableOrderedSet *ordered=[NSMutableOrderedSet orderedSet];for(NSString *e in @[@"👍",@"❤️",@"🔥",@"😂",@"👏",@"😮",@"👎"])if([active containsObject:e])[ordered addObject:e];[ordered addObjectsFromArray:active.array];
            c.tgAllowedReactions=ordered.array;TG71WarmReactionMenu(c.table,c.tgAllowedReactions);TGNativeMessageMenu *menu=c.tgNativeMenu;if(menu.react&&!menu.closing){menu.emojis=c.tgAllowedReactions;[menu refreshReactionButtons];}return;
        }
        if(error||!value[@"full_chat"]){c.tgAllowedReactions=nil;c.tg75CustomPolicy=nil;c.tgPolicyAt=0;[c updateComposer];return;}
        NSDictionary *full=value[@"full_chat"];c.tgHeaderFull=full;c.tgAllowedReactions=TGSharedReactionPolicy(value);c.tgMuteUntil=full[@"notify_settings"]? (full[@"notify_settings"][@"mute_until"]?:@0):nil;
        BOOL matching=NO;for(NSDictionary *p in value[@"chats"])if([p[@"id"] isEqual:c.dialog[@"peer"][@"id"]]&&[p[@"_"] isEqual:c.dialog[@"peer"][@"_"]]&&![p[@"min"] boolValue]){matching=YES;break;}
        if(!matching){c.tg75CustomPolicy=nil;c.tgPolicyAt=0;[c updateComposer];return;}c.dialog=TGSharedRefreshPeer(c.dialog,value);c.tg523PolicyPending=NO;c.tg75CustomPolicy=full[@"available_reactions"];if(!TGSharedCanReact(c.dialog)){c.tgAllowedReactions=nil;c.tg75CustomPolicy=nil;}TG71WarmReactionMenu(c.table,c.tgAllowedReactions);
        if(![c tgCanAttachKind:@"send_stickers"]&&![c tgCanAttachKind:@"send_gifs"])[c tgCloseStickers];
        if([c tgReadOnlyComposer]){[c.input resignFirstResponder];[c tgCloseStickers];if(c.voiceState)[c tgVoiceCancel];}
        [c tgUpdateTypingTitle];[c updateComposer];[c.view setNeedsLayout];
    });
}
- (void)tgBotUnblockTap {
    if(!self.tgBotBlocked||self.tgBotUnblockBusy||![self tgAdvancedValid]||self.presentedViewController||self.tgLeaving)return;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Unblock bot?" message:@"This allows messages to and from the bot again. No command will be sent automatically." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak TGConversationController *weak=self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Unblock" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weak;if(!c||![c tgAdvancedValid]||!c.tgBotBlocked||c.tgBotUnblockBusy)return;c.tgBotUnblockBusy=YES;c.tgPolicyGeneration++;c.tgPolicyAt=0;[c updateComposer];
        TGSetPeerBlocked(c.dialog,c.tgAdvancedSlot,NO,^(NSString *error){TGConversationController *owner=weak;if(!owner||![owner tgAdvancedValid])return;owner.tgBotUnblockBusy=NO;owner.tgPolicyGeneration++;owner.tgPolicyAt=0;if(!error)owner.tgBotBlocked=NO;[owner updateComposer];[owner.view setNeedsLayout];[owner tgRefreshChatPolicy];if(error&&owner.view.window)[owner showSendError:error];});
    }]];[self presentViewController:alert animated:YES completion:nil];
}
- (void)tgChannelMuteTap {
    if(self.tgBotBlocked){[self tgBotUnblockTap];return;}
    if(![self tgBroadcastReadOnly]||!self.tgMuteUntil||self.tgMuteBusy||![self tgAdvancedValid])return;
    BOOL mute=self.tgMuteUntil.doubleValue<=[[NSDate date] timeIntervalSince1970];self.tgMuteBusy=YES;[self updateComposer];
    __weak TGConversationController *weak=self;TGSetChatMute(self.dialog,self.tgAdvancedSlot,mute,^(NSString *error){TGConversationController *c=weak;if(!c||![c tgAdvancedValid])return;c.tgMuteBusy=NO;if(!error)c.tgMuteUntil=mute?@(INT32_MAX):@0;else if(c.view.window)[c showSendError:error];[c updateComposer];});
}
- (void)updateComposer
{
    [self tgBotValidateReply];
    if(self.tg92PendingPost&&self.initialHistoryReady&&self.view.window&&!self.loading&&!self.sending&&!self.tgPinJumpID){uint32_t mid=self.tg92PendingPost;self.tg92PendingPost=0;self.tgReplyNavigation=YES;[self tgJumpToPin:mid];}
    BOOL readOnly=[self tgReadOnlyComposer];self.composer.hidden=readOnly||self.tgSearchActive||self.tgSelectedIDs!=nil;
    if(readOnly&&!self.tgChannelAction){self.tgChannelAction=[UIButton buttonWithType:UIButtonTypeSystem];self.tgChannelAction.titleLabel.font=[UIFont systemFontOfSize:16];[self.tgChannelAction addTarget:self action:@selector(tgChannelMuteTap) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:self.tgChannelAction];}
    self.tgChannelAction.hidden=!readOnly||self.tgSearchActive||self.tgSelectedIDs!=nil;
    self.tgChannelAction.backgroundColor=TGThemeColor(@"surface");self.tgChannelAction.tintColor=TGThemeColor(@"accent");
    BOOL joined=![self.dialog[@"peer"][@"left"] boolValue]&&![self.dialog[@"peer"][@"_"] hasSuffix:@"Forbidden"];
    self.tgChannelAction.enabled=self.tgBotBlocked?(!self.tgBotUnblockBusy&&[self tgAdvancedValid]):(joined&&self.tgMuteUntil!=nil&&!self.tgMuteBusy);
    if(self.tgBotBlocked)[self.tgChannelAction setTitle:self.tgBotUnblockBusy?@"Unblocking…":@"Unblock bot" forState:UIControlStateNormal];
    else [self.tgChannelAction setTitle:!joined?@"Channel · Read only":!self.tgMuteUntil?@"Channel":self.tgMuteUntil.doubleValue>[[NSDate date] timeIntervalSince1970]?@"Unmute":@"Mute" forState:UIControlStateNormal];
    self.placeholder.hidden =
        self.input.text.length > 0;
    self.tgReplyPanel.hidden=(!self.tgReplyID&&!self.tgEditID);

    NSString *trimmed =
        [self.input.text
            stringByTrimmingCharactersInSet:
                [NSCharacterSet
                    whitespaceAndNewlineCharacterSet]];

    self.tgAttachButton.enabled=[self tgCanAttach];
    self.tgAttachButton.alpha=self.tgAttachButton.enabled?1:.4;
    self.tgStickerButton.enabled=([self tgCanAttachKind:@"send_stickers"]||[self tgCanAttachKind:@"send_gifs"])&&!self.voiceState;self.tgStickerButton.alpha=self.tgStickerButton.enabled?1:.4;
    self.sendButton.enabled =
        !self.tgBotBlocked && !self.tg523PolicyPending && TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]) && !self.tgPinJumpID && self.initialHistoryReady &&
        !self.sending &&
        !self.loading &&
        trimmed.length > 0;
    BOOL visible=trimmed.length>0;
    [self.sharedBar setSendVisible:visible previously:self.tgComposerSendVisible onScreen:self.view.window!=nil];self.tgComposerSendVisible=visible;
    self.sendButton.alpha=self.sendButton.enabled?1:.45;[self tgVoiceRefresh];
    if(self.input.editable==self.tgEditSubmitting)self.input.editable=!self.tgEditSubmitting;
    self.tgReplyClose.enabled=!self.tgEditSubmitting;

    if(!self.tgSelectedIDs&&!self.tgSearchActive)self.tgHeaderMoreItem.enabled = YES;
    else if(self.tgSelectedIDs)[self tgUpdateSelection];

    self.olderButton.enabled =
        !self.loading &&
        !self.sending &&
        self.hasMore && self.tgHistoryFailed;
    [self tgUpdateLatestBadge];[self tgUpdateLatestButton];[self tgSearchUpdateControls];
}

- (void)textViewDidChange:
    (UITextView *)textView
{
    self.tgMeasuredInputText=nil;
    [self tg23PreviewChanged];
    [self tgSaveDraft];
    [self tgHashtagUpdateSuggestions];
    [self updateComposer];
    BOOL atBottom=!self.tgDetachedHistory&&self.table.contentSize.height-self.table.contentOffset.y-CGRectGetHeight(self.table.bounds)<=2;
    [self.view setNeedsLayout];[self.view layoutIfNeeded];
    if(atBottom){CGFloat y=TGKeyboardTargetY(self.table.contentOffset.y,self.table.contentSize.height,CGRectGetHeight(self.table.bounds),self.table.contentInset.top,self.table.contentInset.bottom,1);if(fabs(self.table.contentOffset.y-y)>.25)[self.table setContentOffset:CGPointMake(self.table.contentOffset.x,y) animated:NO];[self tgUpdateLatestButton];}
    double now=[NSDate timeIntervalSinceReferenceDate];
    if(!self.tgEditID&&textView.text.length&&(!self.tgTypingActive||now-self.tgTypingAt>=4)){self.tgTypingActive=YES;self.tgTypingAt=now;TGTypingSend(self.dialog,YES);}
    else if(!textView.text.length&&self.tgTypingActive){self.tgTypingActive=NO;TGTypingSend(self.dialog,NO);}
}

#pragma mark - Keyboard

- (void)viewWillAppear:(BOOL)animated
{
    double appearStart=CACurrentMediaTime();
    [super viewWillAppear:animated];self.tgHashtagRecent=nil;self.tgLeaving=NO;[self tgApplyCorrectionPreference];self.tgForwardPickerActive=NO;double themeStart=CACurrentMediaTime();[self tgApplyAppearance];TGPerfMetric(@"conversation_theme_ms",(CACurrentMediaTime()-themeStart)*1000);
    if(self.tgExpandedRoundID&&![self tgRoundStateForChat]){NSDictionary *anchor=[self tgCaptureHistoryAnchor];CGFloat y=self.table.contentOffset.y;self.tgExpandedRoundID=nil;[UIView performWithoutAnimation:^{TG111ConversationReload(self.table);[self.table layoutIfNeeded];[self tgRestoreHistoryAnchor:anchor inserted:0 fallbackY:y];}];}
    [self tgAudioChanged:nil];
    self.tgReadVisibleNow=NO;self.tgReadCandidate=0;self.tgReadAttemptAt=0;
    if(self.dialog&&!self.tgPhotoTimer)self.tgPhotoTimer=[NSTimer scheduledTimerWithTimeInterval:0.8 target:self selector:@selector(tgVisiblePhotos:) userInfo:nil repeats:YES];

    if (!self.dialog)
        return;

    [[NSNotificationCenter defaultCenter]
        addObserver:self
        selector:@selector(keyboardChanged:)
        name:UIKeyboardWillChangeFrameNotification
        object:nil];

    [[NSNotificationCenter defaultCenter]
        addObserver:self
        selector:@selector(keyboardChanged:)
        name:UIKeyboardWillHideNotification
        object:nil];
    [self tg5315StartHistory];
    TGPerfMetric(@"conversation_will_appear_ms",(CACurrentMediaTime()-appearStart)*1000);
}

- (void)viewDidAppear:(BOOL)animated {
    double didStart=CACurrentMediaTime();
    [super viewDidAppear:animated];self.tgReadVisibleNow=YES;[self tg5315StartHistory];if(self.tgHistoryFailed||self.initialHistoryReady)[self tg107RecoverVisibleHistory];TGUpdatesWatchChannel(self.dialog,YES);[self tgReadTick];if([self.dialog[@"peer"][@"bot"] boolValue])self.tgPolicyAt=0;if([self.dialog[@"peerKey"] hasPrefix:@"channel:"]&&![self.dialog[@"peer"][@"megagroup"] boolValue]&&!self.tgServerHistory&&self.initialHistoryReady){self.updateDirty=YES;[self tgUpdate:nil];}[self tgRoundPlaybackRefresh];[self tgUpdateTypingTitle];[self tgSyncInlineUploads:nil];[self tgUpdateLatestButton];
    __weak TGConversationController *foregroundOwner=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.55*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGConversationController *c=foregroundOwner;if(!c||c.tgLeaving||!c.view.window||![c tgAdvancedValid])return;TG71WarmReactionMenu(c.table,[c tgReactionOptions]);[c tgRefreshChatPolicy];[c tgMaybeRefreshPins];});
    [self tg112SavedScrollState];[self tg23PreviewChanged];
    __weak TGConversationController *draftOwner=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.8*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[draftOwner tg28FetchDraft];});
    TGPerfMetric(@"conversation_did_appear_ms",(CACurrentMediaTime()-didStart)*1000);
}
- (void)viewWillDisappear:(BOOL)animated
{
    double leaveStart=CACurrentMediaTime();TG24CancelPendingManagement(self);[self tg23InvalidatePreview];TGUpdatesWatchChannel(self.dialog,NO);
    if(!self.initialHistoryReady&&!self.loading){self.tg110HistoryGeneration++;self.tg5315HistoryStarted=NO;[self.heightCache removeAllObjects];}
    [self.tgHeaderContextMenu dismiss];self.tgHeaderContextMenu=nil;[self tgBotCloseReply];self.tgLeaving=YES;[super viewWillDisappear:animated];self.roundExportGeneration++;[self.roundEncodingProgress cancel];self.roundPendingPlayback=nil;[TGMessageCell tgStopActiveRound];self.tgRoundRefreshPending=YES;[self tgSearchClose];[self tgClearReplyFlash];self.tgReplyNavigation=NO;[self tgCloseStickers];[self tgVoiceCancel];[self.tgAttachmentPanel dismiss:NO action:0 asset:nil];self.tgLeaving=YES;self.tgMenuRestoreKeyboard=NO;self.tgKeyboardGeneration++;self.tgKeyboardTransition=NO;[self.tgNativeMenu finish:nil animated:NO];[self tgReplyStopDrag:NO];self.tgWindowGeneration++;self.tgPinJumpID=0;self.tgPinAdvance=NO;self.tgPinNextPage=NO;self.tgOlderIntent=NO;
    if(self.tgSelectedIDs&&!self.tgForwardPickerActive)[self tgEndSelection];
    self.tgReadVisibleNow=NO;self.tgReadCandidate=0;
    if(self.tgTypingActive){self.tgTypingActive=NO;TGTypingSend(self.dialog,NO); }
    [self.tgPhotoTimer invalidate];self.tgPhotoTimer=nil;

    double saveStart=CACurrentMediaTime();[self tgSaveDraft];
    TGPerfMetric(@"conversation_draft_save_ms",(CACurrentMediaTime()-saveStart)*1000);
    [self.input resignFirstResponder];

    self.keyboardOverlap = 0;

    [[NSNotificationCenter defaultCenter]
        removeObserver:self
        name:UIKeyboardWillChangeFrameNotification
        object:nil];

    [[NSNotificationCenter defaultCenter]
        removeObserver:self
        name:UIKeyboardWillHideNotification
        object:nil];
    TGPerfMetric(@"conversation_will_disappear_ms",(CACurrentMediaTime()-leaveStart)*1000);
}

- (void)dealloc
{
    [self.tgPhotoTimer invalidate];
    if(_roundReviewEnd)[[NSNotificationCenter defaultCenter] removeObserver:_roundReviewEnd];
    [_roundEncodingProgress cancel];
    [[NSNotificationCenter defaultCenter]
        removeObserver:self];
}

- (void)tgApplyCorrectionPreference {
    UITextAutocorrectionType type=[[NSUserDefaults standardUserDefaults] boolForKey:@"TGComposerAutoCorrection"]?UITextAutocorrectionTypeDefault:UITextAutocorrectionTypeNo;
    if(self.input.autocorrectionType!=type){self.input.autocorrectionType=type;if(self.input.isFirstResponder)[self.input reloadInputViews];}
}
- (BOOL)textViewShouldBeginEditing:(UITextView *)textView {
    if(textView!=self.input)return YES;
    if(!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"])||self.tgSearchActive||self.tgNativeMenu||self.tgLeaving||self.voiceState)return NO;
    [self tgCloseStickers];[self tgApplyCorrectionPreference];return YES;
}
- (void)keyboardChanged:(NSNotification *)note
{
    if(self.tgLeaving||self.tgForwardPickerActive||!self.isViewLoaded||!self.view.window)return;
    NSDictionary *info = note.userInfo;

    CGFloat nextOverlap=TG524KeyboardOverlap(self.view,note);
    if (fabs(nextOverlap - self.keyboardOverlap) < .5) return;
    TGPerfBegin(@"chat_keyboard");
    BOOL keepLatest=!self.tgSearchActive&&!self.tgDetachedHistory&&self.table.contentSize.height-self.table.contentOffset.y-CGRectGetHeight(self.table.bounds)<=2;
    CGPoint oldOffset=self.table.contentOffset;
    NSUInteger generation=++self.tgKeyboardGeneration;self.tgKeyboardTransition=YES;
    self.keyboardOverlap=nextOverlap;
    NSTimeInterval duration=[info[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    NSUInteger curve=[info[UIKeyboardAnimationCurveUserInfoKey] unsignedIntegerValue];
    NSDictionary *renderBefore=TGPerfEnabled()?TGRenderCounters():nil;
    CFTimeInterval started=CACurrentMediaTime();
    __block double layoutMS=0;
    [UIView animateWithDuration:TGThemeMotion()?duration:0 delay:0
        options:(curve<<16)|UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction
        animations:^{
            CFTimeInterval t=CACurrentMediaTime();
            TG524KeyboardLayout(self.view,self.table,oldOffset,keepLatest);
            layoutMS=(CACurrentMediaTime()-t)*1000;TGPerfLayout(layoutMS);TGPerfMetric(@"keyboard_sync_layout_ms",layoutMS);
        } completion:^(BOOL finished){
            if(generation!=self.tgKeyboardGeneration)return;
            self.tgKeyboardTransition=NO;self.tgLastScrollY=self.table.contentOffset.y;
            TGRenderLogKeyboard(renderBefore);
            TGPerfMetric(@"chat_keyboard_elapsed_ms",(CACurrentMediaTime()-started)*1000);TGPerfMetric(@"chat_keyboard_finished",finished);
            if(self.tgLeaving)return;
            if(self.tgNativeMenu){if(!self.keyboardOverlap)[self tgOpenPendingMenu];return;}
            [self tgUpdateLatestButton];[self tgAudioChanged:nil];[self tgFlushDeferredReactions];
            if(self.tgMenuDeferredEvents.count||self.updateDirty)[self tgUpdate:nil];
        }];
}

#pragma mark - Layout

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    if(self.tgAttachmentPanel){self.tgAttachmentPanel.top=self.topLayoutGuide.length;self.tgAttachmentPanel.bottom=MAX(self.bottomLayoutGuide.length,self.keyboardOverlap)+48;[self.tgAttachmentPanel setNeedsLayout];}

    [self tgHeaderLayout];
    CGRect bounds = self.view.bounds;

    CGFloat width = CGRectGetWidth(bounds);
    CGFloat height = CGRectGetHeight(bounds);

    CGFloat top = self.topLayoutGuide.length;
    if(self.tgAudioBar){self.tgAudioBar.frame=CGRectMake(0,top,width,48);self.tgAudioToggleButton.frame=CGRectMake(4,1,44,44);self.tgAudioLabel.frame=CGRectMake(52,5,MAX(0,width-150),19);self.tgAudioDetail.frame=CGRectMake(52,24,MAX(0,width-150),17);self.tgAudioRateButton.frame=CGRectMake(width-92,1,44,44);[self.tgAudioBar viewWithTag:901].frame=CGRectMake(width-48,1,44,44);self.tgAudioProgressTrack.frame=CGRectMake(0,46,width,2);self.tgAudioProgressFill.frame=CGRectMake(0,0,width*self.tgAudioProgressFraction,2);if(self.tgAudioBarVisible)top+=48;}

    if(self.tgPinnedBar&&!self.tgPinnedBar.hidden){self.tgPinnedBar.frame=CGRectMake(0,top,width,44);self.tgPinnedPreview.frame=CGRectMake(0,0,width,44);[self.tgPinnedPreview viewWithTag:51901].frame=CGRectMake(10,7,3,30);self.tgPinnedTitle.frame=CGRectMake(21,3,MAX(0,width-33),18);self.tgPinnedText.frame=CGRectMake(21,21,MAX(0,width-33),19);top+=44;}
    CGFloat bottom =
        MAX(self.bottomLayoutGuide.length,
            self.keyboardOverlap);

    if(self.tgInlineStickers){
        CGFloat panelHeight=MIN(300,MAX(0,floor((height-top-self.bottomLayoutGuide.length)*.42)));
        CGFloat base=bottom;panelHeight=base>self.bottomLayoutGuide.length+1?MIN(300,MAX(86,height-top-base-48)):MIN(panelHeight,MAX(86,height-top-base-48));bottom=base+panelHeight;
        self.tgInlineStickers.view.frame=CGRectMake(0,height-bottom,width,panelHeight);
    }
    self.stateLabel.frame =
        CGRectInset(bounds, 20, 80);

    if (!self.dialog)
        return;

    CGFloat inputWidth =
        MAX(80, width - 154);

    NSString *currentText=self.input.text?:@"";
    if(!self.tgMeasuredInputText||fabs(inputWidth-self.tgMeasuredInputWidth)>.5||![currentText isEqualToString:self.tgMeasuredInputText]){
        self.tgMeasuredInputText=[currentText copy];self.tgMeasuredInputWidth=inputWidth;
        self.tgComposerMeasuredHeight=[self.input sizeThatFits:CGSizeMake(inputWidth,CGFLOAT_MAX)].height;
    }
    CGFloat inputHeight=self.tgComposerMeasuredHeight;

    CGFloat cap=MIN(132,MAX(40,floor((height-top-bottom)*.30)));
    BOOL overflow=inputHeight>cap+.5;
    inputHeight=MIN(cap,MAX(40,ceil(inputHeight)));
    if(self.input.scrollEnabled!=overflow)self.input.scrollEnabled=overflow;

    CGFloat replyHeight=(!self.tgSelectedIDs&&(self.tgReplyID||self.tgEditID))?50:0;
    CGFloat linkHeight=[self tg23PreviewVisible]?48:0;
    self.tg23PreviewPanel.hidden=linkHeight==0;
    if(linkHeight){
        TGKeyboardSetFrame(self.tg23PreviewPanel,CGRectMake(8,replyHeight,MAX(0,width-16),48));
        TGKeyboardSetFrame(self.tg23PreviewTitle,CGRectMake(12,4,MAX(0,width-78),19));
        TGKeyboardSetFrame(self.tg23PreviewDetail,CGRectMake(12,24,MAX(0,width-78),19));
        TGKeyboardSetFrame(self.tg23PreviewClose,CGRectMake(MAX(0,width-60),2,44,44));
    }
    BOOL showTags=self.tgHashtagChoices.count&&self.input.isFirstResponder&&!self.input.markedTextRange&&!self.tgSearchActive&&!self.tgSelectedIDs&&!self.voiceState&&!self.tgInlineStickers&&![self tgReadOnlyComposer];
    BOOL showCommands=self.tgAMCommandsPanel.items.count&&self.input.isFirstResponder&&!self.input.markedTextRange&&!self.tgSearchActive&&!self.tgSelectedIDs&&!self.voiceState&&!self.tgInlineStickers&&![self tgReadOnlyComposer]&&[self tgBotCommandPrefix].location!=NSNotFound;
    CGFloat commandHeight=showCommands?MIN(MIN(240,self.tgAMCommandsPanel.items.count*48),MAX(0,height-top-bottom-inputHeight-replyHeight-linkHeight-100)):0;
    showCommands=showCommands&&commandHeight>=48;
    if(!showCommands)commandHeight=0;
    showTags=showTags&&!showCommands;
    CGFloat tagsHeight=showCommands?commandHeight:(showTags?44:0);
    self.tgAMCommandsPanel.hidden=!showCommands;
    if(showCommands)self.tgAMCommandsPanel.frame=CGRectMake(8,replyHeight+linkHeight,MAX(0,width-16),commandHeight);
    self.tgHashtagStrip.hidden=!showTags;
    if(showTags){self.tgHashtagStrip.frame=CGRectMake(8,replyHeight+linkHeight,MAX(0,width-16),44);CGFloat bw=floor(self.tgHashtagStrip.bounds.size.width/self.tgHashtagChoices.count);for(NSUInteger i=0;i<self.tgHashtagButtons.count;i++){UIButton *b=self.tgHashtagButtons[i];b.frame=CGRectMake(i*bw,0,bw,44);}}
    CGFloat composerHeight =
        (self.tgSelectedIDs||self.tgSearchActive||[self tgReadOnlyComposer]) ? 48 : inputHeight + 12 + replyHeight + linkHeight + tagsHeight;

    CGFloat composerY =
        MAX(top,
            height - bottom - composerHeight);

    TGKeyboardSetFrame(self.composer,CGRectMake(0,composerY,width,composerHeight));

    self.tgChannelAction.frame=self.composer.frame;self.tgChannelAction.hidden=![self tgReadOnlyComposer]||self.tgSearchActive||self.tgSelectedIDs!=nil;
    [self.sharedBar layoutWidth:width height:composerHeight inputWidth:inputWidth inputHeight:inputHeight replyHeight:replyHeight tagsHeight:tagsHeight+linkHeight];

    [self tgVoiceLayout];[self tgRoundLayout];
    if(self.tgSelectionBar){
        self.tgSelectionBar.frame=self.composer.frame;
        self.tgSelectionForward.frame=CGRectMake(8,0,100,48);
        self.tgSelectionDelete.frame=CGRectMake(width-108,0,100,48);
        self.tgSelectionCount.frame=CGRectMake(108,0,MAX(0,width-216),48);
    }
    if(self.tgSearchActive){
        self.tgSearchControls.frame=self.composer.frame;
        self.tgSearchOlder.frame=CGRectMake(6,2,44,44);
        self.tgSearchNewer.frame=CGRectMake(54,2,44,44);
        self.tgSearchCount.frame=CGRectMake(104,0,MAX(0,width-178),48);
        self.tgSearchRetry.frame=CGRectMake(MAX(104,width-70),2,64,44);
    }
    CGRect tableFrame=CGRectMake(0,top,width,MAX(0,composerY-top));
    if(!CGRectEqualToRect(self.table.frame,tableFrame))self.table.frame=tableFrame;

    CGRect latestFrame=CGRectMake(MAX(0,width-56),MAX(top,composerY-54),44,44);
    if(!CGRectEqualToRect(self.tgLatestButton.frame,latestFrame))self.tgLatestButton.frame=latestFrame;
    if (fabs(width - self.lastTableWidth) > .5) {

        self.lastTableWidth = width;

        [self.heightCache removeAllObjects];

        // First layout of an empty conversation has no row geometry to invalidate.
        if(self.messages.count||[self.table numberOfRowsInSection:0]>0){TG111ConversationReload(self.table);}
    }
    [self tgUpdateLatestButton];
    if(self.tgNativeMenu.panel){TGNativeMessageMenu *menu=self.tgNativeMenu;UIView *host=menu.superview;if(menu.themeRevision!=TGThemeRevision()){[menu finish:nil animated:NO];}else if(host){CGRect nextSafe=[self.table convertRect:self.table.bounds toView:menu];if(menu.roundPreview&&!CGRectEqualToRect(menu.safe,nextSafe)){[menu finish:nil animated:NO];return;}menu.frame=host.bounds;menu.safe=nextSafe;[host bringSubviewToFront:menu];[menu setNeedsLayout];}}
}

- (void)scrollToLatest:(BOOL)animated
{
    if (!self.messages.count)
        return;

    double layoutStart=TGPerfEnabled()?CACurrentMediaTime():0;
    [self.table layoutIfNeeded];
    if(layoutStart)TGPerfMetric(@"conversation_scroll_layout_ms",(CACurrentMediaTime()-layoutStart)*1000);
    double scrollStart=TGPerfEnabled()?CACurrentMediaTime():0;
    [self.table
        scrollToRowAtIndexPath:
            [NSIndexPath
                indexPathForRow:
                    self.messages.count - 1
                inSection:0]
        atScrollPosition:
            UITableViewScrollPositionBottom
        animated:animated];
    if(scrollStart)TGPerfMetric(@"conversation_scroll_native_ms",(CACurrentMediaTime()-scrollStart)*1000);
    if(!animated)[self tgUpdateLatestButton];
}

#pragma mark - History

- (void)refreshHistory
{
    if(self.tgDetachedHistory){[self tgReturnToLatest];return;}
    if (self.loading || self.sending || self.updateBusy)
        return;

    [self.messages removeAllObjects];
    [self.seenMessages removeAllObjects];
    [self.heightCache removeAllObjects];

    self.oldestID = 0;
    [self tgClearReplyFlash];self.tgReplyNavigation=NO;
    self.tgHistoryFailed=NO;self.tgPinJumpID=0;self.tgPinAdvance=NO;self.tgOlderIntent=NO;
    self.hasMore = YES;
    self.initialHistoryReady = NO;

    TG111ConversationReload(self.table);

    [self loadHistory];
}

/* Preserve a visible message rather than the total content height. UIKit may
 * already adjust the offset during insertion, so restore an absolute target. */
- (NSDictionary *)tgCaptureHistoryAnchor {
    UITableView *t=self.table;
    CGFloat top=CGRectGetMinY(t.bounds)+t.contentInset.top;
    CGFloat bottom=CGRectGetMaxY(t.bounds)-t.contentInset.bottom;
    NSIndexPath *best=nil; CGFloat bestY=CGFLOAT_MAX;
    for(NSIndexPath *p in t.indexPathsForVisibleRows){
        if(p.section!=0||p.row<0||(NSUInteger)p.row>=self.messages.count)continue;
        if([self tgAlbumHead:(NSUInteger)p.row]!=(NSUInteger)p.row)continue;
        CGRect rect=[t rectForRowAtIndexPath:p];
        if(CGRectGetHeight(rect)<=.5||CGRectGetMaxY(rect)<=top||CGRectGetMinY(rect)>=bottom)continue;
        if(![self.messages[p.row][@"id"] unsignedIntValue])continue;
        if(CGRectGetMinY(rect)<bestY){best=p;bestY=CGRectGetMinY(rect);}
    }
    if(!best)return nil;
    return @{@"id":self.messages[best.row][@"id"],@"row":@(best.row),@"delta":@(t.contentOffset.y-bestY)};
}
- (void)tgRestoreHistoryAnchor:(NSDictionary *)anchor inserted:(NSUInteger)inserted fallbackY:(CGFloat)fallbackY {
    UITableView *t=self.table; CGFloat target=fallbackY;
    if(anchor){
        NSUInteger row=[anchor[@"row"] unsignedIntegerValue]+inserted;
        NSNumber *mid=anchor[@"id"];
        if(row>=self.messages.count||![self.messages[row][@"id"] isEqual:mid]){
            row=NSNotFound;
            for(NSUInteger i=0;i<self.messages.count;i++)if([self.messages[i][@"id"] isEqual:mid]){row=i;break;}
        }
        if(row!=NSNotFound&&row<self.messages.count){
            NSUInteger head=[self tgAlbumHead:row];
            CGRect rect=[t rectForRowAtIndexPath:[NSIndexPath indexPathForRow:head inSection:0]];
            target=CGRectGetMinY(rect)+[anchor[@"delta"] doubleValue];
        }
    }
    CGFloat minY=-t.contentInset.top;
    CGFloat maxY=MAX(minY,t.contentSize.height-CGRectGetHeight(t.bounds)+t.contentInset.bottom);
    target=MAX(minY,MIN(maxY,target));
    if(fabs(t.contentOffset.y-target)>.25)[t setContentOffset:CGPointMake(t.contentOffset.x,target) animated:NO];
    self.tgLastScrollY=t.contentOffset.y;
}

- (void)loadHistory
{
    if (self.loading ||
        self.sending || self.updateBusy || self.tgHistoryApplying ||
        !self.hasMore ||
        !self.dialog)
        return;

    self.loading = YES;self.tgHistoryFailed=NO;

    [self updateComposer];

    [self.olderButton
        setTitle:@"Loading..."
        forState:UIControlStateNormal];

    if (!self.messages.count)
        self.stateLabel.text =
            @"Loading messages...";

    __weak TGConversationController *weakSelf =
        self;

    [TGHistoryService
        fetchVisibleDialog:self.dialog
        beforeID:self.oldestID
        completion:^(
            NSArray *messages,
            BOOL hasMore,
            NSString *error
        ) {

            TGKeyboardApplyWhenQuiet(^BOOL{TGConversationController *c=weakSelf;return c&&c.tgKeyboardTransition&&!c.tgLeaving&&[c tgAdvancedValid];}, ^{
            TGConversationController *controller =
                weakSelf;

            if (!controller)
                return;

            controller.loading = NO;
            if(![controller tgAdvancedValid])return;
            if(controller.tgLeaving){if(!controller.initialHistoryReady)controller.tg5315HistoryStarted=NO;return;}

            if (error || !messages) {
                controller.tgHistoryFailed=YES;
                if (!controller.messages.count) {

                    controller.stateLabel.text =
                        error ?: @"Unable to load messages";
                }

                [controller.olderButton
                    setTitle:@"Load failed - retry"
                    forState:UIControlStateNormal];

                [controller updateComposer];
                if(controller.tgPinJumpID){BOOL reply=controller.tgReplyNavigation;controller.tgPinJumpID=0;controller.tgPinAdvance=NO;controller.tgReplyNavigation=NO;[controller updateComposer];if(controller.view.window&&!controller.presentedViewController)[controller showSendError:error?:(reply?@"Original message unavailable":@"Unable to load pinned message")];}
                return;
            }

            BOOL firstPage =
                !controller.initialHistoryReady;

            controller.initialHistoryReady = YES;

            NSMutableArray *older =
                [NSMutableArray array];

            uint32_t previousOldest =
                controller.oldestID;

            for (NSDictionary *message in
                 [messages reverseObjectEnumerator]) {

                NSNumber *identifier =
                    message[@"id"];

                uint32_t mid =
                    identifier.unsignedIntValue;

                if (!mid || mid<=controller.tg53119ClearFloor)
                    continue;

                if (previousOldest &&
                    mid >= previousOldest)
                    continue;

                if ([controller.seenMessages
                    containsObject:identifier])
                    continue;

                [controller.seenMessages
                    addObject:identifier];

                if (!controller.oldestID ||
                    mid < controller.oldestID) {

                    controller.oldestID = mid;
                }

                [older addObject:message];
            }

            controller.hasMore =
                hasMore &&
                older.count > 0 &&
                controller.oldestID != previousOldest;

            controller.tgHistoryApplying=YES;
            NSDictionary *historyAnchor=(!firstPage&&older.count)?[controller tgCaptureHistoryAnchor]:nil;
            CGFloat previousHeight =
                controller.table.contentSize.height;

            CGFloat previousOffset =
                controller.table.contentOffset.y;

            if (older.count) {

                NSIndexSet *indexes =
                    [NSIndexSet indexSetWithIndexesInRange:
                        NSMakeRange(0, older.count)];

                [controller.messages
                    insertObjects:older
                        atIndexes:indexes];
            }

            controller.stateLabel.text =
                controller.messages.count
                ? @""
                : @"No messages";

            [controller.olderButton
                setTitle:
                    controller.hasMore
                    ? @"Older messages"
                    : @"Beginning of loaded history"
                forState:UIControlStateNormal];

            [controller updateComposer];

            controller.tgServerHistory=YES;
            [controller tgSaveHistory];[controller tgRefreshChatPolicy];
            if(!firstPage&&older.count){
                NSMutableArray *paths=[NSMutableArray arrayWithCapacity:older.count];
                for(NSUInteger i=0;i<older.count;i++)[paths addObject:[NSIndexPath indexPathForRow:i inSection:0]];
                BOOL albumBoundary=older.count<controller.messages.count&&[older.lastObject[@"groupedID"] unsignedLongLongValue]&&[older.lastObject[@"groupedID"] isEqual:controller.messages[older.count][@"groupedID"]];if(albumBoundary){[controller.heightCache removeAllObjects];[UIView performWithoutAnimation:^{TG111ConversationReload(controller.table);}];}else [UIView performWithoutAnimation:^{[controller.table insertRowsAtIndexPaths:paths withRowAnimation:UITableViewRowAnimationNone];}];
            }else if(firstPage)TG111ConversationReload(controller.table);
            [controller.table layoutIfNeeded];

            if (firstPage) {

                [controller scrollToLatest:NO];

            } else if (older.count) {

                CGFloat difference =
                    controller.table.contentSize.height -
                    previousHeight;

                [UIView performWithoutAnimation:^{
                    [controller tgRestoreHistoryAnchor:historyAnchor inserted:older.count fallbackY:previousOffset+difference];
                }];
            }
            controller.tgHistoryApplying=NO;[controller tgFlushDeferredReactions];
            [controller tgContinuePinJump];[controller tgUpdateLatestButton];
            if(!controller.tgPinJumpID){[controller tgReadTick];[controller tgMaybeRefreshPins];if(controller.table.dragging||controller.table.decelerating){[controller tgAutoOlder];if(!controller.tgOlderIntent)[controller tgAutoNewer];}}
            },CACurrentMediaTime()+2.0);
        }];
}


- (void)tgRoundPruneConfirmed:(NSArray *)rows {
    if(!rows.count)return;NSMutableSet *ids=[NSMutableSet new];for(NSDictionary *row in rows)if([row[@"id"] unsignedIntValue])[ids addObject:row[@"id"]];
    for(NSDictionary *job in [TGInlineJobs() copy]){NSDictionary *row=job[@"row"];NSNumber *mid=row[@"tgUploadConfirmedID"];if([job[@"threadRoot"] unsignedIntValue]||!mid||![ids containsObject:mid]||![job[@"slot"] isEqual:self.tgAdvancedSlot]||![job[@"peer"] isEqual:self.dialog[@"peerKey"]])continue;
        UIImage *thumb=row[@"tgUploadThumb"];if(thumb){if(!self.roundSentThumbs)self.roundSentThumbs=[NSMutableDictionary new];if(self.roundSentThumbs.count>=8)[self.roundSentThumbs removeObjectForKey:self.roundSentThumbs.allKeys.firstObject];self.roundSentThumbs[mid]=thumb;}
        [TGInlineJobs() removeObjectIdenticalTo:job];
    }
}
- (void)tgSyncInlineUploads:(NSNotification *)note {
    (void)note;if(!self.initialHistoryReady||self.loading||self.tgDetachedHistory||self.tgNativeMenu||self.tgKeyboardTransition||self.tgHistoryApplying||self.tgPinJumpID||self.tgReplyDragID||self.tgSelectedIDs||!self.view.window||![self tgAdvancedValid])return;
    [self tgRoundPruneConfirmed:self.messages];
    NSMutableArray *wanted=[NSMutableArray new];for(NSDictionary *job in TGInlineJobs())if(![job[@"threadRoot"] unsignedIntValue]&&[job[@"slot"] isEqual:self.tgAdvancedSlot]&&[job[@"peer"] isEqual:self.dialog[@"peerKey"]])[wanted addObject:job[@"row"]];
    NSMutableArray *existing=[NSMutableArray new];for(NSDictionary *row in self.messages)if(row[@"tgUploadToken"])[existing addObject:row];
    if(![existing isEqualToArray:wanted]){BOOL bottom=self.table.contentSize.height-self.table.contentOffset.y-CGRectGetHeight(self.table.bounds)<=2;NSDictionary *anchor=bottom?nil:[self tgCaptureHistoryAnchor];CGFloat oldY=self.table.contentOffset.y;self.tgHistoryApplying=YES;[self.messages removeObjectsInArray:existing];[self.messages addObjectsFromArray:wanted];[self.heightCache removeAllObjects];[UIView performWithoutAnimation:^{TG111ConversationReload(self.table);[self.table layoutIfNeeded];if(bottom)[self scrollToLatest:NO];else [self tgRestoreHistoryAnchor:anchor inserted:0 fallbackY:oldY];}];self.tgHistoryApplying=NO;self.updateDirty=YES;}
    for(NSIndexPath *path in self.table.indexPathsForVisibleRows){if(path.row>=(NSInteger)self.messages.count)continue;NSDictionary *row=self.messages[path.row];if(row[@"tgUploadToken"])[(TGMessageCell *)[self.table cellForRowAtIndexPath:path] tgUpdateReceipt:[self tgReceiptRow:[self tgDisplayRowAt:path.row]]];}
}
- (void)tgInlineAction:(NSDictionary *)row {
    for(NSMutableDictionary *job in [TGInlineJobs() copy]){if([job[@"threadRoot"] unsignedIntValue]||job[@"row"][@"tgUploadConfirmedID"]||![job[@"row"][@"tgUploadToken"] isEqual:row[@"tgUploadToken"]]||![job[@"slot"] isEqual:self.tgAdvancedSlot]||![job[@"peer"] isEqual:self.dialog[@"peerKey"]])continue;
        if(job[@"error"]){BOOL uncertain=[[NSFileManager defaultManager] fileExistsAtPath:TGOutboxCommitPath(job)];UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Upload" message:job[@"error"] preferredStyle:UIAlertControllerStyleAlert];__weak TGConversationController *weakSelf=self;if(!uncertain)[alert addAction:[UIAlertAction actionWithTitle:@"Resume" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(!c||![c tgAdvancedValid])return;NSArray *entries=[NSDictionary dictionaryWithContentsOfFile:[TGOutboxPath(job) stringByAppendingPathComponent:@"job.plist"]][@"items"];for(NSDictionary *item in entries){NSString *kind=item[@"voice"]?@"send_voices":[item[@"kind"] isEqual:@"file"]?@"send_docs":item[@"video"]?([item[@"video"][@"round"] boolValue]?@"send_roundvideos":@"send_videos"):@"send_photos";if(!TGForwardWritable(c.dialog,[NSSet setWithObject:kind])){[c showSendError:@"Media permission changed"];return;}}TGOutboxRun(job,^{TGConversationController *o=weakSelf;if([o tgAdvancedValid]){o.updateDirty=YES;[o tgUpdate:nil];}});}]];[alert addAction:[UIAlertAction actionWithTitle:@"Discard" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a){(void)a;TGOutboxRemove(job);[TGInlineJobs() removeObjectIdenticalTo:job];TGInlineNotify();}]];[alert addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:alert animated:YES completion:nil];return;}
        if([job[@"committing"] boolValue]||[[NSFileManager defaultManager] fileExistsAtPath:TGOutboxCommitPath(job)])return;[(NSProgress *)job[@"progress"] cancel];NSMutableDictionary *mutableRow=job[@"row"];mutableRow[@"tgUploadStatus"]=@"Pausing…";TGInlineNotify();return;
    }
}
- (void)tg24DialogChanged:(NSNotification *)note {
    if(![self tgAdvancedValid]||![note.object isEqual:self.dialog[@"peerKey"]]||![note.userInfo[@"slot"] isEqual:self.tgAdvancedSlot])return;
    if(![note.userInfo[@"removed"] boolValue]){self.tgPolicyAt=0;self.tgPolicyGeneration++;self.updateDirty=YES;[self tgRefreshChatPolicy];return;}
    self.tg24Removed=YES;self.tgLeaving=YES;self.tg110HistoryGeneration++;self.tgPolicyGeneration++;
    [self.input resignFirstResponder];self.input.editable=NO;[self.messages removeAllObjects];[self.heightCache removeAllObjects];TG111ConversationReload(self.table);
    UINavigationController *nav=self.navigationController;if(!nav)return;
    NSArray *stack=nav.viewControllers;NSUInteger i=[stack indexOfObjectIdenticalTo:self];
    if(i==NSNotFound)return;
    if(i>0)[nav setViewControllers:[stack subarrayWithRange:NSMakeRange(0,i)] animated:NO];
    else [nav setViewControllers:@[[[TGConversationController alloc]initWithDialog:nil]] animated:NO];
}
- (void)tg53119HistoryCleared:(NSNotification *)note {
    if(![self tgAdvancedValid]||![note.object isEqual:self.dialog[@"peerKey"]]||![note.userInfo[@"slot"] isEqual:self.tgAdvancedSlot])return;
    uint32_t floor=[note.userInfo[@"maxID"] unsignedIntValue];if(!floor)return;
    self.tg53119ClearFloor=MAX(self.tg53119ClearFloor,floor);self.tg53116Resync=YES;self.updateDirty=YES;
    NSIndexSet *removed=[self.messages indexesOfObjectsPassingTest:^BOOL(NSDictionary *r,NSUInteger i,BOOL *stop){(void)i;(void)stop;uint32_t mid=[r[@"id"] unsignedIntValue];return mid&&mid<=floor;}];
    [self.messages removeObjectsAtIndexes:removed];[self.seenMessages removeAllObjects];[self.heightCache removeAllObjects];self.oldestID=0;
    for(NSDictionary *r in self.messages){NSNumber *mid=r[@"id"];if(mid.unsignedIntValue){[self.seenMessages addObject:mid];if(!self.oldestID||mid.unsignedIntValue<self.oldestID)self.oldestID=mid.unsignedIntValue;}}
    self.hasMore=!self.initialHistoryReady;self.tgPinsDirty=YES;self.tgPinsGeneration++;self.tgPinsFromServer=YES;NSMutableArray *remainingPins=[NSMutableArray new];for(NSDictionary *pin in self.tgPins)if([pin[@"id"] unsignedIntValue]>floor)[remainingPins addObject:pin];self.tgPins=remainingPins;[self tgUpdatePinnedBar];
    if(self.initialHistoryReady){self.stateLabel.text=self.messages.count?@"":@"No messages";TG111ConversationReload(self.table);[self tgSaveHistory];}
    [self tgUpdate:nil];
}
- (void)tgUpdate:(NSNotification *)note {
    NSString *channelKey=note.userInfo[@"channelKey"];
    if(channelKey&&![channelKey isEqual:self.dialog[@"peerKey"]])return;
    if([note.userInfo[@"channelResync"] boolValue]||[note.userInfo[@"globalResync"] boolValue])self.tg53116Resync=YES;
    [self tgSyncInlineUploads:nil];
    NSArray *events=note.userInfo[@"events"];
    for(NSDictionary *e in events)if([e[@"_"] isEqual:@"updateDraftMessage"]&&!e[@"top_msg_id"]&&!e[@"saved_peer_id"]&&[TGAdvancedPeerKey(e[@"peer"]) isEqual:self.dialog[@"peerKey"]])[self tg28ReceiveDraft:e[@"draft"]];
    if(self.tgNativeMenu||self.tgKeyboardTransition){if(events.count){if(!self.tgMenuDeferredEvents)self.tgMenuDeferredEvents=[NSMutableArray array];[self.tgMenuDeferredEvents addObjectsFromArray:events];}self.updateDirty=YES;return;}
    if(self.tgMenuDeferredEvents.count){NSMutableArray *pending=self.tgMenuDeferredEvents;self.tgMenuDeferredEvents=nil;if(events.count)[pending addObjectsFromArray:events];events=pending;}
    for(NSDictionary *e in events){NSString *kind=e[@"_"];NSString *key=nil;if([kind isEqual:@"updateChannel"])key=[NSString stringWithFormat:@"channel:%@",e[@"channel_id"]];else if([kind isEqual:@"updateChat"])key=[NSString stringWithFormat:@"chat:%@",e[@"chat_id"]];if([key isEqual:self.dialog[@"peerKey"]]){self.tgAllowedReactions=nil;self.tg75CustomPolicy=nil;self.tgPolicyAt=0;self.tgPolicyGeneration++;self.tg523PolicyPending=YES;}}
    if(self.tg523PolicyPending)[self updateComposer];
    [self tgRefreshChatPolicy];
    [self tgApplyAdvancedEvents:events];
    for(NSDictionary *event in events){NSString *kind=event[@"_"];BOOL channel=[kind isEqualToString:@"updateDeleteChannelMessages"];
        if(!channel&&![kind isEqualToString:@"updateDeleteMessages"])continue;
        NSString *key=self.dialog[@"peerKey"];
        if(channel){if(![key isEqualToString:[NSString stringWithFormat:@"channel:%@",event[@"channel_id"]]])continue;}
        else if([key hasPrefix:@"channel:"])continue;
        NSSet *ids=[NSSet setWithArray:event[@"messages"]?:@[]];
        if(ids.count&&self.tg5315HistoryStarted&&!self.initialHistoryReady&&!self.loading&&self.view.window&&!self.tgLeaving&&[self tgAdvancedValid]){self.tg110HistoryGeneration++;[self.heightCache removeAllObjects];[self loadHistory];}
        NSIndexSet *removed=[self.messages indexesOfObjectsPassingTest:^BOOL(NSDictionary *r,NSUInteger i,BOOL *stop){(void)i;(void)stop;return [ids containsObject:r[@"id"]];}];if(removed.count){[self.messages removeObjectsAtIndexes:removed];[self.seenMessages minusSet:ids];[self.tgSelectedIDs minusSet:ids];[self tgSaveHistory];[self.heightCache removeAllObjects];TG111ConversationReload(self.table);[self tgUpdateSelection];}
    }
    BOOL reactionOnly=events.count>0&&!self.tg53116Resync&&![note.userInfo[@"globalResync"] boolValue]&&![note.userInfo[@"channelResync"] boolValue];
    for(NSDictionary *e in events)if(![e[@"_"] isEqual:@"updateMessageReactions"]||![e[@"reactions"] isKindOfClass:[NSDictionary class]]||[e[@"reactions"][@"min"] boolValue]||e[@"saved_peer_id"]){reactionOnly=NO;break;}
    if(reactionOnly)return;
    self.updateTicks++;
    if([note.userInfo[@"changed"] boolValue]&&self.tgPinsLastFetch>0&&[NSDate timeIntervalSinceReferenceDate]-self.tgPinsLastFetch>60)self.tgPinsDirty=YES;
    [self tgMaybeRefreshPins];
    if ([note.userInfo[@"changed"] boolValue] || self.updateTicks%2==0) self.updateDirty=YES;
    if (self.tgLeaving || self.tg72Intent || TG72ReactionVisualBusy(self.table) || self.tgSelectedIDs || self.tgNativeMenu || self.tgReplyDragID || self.tgDetachedHistory || self.tgPinJumpID || self.tgHistoryApplying || self.tgForwardPickerActive || !self.updateDirty || self.updateBusy || self.loading || self.sending || !self.initialHistoryReady || !self.view.window || self.table.dragging || self.table.decelerating) return;
    self.updateDirty=NO;self.updateBusy=YES;
    __weak TGConversationController *weakSelf=self;
    void (^refreshComplete)(NSArray *,BOOL,NSString *)=^(NSArray *messages,BOOL more,NSString *error){
        (void)more;TGConversationController *c=weakSelf;if(!c)return;c.updateBusy=NO;
        if(![c tgAdvancedValid]||c.tgLeaving||error||!messages||c.tg72Intent||TG72ReactionVisualBusy(c.table)||c.tgSelectedIDs||c.tgKeyboardTransition||c.tgNativeMenu||c.tgReplyDragID||c.tgDetachedHistory||c.tgForwardPickerActive||(c.updateDirty&&c.tgServerHistory)||c.loading||c.sending||c.table.dragging||c.table.decelerating||(TGConversationIsSaved(c.dialog)&&c.table.tracking)||c.tgPinJumpID){c.updateDirty=YES;[c tgContinuePinJump];if(!c.tgPinJumpID)[c tgAutoOlder];return;}

        // The latest server page is authoritative only within its covered ID range.
        // Keep older pages and unconfirmed local messages intact.
        BOOL bottom=c.table.contentSize.height-c.table.contentOffset.y-CGRectGetHeight(c.table.bounds)<=2;
        NSMutableDictionary *remote=[NSMutableDictionary dictionary];uint32_t floorID=UINT32_MAX;
        for(NSDictionary *row in messages){NSNumber *mid=row[@"id"];if(!mid.unsignedIntValue||mid.unsignedIntValue<=c.tg53119ClearFloor)continue;remote[mid]=row;floorID=MIN(floorID,mid.unsignedIntValue);}
        [c tgRoundPruneConfirmed:messages];
        BOOL reset=c.tg53116Resync;c.tg53116Resync=NO;
        NSMutableArray *merged=[NSMutableArray array];NSMutableArray *pending=[NSMutableArray array];
        for(NSDictionary *row in c.messages){NSNumber *mid=row[@"id"];if(!mid.unsignedIntValue){if(!row[@"tgUploadConfirmedID"]||!remote[row[@"tgUploadConfirmedID"]])[pending addObject:row];continue;}if(!reset&&!remote[mid]&&more&&mid.unsignedIntValue>c.tg53119ClearFloor&&mid.unsignedIntValue<floorID)[merged addObject:row];}
        [merged addObjectsFromArray:remote.allValues];
        [merged sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"id"] compare:b[@"id"]];}];
        [merged addObjectsFromArray:pending];
        c.tgServerHistory=YES;if(reset||!more)c.hasMore=more;[c tgRefreshChatPolicy];[c tgMaybeRefreshPins];
        if([merged isEqualToArray:c.messages]){[c tgReadTick];[c tgUpdateLatestButton];[c tgAutoOlder];return;}
        if([c tgMergeAdvancedOnly:merged]){[c tgReadTick];[c tgUpdateLatestButton];[c tgAutoOlder];return;}
        NSIndexPath *first=[[c.table indexPathsForVisibleRows] firstObject];NSNumber *anchor=nil;CGFloat delta=0;
        if(first&&first.row<(NSInteger)c.messages.count){anchor=c.messages[first.row][@"id"];delta=c.table.contentOffset.y-[c.table rectForRowAtIndexPath:first].origin.y;}
        c.messages=merged;[c tgSaveHistory];[c.seenMessages removeAllObjects];[c.heightCache removeAllObjects];c.oldestID=0;
        for(NSDictionary *row in merged){NSNumber *mid=row[@"id"];if(mid.unsignedIntValue){[c.seenMessages addObject:mid];if(!c.oldestID||mid.unsignedIntValue<c.oldestID)c.oldestID=mid.unsignedIntValue;}}
        if(reset)c.hasMore=more;else if(!more)c.hasMore=NO;
        c.stateLabel.text=merged.count?@"":@"No messages";
        [c.olderButton setTitle:c.tgHistoryFailed?@"Load failed - retry":(c.hasMore?@"Older messages":@"Beginning of loaded history") forState:UIControlStateNormal];[c updateComposer];
        TG111ConversationReload(c.table);[c.table layoutIfNeeded];
        if(bottom)[c scrollToLatest:NO];else if(anchor.unsignedIntValue){for(NSUInteger i=0;i<merged.count;i++){if([merged[i][@"id"] isEqual:anchor]){CGRect rect=[c.table rectForRowAtIndexPath:[NSIndexPath indexPathForRow:[c tgAlbumHead:i] inSection:0]];CGFloat maxY=MAX(0,c.table.contentSize.height-CGRectGetHeight(c.table.bounds));[c.table setContentOffset:CGPointMake(0,MAX(0,MIN(maxY,rect.origin.y+delta))) animated:NO];break;}}}
        [c tgReadTick];[c tgUpdateLatestBadge];[c tgUpdateLatestButton];[c tgAutoOlder];
    };
    if(!self.tgServerHistory)[TGHistoryService fetchVisibleDialog:self.dialog beforeID:0 completion:refreshComplete];
    else [TGHistoryService fetchDialog:self.dialog beforeID:0 completion:refreshComplete];
}


- (void)tgMessagePress:(UILongPressGestureRecognizer *)press {
    if(TG115TableMoving(self.table)||self.table.decelerating||!self.table.scrollEnabled)return;
    if(self.tgSearchActive||self.tgNativeMenu||self.tgReplyDragID||self.tgPinJumpID||self.tgHistoryApplying||![self tgAdvancedValid]||self.tgSelectedIDs||press.state!=UIGestureRecognizerStateBegan||self.loading||self.sending||self.presentedViewController)return;
    NSIndexPath *path=[self.table indexPathForRowAtPoint:[press locationInView:self.table]];
    if(!path||path.row>=(NSInteger)self.messages.count)return;
    TGMessageCell *sourceCell=(TGMessageCell *)[self.table cellForRowAtIndexPath:path];if(self.voiceState||!sourceCell||CGRectGetHeight(sourceCell.bounds)<1||[sourceCell tg76ReactionHit:[press locationInView:sourceCell]])return;NSDictionary *row=[sourceCell tgAlbumMessageAtPoint:[press locationInView:sourceCell]]?:self.messages[path.row];if(TGIsServiceRow(row))return;if(row[@"tgUploadToken"]){[self tgInlineAction:row];return;}uint32_t mid=[row[@"id"] unsignedIntValue];if(!mid)return;
    NSString *link=[sourceCell tg92URLAtPoint:[press locationInView:sourceCell]];
    if(link.length){UIAlertController *sheet=[UIAlertController alertControllerWithTitle:nil message:link preferredStyle:UIAlertControllerStyleActionSheet];__weak TGConversationController *weak=self;
        [sheet addAction:[UIAlertAction actionWithTitle:@"Open Link" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;dispatch_async(dispatch_get_main_queue(),^{TGConversationController *c=weak;if(c.presentedViewController)[c dismissViewControllerAnimated:NO completion:^{[c tg92OpenURL:link];}];else [c tg92OpenURL:link];});}]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Copy Link" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[UIPasteboard generalPasteboard].string=link;}]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];sheet.popoverPresentationController.sourceView=sourceCell;CGPoint p=[press locationInView:sourceCell];sheet.popoverPresentationController.sourceRect=CGRectMake(p.x,p.y,1,1);[self presentViewController:sheet animated:YES completion:nil];return;}
    BOOL outgoing=[row[@"outgoing"] boolValue];BOOL channel=[self.dialog[@"peerKey"] hasPrefix:@"channel:"];
    [self tgCloseStickers];TGNativeMessageMenu *menu=[[TGNativeMessageMenu alloc]initWithFrame:self.view.bounds];
    __weak TGConversationController *weakSelf=self;
    NSMutableArray *extra=[NSMutableArray new];BOOL protected=[row[@"tgNoForward"] boolValue]||[self.dialog[@"peer"][@"noforwards"] boolValue]||[row[@"document"][@"tg43Protected"] boolValue];
    if([row[@"tgPoll"] count])[extra addObject:[TGContextAction actionWithTitle:@"Poll / quiz…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[weakSelf tgAMPollMenu:mid];}]];
    if([row[@"tgPoll"][@"openAnswers"] boolValue]&&![row[@"tgPoll"][@"closed"] boolValue])[extra addObject:[TGContextAction actionWithTitle:@"Manage poll answers" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(!c||![c tgAdvancedValid])return;TG99OpenPollOptions(c,c.dialog,@(mid),[c tgMessageForID:mid][@"tgPoll"],c.tgAdvancedSlot,^{TGConversationController *v=weakSelf;if(v)[v tgAMPerform:@"results" parameters:@{@"id":@(mid),@"pollID":[v tgMessageForID:mid][@"tgPoll"][@"id"]?:@0}];});}]];
    if([row[@"tgBotMarkup"][@"rows"] count])[extra addObject:[TGContextAction actionWithTitle:@"Bot buttons…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[weakSelf tgBotMenu:mid];}]];
    if(!self.tgEditID&&TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]))[menu addAction:[TGContextAction actionWithTitle:@"Reply" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;[c tgReplyApply:row focus:YES];}]];
    if(self.tgReplyID&&!self.tgEditID)[extra addObject:[TGContextAction actionWithTitle:@"Cancel reply" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;[c tgReplyClear];}]];
    if(!protected)[menu addAction:[TGContextAction actionWithTitle:@"Forward" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[weakSelf tgForwardRow:row];}]];
    if(!outgoing&&TGAdvancedLayerSupported()&&[self.dialog[@"peer"][@"bot"] boolValue]&&[self.dialog[@"peer"][@"id"] unsignedLongLongValue]==1271266957ull)[extra addObject:[TGContextAction actionWithTitle:@"Block reply sender" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(c&&[c tgAdvancedValid])TG103BlockReplies(c,c.dialog,mid,c.tgAdvancedSlot);}]];
    if(!outgoing&&TGAdvancedLayerSupported()&&[self.dialog[@"peer"][@"megagroup"] boolValue]&&([self.dialog[@"peer"][@"creator"] boolValue]||[self.dialog[@"peer"][@"admin_rights"] isKindOfClass:[NSDictionary class]])&&[row[@"tgSenderPeer"][@"peerKey"] hasPrefix:@"user:"]&&TG26Peer(row[@"tgSenderPeer"]))[extra addObject:[TGContextAction actionWithTitle:@"Report member spam" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(c&&[c tgAdvancedValid])TG103ReportGroupSpam(c,c.dialog,row[@"tgSenderPeer"],mid,c.tgAdvancedSlot);}]];
    if(!outgoing&&!TGConversationIsSaved(self.dialog)&&TGAdvancedLayerSupported())[extra addObject:[TGContextAction actionWithTitle:@"Report message" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(c&&[c tgAdvancedValid])TG103ReportMessage(c,c.dialog,mid,c.tgAdvancedSlot);}]];
    if(channel||(outgoing&&[self.dialog[@"peerKey"] hasPrefix:@"user:"]&&!TGConversationIsSaved(self.dialog)))[extra addObject:[TGContextAction actionWithTitle:@"Message information" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(c)TG80MessageInfo(c,c.dialog,mid,outgoing,c.tgAdvancedSlot);}]];
    if(TGAdvancedLayerSupported()&&([row[@"document"][@"tg106AttachedStickers"] boolValue]||[row[@"photo"][@"tg106AttachedStickers"] boolValue]))[extra addObject:[TGContextAction actionWithTitle:@"Attached sticker packs" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(c)TG91OpenAttachedStickers(c,row,c.tgAdvancedSlot);}]];
    if(TGAdvancedLayerSupported()&&[row[@"tgReactable"] boolValue]){
        if(TGConversationIsSaved(self.dialog))[menu addAction:[TGContextAction actionWithTitle:@"Saved tags…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(c)TG33OpenSavedTagPicker(c,c.dialog,mid,c.tgAdvancedSlot);}]];
        if(outgoing&&([self.dialog[@"peerKey"] hasPrefix:@"chat:"]||(channel&&[self.dialog[@"peer"][@"megagroup"] boolValue])))[extra addObject:[TGContextAction actionWithTitle:@"Read by…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(c)TG33OpenReaders(c,c.dialog,mid,c.tgAdvancedSlot);}]];
        if([row[@"tgReactionListVisible"] boolValue]&&!TGConversationIsSaved(self.dialog))[extra addObject:[TGContextAction actionWithTitle:@"Reaction details…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(c)TG33OpenReactions(c,c.dialog,mid,c.tgAdvancedSlot);}]];
        NSArray *allowed=TGConversationIsSaved(self.dialog)?@[]:[self tgReactionOptions];
        menu.emojis=[allowed copy];menu.chosenReactions=TGSharedChosenReactions(row);
        menu.react=^(NSString *emoji){TGConversationController *c=weakSelf;NSDictionary *fresh=[c tgMessageForID:mid];if(!fresh)return;for(NSDictionary *r in fresh[@"tgReactions"]){if([r[@"emoji"] isEqual:emoji]&&[r[@"chosen"] boolValue]){emoji=@"";break;}}[c tgSetReaction:emoji message:mid];};
        if(allowed.count)[extra addObject:[TGContextAction actionWithTitle:@"More reactions" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[weakSelf tgShowReactionPicker:row];}]];
        if(TGAdvancedCanPin(self.dialog)){BOOL pinned=[row[@"tgPinned"] boolValue]||[self tgPinnedContains:mid];
            NSString *label=pinned?@"Unpin message":@"Pin message";
            [menu addAction:[TGContextAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[weakSelf tgSetPin:mid unpin:pinned local:NO];}]];
            if(!pinned&&[self.dialog[@"peerKey"] hasPrefix:@"user:"]&&![self.dialog[@"peer"][@"self"] boolValue])
                [extra addObject:[TGContextAction actionWithTitle:@"Pin for me" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[weakSelf tgSetPin:mid unpin:NO local:YES];}]];
        }
    }
    if(!protected&&[row[@"tg36Animated"] boolValue])[menu addAction:[TGContextAction actionWithTitle:@"Save GIF" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(c)TG36SaveGIF(c,row[@"document"],c.tgAdvancedSlot);}]];
    NSDictionary *doc=TGDocumentExportOrigin(row[@"document"],row,self.dialog);
    if(TGDocumentCanExport(doc)){
        NSString *share=TGVideoIsVideo(doc)?@"Share video":@"Share file";
        [menu addAction:[TGContextAction actionWithTitle:share style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGDocumentExport(doc,weakSelf,NO);}]];
        [menu addAction:[TGContextAction actionWithTitle:@"Save to file" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGDocumentExport(doc,weakSelf,YES);}]];
    }
    if(doc.count){NSString *state=TGDocumentStatus(doc)[@"state"];if([state isEqual:@"loading"]||[state isEqual:@"paused"])[extra addObject:[TGContextAction actionWithTitle:@"Cancel download" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGCancelDocument(doc);}]];}
    if(!protected&&[row[@"text"] length])[menu addAction:[TGContextAction actionWithTitle:@"Copy" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[UIPasteboard generalPasteboard].string=row[@"text"];}]];
    if(!self.tgEditID&&outgoing&&TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"])&&TG47CanEditText(row)){
        [menu addAction:[TGContextAction actionWithTitle:@"Edit" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[weakSelf tg91CheckEdit:row];}]];
    }
    if(extra.count)[menu addAction:[TGContextAction actionWithTitle:@"More…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(!c||![c tgAdvancedValid]||!c.view.window||c.presentedViewController)return;
        UIAlertController *sheet=[UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:UIAlertControllerStyleActionSheet];for(TGContextAction *item in extra){[sheet addAction:[UIAlertAction actionWithTitle:item.title style:item.style handler:^(UIAlertAction *action){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TGConversationController *owner=weakSelf;if(owner&&[owner tgAdvancedValid]&&[owner tgMessageForID:mid]&&owner.view.window&&!owner.presentedViewController&&item.handler)item.handler(action);});}]];}
        [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];sheet.popoverPresentationController.sourceView=c.view;sheet.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(c.view.bounds),CGRectGetMidY(c.view.bounds),1,1);[c presentViewController:sheet animated:YES completion:nil];
    }]];
    if(!self.tgEditID)[menu addAction:[TGContextAction actionWithTitle:@"Select messages" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[weakSelf tgSelectBatch:mid];}]];
    if(!channel||outgoing){
        [menu addAction:[TGContextAction actionWithTitle:@"Delete..." style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weakSelf;if(!c)return;
            UIAlertController *confirm=[UIAlertController alertControllerWithTitle:@"Delete message?" message:channel?@"This removes the message for channel participants.":@"Choose who the message is deleted for." preferredStyle:UIAlertControllerStyleAlert];
            if(!channel)[confirm addAction:[UIAlertAction actionWithTitle:@"Delete for me" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){(void)x;[weakSelf tgChange:mid text:nil revoke:NO];}]];
            [confirm addAction:[UIAlertAction actionWithTitle:@"Delete for everyone" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){(void)x;[weakSelf tgChange:mid text:nil revoke:YES];}]];
            [confirm addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
            [c presentViewController:confirm animated:YES completion:nil];
        }]];
    }
    TGMessageCell *cell=(TGMessageCell *)[self.table cellForRowAtIndexPath:path];
    if(![cell isKindOfClass:[TGMessageCell class]]||![cell tgReplyMessageID])return;uint32_t sourceID=[cell tgReplyMessageID];
    UIWindow *host=self.view.window;if(!host)return;
    CGRect anchor=CGRectZero;menu.roundPreview=[row[@"document"][@"tgRoundVideo"] boolValue];menu.preview=menu.roundPreview?[cell tgRoundContextSnapshotInView:host rect:&anchor]:[cell tgContextSnapshotInView:host rect:&anchor];if(!menu.preview)menu.roundPreview=NO;
    if(menu.roundPreview){
        UIView *thumbnail=menu.preview;TGRoundMenuPreview *live=[[TGRoundMenuPreview alloc]initWithFrame:anchor];live.clipsToBounds=YES;live.backgroundColor=[UIColor blackColor];
        // Put the thumbnail in the backing contents, below the shared AVPlayerLayer.
        if([thumbnail isKindOfClass:[UIImageView class]]){live.layer.contents=(__bridge id)((UIImageView *)thumbnail).image.CGImage;live.layer.contentsGravity=kCAGravityResizeAspectFill;}
        menu.preview=live;
        __weak TGNativeMessageMenu *weakMenu=menu;
        menu.roundRefresh=^(BOOL checkDownload){TGConversationController *c=weakSelf;TGNativeMessageMenu *m=weakMenu;TGMessageCell *source=c.tgMenuSourceCell;
            if(!c||!m||m.closing||c.tgNativeMenu!=m||[source tgReplyMessageID]!=sourceID||![c tgAdvancedValid])return;
            if([TGMessageCell tgRoundMatchesRow:row peer:c.dialog[@"peerKey"] slot:c.tgAdvancedSlot]){[source tgRoundContextAttachToView:m.preview];[m updateRoundControl:[[[TGMessageCell tgRoundState] objectForKey:@"playing"] boolValue]?@"playing":@"play"];}
            else if(checkDownload||[m.roundControlState isEqual:@"playing"]||!m.roundControlState){NSString *state=TGDocumentStatus(row[@"document"])[@"state"];[m updateRoundControl:[state isEqual:@"loading"]?@"loading":TGDocumentReadyPath(row[@"document"])?@"play":@"download"];}
        };
        menu.roundTap=^{TGConversationController *c=weakSelf;TGNativeMessageMenu *m=weakMenu;TGMessageCell *source=c.tgMenuSourceCell;
            if(!c||!m||m.closing||c.tgNativeMenu!=m||[source tgReplyMessageID]!=sourceID||![c tgAdvancedValid]||c.tgLeaving||c.voiceState)return;
            if([TGMessageCell tgRoundMatchesRow:row peer:c.dialog[@"peerKey"] slot:c.tgAdvancedSlot])[TGMessageCell tgToggleActiveRound];
            else if(![TGDocumentStatus(row[@"document"])[@"state"] isEqual:@"loading"]&&source.tgOpenDocument){NSMutableDictionary *doc=[row[@"document"] mutableCopy];doc[@"tgOriginMessage"]=row[@"id"];source.tgOpenDocument(doc);}
            if(m.roundRefresh)m.roundRefresh(YES);
        };
    }
    menu.anchor=CGRectIsEmpty(anchor)?[self.table convertRect:[self.table rectForRowAtIndexPath:path] toView:host]:anchor;
    menu.frame=host.bounds;menu.safe=[self.table convertRect:self.table.bounds toView:host];menu.outgoing=outgoing||TGConversationIsSaved(self.dialog);
    self.tgMenuSourceCell=cell;self.tgMenuSourceID=sourceID;
    self.tgMenuRestoreKeyboard=self.input.isFirstResponder;
    menu.closed=^(TGNativeMessageMenu *closed,void (^action)(void)){
        TGConversationController *c=weakSelf;if(!c||c.tgNativeMenu!=closed)return;
        if([c.tgMenuSourceCell tgReplyMessageID]==sourceID){if(closed.roundPreview)[c.tgMenuSourceCell tgRoundContextAttachToView:nil];[c.tgMenuSourceCell tgContextSetBubbleHidden:NO];}
        c.tgMenuSourceCell=nil;c.tgMenuSourceID=0;
        if(c.tg112MenuOwnsScroll){
            if(CGRectEqualToRect(c.tgMenuTableFrame,c.table.frame)&&!CGPointEqualToPoint(c.tgMenuOffset,c.table.contentOffset))[c.table setContentOffset:c.tgMenuOffset animated:NO];
            c.table.scrollEnabled=c.tgMenuScrollEnabled;
        }
        c.tg112MenuOwnsScroll=NO;c.tgLastScrollY=c.table.contentOffset.y;c.tgNativeMenu=nil;
        [c tg112SavedScrollState];
        BOOL restore=c.tgMenuRestoreKeyboard;c.tgMenuRestoreKeyboard=NO;
        if(c.tgLeaving)return;
        if(action&&c.view.window&&[c tgAdvancedValid]&&[c tgMessageForID:mid]&&!c.presentedViewController)action();
        else if(!action&&restore&&c.view.window&&!c.presentedViewController)[c.input becomeFirstResponder];
        if(!c.tgKeyboardTransition){[c tgRoundPlaybackChanged:nil];[c tgAudioChanged:nil];[c tgUpdate:nil];}
    };
    self.tgNativeMenu=menu;self.tg112MenuOwnsScroll=NO;
    // Pending menus must not lock any conversation before the overlay is visible.
    __weak TGNativeMessageMenu *pendingMenu=menu;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,1200*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        TGConversationController *c=weakSelf;TGNativeMessageMenu *m=pendingMenu;
        if(c&&m&&c.tgNativeMenu==m&&!m.panel&&!m.closing){
            TGPerfMetric(@"chat_scroll_pending_menu_cancel",1);[m finish:nil animated:NO];
        }
    });
    menu.accessibilityViewIsModal=YES;
    if(self.tgMenuRestoreKeyboard){[self.input resignFirstResponder];}else if(self.keyboardOverlap){[host endEditing:YES];}
    if(!self.tgKeyboardTransition&&!self.keyboardOverlap)[self tgOpenPendingMenu];
    else if(!self.tgKeyboardTransition){[self tgOpenPendingMenu];}
}
- (void)tgOpenPendingMenu {
    TGNativeMessageMenu *menu=self.tgNativeMenu;UIWindow *host=self.view.window;
    if(!menu||menu.panel||menu.closing||self.tgLeaving)return;
    if(!host||![self tgAdvancedValid]){[menu finish:nil animated:NO];return;}
    if(TG115TableMoving(self.table)||self.table.decelerating){self.tgMenuRestoreKeyboard=NO;[menu finish:nil animated:NO];return;}
    // Reacquire the visible source after the keyboard changes the viewport.
    for(TGMessageCell *cell in self.table.visibleCells){if([cell isKindOfClass:[TGMessageCell class]]&&[cell tgReplyMessageID]==self.tgMenuSourceID){
        self.tgMenuSourceCell=cell;CGRect anchor=menu.roundPreview?[cell tgRoundContextRectInView:host]:[cell tgContextRectInView:host];if(!CGRectIsEmpty(anchor))menu.anchor=anchor;
        if(menu.preview)[cell tgContextSetBubbleHidden:YES];break;
    }}
    self.tgMenuOffset=self.table.contentOffset;self.tgMenuTableFrame=self.table.frame;
    menu.frame=host.bounds;menu.safe=[self.table convertRect:self.table.bounds toView:host];
    if(menu.roundPreview){
        // Only visible neighbours move; table geometry, row IDs and layout caches stay untouched.
        NSMutableArray *cells=[NSMutableArray array];NSMutableArray *frames=[NSMutableArray array];NSMutableArray *transforms=[NSMutableArray array];NSMutableArray *ids=[NSMutableArray array];
        TGMessageCell *source=self.tgMenuSourceCell;NSIndexPath *sourcePath=[self.table indexPathForCell:source];
        if(sourcePath){CGRect sourceRect=[self.table convertRect:[self.table rectForRowAtIndexPath:sourcePath] toView:host];
            for(UITableViewCell *v in self.table.visibleCells){if(v==source||![v isKindOfClass:[TGMessageCell class]])continue;NSIndexPath *ip=[self.table indexPathForCell:v];if(!ip)continue;[cells addObject:v];[frames addObject:[NSValue valueWithCGRect:[self.table convertRect:[self.table rectForRowAtIndexPath:ip] toView:host]]];[transforms addObject:[NSValue valueWithCGAffineTransform:v.transform]];[ids addObject:@([(TGMessageCell *)v tgReplyMessageID])];}
            menu.displace=^(CGRect reserved){CGFloat up=CGRectIsNull(reserved)?0:MIN(0,CGRectGetMinY(reserved)-8-CGRectGetMinY(sourceRect));CGFloat down=CGRectIsNull(reserved)?0:MAX(0,CGRectGetMaxY(reserved)+8-CGRectGetMaxY(sourceRect));
                for(NSUInteger i=0;i<cells.count;i++){TGMessageCell *v=cells[i];if([v tgReplyMessageID]!=[ids[i] unsignedIntValue])continue;CGRect r=[frames[i] CGRectValue];CGAffineTransform t=[transforms[i] CGAffineTransformValue];CGFloat dy=CGRectGetMidY(r)<CGRectGetMidY(sourceRect)?up:down;v.transform=CGAffineTransformConcat(t,CGAffineTransformMakeTranslation(0,dy));}
            };
        }
    }
    if(!self.tg112MenuOwnsScroll){self.tgMenuScrollEnabled=self.table.scrollEnabled;self.tg112MenuOwnsScroll=YES;self.table.scrollEnabled=NO;}
    [host addSubview:menu];[menu open];[self tg112SavedScrollState];
}
- (void)tgChange:(uint32_t)mid text:(NSString *)text revoke:(BOOL)revoke {
    if(self.loading||self.sending){[self showSendError:@"Another message operation is in progress. Please retry."];return;}
    self.sending=YES;[self updateComposer];__weak TGConversationController *weakSelf=self;
    TGLifecycleChange(self.dialog,mid,text,revoke,^(NSString *error){
        TGConversationController *c=weakSelf;if(!c)return;c.sending=NO;
        if(error){[c updateComposer];if(c.view.window)[c showSendError:error];return;}
        for(NSUInteger i=0;i<c.messages.count;i++){NSDictionary *row=c.messages[i];if([row[@"id"] unsignedIntValue]!=mid)continue;
            if(text){NSMutableDictionary *edited=[row mutableCopy];edited[@"text"]=text;c.messages[i]=edited;}
            else{[c.messages removeObjectAtIndex:i];[c.seenMessages removeObject:row[@"id"]];}break;}
        [c tgSaveHistory];[c.heightCache removeAllObjects];TG111ConversationReload(c.table);[c updateComposer];c.updateDirty=YES;
    });
}
#pragma mark - Inline editing
// Server-generated preview of the first validated HTTP(S) link only.
- (NSString *)tg23FirstURL {
    NSString *text=self.input.text?:@"";if(!text.length||text.length>4096)return nil;
    static NSDataDetector *detector;static dispatch_once_t once;dispatch_once(&once,^{detector=[NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:NULL];});
    __block NSString *raw=nil;__block NSUInteger first=NSNotFound;
    if([text rangeOfString:@"."].location!=NSNotFound||[text rangeOfString:@"://"].location!=NSNotFound)[detector enumerateMatchesInString:text options:0 range:NSMakeRange(0,text.length) usingBlock:^(NSTextCheckingResult *m,NSMatchingFlags flags,BOOL *stop){(void)flags;NSURL *u=TGSharedValidatedURL(m.URL.absoluteString);if([@[@"http",@"https"] containsObject:u.scheme.lowercaseString?:@""]&&[u.absoluteString lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=2048){raw=u.absoluteString;first=m.range.location;*stop=YES;}}];
    [self.input.attributedText enumerateAttribute:@"messageEntityTextUrl" inRange:NSMakeRange(0,text.length) options:0 usingBlock:^(id value,NSRange r,BOOL *stop){if(r.location>=first){*stop=YES;return;}if(![value isKindOfClass:[NSString class]])return;NSURL *u=TGSharedValidatedURL(value);if([@[@"http",@"https"] containsObject:u.scheme.lowercaseString?:@""]&&[u.absoluteString lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=2048){raw=u.absoluteString;first=r.location;*stop=YES;}}];
    return raw;
}
- (void)tg23PreviewTheme {
    self.tg23PreviewPanel.backgroundColor=TGThemeColor(@"group");self.tg23PreviewTitle.textColor=TGThemeColor(@"accent");self.tg23PreviewDetail.textColor=TGThemeColor(@"secondary");self.tg23PreviewClose.tintColor=TGThemeColor(@"accent");
}
- (BOOL)tg23PreviewVisible {
    return self.tg23Candidate.length&&![self.tg23Candidate isEqual:self.tg23Suppressed]&&self.tg23PreviewTitle.text.length&&
        !self.tgEditID&&!self.tgSearchActive&&!self.tgSelectedIDs&&!self.voiceState&&![self tgReadOnlyComposer];
}
- (void)tg23PreviewChanged {
    if(!self.tg23PreviewPanel)return;
    if(self.tgEditID||self.tgLeaving||![self tgAdvancedValid]){[self tg23InvalidatePreview];return;}
    NSString *url=[self tg23FirstURL];
    if(!url&&!self.tg23Candidate){self.tg23Suppressed=nil;return;}
    if([url isEqual:self.tg23Candidate])return;
    ++self.tg23PreviewGeneration;self.tg23PreviewRetries=0;
    if(self.tg23Suppressed&&![self.tg23Suppressed isEqual:url])self.tg23Suppressed=nil;
    self.tg23Candidate=url;self.tg23PreviewPending=url.length&&![url isEqual:self.tg23Suppressed];
    self.tg23PreviewTitle.text=self.tg23PreviewPending?@"Link preview":nil;
    self.tg23PreviewDetail.text=self.tg23PreviewPending?[NSURL URLWithString:url].host:nil;
    [self.view setNeedsLayout];
    if(self.tg23PreviewPending)[self tg23SchedulePreview];
}
- (void)tg23SchedulePreview {
    NSUInteger gen=self.tg23PreviewGeneration;__weak TGConversationController *weak=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.65*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGConversationController *c=weak;if(c&&c.tg23PreviewGeneration==gen)[c tg23StartPreview];});
}
- (void)tg23StartPreview {
    if(!self.tg23PreviewPending||self.tg23PreviewBusy||self.tgEditID||self.tgLeaving||!self.view.window||![self tgAdvancedValid]||[self tgReadOnlyComposer])return;
    self.tg23PreviewPending=NO;self.tg23PreviewBusy=YES;NSUInteger gen=self.tg23PreviewGeneration;NSString *url=self.tg23Candidate;
    __weak TGConversationController *weak=self;
    TG23FetchPreview(url,self.tgAdvancedSlot,^(NSDictionary *preview,NSString *error){
        TGConversationController *c=weak;if(!c)return;c.tg23PreviewBusy=NO;
        if(![c tgAdvancedValid]||c.tgLeaving||!c.view.window)return;
        if(c.tg23PreviewGeneration!=gen){if(c.tg23PreviewPending)[c tg23SchedulePreview];return;}
        if([preview[@"pending"] boolValue]&&c.tg23PreviewRetries<1){
            c.tg23PreviewRetries++;c.tg23PreviewPending=YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(2*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGConversationController *next=weak;if(next&&next.tg23PreviewGeneration==gen)[next tg23StartPreview];});return;
        }
        c.tg23PreviewTitle.text=preview[@"title"]?:@"Link preview";
        c.tg23PreviewDetail.text=preview[@"detail"]?: (error?@"Preview unavailable":([preview[@"pending"] boolValue]?@"Preview pending":@"No preview available"));
        [c.view setNeedsLayout];
    });
}
- (void)tg23CancelPreview {
    if(![self tg23PreviewVisible])return;
    self.tg23Suppressed=self.tg23Candidate;++self.tg23PreviewGeneration;self.tg23PreviewPending=NO;
    self.tg23PreviewTitle.text=nil;self.tg23PreviewDetail.text=nil;[self tgReplyRelayout];
}
- (void)tg23InvalidatePreview {
    ++self.tg23PreviewGeneration;self.tg23Candidate=nil;self.tg23PreviewPending=NO;self.tg23PreviewTitle.text=nil;self.tg23PreviewDetail.text=nil;self.tg23PreviewPanel.hidden=YES;
}
- (void)tgOpenSearchMessageID:(uint32_t)mid {
    if(!mid||mid>INT32_MAX)return;self.tg92PendingPost=mid;
    if(self.isViewLoaded)[self updateComposer];
}
- (void)tgComposerPreview {
    [self.sharedBar previewEditing:self.tgEditID!=0 replying:self.tgReplyID!=0 author:self.tgReplyAuthor body:self.tgEditID?self.tgEditOriginal:self.tgReplyText];
}
- (void)tg91CheckEdit:(NSDictionary *)row {
    uint32_t mid=[row[@"id"] unsignedIntValue];NSDictionary *peer=TG26Peer(self.dialog);
    if(!mid||!peer||self.tg91EditChecking||self.tgLeaving||![self tgAdvancedValid])return;
    self.tg91EditChecking=YES;NSString *slot=[self.tgAdvancedSlot copy],*key=[self.dialog[@"peerKey"] copy];__weak TGConversationController *w=self;
    TG26RPC(@"messages.getMessageEditData",@{@"peer":peer,@"id":@(mid)},slot,NO,^(NSDictionary *v,NSString *e){
        TGConversationController *c=w;if(!c)return;c.tg91EditChecking=NO;
        if(![c tgAdvancedValid]||![slot isEqual:c.tgAdvancedSlot]||![key isEqual:c.dialog[@"peerKey"]]||c.navigationController.topViewController!=c||c.presentedViewController)return;
        if(e||!v){[c showSendError:e?:@"Message edit is not available"];return;}[c tgBeginEdit:row];
    });
}
- (void)tg103InvalidateVisibleCodes:(NSArray *)rows {
    if(![self tgAdvancedValid]||![self.dialog[@"peerKey"] isEqual:@"user:777000"]||!TGAdvancedLayerSupported())return;
    NSMutableOrderedSet *codes=[NSMutableOrderedSet new];
    for(NSDictionary *r in rows){if(![r[@"tg103LoginCodeSource"] boolValue]||[r[@"outgoing"] boolValue])continue;
        NSString *text=r[@"tgEditSource"];if(![text isKindOfClass:[NSString class]]||text.length>4096)continue;NSData *utf8=[text dataUsingEncoding:NSUTF8StringEncoding];size_t cursor=0;char code[8]={0};
        while(codes.count<32&&tg103_next_code(utf8.bytes,utf8.length,&cursor,code)){[codes addObject:[NSString stringWithUTF8String:code]];}memset(code,0,sizeof(code));
        if(codes.count>=32)break;
    }
    if(codes.count)TG26RPC(@"account.invalidateSignInCodes",@{@"codes":codes.array},self.tgAdvancedSlot,YES,^(id v,NSString *e){(void)v;(void)e;});
}
- (void)tg91ScreenshotTaken:(NSNotification *)note {
    if([UIApplication sharedApplication].applicationState==UIApplicationStateActive&&!self.tgLeaving&&self.view.window&&self.navigationController.topViewController==self&&!self.presentedViewController&&[self.dialog[@"peerKey"] isEqual:@"user:777000"]){
        NSMutableArray *visible=[NSMutableArray new];for(NSIndexPath *path in self.table.indexPathsForVisibleRows)if(path.row>=0&&path.row<(NSInteger)self.messages.count)[visible addObject:self.messages[path.row]];
        [self tg103InvalidateVisibleCodes:visible];
    }
    (void)note;if([UIApplication sharedApplication].applicationState!=UIApplicationStateActive||!self.tg91ScreenshotNotice||self.tgLeaving||![self tgAdvancedValid]||!self.view.window||self.navigationController.topViewController!=self||self.presentedViewController||self.tgNativeMenu||self.tgSelectedIDs||![self.dialog[@"peerKey"] hasPrefix:@"user:"]||TGConversationIsSaved(self.dialog)||[self.dialog[@"peer"][@"bot"] boolValue])return;
    NSDictionary *peer=TG26Peer(self.dialog);if(!peer)return;NSString *slot=[self.tgAdvancedSlot copy];uint64_t random=0;arc4random_buf(&random,sizeof(random));if(!random)random=1;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Screenshot taken" message:@"Notify the other person about this screenshot?" preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];__weak TGConversationController *w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Notify" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act){(void)act;TGConversationController *c=w;if(![c tgAdvancedValid]||![slot isEqual:c.tgAdvancedSlot])return;TG26RPC(@"messages.sendScreenshotNotification",@{@"peer":peer,@"reply_to":@{@"_":@"inputReplyToMessage",@"reply_to_msg_id":@0},@"random_id":@(random)},slot,YES,^(id v,NSString *e){(void)v;if(e&&w.view.window)[w showSendError:e];});}]];
    [self presentViewController:a animated:TGThemeMotion() completion:nil];
}
- (void)tgBeginEdit:(NSDictionary *)row {
    uint32_t mid=[row[@"id"] unsignedIntValue];NSDictionary *fresh=[self tgMessageForID:mid];
    if(!mid||self.sending||self.loading||self.tgSelectedIDs||![self tgAdvancedValid]||!TG47CanEditText(fresh)||!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]))return;
    NSString *text=fresh[@"tgEditSource"]?:fresh[@"text"];
    if(![text isKindOfClass:[NSString class]]||!text.length)return;
    if(self.tgEditID==mid){[self.input becomeFirstResponder];return;}
    if(self.tgEditID){[self showSendError:@"Finish or cancel the current edit first."];return;}
    [self tgSaveDraft];self.tgEditSavedDraft=[self.input.text copy]?:@"";self.tg98SavedRichDraft=[self.input.attributedText copy];
    if(self.tgTypingActive){self.tgTypingActive=NO;TGTypingSend(self.dialog,NO);}
    self.tgEditID=mid;[self tg23InvalidatePreview];self.tgEditOriginal=[text copy];self.input.attributedText=TG98Draft(text,fresh[@"tg97Entities"]);self.tg98EditOriginalEntities=TG97Outgoing(self.input.attributedText);
    [self tgComposerPreview];[self tgReplyRelayout];[self.input becomeFirstResponder];
    self.input.selectedRange=NSMakeRange(self.input.text.length,0);
}
- (void)tgEndEdit {
    if(!self.tgEditID||self.tgEditSubmitting)return;
    NSString *draft=self.tgEditSavedDraft?:@"";
    self.tgEditID=0;self.tgEditOriginal=nil;self.tgEditSavedDraft=nil;self.input.attributedText=self.tg98SavedRichDraft?:TG98Draft(draft,@[]);self.tg98SavedRichDraft=nil;self.tg98EditOriginalEntities=nil;
    [self tg23PreviewChanged];[self tgComposerPreview];[self tgSaveDraft];[self tgReplyRelayout];
}
- (void)tgComposerCancel {
    if(self.tgEditSubmitting)return;
    if(self.tgEditID)[self tgEndEdit];else [self tgReplyClear];
}
- (void)tgSubmitEdit {
    if(!self.tgEditID||self.tgEditSubmitting||self.sending||self.loading||self.updateBusy||![self tgAdvancedValid])return;
    NSString *text=[self.input.text copy];uint32_t mid=self.tgEditID;
    if(![[text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] length])return;
    if([text lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096){[self showSendError:@"Message exceeds 4096-byte limit"];return;}
    NSArray *entities=TG97Outgoing(self.input.attributedText);if(entities.count>128){[self showSendError:@"Too many formatting ranges"];return;}if([text isEqualToString:self.tgEditOriginal]&&[entities isEqual:self.tg98EditOriginalEntities]){[self tgEndEdit];return;}
    NSDictionary *fresh=[self tgMessageForID:mid];
    if(!TG47CanEditText(fresh)||![fresh[@"outgoing"] boolValue]||![(fresh[@"tgEditSource"]?:fresh[@"text"]) isEqualToString:self.tgEditOriginal]){[self showSendError:@"Message changed or is no longer available. Cancel edit and reopen it."];return;}
    self.tgEditSubmitting=YES;self.sending=YES;[self updateComposer];
    __weak TGConversationController *weakSelf=self;
    NSMutableDictionary *destination=[self.dialog mutableCopy];destination[@"tg97Entities"]=entities;TGLifecycleChange(destination,mid,text,NO,^(NSString *error){
        TGConversationController *c=weakSelf;if(!c||![c tgAdvancedValid])return;
        c.tgEditSubmitting=NO;c.sending=NO;
        if(error){[c updateComposer];if(c.view.window)[c showSendError:error];return;}
        NSIndexPath *first=[[c.table indexPathsForVisibleRows] firstObject];NSNumber *anchor=nil;CGFloat delta=0;
        if(first&&first.row<(NSInteger)c.messages.count){anchor=c.messages[first.row][@"id"];delta=c.table.contentOffset.y-[c.table rectForRowAtIndexPath:first].origin.y;}
        BOOL bottom=!c.tgDetachedHistory&&c.table.contentSize.height-c.table.contentOffset.y-CGRectGetHeight(c.table.bounds)<=2;
        for(NSUInteger i=0;i<c.messages.count;i++){
            NSDictionary *row=c.messages[i];if([row[@"id"] unsignedIntValue]!=mid)continue;
            NSDictionary *edited=TGSharedEditedRow(row,text,entities);c.messages[i]=edited;
            [c.heightCache removeAllObjects];[UIView performWithoutAnimation:^{[c.table reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:i inSection:0]] withRowAnimation:UITableViewRowAnimationNone];}];break;
        }
        [c tgSaveHistory];[c tgEndEdit];[c.table layoutIfNeeded];
        if(bottom)[c scrollToLatest:NO];else if(anchor.unsignedIntValue){for(NSUInteger i=0;i<c.messages.count;i++)if([c.messages[i][@"id"] isEqual:anchor]){CGRect rect=[c.table rectForRowAtIndexPath:[NSIndexPath indexPathForRow:[c tgAlbumHead:i] inSection:0]];CGFloat maxY=MAX(0,c.table.contentSize.height-CGRectGetHeight(c.table.bounds));[c.table setContentOffset:CGPointMake(0,MAX(0,MIN(maxY,rect.origin.y+delta))) animated:NO];break;}}
        c.updateDirty=YES;
    });
}
#pragma mark - Sending

- (void)sendMessage { [self tg33SendMessageSilent:NO]; }
- (void)tg33SendMessageSilent:(BOOL)silent
{
    if(silent&&(self.tgEditID||self.tgDetachedHistory||![self tgAdvancedValid]))return;
    if(self.tg89Scheduling)return;
    if(self.tgBotBlocked||self.tg523PolicyPending)return;
    if(!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]))return;
    if(self.tgPinJumpID)return;
    if(self.tgEditID){[self tgSubmitEdit];return;}
    if(self.tgDetachedHistory){[self tgReturnToLatestThenSend:YES];return;}
    if (self.sending ||
        self.loading ||
        !self.initialHistoryReady)
        return;

    NSString *text = [self.input.text copy];
    NSString *suppressedURL=[self.tg23Suppressed copy];BOOL suppressPreview=suppressedURL.length&&[suppressedURL isEqual:[self tg23FirstURL]];
    NSAttributedString *formattedDraft=[self.input.attributedText copy];NSArray *entities=TG97Outgoing(formattedDraft);if(entities.count>128){[self showSendError:@"Too many formatting ranges"];return;}

    NSString *trimmed =
        [text stringByTrimmingCharactersInSet:
            [NSCharacterSet
                whitespaceAndNewlineCharacterSet]];

    if (!trimmed.length)
        return;

    if ([text lengthOfBytesUsingEncoding:
        NSUTF8StringEncoding] > 4096) {

        [self showSendError:
            @"Message exceeds 4096-byte limit"];

        return;
    }

    uint64_t randomID = 0;

    if (RAND_bytes(
        (uint8_t *)&randomID,
        sizeof(randomID)
    ) != 1 || !randomID) {

        [self showSendError:
            @"Unable to generate message ID"];

        return;
    }

    self.sending = YES;

    NSMutableDictionary *pending = [@{
        @"id": @0,
        @"randomID": @(randomID),
        @"text": text,
        @"sender": @"You",
        @"time": @"",
        @"outgoing": @YES,
        @"state": @"sending"
    } mutableCopy];
    if(entities.count)pending[@"tg97Entities"]=entities;
    if(self.tgReplyID){pending[@"replyID"]=@(self.tgReplyID);pending[@"replyName"]=self.tgReplyAuthor?:@"Reply";pending[@"replyPreview"]=self.tgReplyText?:@"";}

    [self.messages addObject:pending];

    [self tgHashtagRememberText:text];
    self.input.text = @"";
    [self tg23PreviewChanged];
    [self tgHashtagUpdateSuggestions];
    [self tgSaveDraft];
    self.stateLabel.text = @"";

    [self updateComposer];

    TG111ConversationReload(self.table);

    [self.view setNeedsLayout];
    [self.view layoutIfNeeded];

    [self scrollToLatest:YES];

    __weak TGConversationController *weakSelf =
        self;

    NSMutableDictionary *destination=[self.dialog mutableCopy];
    if(silent)destination[@"tg33Silent"]=@YES;
    if(entities.count)destination[@"tg97Entities"]=entities;
    if(suppressPreview)destination[@"tg23NoWebpage"]=@YES;
    if(self.tgReplyID)destination[@"tgReplyID"]=@(self.tgReplyID);
    if(self.tgTypingActive){self.tgTypingActive=NO;TGTypingSend(self.dialog,NO);}
    [self tgReplyClear];
    [TGSendService
        sendText:text
        toDialog:destination
        randomID:randomID
        completion:^(
            NSDictionary *message,
            NSString *error
        ) {

            TGConversationController *controller =
                weakSelf;

            if (!controller || ![controller tgAdvancedValid])
                return;

            controller.sending = NO;if(message&&!error)[controller tg28QueueDraft];

            NSUInteger index =
                [controller.messages
                    indexOfObjectIdenticalTo:pending];

            if (index != NSNotFound) {

                if (message && !error) {

                    if([pending[@"replyID"] unsignedIntValue]&&![message[@"replyID"] unsignedIntValue]){
                        NSMutableDictionary *confirmed=[message mutableCopy];for(NSString *key in @[@"replyID",@"replyName",@"replyPreview"])confirmed[key]=pending[key];message=confirmed;
                    }
                    if(entities.count){NSMutableDictionary *confirmed=[message mutableCopy];confirmed[@"tg97Entities"]=entities;confirmed[@"tgPlainEditable"]=@YES;message=confirmed;}
                    controller.messages[index] = message;

                    NSNumber *mid =
                        message[@"id"];

                    [controller.seenMessages
                        addObject:mid];

                    if (!controller.oldestID ||
                        mid.unsignedIntValue <
                            controller.oldestID) {

                        controller.oldestID =
                            mid.unsignedIntValue;
                    }

                } else {

                    NSMutableDictionary *failed =
                        [pending mutableCopy];

                    failed[@"state"] = @"failed";
                    if(TGBotExplicitBlocked(error.UTF8String)){failed[@"tgSendRejected"]=@YES;if([controller.dialog[@"peer"][@"bot"] boolValue]){controller.tgBotBlocked=YES;controller.tgPolicyGeneration++;controller.tgPolicyAt=0;[controller.input resignFirstResponder];}}

                    controller.messages[index] =
                        failed;
                    if(!controller.input.text.length&&!controller.tgReplyID&&!controller.tgEditID){
                        controller.input.attributedText=formattedDraft;
                        if(suppressPreview)controller.tg23Suppressed=suppressedURL;
                        [controller tg23PreviewChanged];
                        if([pending[@"replyID"] unsignedIntValue]){controller.tgReplyID=[pending[@"replyID"] unsignedIntValue];controller.tgReplyAuthor=pending[@"replyName"];controller.tgReplyText=pending[@"replyPreview"];}
                        [controller tgComposerPreview];[controller tgSaveDraft];[controller.view setNeedsLayout];
                    }
                }
            }

            [controller tgSaveHistory];
            [controller.heightCache
                removeAllObjects];

            TG111ConversationReload(controller.table);

            [controller updateComposer];[controller.view setNeedsLayout];

            [controller scrollToLatest:YES];

            if (error &&
                controller.view.window) {

                [controller showSendError:TGBotExplicitBlocked(error.UTF8String)?@"Message rejected: you have blocked this user. Unblock before sending again.":[error stringByAppendingString:@". Check history before retrying; delivery may be unconfirmed."]];
            }
        }];
}

#pragma mark - Inline reply
- (void)tgReplyTheme {
    [self.sharedBar applyReplyTheme];[self tg23PreviewTheme];
}
- (void)tgReplyRelayout {
    BOOL bottom=!self.tgDetachedHistory&&self.table.contentSize.height-self.table.contentOffset.y-CGRectGetHeight(self.table.bounds)<=2;
    [self updateComposer];[self.view setNeedsLayout];[self.view layoutIfNeeded];if(bottom)[self scrollToLatest:NO];
}
- (void)tgReplyApply:(NSDictionary *)row focus:(BOOL)focus {
    if(!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]))return;
    uint32_t mid=[row[@"id"] unsignedIntValue];if(!mid||self.tgSelectedIDs||self.tgEditSubmitting||![self tgAdvancedValid])return;
    if(self.tgEditID)return;
    NSString *name=[row[@"sender"] isKindOfClass:[NSString class]]?row[@"sender"]:@"";
    if(!name.length)name=[row[@"outgoing"] boolValue]?@"You":(self.dialog[@"name"]?:@"Message");
    NSString *text=[row[@"text"] isKindOfClass:[NSString class]]?row[@"text"]:@"";
    if(!text.length){if([row[@"photo"] count])text=@"Photo";else if([row[@"document"] count])text=[row[@"document"][@"tgVoice"] boolValue]?@"Voice message":@"Media / document";else text=@"Message";}
    if(text.length>240)text=[text substringToIndex:NSMaxRange([text rangeOfComposedCharacterSequenceAtIndex:239])];
    self.tgReplyID=mid;self.tgReplyAuthor=name;self.tgReplyText=text;[self tgComposerPreview];[self tgSaveDraft];
    [self tgReplyRelayout];if(focus)[self.input becomeFirstResponder];
}
- (void)tgReplyClear {
    if(!self.tgReplyID)return;self.tgReplyID=0;self.tgReplyAuthor=nil;self.tgReplyText=nil;[self tgComposerPreview];[self tgSaveDraft];[self tgReplyRelayout];
}
- (void)tgReplyJumpTap {
    uint32_t target=self.tgEditID?:self.tgReplyID;if(!target||self.tgSelectedIDs||self.loading||self.sending||self.tgPinJumpID)return;
    [self.input resignFirstResponder];self.tgPinAdvance=NO;
    if(!self.tgEditID){[self tgOpenReplyMessage:@{@"replyID":@(target)}];return;}
    [self tgJumpToPin:target];
}
- (BOOL)tgReplyAllowed {
    return TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"])&&!self.tgSearchActive&&!self.tgEditID&&!self.tgNativeMenu&&self.initialHistoryReady&&!self.tgSelectedIDs&&!self.loading&&!self.sending&&!self.tgHistoryApplying&&!self.tgPinJumpID&&!self.presentedViewController&&!self.tgForwardPickerActive&&[self tgAdvancedValid];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldReceiveTouch:(UITouch *)touch {
    if(gesture==self.tgReplyPan||[gesture isKindOfClass:[UILongPressGestureRecognizer class]]){NSIndexPath *path=[self.table indexPathForRowAtPoint:[touch locationInView:self.table]];TGMessageCell *cell=(TGMessageCell *)[self.table cellForRowAtIndexPath:path];if([cell isKindOfClass:[TGMessageCell class]]&&([cell tgTimelineHit:[touch locationInView:cell]]||[cell tg93CommentsHit:[touch locationInView:cell]]||[cell tgBotHit:[touch locationInView:cell]]||[cell tgPollHit:[touch locationInView:cell]]||[cell tg76ReactionHit:[touch locationInView:cell]]))return NO;}
    if(gesture!=self.tgReplyPan)return YES;
    // Accept controls inside the message as well as its expanded hitbox.
    // A recognized pan cancels control tracking before touch-up is delivered.
    self.tgReplyTouchCell=nil;self.tgReplyTouchID=0;self.tgReplyTouchTargetID=0;
    if(![self tgReplyAllowed])return NO;
    CGPoint p=[touch locationInView:self.table];NSIndexPath *path=[self.table indexPathForRowAtPoint:p];
    TGMessageCell *cell=path?(TGMessageCell *)[self.table cellForRowAtIndexPath:path]:nil;
    if(![cell isKindOfClass:[TGMessageCell class]]||![cell tgReplyMessageID]||![cell tgReplyHit:[touch locationInView:cell]])return NO;
    self.tgReplyTouchCell=cell;self.tgReplyTouchID=[cell tgReplyMessageID];self.tgReplyTouchTargetID=[[cell tgAlbumMessageAtPoint:[touch locationInView:cell]][@"id"] unsignedIntValue]?:self.tgReplyTouchID;return YES;
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    if(gesture!=self.tgReplyPan)return YES;
    TGMessageCell *cell=self.tgReplyTouchCell;
    if(![self tgReplyAllowed]||!cell||!self.tgReplyTouchID||[cell tgReplyMessageID]!=self.tgReplyTouchID||![self.table indexPathForCell:cell])return NO;
    CGPoint v=[self.tgReplyPan velocityInView:self.table], t=[self.tgReplyPan translationInView:self.table];
    BOOL allowed=TG113ReplyDirection(v.x,v.y,t.x,t.y);
    if(TGPerfEnabled())TGPerfMetric(@"chat_reply_direction_allowed",allowed?1:0);
    return allowed;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {
    UIGestureRecognizer *native=self.table.panGestureRecognizer;
    return (a==self.tgReplyPan&&b==native)||(b==self.tgReplyPan&&a==native);
}
- (void)tgReplyStopDrag:(BOOL)animated {
    TGMessageCell *cell=self.tgReplyDragCell;uint32_t mid=self.tgReplyDragID;self.tgReplyDragCell=nil;self.tgReplyDragID=0;self.tgReplyDragTargetID=0;
    if([cell tgReplyMessageID]==mid)[cell tgReplyReset:animated&&TGThemeMotion()];
}
- (void)tgReplySwipe:(UIPanGestureRecognizer *)pan {
    if(pan.state==UIGestureRecognizerStateCancelled||pan.state==UIGestureRecognizerStateFailed){[self tgReplyStopDrag:YES];return;}
    if(![self tgReplyAllowed]){[self tgReplyStopDrag:NO];return;}
    CGPoint t=[pan translationInView:self.table];
    // A reply that turns into a vertical drag must not activate on release.
    if(TG113ReplyAbandon(t.x,t.y)){[self tgReplyStopDrag:YES];return;}
    if(pan.state==UIGestureRecognizerStateBegan){
        // Keep the identity captured at touch-down; never retarget after movement.
        TGMessageCell *cell=self.tgReplyTouchCell;uint32_t mid=self.tgReplyTouchID;
        uint32_t target=self.tgReplyTouchTargetID;self.tgReplyTouchCell=nil;self.tgReplyTouchID=0;self.tgReplyTouchTargetID=0;
        if(!cell||!mid||[cell tgReplyMessageID]!=mid||![self.table indexPathForCell:cell])return;
        self.tgReplyDragCell=cell;self.tgReplyDragID=mid;self.tgReplyDragTargetID=target?:mid;
    }
    TGMessageCell *cell=self.tgReplyDragCell;uint32_t mid=self.tgReplyDragID;
    if(!cell||!mid||[cell tgReplyMessageID]!=mid){[self tgReplyStopDrag:NO];return;}
    if(pan.state==UIGestureRecognizerStateBegan||pan.state==UIGestureRecognizerStateChanged){CGFloat distance=MAX(0,-t.x);[cell tgReplyDrag:MIN(82,distance*.78) armed:distance>=60];return;}
    if(pan.state==UIGestureRecognizerStateEnded){BOOL activate=TG113ReplyActivate(t.x,t.y);uint32_t target=self.tgReplyDragTargetID;[self tgReplyStopDrag:YES];if(!activate)return;
        NSIndexPath *path=[self.table indexPathForCell:cell];if(path&&path.row<(NSInteger)self.messages.count){NSDictionary *row=[self tgMessageForID:target];if(row)[self tgReplyApply:row focus:YES];}
    }
}

- (UIButton *)tgVoiceButton:(NSString *)icon action:(SEL)action label:(NSString *)label {UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setImage:TGContextIcon(icon) forState:UIControlStateNormal];b.accessibilityLabel=label;[b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];return b;}
- (void)tgVoiceSetup {
    self.voicePanel=[UIView new];self.voicePanel.hidden=YES;[self.composer addSubview:self.voicePanel];
    self.voiceTime=[UILabel new];self.voiceTime.font=[UIFont systemFontOfSize:14];[self.voicePanel addSubview:self.voiceTime];
    self.voiceHint=[UILabel new];self.voiceHint.font=[UIFont systemFontOfSize:13];self.voiceHint.textAlignment=NSTextAlignmentCenter;[self.voicePanel addSubview:self.voiceHint];
    self.voiceLock=[UILabel new];self.voiceLock.font=[UIFont systemFontOfSize:11];self.voiceLock.textAlignment=NSTextAlignmentCenter;[self.voicePanel addSubview:self.voiceLock];
    self.voiceWave=[TGAudioWave new];self.voiceWave.backgroundColor=[UIColor clearColor];self.voiceWave.userInteractionEnabled=NO;[self.voicePanel addSubview:self.voiceWave];
    self.voiceDelete=[UIButton buttonWithType:UIButtonTypeCustom];self.voiceDelete.accessibilityLabel=@"Discard recording";[self.voiceDelete addTarget:self action:@selector(tgVoiceCancel) forControlEvents:UIControlEventTouchUpInside];TGComposerStyledCircle(self.voiceDelete,TGComposerDestructiveColor(),32,@"delete",YES);[self.voicePanel addSubview:self.voiceDelete];
    self.voiceStop=[self tgVoiceButton:@"voice stop" action:@selector(tgVoiceStopTap) label:@"Stop or preview"];[self.voicePanel addSubview:self.voiceStop];
    self.voiceSend=[UIButton buttonWithType:UIButtonTypeCustom];self.voiceSend.accessibilityLabel=@"Send voice message";[self.voiceSend addTarget:self action:@selector(tgVoiceSubmit) forControlEvents:UIControlEventTouchUpInside];[self.voicePanel addSubview:self.voiceSend];TGComposerCircle(self.voiceSend,TGThemeColor(@"accent"),32,@"composer send");
    self.voiceMic=[UIButton buttonWithType:UIButtonTypeCustom];self.voiceMic.accessibilityLabel=@"Hold to record voice message";TGComposerCircle(self.voiceMic,TGThemeColor(@"accent"),32,@"voice mic");[self.composer addSubview:self.voiceMic];
    UILongPressGestureRecognizer *g=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(tgVoiceHold:)];g.minimumPressDuration=.12;g.allowableMovement=1000;[self.voiceMic addGestureRecognizer:g];
    UITapGestureRecognizer *tap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(tgRoundToggle:)];[tap requireGestureRecognizerToFail:g];[self.voiceMic addGestureRecognizer:tap];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgVoiceInterrupted:) name:AVAudioSessionInterruptionNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgVoiceBackground:) name:UIApplicationDidEnterBackgroundNotification object:nil];
}
- (void)tgVoiceLayout {CGFloat w=self.composer.bounds.size.width,h=self.composer.bounds.size.height;self.voiceMic.frame=CGRectMake(w-50,h-48,44,44);self.voicePanel.frame=CGRectMake(0,h-52,w,52);self.voiceDelete.frame=CGRectMake(4,4,44,44);self.voiceTime.frame=CGRectMake(self.voiceState==1||self.voiceState>=4?12:48,4,70,44);self.voiceHint.frame=CGRectMake(80,4,MAX(0,w-140),44);self.voiceLock.frame=CGRectMake(MAX(0,w-110),0,58,15);self.voiceWave.frame=CGRectMake(120,12,MAX(0,w-222),28);self.voiceStop.frame=CGRectMake(w-92,4,40,44);self.voiceSend.frame=CGRectMake(w-50,4,44,44);}
- (void)tgVoiceRefresh {if(!self.voiceMic)return;BOOL active=self.voiceState!=0;BOOL empty=![[(self.input.text?:@"") stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] length];UIColor *accent=TGThemeColor(@"accent");self.voiceMic.hidden=active?self.voiceState!=1:!empty||self.tgEditID||self.tgSelectedIDs;self.voiceMic.enabled=active?self.voiceState==1:([self tgCanAttachKind:@"send_voices"]||[self tgCanAttachKind:@"send_roundvideos"]);TGComposerCircle(self.voiceMic,accent,self.voiceState==1?40:32,self.tgRoundMode?@"attach video":@"voice mic");self.voiceMic.accessibilityLabel=self.tgRoundMode?@"Video note. Tap to switch, hold to record":@"Voice message. Tap to switch, hold to record";self.voiceMic.alpha=self.voiceMic.enabled?1:.45;self.voicePanel.hidden=!active;self.input.hidden=active;self.tgAttachButton.hidden=active;self.tgStickerButton.hidden=active;self.tgStickerButton.enabled=!active&&[self tgCanAttachKind:@"send_stickers"];self.tgStickerButton.alpha=self.tgStickerButton.enabled?1:.4;self.tgReplyClose.enabled=!active&&!self.tgEditSubmitting;if(active)self.sendButton.hidden=YES;else self.sendButton.hidden=!self.tgComposerSendVisible;self.voicePanel.backgroundColor=TGThemeColor(@"surface");self.voiceTime.textColor=self.voiceState==1||self.voiceState==2?[UIColor redColor]:TGThemeColor(@"text");self.voiceHint.textColor=TGThemeColor(@"secondary");self.voiceLock.textColor=TGThemeColor(@"secondary");self.voiceLock.text=@"↑ Lock";self.voiceLock.hidden=self.voiceState!=1;self.voiceWave.accent=accent;self.voiceWave.hidden=self.voiceState!=2&&self.voiceState!=3;self.voiceDelete.hidden=self.voiceState==1||self.voiceState>=4;self.voiceStop.hidden=self.voiceState!=2&&self.voiceState!=3;self.voiceSend.hidden=self.voiceState!=2&&self.voiceState!=3;self.voiceHint.hidden=self.voiceState==2||self.voiceState==3;self.voiceHint.text=self.voiceState==4?@"Preparing voice…":self.voiceState==5?@"Microphone permission…":@"‹ Slide to cancel";TGComposerStyledCircle(self.voiceDelete,TGComposerDestructiveColor(),32,@"delete",YES);self.voiceStop.tintColor=self.voiceState==2?[UIColor redColor]:accent;TGComposerCircle(self.voiceSend,accent,32,@"composer send");TGComposerCircle(self.sendButton,accent,32,self.tgEditID?@"composer check":@"composer send");[self.voiceStop setImage:self.voiceState==3?TGAudioControlIcon(self.voicePlayer.playing,accent):TGContextIcon(@"voice stop") forState:UIControlStateNormal];if(self.roundActive){self.voiceWave.hidden=YES;if(self.voiceState!=1){self.voiceHint.transform=CGAffineTransformIdentity;self.voiceHint.alpha=1;self.voiceLock.alpha=1;}self.voiceHint.text=self.voiceState==4?@"Preparing video…":@"‹ Slide to cancel";self.voiceSend.accessibilityLabel=@"Send video note";if(self.voiceState==3)[self.voiceStop setImage:TGAudioControlIcon(NO,accent) forState:UIControlStateNormal];}else{self.voiceSend.accessibilityLabel=@"Send voice message";self.voiceHint.transform=CGAffineTransformIdentity;self.voiceHint.alpha=1;self.voiceLock.alpha=1;}[self tgVoiceLayout];}
- (void)tgVoiceTick:(NSTimer *)timer {(void)timer;if(self.roundActive){double d=CMTimeGetSeconds(self.roundMovie.recordedDuration);if(isfinite(d)&&d>=0&&!self.roundSwitching&&!self.roundFinalizing)self.voiceDuration=MAX(self.voiceDuration,self.roundCompletedDuration+d);unsigned n=(unsigned)MIN(60,self.voiceDuration);self.voiceTime.text=[NSString stringWithFormat:@"● %u:%02u",n/60,n%60];[CATransaction begin];[CATransaction setDisableActions:YES];self.roundRecordRing.strokeEnd=MIN(1,self.voiceDuration/60);[CATransaction commit];return;}if(self.voiceState==1||self.voiceState==2){[self.voiceRecorder updateMeters];double db=[self.voiceRecorder peakPowerForChannel:0];uint8_t level=(uint8_t)MAX(0,MIN(31,round((db+55)*31/55)));[self.voiceLevels appendBytes:&level length:1];if(self.voiceLevels.length>48)[self.voiceLevels replaceBytesInRange:NSMakeRange(0,self.voiceLevels.length-48) withBytes:NULL length:0];self.voiceDuration=self.voiceRecorder.currentTime;if(!self.voiceRecorder.recording||self.voiceDuration>=599.9){[self tgVoiceStopTap];return;}}else if(self.voiceState==3&&self.voicePlayer){self.voiceWave.progress=self.voiceDuration>0?self.voicePlayer.currentTime/self.voiceDuration:0;[self.voiceStop setImage:TGAudioControlIcon(self.voicePlayer.playing,TGThemeColor(@"accent")) forState:UIControlStateNormal];}
    unsigned sec=(unsigned)self.voiceDuration;self.voiceTime.text=[NSString stringWithFormat:@"%@%u:%02u",self.voiceState<=2?@"● ":@"",sec/60,sec%60];if(self.voiceState<=2){uint8_t packed[30]={0};const uint8_t *p=self.voiceLevels.bytes;for(NSUInteger i=0;i<self.voiceLevels.length;i++){NSUInteger bit=i*5;packed[bit/8]|=p[i]<<(bit%8);if(bit%8>3)packed[bit/8+1]|=p[i]>>(8-bit%8);}self.voiceWave.samples=[NSData dataWithBytes:packed length:sizeof(packed)];}}
- (void)tgVoiceHold:(UILongPressGestureRecognizer *)g {CGPoint p=[g locationInView:self.view];if(g.state==UIGestureRecognizerStateBegan){self.voiceStart=p;if(self.tgRoundMode){[self tgOpenRoundCamera];return;}if(self.voiceState||![self tgCanAttachKind:@"send_voices"]||self.presentedViewController||self.tgNativeMenu)return;AVAudioSession *session=[AVAudioSession sharedInstance];if(session.recordPermission!=AVAudioSessionRecordPermissionGranted){if(session.recordPermission==AVAudioSessionRecordPermissionDenied){[self showSendError:@"Enable microphone access in Settings."];return;}[session requestRecordPermission:^(BOOL granted){dispatch_async(dispatch_get_main_queue(),^{if(self.view.window&&!granted)[self showSendError:@"Microphone access denied"];});}];return;}[self tgVoiceStartRecording];}else if(g.state==UIGestureRecognizerStateChanged&&self.voiceState==1){if(self.roundActive){CGFloat cancel=MAX(0,MIN(1,(self.voiceStart.x-p.x)/80));CGFloat lock=MAX(0,MIN(1,(self.voiceStart.y-p.y)/65));self.voiceHint.transform=CGAffineTransformMakeTranslation(-24*cancel,0);self.voiceHint.alpha=1-.55*cancel;self.voiceLock.alpha=.55+.45*lock;}if(p.x-self.voiceStart.x < -80){[self tgVoiceCancel];}else if(p.y-self.voiceStart.y < -65){self.voiceState=2;[self tgVoiceRefresh];}}else if(g.state==UIGestureRecognizerStateEnded&&self.voiceState==1){[self tgVoiceSubmit];}else if((g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed)&&self.voiceState==1){[self tgVoiceCancel];}}
- (void)tgVoiceStartRecording {[self tgCloseStickers];self.roundPendingPlayback=nil;[TGMessageCell tgStopActiveRound];TGAudioStop();[self.input resignFirstResponder];self.voiceSlot=[self.tgAdvancedSlot copy];NSMutableDictionary *target=[self.dialog mutableCopy];if(self.tgReplyID)target[@"tgReplyID"]=@(self.tgReplyID);self.voiceTarget=target;self.voiceDir=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"TGVoice-" stringByAppendingString:[[NSUUID UUID] UUIDString]]];NSError *error=nil;if(![[NSFileManager defaultManager] createDirectoryAtPath:self.voiceDir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:&error]){[self tgVoiceCancel];[self showSendError:@"Cannot create recording file"];return;}AVAudioSession *session=[AVAudioSession sharedInstance];BOOL ok=[session setCategory:AVAudioSessionCategoryPlayAndRecord withOptions:AVAudioSessionCategoryOptionDefaultToSpeaker error:&error]&&[session setActive:YES error:&error];if(ok)self.voiceRecorder=[[AVAudioRecorder alloc]initWithURL:[NSURL fileURLWithPath:[self.voiceDir stringByAppendingPathComponent:@"record.caf"]] settings:@{AVFormatIDKey:@(kAudioFormatLinearPCM),AVSampleRateKey:@48000,AVNumberOfChannelsKey:@1,AVLinearPCMBitDepthKey:@16,AVLinearPCMIsFloatKey:@NO,AVLinearPCMIsBigEndianKey:@NO} error:&error];self.voiceRecorder.meteringEnabled=YES;if(!self.voiceRecorder||![self.voiceRecorder recordForDuration:600]){[self tgVoiceCancel];[self showSendError:error.localizedDescription?:@"Unable to record audio"];return;}self.voiceState=1;self.voiceDuration=0;self.voiceLevels=[NSMutableData new];self.voiceTime.text=@"● 0:00";self.voiceTimer=[NSTimer timerWithTimeInterval:.05 target:self selector:@selector(tgVoiceTick:) userInfo:nil repeats:YES];[[NSRunLoop mainRunLoop] addTimer:self.voiceTimer forMode:NSRunLoopCommonModes];[self tgVoiceRefresh];}
- (void)tgVoiceStopTap {if(self.roundActive){if(self.voiceState==3){if(self.roundReviewPlayer.rate>0){[self.roundReviewPlayer pause];[self.voiceStop setImage:TGAudioControlIcon(NO,TGThemeColor(@"accent")) forState:UIControlStateNormal];}else{CMTime duration=self.roundReviewPlayer.currentItem.duration;if(CMTIME_IS_NUMERIC(duration)&&CMTimeCompare(self.roundReviewPlayer.currentTime,CMTimeSubtract(duration,CMTimeMake(1,10)))>=0)[self.roundReviewPlayer seekToTime:kCMTimeZero];[self.roundReviewPlayer play];[self.voiceStop setImage:TGAudioControlIcon(YES,TGThemeColor(@"accent")) forState:UIControlStateNormal];[self tgRoundRevealReview:0 player:self.roundReviewPlayer];}}else [self tgRoundFinish:NO];return;}if(self.voiceState==3){if(self.voicePlayer.playing)[self.voicePlayer pause];else{if(!self.voicePlayer){NSError *e=nil;self.voicePlayer=[[AVAudioPlayer alloc]initWithContentsOfURL:[NSURL fileURLWithPath:[self.voiceDir stringByAppendingPathComponent:@"record.caf"]] error:&e];if(!self.voicePlayer){[self showSendError:e.localizedDescription?:@"Preview unavailable"];return;}}[self.voicePlayer play];}[self tgVoiceRefresh];return;}if(self.voiceState!=1&&self.voiceState!=2)return;self.voiceDuration=MAX(self.voiceDuration,self.voiceRecorder.currentTime);[self.voiceRecorder stop];self.voiceRecorder=nil;if(self.voiceDuration<.35){[self tgVoiceCancel];return;}self.voiceState=3;[self tgVoiceRefresh];}
- (void)tgVoiceCancel {if(self.roundActive){[self tgRoundCancel];return;}if(!self.voiceState&&!self.voiceDir)return;self.voiceGeneration++;NSInteger old=self.voiceState;self.voiceState=0;[self.voiceTimer invalidate];self.voiceTimer=nil;[self.voiceRecorder stop];self.voiceRecorder=nil;[self.voicePlayer stop];self.voicePlayer=nil;NSString *dir=self.voiceDir;self.voiceDir=nil;self.voiceTarget=nil;self.voiceSlot=nil;self.voiceLevels=nil;if(dir&&old!=4)[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];[[AVAudioSession sharedInstance] setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:nil];[self tgVoiceRefresh];}
- (void)tgVoiceBackground:(NSNotification *)n {(void)n;self.roundExportGeneration++;[self.roundEncodingProgress cancel];self.roundPendingPlayback=nil;[TGMessageCell tgStopActiveRound];[self tgCloseStickers];[self tgVoiceCancel];}
- (void)tgVoiceInterrupted:(NSNotification *)n {if([n.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue]==AVAudioSessionInterruptionTypeBegan)[self tgVoiceCancel];}
- (void)tgVoiceSubmit {if(self.roundActive){[self tgRoundFinish:YES];return;}if(self.voiceState==1||self.voiceState==2)[self tgVoiceStopTap];if(self.voiceState!=3)return;[self.voicePlayer stop];self.voicePlayer=nil;[self.voiceTimer invalidate];self.voiceTimer=nil;self.voiceState=4;[[AVAudioSession sharedInstance] setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:nil];[self tgVoiceRefresh];NSString *dir=[self.voiceDir copy],*slot=[self.voiceSlot copy];NSDictionary *target=[self.voiceTarget copy];NSUInteger gen=++self.voiceGeneration;NSURL *input=[NSURL fileURLWithPath:[dir stringByAppendingPathComponent:@"record.caf"]],*output=[NSURL fileURLWithPath:[dir stringByAppendingPathComponent:@"voice.ogg"]];__weak TGConversationController *weakSelf=self;dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW,0),^{@autoreleasepool{NSDictionary *metadata=TGVoiceEncode(input,output);NSUInteger size=[[[NSFileManager defaultManager] attributesOfItemAtPath:output.path error:nil][NSFileSize] unsignedIntegerValue];dispatch_async(dispatch_get_main_queue(),^{TGConversationController *c=weakSelf;if(!c||c.voiceGeneration!=gen||!c.view.window||![slot isEqual:TGForwardSlot()]||![target[@"peerKey"] isEqual:c.dialog[@"peerKey"]]||![c tgCanAttachKind:@"send_voices"]||!metadata||!size){[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];if(c&&c.voiceGeneration==gen){[c tgVoiceCancel];[c showSendError:@"Voice encoding failed or chat unavailable"]; }return;}NSProgress *progress=[NSProgress progressWithTotalUnitCount:1];NSMutableDictionary *job=TGInlineBegin(slot,target[@"peerKey"],@"Voice message",@"",progress,NO,nil,CGSizeZero,size);if(!job){[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];[c tgVoiceCancel];[c showSendError:@"Too many upload jobs"];return;}TGOutboxPrepare(job,target,@[@{@"kind":@"voice",@"url":output,@"voice":metadata}],nil,^(BOOL ok){[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];if(!ok||progress.cancelled||![slot isEqual:TGForwardSlot()]||tg_auth_store_disabled()){TGOutboxRemove(job);[TGInlineJobs() removeObjectIdenticalTo:job];TGInlineNotify();if(c.voiceGeneration==gen){[c tgVoiceCancel];if(c.view.window)[c showSendError:@"Unable to save voice upload"]; }return;}if(c.voiceGeneration==gen){uint32_t reply=[target[@"tgReplyID"] unsignedIntValue];[c tgVoiceCancel];if(reply&&c.tgReplyID==reply)[c tgReplyClear];}TGOutboxRun(job,^{TGConversationController *owner=weakSelf;if([owner tgAdvancedValid]){owner.updateDirty=YES;[owner tgUpdate:nil];}});});});}});}
- (void)tgStickerRelayout {
    if(!self.isViewLoaded)return;
    BOOL latest=!self.tgDetachedHistory&&self.table.contentSize.height-self.table.contentOffset.y-self.table.bounds.size.height<=2;
    CGPoint old=self.table.contentOffset;[self.view setNeedsLayout];[self.view layoutIfNeeded];
    CGFloat maxY=MAX(0,self.table.contentSize.height-self.table.bounds.size.height);
    [self.table setContentOffset:CGPointMake(old.x,latest?maxY:MAX(0,MIN(maxY,old.y))) animated:NO];self.tgLastScrollY=self.table.contentOffset.y;[self tgUpdateLatestButton];
}
- (void)tgCloseStickers {
    TGStickerPanel *panel=self.tgInlineStickers;if(!panel)return;self.tgInlineStickers=nil;
    TGSharedUnmountStickerPanel(panel);
    TGComposerStyledCircle(self.tgStickerButton,TGThemeColor(@"accent"),32,@"composer sticker",YES);self.tgStickerButton.accessibilityLabel=@"Stickers";[self tgStickerRelayout];
}
- (void)tgStickerTap {
    if(self.tgInlineStickers){[self tgCloseStickers];[self.input becomeFirstResponder];return;}
    if(self.voiceState||self.presentedViewController||self.tgAttachmentPanel||self.tgNativeMenu||(![self tgCanAttachKind:@"send_stickers"]&&![self tgCanAttachKind:@"send_gifs"]))return;
    TGStickerPanel *panel=[TGStickerPanel new];panel.slot=[self.tgAdvancedSlot copy];panel.dialog=self.dialog;panel.canStickers=[self tgCanAttachKind:@"send_stickers"];panel.canGIFs=[self tgCanAttachKind:@"send_gifs"];__weak TGConversationController *weakSelf=self;
    panel.selected=^(NSDictionary *document){[weakSelf tgSendSticker:document];};panel.closed=^{[weakSelf tgCloseStickers];};
    self.tgInlineStickers=panel;TGSharedMountStickerPanel(self,panel,^{[self tgStickerRelayout];});
    TGComposerStyledCircle(self.tgStickerButton,TGThemeColor(@"accent"),32,@"composer keyboard",YES);self.tgStickerButton.accessibilityLabel=@"Keyboard";[self.input resignFirstResponder];
}
- (void)tgSendSticker:(NSDictionary *)document {
    if(!self.view.window||self.voiceState||![self tgCanAttachKind:document[@"tg37GIFKind"]?@"send_gifs":@"send_stickers"]){if(self.view.window)[self showSendError:@"Sticker sending unavailable in this chat"];return;}
    NSString *slot=[self.tgAdvancedSlot copy];uint32_t reply=self.tgReplyID;self.sending=YES;[self updateComposer];__weak TGConversationController *weakSelf=self;
    TGStickerSend(document,self.dialog,reply,slot,^(NSString *error){TGConversationController *c=weakSelf;if(!c||![c tgAdvancedValid])return;c.sending=NO;if(!error&&reply&&c.tgReplyID==reply)[c tgReplyClear];[c updateComposer];c.updateDirty=YES;[c tgUpdate:nil];if(error&&c.view.window&&!c.presentedViewController)[c showSendError:error];});
}
- (BOOL)tgCanAttachKind:(NSString *)kind {return !self.tgBotBlocked&&self.initialHistoryReady&&!self.loading&&!self.sending&&!self.tgEditID&&!self.tgSelectedIDs&&!self.tgDetachedHistory&&!self.tgPinJumpID&&[self tgAdvancedValid]&&TGAdvancedLayerSupported()&&!self.tg523PolicyPending&&TGForwardWritable(self.dialog,[NSSet setWithObject:kind]);}
- (BOOL)tgCanAttach {return [self tgCanAttachKind:@"send_photos"]||[self tgCanAttachKind:@"send_docs"]||[self tgCanAttachKind:@"send_videos"];}
- (void)tgAttachTap {
    if(self.tgAttachmentPanel){[self.tgAttachmentPanel dismiss:YES action:0 asset:nil];return;}
    if(![self tgCanAttach]||self.presentedViewController||self.tgNativeMenu||self.tgKeyboardTransition)return;
    [self tgCloseStickers];[self.input resignFirstResponder];TGAttachmentPanel *panel=TGSharedAttachmentPanel(self,[self tgCanAttachKind:@"send_photos"],[self tgCanAttachKind:@"send_videos"],[self tgCanAttachKind:@"send_docs"],YES,self.keyboardOverlap);
    __weak TGConversationController *weakSelf=self;panel.closed=^{TGConversationController *c=weakSelf;c.tgAttachmentPanel=nil;};panel.choose=^(NSInteger action,NSURL *asset){TGConversationController *c=weakSelf;if(!c.view.window||c.presentedViewController||![c tgCanAttach])return;switch(action){case 10:[c tgPickAlbumAsset:asset];break;case 21:[c tgPickPhoto:UIImagePickerControllerSourceTypeCamera];break;case 22:[c tgPickVideo:UIImagePickerControllerSourceTypeCamera];break;case 23:[c tgPickLocalFile];break;case 24:[c tgPickOriginalPhoto];break;default:break;}};panel.chooseSelection=^(NSArray *urls){[weakSelf tgPickAlbumAssets:urls];};self.tgAttachmentPanel=panel;[self.view addSubview:panel];[panel open];
}
- (void)tgPickAlbumAsset:(NSURL *)asset {[self tgPickAlbumAssets:asset?@[asset]:@[]];}
- (void)tgPickAlbumAssets:(NSArray *)assets {
    __weak TGConversationController *weakSelf=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.35*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGConversationController *c=weakSelf;if(!c.view.window||c.presentedViewController)return;BOOL photos=[c tgCanAttachKind:@"send_photos"],videos=[c tgCanAttachKind:@"send_videos"];if(!photos&&!videos)return;TGAlbumPicker *picker=[TGAlbumPicker new];picker.photos=photos;picker.videos=videos;picker.initialAssets=assets;picker.photoPreview=^{[weakSelf tgPickPhoto:UIImagePickerControllerSourceTypePhotoLibrary];};picker.qualityVideo=^{[weakSelf tgPickVideo:UIImagePickerControllerSourceTypePhotoLibrary];};NSString *slot=[c.tgAdvancedSlot copy];picker.closed=^{TGConversationController *owner=weakSelf;if(owner&&[owner tgAdvancedValid]){[owner updateComposer];if(owner.updateDirty)[owner tgUpdate:nil];}};
    picker.submit=^(TGAlbumPicker *p,NSArray *items,NSString *caption){TGConversationController *owner=weakSelf;if(!owner||![slot isEqualToString:TGForwardSlot()]){[p finish:@"Chat unavailable"];return;}for(NSDictionary *item in items)if(![owner tgCanAttachKind:item[@"video"]?@"send_videos":@"send_photos"]){[p finish:@"Media permission changed"];return;}NSMutableDictionary *target=[owner.dialog mutableCopy];uint32_t reply=owner.tgReplyID;if(reply)target[@"tgReplyID"]=@(reply);NSString *folder=[p.folder copy];NSArray *formats=TG97Outgoing(p.caption.attributedText);if(formats.count>128){[p finish:@"Too many formatting ranges"];return;}if(formats.count)target[@"tg97Entities"]=formats;
        NSMutableDictionary *job=TGInlineBegin(slot,owner.dialog[@"peerKey"],items.count>1?[NSString stringWithFormat:@"Media album · %lu items",(unsigned long)items.count]:(items.firstObject[@"video"]?@"Video":@"Photo"),caption,p.job,items.count>1,nil,CGSizeZero,0);if(!job){[p finish:@"Too many upload jobs — dismiss failed jobs first"];return;}
        NSMutableArray *sources=[NSMutableArray array];for(NSDictionary *item in items){NSMutableDictionary *entry=[item mutableCopy];entry[@"kind"]=item[@"video"]?@"video":@"photo";[sources addObject:entry];}
        TGOutboxPrepare(job,target,sources,nil,^(BOOL ok){if(!ok||p.job.cancelled||tg_auth_store_disabled()){TGOutboxRemove(job);[TGInlineJobs() removeObjectIdenticalTo:job];TGInlineNotify();[p finish:@"Unable to save upload or cancelled"];return;}if(folder)[[NSFileManager defaultManager] removeItemAtPath:folder error:nil];p.folder=nil;if(reply&&owner.tgReplyID==reply)[owner tgReplyClear];void (^closed)(void)=p.closed;p.closed=nil;[p dismissViewControllerAnimated:TGThemeMotion() completion:closed];TGOutboxRun(job,^{TGConversationController *o=weakSelf;if(o&&[o tgAdvancedValid]){o.updateDirty=YES;[o tgUpdate:nil];}});});};
    UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:picker];nav.modalPresentationStyle=UIModalPresentationFormSheet;[c presentViewController:nav animated:YES completion:nil];});
}
- (void)tgPickPhoto:(UIImagePickerControllerSourceType)type {
    if(![self tgCanAttachKind:@"send_photos"]||![UIImagePickerController isSourceTypeAvailable:type])return;self.tgOriginalPhoto=NO;
    UIImagePickerController *picker=[UIImagePickerController new];picker.sourceType=type;picker.mediaTypes=@[@"public.image"];picker.delegate=self;picker.allowsEditing=NO;picker.modalPresentationStyle=type==UIImagePickerControllerSourceTypeCamera?UIModalPresentationFullScreen:UIModalPresentationPopover;picker.popoverPresentationController.sourceView=self.tgAttachButton;picker.popoverPresentationController.sourceRect=self.tgAttachButton.bounds;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.35*NSEC_PER_SEC)),dispatch_get_main_queue(),^{if(self.view.window&&[self tgCanAttachKind:@"send_photos"]&&!self.presentedViewController)[self presentViewController:picker animated:YES completion:nil];else if(self.presentedViewController.isBeingDismissed){id<UIViewControllerTransitionCoordinator> transition=self.presentedViewController.transitionCoordinator;[transition animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context){(void)context;if(self.view.window&&!self.presentedViewController)[self presentViewController:picker animated:YES completion:nil];}];}});
}
// Compose each camera segment with its own orientation, keeping one square timeline.
static NSDictionary *TGRoundComposition(NSArray *segments) {
    AVMutableComposition *asset=[AVMutableComposition composition];
    AVMutableCompositionTrack *video=[asset addMutableTrackWithMediaType:AVMediaTypeVideo preferredTrackID:kCMPersistentTrackID_Invalid];
    AVMutableCompositionTrack *audio=[asset addMutableTrackWithMediaType:AVMediaTypeAudio preferredTrackID:kCMPersistentTrackID_Invalid];
    NSMutableArray *instructions=[NSMutableArray new];CMTime cursor=kCMTimeZero;
    for(NSURL *url in segments){@autoreleasepool {
        AVURLAsset *part=[AVURLAsset URLAssetWithURL:url options:nil];AVAssetTrack *v=[[part tracksWithMediaType:AVMediaTypeVideo] firstObject],*a=[[part tracksWithMediaType:AVMediaTypeAudio] firstObject];
        if(!v||!a)return nil;CMTimeRange common=CMTimeRangeGetIntersection(v.timeRange,a.timeRange);double d=CMTimeGetSeconds(common.duration);if(!isfinite(d)||d<=0)return nil;
        CMTime left=CMTimeSubtract(CMTimeMake(60,1),cursor);if(CMTimeCompare(left,kCMTimeZero)<=0)break;CMTime duration=CMTimeMinimum(common.duration,left);CMTimeRange range=CMTimeRangeMake(common.start,duration);
        NSError *e=nil;if(![video insertTimeRange:range ofTrack:v atTime:cursor error:&e]||![audio insertTimeRange:range ofTrack:a atTime:cursor error:&e])return nil;
        CGRect upright=CGRectStandardize(CGRectApplyAffineTransform((CGRect){CGPointZero,v.naturalSize},v.preferredTransform));CGFloat side=MIN(upright.size.width,upright.size.height);if(!isfinite(side)||side<1)return nil;
        CGFloat scale=384.0/side;CGAffineTransform t=v.preferredTransform;t.tx-=CGRectGetMidX(upright)-side/2;t.ty-=CGRectGetMidY(upright)-side/2;t.a*=scale;t.b*=scale;t.c*=scale;t.d*=scale;t.tx*=scale;t.ty*=scale;
        AVMutableVideoCompositionLayerInstruction *layer=[AVMutableVideoCompositionLayerInstruction videoCompositionLayerInstructionWithAssetTrack:video];[layer setTransform:t atTime:cursor];
        AVMutableVideoCompositionInstruction *instruction=[AVMutableVideoCompositionInstruction videoCompositionInstruction];instruction.timeRange=CMTimeRangeMake(cursor,duration);instruction.layerInstructions=@[layer];[instructions addObject:instruction];cursor=CMTimeAdd(cursor,duration);
    }}
    double duration=CMTimeGetSeconds(cursor);if(!instructions.count||!isfinite(duration)||duration<.35||duration>60.01)return nil;
    AVMutableVideoComposition *composition=[AVMutableVideoComposition videoComposition];composition.renderSize=CGSizeMake(384,384);composition.frameDuration=CMTimeMake(1,30);composition.instructions=instructions;
    return @{@"asset":asset,@"composition":composition,@"duration":@(duration)};
}
static UIImage *TGRoundStill(NSURL *url,BOOL last) {
    AVURLAsset *asset=[AVURLAsset URLAssetWithURL:url options:nil];double d=CMTimeGetSeconds(asset.duration);if(!isfinite(d)||d<=0)return nil;
    AVAssetImageGenerator *g=[[AVAssetImageGenerator alloc]initWithAsset:asset];g.appliesPreferredTrackTransform=YES;g.maximumSize=CGSizeMake(384,384);CMTime time=CMTimeMakeWithSeconds(last?MAX(0,d-.12):0,600);CGImageRef cg=[g copyCGImageAtTime:time actualTime:NULL error:nil];UIImage *result=cg?[UIImage imageWithCGImage:cg]:nil;if(cg)CGImageRelease(cg);return result;
}
// Reader/writer backpressure bounds live decoded frames. Both inputs are serviced
// by one serial queue; no unbounded sample array and no synchronous main-thread export.
static void TGRoundEncode(NSDictionary *prepared,NSURL *output,NSProgress *progress,void (^done)(NSString *)) {
    AVAsset *asset=prepared[@"asset"];AVVideoComposition *composition=prepared[@"composition"];NSError *error=nil;
    AVAssetReader *reader=nil;AVAssetWriter *writer=nil;AVAssetReaderVideoCompositionOutput *v=nil;AVAssetReaderAudioMixOutput *a=nil;AVAssetWriterInput *vi=nil,*ai=nil;
    @try {reader=[[AVAssetReader alloc]initWithAsset:asset error:&error];writer=[[AVAssetWriter alloc]initWithURL:output fileType:AVFileTypeMPEG4 error:&error];
    if(!reader||!writer){done(error.localizedDescription?:@"Video encoder unavailable");return;}
    v=[[AVAssetReaderVideoCompositionOutput alloc]initWithVideoTracks:[asset tracksWithMediaType:AVMediaTypeVideo] videoSettings:@{(__bridge NSString *)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange)}];v.videoComposition=composition;v.alwaysCopiesSampleData=NO;
    a=[[AVAssetReaderAudioMixOutput alloc]initWithAudioTracks:[asset tracksWithMediaType:AVMediaTypeAudio] audioSettings:@{AVFormatIDKey:@(kAudioFormatLinearPCM),AVLinearPCMBitDepthKey:@16,AVLinearPCMIsFloatKey:@NO,AVLinearPCMIsNonInterleaved:@NO,AVSampleRateKey:@44100,AVNumberOfChannelsKey:@1}];a.alwaysCopiesSampleData=NO;
    NSDictionary *videoSettings=@{AVVideoCodecKey:AVVideoCodecH264,AVVideoWidthKey:@384,AVVideoHeightKey:@384,AVVideoCompressionPropertiesKey:@{AVVideoAverageBitRateKey:@700000,AVVideoMaxKeyFrameIntervalKey:@30,AVVideoProfileLevelKey:AVVideoProfileLevelH264BaselineAutoLevel}};
    NSDictionary *audioSettings=@{AVFormatIDKey:@(kAudioFormatMPEG4AAC),AVSampleRateKey:@44100,AVNumberOfChannelsKey:@1,AVEncoderBitRateKey:@64000};
    vi=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:videoSettings];ai=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio outputSettings:audioSettings];
    if(![reader canAddOutput:v]||![reader canAddOutput:a]||![writer canAddInput:vi]||![writer canAddInput:ai]){done(@"Video encoder configuration rejected");return;}
    [reader addOutput:v];[reader addOutput:a];[writer addInput:vi];[writer addInput:ai];writer.shouldOptimizeForNetworkUse=YES;
    if(progress.cancelled||![reader startReading]||![writer startWriting]){if(reader.status==AVAssetReaderStatusReading)[reader cancelReading];if(writer.status==AVAssetWriterStatusWriting)[writer cancelWriting];done(@"Video encoding could not start");return;}[writer startSessionAtSourceTime:kCMTimeZero];} @catch(NSException *exception){if(reader.status==AVAssetReaderStatusReading)[reader cancelReading];if(writer.status==AVAssetWriterStatusWriting)[writer cancelWriting];done(exception.reason?:@"Video encoder rejected settings");return;}
    dispatch_queue_t q=dispatch_queue_create("tg.round.encode",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_UTILITY,0));__block BOOL videoDone=NO,audioDone=NO,finished=NO;__block CFTimeInterval lastProgress=CACurrentMediaTime();__block dispatch_source_t watchdog=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,q);
    void (^finish)(NSString *)=^(NSString *failure){if(finished)return;finished=YES;if(watchdog){dispatch_source_cancel(watchdog);watchdog=nil;}if(failure){if(reader.status==AVAssetReaderStatusReading)[reader cancelReading];if(writer.status==AVAssetWriterStatusWriting)[writer cancelWriting];done(failure);return;}[writer finishWritingWithCompletionHandler:^{done(writer.status==AVAssetWriterStatusCompleted?nil:writer.error.localizedDescription?:@"Video encoding failed");}];};
    if(watchdog){dispatch_source_set_timer(watchdog,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/2),NSEC_PER_SEC/2,NSEC_PER_SEC/10);dispatch_source_set_event_handler(watchdog,^{if(progress.cancelled||reader.status==AVAssetReaderStatusFailed||writer.status==AVAssetWriterStatusFailed||writer.status==AVAssetWriterStatusCancelled||CACurrentMediaTime()-lastProgress>20)finish(@"Video encoding cancelled, failed or stalled");});dispatch_resume(watchdog);}
    // Serial state, each input marks finished once. Cancel/error checked before pulling each sample.
    [vi requestMediaDataWhenReadyOnQueue:q usingBlock:^{while(!finished&&!videoDone&&vi.readyForMoreMediaData){@autoreleasepool{if(progress.cancelled||reader.status==AVAssetReaderStatusFailed||writer.status==AVAssetWriterStatusFailed){finish(@"Video encoding cancelled or failed");return;}CMSampleBufferRef sample=[v copyNextSampleBuffer];if(!sample){videoDone=YES;[vi markAsFinished];if(audioDone)finish(reader.status==AVAssetReaderStatusFailed?@"Video decoding failed":nil);return;}BOOL ok=[vi appendSampleBuffer:sample];CFRelease(sample);lastProgress=CACurrentMediaTime();if(!ok){finish(writer.error.localizedDescription?:@"Video frame encoding failed");return;}}}}];
    [ai requestMediaDataWhenReadyOnQueue:q usingBlock:^{while(!finished&&!audioDone&&ai.readyForMoreMediaData){@autoreleasepool{if(progress.cancelled||reader.status==AVAssetReaderStatusFailed||writer.status==AVAssetWriterStatusFailed){finish(@"Video encoding cancelled or failed");return;}CMSampleBufferRef sample=[a copyNextSampleBuffer];if(!sample){audioDone=YES;[ai markAsFinished];if(videoDone)finish(reader.status==AVAssetReaderStatusFailed?@"Audio decoding failed":nil);return;}BOOL ok=[ai appendSampleBuffer:sample];CFRelease(sample);lastProgress=CACurrentMediaTime();if(!ok){finish(writer.error.localizedDescription?:@"Audio encoding failed");return;}}}}];
}
- (void)tgRoundToggle:(UITapGestureRecognizer *)tap {if(tap.state!=UIGestureRecognizerStateRecognized||self.voiceState||self.presentedViewController)return;self.tgRoundMode=!self.tgRoundMode;[self tgVoiceRefresh];}
- (void)tgRoundLayout {
    if(!self.roundPreview)return;CGFloat w=self.view.bounds.size.width;CGFloat top=self.topLayoutGuide.length,bottom=CGRectGetMinY(self.composer.frame);CGFloat side=MAX(100,MIN(300,MIN(w-36,bottom-top-36)));self.roundPreview.frame=CGRectMake((w-side)/2,top+MAX(0,(bottom-top-side)/2),side,side);[CATransaction begin];[CATransaction setDisableActions:YES];self.roundPreview.layer.cornerRadius=side/2;self.roundFreeze.frame=self.roundPreview.bounds;self.roundSwitchButton.frame=CGRectMake(MAX(8,CGRectGetMaxX(self.roundPreview.frame)-44),MIN(bottom-48,CGRectGetMaxY(self.roundPreview.frame)+8),44,44);self.roundPreviewLayer.frame=self.roundPreview.bounds;self.roundReviewLayer.frame=self.roundPreview.bounds;if(!self.roundRecordRing.path||!CGRectEqualToRect(self.roundRecordRing.frame,self.roundPreview.bounds)){self.roundRecordRing.frame=self.roundPreview.bounds;self.roundRecordRing.path=[UIBezierPath bezierPathWithArcCenter:CGPointMake(side/2,side/2) radius:side/2-2 startAngle:-M_PI_2 endAngle:3*M_PI_2 clockwise:YES].CGPath;}[CATransaction commit];
}
- (void)tgOpenRoundCamera {
    if(self.voiceState||self.sending||self.tgNativeMenu||self.presentedViewController||![self tgCanAttachKind:@"send_roundvideos"])return;
    AVAuthorizationStatus cam=[AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo],mic=[AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio];
    if(cam!=AVAuthorizationStatusAuthorized||mic!=AVAuthorizationStatusAuthorized){if(cam==AVAuthorizationStatusNotDetermined)[AVCaptureDevice requestAccessForMediaType:AVMediaTypeVideo completionHandler:^(BOOL ok){if(ok&&[AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio]==AVAuthorizationStatusNotDetermined)[AVCaptureDevice requestAccessForMediaType:AVMediaTypeAudio completionHandler:^(BOOL audioOK){(void)audioOK;}];}];else if(mic==AVAuthorizationStatusNotDetermined)[AVCaptureDevice requestAccessForMediaType:AVMediaTypeAudio completionHandler:^(BOOL ok){(void)ok;}];else [self showSendError:@"Enable camera and microphone access in Settings."];return;}
    [self tgCloseStickers];self.roundPendingPlayback=nil;[TGMessageCell tgStopActiveRound];TGAudioStop();[self.input resignFirstResponder];
    NSString *dir=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"TGVideoSource-" stringByAppendingString:[[NSUUID UUID] UUIDString]]];if(![[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]){[self showSendError:@"Cannot create video recording"];return;}
    self.roundSource=[NSURL fileURLWithPath:[dir stringByAppendingPathComponent:@"source.mov"]];self.roundCurrentURL=self.roundSource;self.roundSegments=[NSMutableArray new];self.roundCompletedDuration=0;self.roundSwitchCount=0;self.roundSwitching=NO;self.roundFinalizing=NO;self.roundStarted=NO;self.roundOrientation=self.interfaceOrientation;self.roundActive=YES;self.roundCancelled=NO;self.roundFinishRequested=NO;self.roundSendRequested=NO;self.voiceState=1;self.voiceDuration=0;self.voiceSlot=[self.tgAdvancedSlot copy];NSMutableDictionary *target=[self.dialog mutableCopy];if(self.tgReplyID)target[@"tgReplyID"]=@(self.tgReplyID);self.voiceTarget=target;
    self.roundPreview=[UIView new];self.roundPreview.backgroundColor=[UIColor blackColor];self.roundPreview.clipsToBounds=YES;self.roundPreview.userInteractionEnabled=NO;[self.view insertSubview:self.roundPreview belowSubview:self.composer];self.roundFreeze=[UIImageView new];self.roundFreeze.contentMode=UIViewContentModeScaleAspectFill;self.roundFreeze.clipsToBounds=YES;self.roundFreeze.hidden=YES;[self.roundPreview addSubview:self.roundFreeze];self.roundSwitchButton=[UIButton buttonWithType:UIButtonTypeCustom];self.roundSwitchButton.backgroundColor=[UIColor colorWithWhite:0 alpha:.72];self.roundSwitchButton.layer.cornerRadius=22;[self.roundSwitchButton setImage:TGContextIcon(@"white:switch camera") forState:UIControlStateNormal];self.roundSwitchButton.accessibilityLabel=@"Switch camera";self.roundSwitchButton.enabled=NO;[self.roundSwitchButton addTarget:self action:@selector(tgRoundSwitch) forControlEvents:UIControlEventTouchUpInside];[self.view insertSubview:self.roundSwitchButton belowSubview:self.composer];self.roundRecordRing=[CAShapeLayer layer];self.roundRecordRing.fillColor=[UIColor clearColor].CGColor;self.roundRecordRing.strokeColor=TGThemeColor(@"accent").CGColor;self.roundRecordRing.lineWidth=3;self.roundRecordRing.strokeEnd=0;
    self.roundCapture=[AVCaptureSession new];self.roundMovie=[AVCaptureMovieFileOutput new];self.roundQueue=dispatch_queue_create("tg.round.capture",DISPATCH_QUEUE_SERIAL);self.roundPreviewLayer=[AVCaptureVideoPreviewLayer layerWithSession:self.roundCapture];self.roundPreviewLayer.videoGravity=AVLayerVideoGravityResizeAspectFill;[self.roundPreview.layer insertSublayer:self.roundPreviewLayer atIndex:0];[self.roundPreview.layer addSublayer:self.roundRecordRing];[self tgRoundLayout];self.roundPreview.alpha=0;self.roundSwitchButton.alpha=0;self.voiceTime.text=@"● 0:00";[self tgVoiceRefresh];
    AVCaptureSession *session=self.roundCapture;AVCaptureMovieFileOutput *movie=self.roundMovie;NSURL *url=self.roundSource;BOOL front=YES;UIInterfaceOrientation orientation=self.roundOrientation;dispatch_queue_t q=self.roundQueue;
    dispatch_async(q,^{@autoreleasepool{AVCaptureDevice *camera=nil;for(AVCaptureDevice *device in [AVCaptureDevice devicesWithMediaType:AVMediaTypeVideo]){if(!camera)camera=device;if(device.position==(front?AVCaptureDevicePositionFront:AVCaptureDevicePositionBack)){camera=device;break;}}NSError *error=nil;AVCaptureDeviceInput *video=camera?[AVCaptureDeviceInput deviceInputWithDevice:camera error:&error]:nil;AVCaptureDevice *audioDevice=[AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeAudio];AVCaptureDeviceInput *audio=audioDevice?[AVCaptureDeviceInput deviceInputWithDevice:audioDevice error:&error]:nil;
        [session beginConfiguration];if([session canSetSessionPreset:AVCaptureSessionPreset640x480])session.sessionPreset=AVCaptureSessionPreset640x480;BOOL ok=video&&audio&&[session canAddInput:video];if(ok)[session addInput:video];ok=ok&&[session canAddInput:audio];if(ok)[session addInput:audio];ok=ok&&[session canAddOutput:movie];if(ok)[session addOutput:movie];[session commitConfiguration];
        if(ok){AVCaptureConnection *connection=[movie connectionWithMediaType:AVMediaTypeVideo];if(connection.isVideoOrientationSupported)connection.videoOrientation=(AVCaptureVideoOrientation)orientation;movie.maxRecordedDuration=CMTimeMake(60,1);movie.minFreeDiskSpaceLimit=32*1024*1024;[session startRunning];ok=session.isRunning;}
        dispatch_async(dispatch_get_main_queue(),^{if(self.roundCapture!=session)return;if(!ok||self.roundCancelled||self.roundFinishRequested){dispatch_async(q,^{[session stopRunning];});BOOL cancelled=self.roundCancelled||self.roundFinishRequested;[self tgRoundReset:YES];if(!cancelled&&self.view.window)[self showSendError:error.localizedDescription?:@"Camera unavailable"];return;}AVCaptureConnection *preview=self.roundPreviewLayer.connection;if(preview.isVideoOrientationSupported)preview.videoOrientation=(AVCaptureVideoOrientation)orientation;dispatch_async(q,^{[movie startRecordingToOutputFileURL:url recordingDelegate:self];});self.voiceTimer=[NSTimer timerWithTimeInterval:.1 target:self selector:@selector(tgVoiceTick:) userInfo:nil repeats:YES];[[NSRunLoop mainRunLoop] addTimer:self.voiceTimer forMode:NSRunLoopCommonModes];});
    }});
}
- (void)tgRoundReset:(BOOL)removeFile {
    [self.voiceTimer invalidate];self.voiceTimer=nil;if(self.roundReviewEnd)[[NSNotificationCenter defaultCenter] removeObserver:self.roundReviewEnd];self.roundReviewEnd=nil;[self.roundReviewPlayer pause];self.roundReviewPlayer=nil;self.roundReviewLayer=nil;
    UIView *preview=self.roundPreview;UIButton *flip=self.roundSwitchButton;self.roundPreview=nil;self.roundSwitchButton=nil;self.roundFreeze=nil;self.roundPreviewLayer=nil;self.roundRecordRing=nil;
    [preview.layer removeAllAnimations];[flip removeFromSuperview];if(preview&&TGThemeMotion()&&preview.window){[UIView animateWithDuration:.16 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionCurveEaseOut animations:^{preview.alpha=0;preview.transform=CGAffineTransformMakeScale(.90,.90);} completion:^(BOOL done){(void)done;[preview removeFromSuperview];}];}else [preview removeFromSuperview];
    NSURL *source=self.roundSource;self.roundSource=nil;self.roundCurrentURL=nil;self.roundSegments=nil;self.roundCapture=nil;self.roundMovie=nil;self.roundQueue=nil;self.roundActive=NO;self.roundSwitching=NO;self.roundFinalizing=NO;self.roundStarted=NO;self.voiceState=0;self.voiceTarget=nil;self.voiceSlot=nil;if(removeFile&&source)[self tgRemoveVideoSource:source];[self tgVoiceRefresh];
}
- (void)tgRoundSwitch {
    if(!self.roundActive||!self.roundStarted||self.roundSwitching||self.roundFinishRequested||self.roundFinalizing||(self.voiceState!=1&&self.voiceState!=2)||self.roundSwitchCount>=7||self.voiceDuration>=58.5)return;
    self.roundSwitchCount++;self.roundSwitching=YES;self.roundSwitchButton.enabled=NO;AVCaptureMovieFileOutput *movie=self.roundMovie;dispatch_async(self.roundQueue,^{if(movie.isRecording)[movie stopRecording];});
}
- (void)tgRoundCancel {
    if(!self.roundActive)return;self.roundCancelled=YES;if(self.voiceState==3){[self tgRoundReset:YES];return;}self.roundFinishRequested=YES;self.roundSwitchButton.enabled=NO;self.voiceState=4;[self tgVoiceRefresh];
    AVCaptureMovieFileOutput *movie=self.roundMovie;if(self.roundQueue&&!self.roundFinalizing)dispatch_async(self.roundQueue,^{if(movie.isRecording)[movie stopRecording];});
}
- (void)tgRoundFinish:(BOOL)send {
    if(!self.roundActive||self.roundCancelled)return;if(self.voiceState==3){if(send)[self tgRoundSendCaptured];return;}
    if(self.roundFinishRequested)return;self.roundFinishRequested=YES;self.roundSendRequested=send;self.roundSwitchButton.enabled=NO;self.voiceState=4;[self tgVoiceRefresh];AVCaptureMovieFileOutput *movie=self.roundMovie;if(self.roundQueue&&!self.roundFinalizing)dispatch_async(self.roundQueue,^{if(movie.isRecording)[movie stopRecording];});
}
- (void)captureOutput:(AVCaptureFileOutput *)output didStartRecordingToOutputFileAtURL:(NSURL *)url fromConnections:(NSArray *)connections {
    (void)connections;dispatch_async(dispatch_get_main_queue(),^{if(output!=self.roundMovie||![url isEqual:self.roundCurrentURL])return;self.roundStarted=YES;self.roundSwitching=NO;if(self.roundPreview.alpha==0&&!self.roundFinishRequested){UIView *preview=self.roundPreview;UIButton *flip=self.roundSwitchButton;if(TGThemeMotion()){CABasicAnimation *scale=[CABasicAnimation animationWithKeyPath:@"transform.scale"];scale.fromValue=@.82;scale.toValue=@1;scale.duration=.20;scale.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];[preview.layer addAnimation:scale forKey:@"round.open"];[UIView animateWithDuration:.20 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{preview.alpha=1;flip.alpha=1;} completion:nil];}else{preview.alpha=1;flip.alpha=1;}}self.roundSwitchButton.enabled=!self.roundFinishRequested&&self.roundSwitchCount<7;
        UIImageView *cover=self.roundFreeze;if(!cover.hidden){[UIView animateWithDuration:.16 delay:.12 options:UIViewAnimationOptionBeginFromCurrentState animations:^{cover.alpha=0;} completion:^(BOOL done){if(done&&self.roundFreeze==cover&&!self.roundSwitching&&!self.roundFinalizing){cover.hidden=YES;cover.image=nil;}}];}
        if(self.roundFinishRequested){AVCaptureMovieFileOutput *movie=self.roundMovie;dispatch_async(self.roundQueue,^{if(movie.isRecording)[movie stopRecording];});}
    });
}
- (void)captureOutput:(AVCaptureFileOutput *)output didFinishRecordingToOutputFileAtURL:(NSURL *)url fromConnections:(NSArray *)connections error:(NSError *)error {
    (void)connections;dispatch_async(dispatch_get_main_queue(),^{if(output!=self.roundMovie||![url isEqual:self.roundCurrentURL])return;
        self.roundStarted=NO;self.roundSwitchButton.enabled=NO;AVCaptureSession *session=self.roundCapture;AVCaptureMovieFileOutput *movie=self.roundMovie;dispatch_queue_t queue=self.roundQueue;
        BOOL ok=!error||[error.userInfo[AVErrorRecordingSuccessfullyFinishedKey] boolValue];if(self.roundCancelled||!ok||!self.view.window||![self.voiceSlot isEqual:TGForwardSlot()]){BOOL report=!self.roundCancelled&&!ok;dispatch_async(queue,^{[session stopRunning];});[self tgRoundReset:YES];if(report&&self.view.window)[self showSendError:error.localizedDescription?:@"Video recording failed"];return;}
        BOOL wasSwitching=self.roundSwitching;self.roundFinalizing=YES;
        dispatch_async(queue,^{@autoreleasepool{AVURLAsset *asset=[AVURLAsset URLAssetWithURL:url options:nil];double duration=CMTimeGetSeconds(asset.duration);BOOL hasTracks=[asset tracksWithMediaType:AVMediaTypeVideo].count&&[asset tracksWithMediaType:AVMediaTypeAudio].count;UIImage *still=TGRoundStill(url,YES);
            dispatch_async(dispatch_get_main_queue(),^{if(self.roundCapture!=session||self.roundMovie!=movie)return;
                if(self.roundCancelled||!self.view.window||![self.voiceSlot isEqual:TGForwardSlot()]){dispatch_async(queue,^{[session stopRunning];});[self tgRoundReset:YES];return;}
                if(isfinite(duration)&&duration>.05&&hasTracks){[self.roundSegments addObject:url];self.roundCompletedDuration+=duration;}else if(!self.roundSegments.count&&(!wasSwitching||self.roundFinishRequested)){dispatch_async(queue,^{[session stopRunning];});[self tgRoundReset:YES];[self showSendError:@"Video recording too short"];return;}
                if(still){[self.roundFreeze.layer removeAllAnimations];self.roundFreeze.image=still;self.roundFreeze.alpha=1;self.roundFreeze.hidden=NO;}
                self.voiceDuration=MIN(60,self.roundCompletedDuration);
                if(!wasSwitching||self.roundFinishRequested||self.roundCompletedDuration>=59.5||self.roundSegments.count>=8){self.roundSwitching=NO;[self tgRoundFinalizeCapture];return;}
                NSURL *next=[NSURL fileURLWithPath:[[self.roundSource.path stringByDeletingLastPathComponent] stringByAppendingPathComponent:[NSString stringWithFormat:@"segment-%@.mov",[[NSUUID UUID] UUIDString]]]];UIInterfaceOrientation orientation=self.roundOrientation;double remaining=MAX(.1,60-self.roundCompletedDuration);
                dispatch_async(queue,^{@autoreleasepool{AVCaptureDeviceInput *old=nil;for(AVCaptureInput *input in session.inputs)if([input isKindOfClass:[AVCaptureDeviceInput class]]&&[[(AVCaptureDeviceInput *)input device] hasMediaType:AVMediaTypeVideo]){old=(AVCaptureDeviceInput *)input;break;}
                    AVCaptureDevicePosition wanted=old.device.position==AVCaptureDevicePositionFront?AVCaptureDevicePositionBack:AVCaptureDevicePositionFront;AVCaptureDevice *device=nil;for(AVCaptureDevice *candidate in [AVCaptureDevice devicesWithMediaType:AVMediaTypeVideo])if(candidate.position==wanted){device=candidate;break;}AVCaptureDeviceInput *replacement=device?[AVCaptureDeviceInput deviceInputWithDevice:device error:nil]:nil;
                    BOOL switched=NO,usable=old!=nil;[session beginConfiguration];if(old&&replacement){[session removeInput:old];if([session canAddInput:replacement]){[session addInput:replacement];switched=YES;}else if([session canAddInput:old])[session addInput:old];else usable=NO;}[session commitConfiguration];
                    AVCaptureConnection *connection=[movie connectionWithMediaType:AVMediaTypeVideo];if(connection.isVideoOrientationSupported)connection.videoOrientation=(AVCaptureVideoOrientation)orientation;movie.maxRecordedDuration=CMTimeMakeWithSeconds(remaining,600);
                    dispatch_async(dispatch_get_main_queue(),^{if(self.roundCapture!=session||self.roundMovie!=movie)return;self.roundFinalizing=NO;
                        if(self.roundCancelled||!self.view.window||![self.voiceSlot isEqual:TGForwardSlot()]){dispatch_async(queue,^{[session stopRunning];});[self tgRoundReset:YES];return;}
                        if(self.roundFinishRequested||!usable){self.roundSwitching=NO;[self tgRoundFinalizeCapture];return;}
                        AVCaptureConnection *preview=self.roundPreviewLayer.connection;if(preview.isVideoOrientationSupported)preview.videoOrientation=(AVCaptureVideoOrientation)orientation;
                        self.roundCurrentURL=next;dispatch_async(queue,^{[movie startRecordingToOutputFileURL:next recordingDelegate:self];});if(!switched)self.roundSwitchButton.accessibilityLabel=@"Switch camera (unavailable, continuing current camera)";
                    });
                }});
            });
        }});
    });
}
- (void)tgRoundFinalizeCapture {
    self.roundFinalizing=YES;self.roundSwitching=NO;self.roundSwitchButton.hidden=YES;[self.voiceTimer invalidate];self.voiceTimer=nil;
    AVCaptureSession *session=self.roundCapture;dispatch_queue_t queue=self.roundQueue;NSArray *segments=[self.roundSegments copy];BOOL send=self.roundSendRequested||self.voiceState==1;self.voiceState=4;[self tgVoiceRefresh];
    dispatch_async(queue,^{[session stopRunning];NSDictionary *prepared=send?nil:TGRoundComposition(segments);dispatch_async(dispatch_get_main_queue(),^{if(self.roundCapture!=session)return;self.roundFinalizing=NO;if(self.roundCancelled||!self.view.window||![self.voiceSlot isEqual:TGForwardSlot()]){[self tgRoundReset:YES];return;}
        if(send){[self tgRoundSendCaptured];return;}
        if(!prepared){[self tgRoundReset:YES];[self showSendError:@"Invalid video preview"];return;}
        AVPlayerItem *item=[AVPlayerItem playerItemWithAsset:prepared[@"asset"]];item.videoComposition=prepared[@"composition"];[self.roundPreviewLayer removeFromSuperlayer];self.roundReviewPlayer=[AVPlayer playerWithPlayerItem:item];__weak TGConversationController *weakSelf=self;self.roundReviewEnd=[[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:item queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note){(void)note;TGConversationController *c=weakSelf;if(c.voiceState==3&&c.roundReviewPlayer.currentItem==item)[c.voiceStop setImage:TGAudioControlIcon(NO,TGThemeColor(@"accent")) forState:UIControlStateNormal];}];self.roundReviewLayer=[AVPlayerLayer playerLayerWithPlayer:self.roundReviewPlayer];self.roundReviewLayer.videoGravity=AVLayerVideoGravityResizeAspectFill;[self.roundPreview.layer insertSublayer:self.roundReviewLayer atIndex:0];self.voiceState=3;[self tgRoundLayout];[self tgVoiceRefresh];
    });});
}
- (void)tgRoundRevealReview:(NSUInteger)attempt player:(AVPlayer *)player {
    if(!player||self.roundReviewPlayer!=player||self.voiceState!=3)return;UIImageView *cover=self.roundFreeze;if(cover.hidden)return;
    if(self.roundReviewLayer.readyForDisplay||attempt>=40){[UIView animateWithDuration:TGThemeMotion()?.16:0 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{cover.alpha=0;} completion:^(BOOL done){if(done&&self.roundFreeze==cover&&self.roundReviewPlayer==player)cover.hidden=YES;}];return;}
    __weak TGConversationController *weakSelf=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/20),dispatch_get_main_queue(),^{[weakSelf tgRoundRevealReview:attempt+1 player:player];});
}
- (void)tgRoundSendCaptured {
    NSURL *source=self.roundSource;NSArray *segments=[self.roundSegments copy];UIImage *thumb=self.roundFreeze.image;NSString *slot=self.voiceSlot;NSDictionary *target=self.voiceTarget;[self tgRoundReset:NO];self.voiceTarget=target;[self tgExportRound:source segments:segments thumb:thumb slot:slot];
}
- (void)tgExportRound:(NSURL *)source segments:(NSArray *)segments thumb:(UIImage *)thumb slot:(NSString *)slot {
    if(!source||!segments.count||![self tgCanAttachKind:@"send_roundvideos"]||self.presentedViewController){self.voiceTarget=nil;if(source)[self tgRemoveVideoSource:source];return;}
    NSString *peer=[self.dialog[@"peerKey"] copy];NSDictionary *roundTarget=[self.voiceTarget copy]?:[self.dialog copy];self.voiceTarget=nil;NSUInteger generation=++self.roundExportGeneration;NSProgress *progress=[NSProgress progressWithTotalUnitCount:1];self.roundEncodingProgress=progress;
    NSMutableDictionary *job=TGInlineBeginTyped(slot,peer,@"Video note",@"",progress,NO,thumb,CGSizeMake(384,384),0,YES,MIN(60,self.voiceDuration));
    if(!job){self.roundEncodingProgress=nil;[self tgRemoveVideoSource:source];[self showSendError:@"Too many upload jobs"];return;}
    self.sending=YES;[self updateComposer];__weak TGConversationController *weakSelf=self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW,0),^{@autoreleasepool{
        NSString *dir=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"TGVideoUpload-" stringByAppendingString:[[NSUUID UUID] UUIDString]]];NSURL *output=[NSURL fileURLWithPath:[dir stringByAppendingPathComponent:@"video-note.mp4"]];
        void (^finish)(NSString *,NSDictionary *,UIImage *,NSUInteger)=^(NSString *error,NSDictionary *meta,UIImage *newThumb,NSUInteger size){dispatch_async(dispatch_get_main_queue(),^{TGConversationController *c=weakSelf;[[NSFileManager defaultManager] removeItemAtPath:[source.path stringByDeletingLastPathComponent] error:nil];if(c.roundEncodingProgress==progress){c.roundEncodingProgress=nil;c.sending=NO;[c updateComposer];}
            BOOL valid=!error&&!progress.cancelled&&c.view.window&&!c.tgLeaving&&generation==c.roundExportGeneration&&[slot isEqual:TGForwardSlot()]&&[peer isEqual:c.dialog[@"peerKey"]]&&[c tgCanAttachKind:@"send_roundvideos"]&&!c.presentedViewController;
            if(!valid){[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];[TGInlineJobs() removeObjectIdenticalTo:job];TGInlineNotify();if(error&&!progress.cancelled&&c.view.window&&!c.presentedViewController)[c showSendError:error];return;}
            NSMutableDictionary *row=job[@"row"];if(newThumb)row[@"tgUploadThumb"]=newThumb;row[@"tgUploadDuration"]=meta[@"duration"];row[@"tgUploadBytes"]=[NSString stringWithFormat:@"0 / %.2f MiB",size/1048576.0];row[@"tgUploadStatus"]=@"Preparing upload…";TGInlineNotify();
            TGOutboxPrepare(job,roundTarget,@[@{@"kind":@"video",@"url":output,@"video":meta}],nil,^(BOOL ok){[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];if(!ok||progress.cancelled||![slot isEqual:TGForwardSlot()]||tg_auth_store_disabled()){TGOutboxRemove(job);[TGInlineJobs() removeObjectIdenticalTo:job];TGInlineNotify();if(!progress.cancelled&&c.view.window)[c showSendError:@"Unable to save video upload"];return;}uint32_t reply=[roundTarget[@"tgReplyID"] unsignedIntValue];if(reply&&c.tgReplyID==reply)[c tgReplyClear];TGOutboxRun(job,^{TGConversationController *owner=weakSelf;if([owner tgAdvancedValid]){owner.updateDirty=YES;[owner tgUpdate:nil];}});});
        });};
        NSDictionary *prepared=TGRoundComposition(segments);if(progress.cancelled||!prepared||![[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]){finish(@"Invalid video note or unavailable storage",nil,nil,0);return;}
        void (^verify)(NSString *)=^(NSString *error){@autoreleasepool{if(error||progress.cancelled){finish(error?:@"Video encoding cancelled",nil,nil,0);return;}
            AVURLAsset *result=[AVURLAsset URLAssetWithURL:output options:nil];AVAssetTrack *v=[[result tracksWithMediaType:AVMediaTypeVideo] firstObject];CGRect bounds=CGRectStandardize(CGRectApplyAffineTransform((CGRect){CGPointZero,v.naturalSize},v.preferredTransform));double d=CMTimeGetSeconds(result.duration);BOOL h264=NO;for(id desc in v.formatDescriptions)if(CMFormatDescriptionGetMediaSubType((__bridge CMFormatDescriptionRef)desc)==kCMVideoCodecType_H264)h264=YES;NSUInteger bytes=[[[NSFileManager defaultManager] attributesOfItemAtPath:output.path error:nil][NSFileSize] unsignedIntegerValue];
            if(!v||!h264||![result tracksWithMediaType:AVMediaTypeAudio].count||fabs(bounds.size.width-384)>1||fabs(bounds.size.height-384)>1||!(d>0&&d<=60.05)||!bytes||bytes>TGU_MAX_NATIVE_FILE){finish(@"Invalid encoded square H.264 video note",nil,nil,0);return;}
            finish(nil,@{@"round":@YES,@"duration":@(MIN(d,60)),@"width":@384,@"height":@384},TGRoundStill(output,NO),bytes);
        }};
        TGRoundEncode(prepared,output,progress,^(NSString *error){if(!error||progress.cancelled){verify(error);return;}[[NSFileManager defaultManager] removeItemAtURL:output error:nil];
            NSLog(@"[RoundVideo] controlled encoding unavailable, using native square export: %@",error);AVAssetExportSession *exporter=[[AVAssetExportSession alloc]initWithAsset:prepared[@"asset"] presetName:AVAssetExportPresetHighestQuality];if(!exporter||![exporter.supportedFileTypes containsObject:AVFileTypeMPEG4]){verify(error);return;}
            exporter.videoComposition=prepared[@"composition"];exporter.outputURL=output;exporter.outputFileType=AVFileTypeMPEG4;exporter.shouldOptimizeForNetworkUse=YES;[exporter exportAsynchronouslyWithCompletionHandler:^{verify(exporter.status==AVAssetExportSessionStatusCompleted?nil:exporter.error.localizedDescription?:@"Video export failed");}];
        });
    }});
}
- (void)tgPickVideo:(UIImagePickerControllerSourceType)type {
    __weak TGConversationController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.35*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGConversationController *c=weakSelf;if(!c.view.window||c.presentedViewController||![c tgCanAttachKind:@"send_videos"])return;
        UIImagePickerController *picker=[UIImagePickerController new];picker.sourceType=type;picker.mediaTypes=@[@"public.movie"];picker.delegate=c;picker.allowsEditing=NO;picker.videoQuality=UIImagePickerControllerQualityTypeHigh;if(type==UIImagePickerControllerSourceTypeCamera){picker.cameraCaptureMode=UIImagePickerControllerCameraCaptureModeVideo;picker.videoMaximumDuration=600;}picker.modalPresentationStyle=type==UIImagePickerControllerSourceTypeCamera?UIModalPresentationFullScreen:UIModalPresentationPopover;picker.popoverPresentationController.sourceView=c.tgAttachButton;picker.popoverPresentationController.sourceRect=c.tgAttachButton.bounds;c.tgOriginalPhoto=NO;[c presentViewController:picker animated:YES completion:nil];});
}
- (void)tgRemoveVideoSource:(NSURL *)source {if(!source.isFileURL)return;NSString *dir=[source.path stringByDeletingLastPathComponent];if([dir.lastPathComponent hasPrefix:@"TGVideoSource-"]&&[[dir.stringByDeletingLastPathComponent stringByStandardizingPath] isEqualToString:[NSTemporaryDirectory() stringByStandardizingPath]])[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];}
- (void)tgPrepareVideo:(NSURL *)source {
    if(!source.isFileURL||![self tgCanAttachKind:@"send_videos"]||self.presentedViewController){[self tgRemoveVideoSource:source];return;}
    __weak TGConversationController *weakSelf=self;NSString *slot=[self.tgAdvancedSlot copy];
    UIAlertController *choice=[UIAlertController alertControllerWithTitle:@"Video quality" message:@"Original quality uses MP4 passthrough when supported. Compressed uses the system medium quality preset." preferredStyle:UIAlertControllerStyleAlert];
    for(NSNumber *original in @[@YES,@NO]){[choice addAction:[UIAlertAction actionWithTitle:original.boolValue?@"Original quality":@"Compressed" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){(void)action;TGConversationController *c=weakSelf;if(!c.view.window||![c tgCanAttachKind:@"send_videos"]||![slot isEqualToString:TGForwardSlot()]){[c tgRemoveVideoSource:source];return;}[c tgExportVideo:source original:original.boolValue slot:slot];}]];}
    [choice addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a){(void)a;[weakSelf tgRemoveVideoSource:source];}]];[self presentViewController:choice animated:YES completion:nil];
}
- (void)tgExportVideo:(NSURL *)source original:(BOOL)original slot:(NSString *)slot {
    __weak TGConversationController *weakSelf=self;self.sending=YES;[self updateComposer];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{
        AVURLAsset *asset=[AVURLAsset URLAssetWithURL:source options:nil];NSArray *presets=[AVAssetExportSession exportPresetsCompatibleWithAsset:asset];NSString *preset=original?AVAssetExportPresetPassthrough:AVAssetExportPresetMediumQuality;
        NSString *dir=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"TGVideoUpload-" stringByAppendingString:[[NSUUID UUID] UUIDString]]];NSURL *output=[NSURL fileURLWithPath:[dir stringByAppendingPathComponent:@"video.mp4"]];
        AVAssetExportSession *exporter=[presets containsObject:preset]?[[AVAssetExportSession alloc]initWithAsset:asset presetName:preset]:nil;
        void (^finish)(NSString *,NSDictionary *,UIImage *,NSUInteger)=^(NSString *error,NSDictionary *metadata,UIImage *thumb,NSUInteger size){dispatch_async(dispatch_get_main_queue(),^{TGConversationController *c=weakSelf;[[NSFileManager defaultManager] removeItemAtPath:[source.path stringByDeletingLastPathComponent] error:nil];if(c){c.sending=NO;[c updateComposer];}if(!error&&c.view.window&&[slot isEqualToString:TGForwardSlot()]&&[c tgCanAttachKind:@"send_videos"]&&!c.presentedViewController){[c tgPreviewAttachment:nil file:output size:size video:metadata thumbnail:thumb];}else{[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];if(c.view.window&&!c.presentedViewController&&error)[c showSendError:error];}});};
        if(!exporter||![exporter.supportedFileTypes containsObject:AVFileTypeMPEG4]||![[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]){finish(@"Video export unsupported — try compressed quality",nil,nil,0);return;}
        exporter.outputURL=output;exporter.outputFileType=AVFileTypeMPEG4;exporter.shouldOptimizeForNetworkUse=YES;
        [exporter exportAsynchronouslyWithCompletionHandler:^{@autoreleasepool{
            if(exporter.status!=AVAssetExportSessionStatusCompleted){finish(exporter.error.localizedDescription?:@"Video export failed",nil,nil,0);return;}
            struct stat st;if(stat(output.path.fileSystemRepresentation,&st)||st.st_size<=0||st.st_size>TGU_MAX_NATIVE_FILE){finish(@"Video exceeds 512 MiB — try compressed quality",nil,nil,0);return;}
            AVURLAsset *result=[AVURLAsset URLAssetWithURL:output options:nil];AVAssetTrack *track=[[result tracksWithMediaType:AVMediaTypeVideo] firstObject];CGRect bounds=CGRectApplyAffineTransform(CGRectMake(0,0,track.naturalSize.width,track.naturalSize.height),track.preferredTransform);double duration=CMTimeGetSeconds(result.duration);CGFloat width=fabs(bounds.size.width),height=fabs(bounds.size.height);
            BOOL h264=NO;for(id desc in track.formatDescriptions){if(CMFormatDescriptionGetMediaSubType((__bridge CMFormatDescriptionRef)desc)==kCMVideoCodecType_H264){h264=YES;break;}}
            if(!h264){finish(@"Video codec unsupported — try compressed quality",nil,nil,0);return;}
            if(!track||!(duration>0&&duration<=86400)||!(width>=1&&width<=8192&&height>=1&&height<=8192)){finish(@"Invalid video metadata",nil,nil,0);return;}
            AVAssetImageGenerator *generator=[[AVAssetImageGenerator alloc]initWithAsset:result];generator.appliesPreferredTrackTransform=YES;generator.maximumSize=CGSizeMake(480,480);CGImageRef frame=[generator copyCGImageAtTime:kCMTimeZero actualTime:NULL error:nil];UIImage *thumb=frame?[UIImage imageWithCGImage:frame]:nil;if(frame)CGImageRelease(frame);
            finish(nil,@{@"duration":@(duration),@"width":@((NSUInteger)round(width)),@"height":@((NSUInteger)round(height))},thumb,(NSUInteger)st.st_size);
        }}];
    }});
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {self.tgOriginalPhoto=NO;[picker dismissViewControllerAnimated:YES completion:nil];}
- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info {
    if([info[UIImagePickerControllerMediaType] isEqual:@"public.movie"]){NSURL *source=info[UIImagePickerControllerMediaURL];__weak TGConversationController *owner=self;picker.view.userInteractionEnabled=NO;NSString *slot=[self.tgAdvancedSlot copy];
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{NSString *dir=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"TGVideoSource-" stringByAppendingString:[[NSUUID UUID] UUIDString]]];NSString *ext=source.pathExtension.length?source.pathExtension:@"mov";NSURL *local=[NSURL fileURLWithPath:[dir stringByAppendingPathComponent:[@"source" stringByAppendingPathExtension:ext]]];NSFileManager *fm=[NSFileManager new];struct stat st;BOOL ok=source.isFileURL&&!stat(source.path.fileSystemRepresentation,&st)&&st.st_size>0&&st.st_size<=512LL*1024*1024&&[fm createDirectoryAtPath:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]&&[fm copyItemAtURL:source toURL:local error:nil];
        dispatch_async(dispatch_get_main_queue(),^{[picker dismissViewControllerAnimated:YES completion:^{TGConversationController *c=owner;if(ok&&c.view.window&&[slot isEqualToString:TGForwardSlot()]){[c tgPrepareVideo:local];}else{[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];if(c.view.window)[c showSendError:@"Video unavailable or source exceeds 512 MiB"];}}];});}});return;}
    if(self.tgOriginalPhoto){self.tgOriginalPhoto=NO;NSURL *assetURL=info[UIImagePickerControllerReferenceURL];__weak TGConversationController *owner=self;[picker dismissViewControllerAnimated:YES completion:^{[owner tgExportOriginalPhoto:assetURL];}];return;}
    UIImage *photo=info[UIImagePickerControllerOriginalImage];__weak TGConversationController *weakSelf=self;
    [picker dismissViewControllerAnimated:YES completion:^{TGConversationController *c=weakSelf;if(!photo||!c.view.window||![c tgCanAttachKind:@"send_photos"]||c.presentedViewController)return;[c tgPreviewPhoto:photo];}];
}

- (void)tgPickLocalFile {
    if(![self tgCanAttachKind:@"send_docs"])return;__weak TGConversationController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.35*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGConversationController *c=weakSelf;if(!c.view.window||c.presentedViewController||![c tgCanAttachKind:@"send_docs"])return;
        TGNativeFileBrowser *browser=[TGNativeFileBrowser new];browser.picked=^(NSURL *url,NSUInteger size){TGConversationController *owner=weakSelf;if(owner.view.window&&!owner.presentedViewController&&[owner tgCanAttachKind:@"send_docs"])[owner tgPreviewAttachment:nil file:url size:size];};
        UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:browser];nav.modalPresentationStyle=UIModalPresentationFormSheet;[c presentViewController:nav animated:YES completion:nil];});
}
- (void)tgPickOriginalPhoto {
    if(![self tgCanAttachKind:@"send_docs"]||![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary])return;
    __weak TGConversationController *weakSelf=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.35*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGConversationController *c=weakSelf;if(!c.view.window||c.presentedViewController||![c tgCanAttachKind:@"send_docs"])return;
        UIImagePickerController *picker=[UIImagePickerController new];picker.sourceType=UIImagePickerControllerSourceTypePhotoLibrary;picker.mediaTypes=@[@"public.image"];picker.delegate=c;picker.allowsEditing=NO;picker.modalPresentationStyle=UIModalPresentationPopover;picker.popoverPresentationController.sourceView=c.tgAttachButton;picker.popoverPresentationController.sourceRect=c.tgAttachButton.bounds;c.tgOriginalPhoto=YES;[c presentViewController:picker animated:YES completion:nil];});
}
- (void)tgExportOriginalPhoto:(NSURL *)assetURL {
    if(!assetURL||![self tgCanAttachKind:@"send_docs"]){[self showSendError:@"Original photo unavailable"];return;}
    ALAssetsLibrary *library=[ALAssetsLibrary new];__weak TGConversationController *weakSelf=self;NSString *slot=[self.tgAdvancedSlot copy];
    [library assetForURL:assetURL resultBlock:^(ALAsset *asset){ALAssetRepresentation *rep=asset.defaultRepresentation;
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{(void)library;long long size=rep.size;NSString *name=rep.filename.lastPathComponent;NSString *dir=nil,*path=nil;BOOL ok=NO;
            if(size>0&&size<=TGU_MAX_NATIVE_FILE&&name.length&&![name isEqual:@"."]&&![name isEqual:@".."]){dir=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"TGOriginal-" stringByAppendingString:[[NSUUID UUID] UUIDString]]];NSFileManager *fm=[NSFileManager new];if([fm createDirectoryAtPath:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]){path=[dir stringByAppendingPathComponent:name];if([fm createFileAtPath:path contents:nil attributes:@{NSFilePosixPermissions:@0600}]){NSFileHandle *out=[NSFileHandle fileHandleForWritingAtPath:path];uint8_t *buf=malloc(65536);if(out&&buf){@try{long long offset=0;while(offset<size){NSError *err=nil;NSUInteger count=[rep getBytes:buf fromOffset:offset length:(NSUInteger)MIN(65536,size-offset) error:&err];if(err||!count||count>(NSUInteger)(size-offset))break;[out writeData:[NSData dataWithBytes:buf length:count]];offset+=count;}ok=offset==size;}@catch(NSException *exception){(void)exception;ok=NO;}}free(buf);@try{[out closeFile];}@catch(NSException *exception){(void)exception;ok=NO;}}}}
            dispatch_async(dispatch_get_main_queue(),^{TGConversationController *c=weakSelf;if(ok&&c.view.window&&!c.presentedViewController&&[c tgCanAttachKind:@"send_docs"]&&[slot isEqualToString:TGForwardSlot()]){[c tgPreviewAttachment:nil file:[NSURL fileURLWithPath:path] size:(NSUInteger)size];}else{if(dir)[[NSFileManager defaultManager] removeItemAtPath:dir error:nil];if(c.view.window&&!c.presentedViewController)[c showSendError:@"Original photo unavailable or exceeds 512 MiB"];}});
        }});
    } failureBlock:^(NSError *error){(void)library;dispatch_async(dispatch_get_main_queue(),^{TGConversationController *c=weakSelf;if(c.view.window&&!c.presentedViewController)[c showSendError:error.localizedDescription?:@"Photo access denied"];});}];
}
- (void)tgPreviewPhoto:(UIImage *)photo {[self tgPreviewAttachment:photo file:nil size:0];}
- (void)tgPreviewAttachment:(UIImage *)photo file:(NSURL *)url size:(NSUInteger)size {
    [self tgPreviewAttachment:photo file:url size:size video:nil thumbnail:nil];
}
- (void)tgPreviewAttachment:(UIImage *)photo file:(NSURL *)url size:(NSUInteger)size video:(NSDictionary *)video thumbnail:(UIImage *)thumbnail {
    TGPhotoComposeController *preview=[TGPhotoComposeController new];preview.photo=photo;preview.fileURL=url;preview.fileSize=size;preview.videoInfo=video;preview.videoThumbnail=thumbnail;__weak TGConversationController *weakSelf=self;NSString *slot=[self.tgAdvancedSlot copy];
    preview.closed=^{TGConversationController *c=weakSelf;if(c&&[c tgAdvancedValid]){[c updateComposer];if(c.updateDirty)[c tgUpdate:nil];}};
    preview.sendPhoto=^(TGPhotoComposeController *p){TGConversationController *c=weakSelf;if(!c||![c tgCanAttachKind:(p.videoInfo?([p.videoInfo[@"round"] boolValue]?@"send_roundvideos":@"send_videos"):p.fileURL?@"send_docs":@"send_photos")]||![slot isEqualToString:TGForwardSlot()]){[p finish:@"Chat unavailable"];return;}
        NSMutableDictionary *target=[c.dialog mutableCopy];uint32_t reply=c.tgReplyID;if(reply)target[@"tgReplyID"]=@(reply);
        NSString *caption=[p.videoInfo[@"round"] boolValue]?@"":([p.caption.text copy]?:@"");NSArray *formats=caption.length?TG97Outgoing(p.caption.attributedText):@[];if(formats.count>128){[p finish:@"Too many formatting ranges"];return;}if(formats.count)target[@"tg97Entities"]=formats;NSString *title=p.videoInfo?([p.videoInfo[@"round"] boolValue]?@"Video note":@"Video"):p.fileURL?p.fileURL.lastPathComponent:@"Photo";
        NSMutableDictionary *job=TGInlineBegin(slot,c.dialog[@"peerKey"],title,caption,p.job,NO,([p.videoInfo count]||!p.fileURL)?TGInlineThumbnail(p.preview.image):nil,p.videoInfo?CGSizeMake([p.videoInfo[@"width"] doubleValue],[p.videoInfo[@"height"] doubleValue]):p.preview.image.size,p.fileURL?p.fileSize:p.jpeg.length);if(!job){[p finish:@"Too many upload jobs — dismiss failed jobs first"];return;}
        NSMutableDictionary *source=[@{@"kind":p.videoInfo?@"video":p.fileURL?@"file":@"photo"} mutableCopy];if(p.fileURL)source[@"url"]=p.fileURL;if(p.videoInfo)source[@"video"]=p.videoInfo;
        TGOutboxPrepare(job,target,@[source],p.jpeg,^(BOOL ok){if(!ok||p.job.cancelled||tg_auth_store_disabled()){TGOutboxRemove(job);[TGInlineJobs() removeObjectIdenticalTo:job];TGInlineNotify();[p finish:@"Unable to save upload or cancelled"];return;}if(reply&&c.tgReplyID==reply)[c tgReplyClear];[p dismiss];TGOutboxRun(job,^{TGConversationController *owner=weakSelf;if(owner&&[owner tgAdvancedValid]){owner.updateDirty=YES;[owner tgUpdate:nil];}});});
    };
    UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:preview];nav.modalPresentationStyle=UIModalPresentationFormSheet;[self presentViewController:nav animated:YES completion:nil];
}
- (void)showSendError:(NSString *)error
{
    UIAlertController *alert =
        [UIAlertController
            alertControllerWithTitle:@"Message status"
            message:error
            preferredStyle:UIAlertControllerStyleAlert];

    [alert addAction:
        [UIAlertAction
            actionWithTitle:@"OK"
            style:UIAlertActionStyleDefault
            handler:nil]];

    [self presentViewController:alert
                      animated:YES
                    completion:nil];
}

#pragma mark - Table data source

- (NSInteger)tableView:(UITableView *)tableView
 numberOfRowsInSection:(NSInteger)section
{
    return self.messages.count;
}

static BOOL TGAlbumMember(NSDictionary *row,NSDictionary *base){return [row[@"id"] unsignedIntValue]&&[row[@"groupedID"] unsignedLongLongValue]&&[row[@"groupedID"] isEqual:base[@"groupedID"]]&&[row[@"outgoing"] isEqual:base[@"outgoing"]]&&[(row[@"sender"]?:@"") isEqual:(base[@"sender"]?:@"")]&&([row[@"photo"] count]||TGVideoIsVideo(row[@"document"]));}
- (NSRange)tgAlbumRangeAt:(NSUInteger)index {return [self tg110AlbumRangeAt:index rows:self.messages];}
- (NSRange)tg110AlbumRangeAt:(NSUInteger)index rows:(NSArray *)source {if(index>=source.count||self.tgSelectedIDs)return NSMakeRange(index,1);NSDictionary *base=source[index];if(!TGAlbumMember(base,base))return NSMakeRange(index,1);NSUInteger first=index,last=index;while(first>0&&index-first<10&&TGAlbumMember(source[first-1],base))first--;while(last+1<source.count&&last-first<10&&TGAlbumMember(source[last+1],base))last++;if(last-first>=10)return NSMakeRange(index,1);return NSMakeRange(first,last-first+1);}
- (NSUInteger)tgAlbumHead:(NSUInteger)index {return [self tgAlbumRangeAt:index].location;}
- (NSDictionary *)tg110BaseDisplayRowAt:(NSUInteger)index rows:(NSArray *)source {NSDictionary *row=source[index];NSRange group=[self tg110AlbumRangeAt:index rows:source];if(group.length<2)return row;if(group.location!=index)return @{@"id":row[@"id"],@"tgAlbumCollapsed":@YES};NSArray *rows=[source subarrayWithRange:group];NSMutableDictionary *display=[row mutableCopy];display[@"tgAlbumRows"]=rows;[display removeObjectsForKeys:@[@"photo",@"document"]];NSMutableArray *captions=[NSMutableArray new],*entities=[NSMutableArray new];NSUInteger offset=0;for(NSDictionary *item in rows){NSString *text=item[@"tgEditSource"]?:item[@"text"];if(text.length&&![text isEqual:@"[Photo]"]&&![text isEqual:@"[Document / Media]"]&&![captions containsObject:text]){if(captions.count)offset++;[captions addObject:text];for(NSDictionary *e in item[@"tg97Entities"]){if(![e isKindOfClass:[NSDictionary class]])continue;long long o=[e[@"offset"] longLongValue],n=[e[@"length"] longLongValue];if(o<0||n<=0||(unsigned long long)o>text.length||(unsigned long long)n>text.length-(NSUInteger)o)continue;NSMutableDictionary *copy=[e mutableCopy];copy[@"offset"]=@(offset+(NSUInteger)o);[entities addObject:copy];}offset+=text.length;}}display[@"text"]=[captions componentsJoinedByString:@"\n"];display[@"tg97Entities"]=entities;display[@"time"]=rows.lastObject[@"time"]?:@"";for(NSDictionary *item in rows)if([item[@"tg93Comments"] boolValue]&&[item[@"tg93DiscussionGroup"] unsignedLongLongValue]){display[@"tg93Comments"]=@YES;display[@"tg93CommentCount"]=item[@"tg93CommentCount"]?:@0;display[@"tg93DiscussionGroup"]=item[@"tg93DiscussionGroup"];display[@"tg95CommentPost"]=item;break;}return display;}
// Main-thread presentation cache. Exact timestamp keys preserve local date/time semantics.
static NSArray *TGPresentationDateParts(NSTimeInterval timestamp) {
    static NSDateFormatter *day,*clock; static NSCache *cache; static dispatch_once_t once;
    dispatch_once(&once,^{day=[NSDateFormatter new];clock=[NSDateFormatter new];cache=[NSCache new];cache.countLimit=2048;day.dateFormat=@"d MMMM yyyy";clock.dateFormat=@"HH:mm";});
    NSTimeZone *zone=[NSTimeZone localTimeZone]; NSLocale *locale=[NSLocale currentLocale];
    if(![day.timeZone isEqual:zone] || ![day.locale isEqual:locale] || !day.dateFormat.length){
        day.locale=locale;clock.locale=locale;day.timeZone=zone;clock.timeZone=zone;
        day.dateFormat=@"d MMMM yyyy";clock.dateFormat=@"HH:mm";[cache removeAllObjects];
    }
    NSNumber *key=@(timestamp);NSArray *parts=[cache objectForKey:key];if(parts)return parts;
    NSDate *date=[NSDate dateWithTimeIntervalSince1970:timestamp];
    parts=@[[day stringFromDate:date]?:@"",[clock stringFromDate:date]?:@""];
    [cache setObject:parts forKey:key];return parts;
}
// Decorate the existing row rather than insert synthetic message IDs.
static BOOL TG5196Joins(NSDictionary *a,NSDictionary *b){
    if(!a||!b||TGIsServiceRow(a)||TGIsServiceRow(b)||a[@"tgUploadToken"]||b[@"tgUploadToken"]||![a[@"senderKey"] length]||![a[@"senderKey"] isEqual:b[@"senderKey"]]||[a[@"outgoing"] boolValue]!=[b[@"outgoing"] boolValue])return NO;
    double x=[a[@"timestamp"] doubleValue],y=[b[@"timestamp"] doubleValue];return x>0&&y>=x&&y-x<=300&&[TGPresentationDateParts(x)[0] isEqual:TGPresentationDateParts(y)[0]];
}
- (NSDictionary *)tgDisplayRowAt:(NSUInteger)index {return TG74PresentationReactionRow([self tg110DisplayRowAt:index rows:self.messages],self.tg72Intent);}
- (NSDictionary *)tg110DisplayRowAt:(NSUInteger)index rows:(NSArray *)source {
    NSDictionary *base=[self tg110BaseDisplayRowAt:index rows:source];
    if ([base[@"tgAlbumCollapsed"] boolValue]) return base;
    NSMutableDictionary *row=[base mutableCopy];
    NSTimeInterval now=[base[@"timestamp"] doubleValue];
    NSTimeInterval before=index?[source[index-1][@"timestamp"] doubleValue]:0;
    if (now>0) {
        NSArray *parts=TGPresentationDateParts(now);NSString *label=parts[0];
        if (!index || before<=0 || ![label isEqual:TGPresentationDateParts(before)[0]]) row[@"tgDateSeparator"]=label;
        NSTimeInterval last=[[base[@"tgAlbumRows"] lastObject][@"timestamp"] doubleValue];
        row[@"time"]=last>0&&last!=now?TGPresentationDateParts(last)[1]:parts[1];
    }
    BOOL group=[self.dialog[@"kind"] isEqual:@"Group"] || [self.dialog[@"peer"][@"megagroup"] boolValue] || [self.dialog[@"peerKey"] hasPrefix:@"chat:"];
    row[@"tgGroupPresentation"]=@(group);
    row[@"tgBotNative"]=@YES;
    if(group||![self.dialog[@"peerKey"] hasPrefix:@"channel:"])[row removeObjectForKey:@"tg93Comments"];
    if(group&&!TGIsServiceRow(base)){
        NSRange album=[self tg110AlbumRangeAt:index rows:source];NSUInteger end=NSMaxRange(album);
        row[@"tgGroupPrev"]=@(index>0&&TG5196Joins(source[index-1],source[index]));
        row[@"tgGroupNext"]=@(end<source.count&&TG5196Joins(source[end-1],source[end]));
    }
    row[@"tgQuickForward"]=@(!self.tgSelectedIDs && !self.tgSearchActive && ![base[@"outgoing"] boolValue] && !TGIsServiceRow(base) && [base[@"id"] unsignedIntValue] && ![base[@"tgNoForward"] boolValue] && ![self.dialog[@"peer"][@"noforwards"] boolValue] && !base[@"tgUploadToken"] && !base[@"tgAlbumRows"] && [base[@"photo"] count]>0);
    return row;
}
- (void)tgReloadAlbumPresentationAt:(NSUInteger)index {if(!self.messages.count)return;index=MIN(index,self.messages.count-1);[self.heightCache removeAllObjects];[UIView performWithoutAnimation:^{TG111ConversationReload(self.table);[self.table layoutIfNeeded];[self.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:[self tgAlbumHead:index] inSection:0] atScrollPosition:UITableViewScrollPositionMiddle animated:NO];}];}
- (CGFloat)tableView:(UITableView *)tableView
 heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    CGFloat width=CGRectGetWidth(tableView.bounds);NSUInteger i=(NSUInteger)indexPath.row;
    double start=TGPerfEnabled()?CACurrentMediaTime():0;
    CGFloat h=[self tg110HeightForDisplayRow:[self tgDisplayRowAt:i] width:width];
    if(start){double ms=(CACurrentMediaTime()-start)*1000;if(ms>=2)TGPerfMetric(@"conversation_row_height_slow_ms",ms);}
    return h;
}
- (CGFloat)tg110HeightForDisplayRow:(NSDictionary *)message width:(CGFloat)width {
    if([message[@"tgAlbumCollapsed"] boolValue])return .01;

    NSString *key =
        [NSString stringWithFormat:
            @"%@:%@:%@:%@:%d:%.2f",
            message[@"id"] ?: @0,
            message[@"randomID"] ?: @0,
            [message[@"tgSendRejected"] boolValue]?@"rejected":(message[@"state"] ?: @"history"), TGPhotoKey(message[@"photo"],NO) ?: @"",[message[@"tgReactions"] count]>0,width];

    key=[key stringByAppendingFormat:@":reactions:%@:bot:%d:%lu",message[@"tgReactions"]?:@[],[message[@"tgBotMarkup"][@"inline"] boolValue],(unsigned long)[message[@"tgBotMarkup"][@"rows"] count]];
    if([message[@"tgPoll"] count])key=[key stringByAppendingFormat:@":poll:%@",message[@"text"]?:@""];
    if(message[@"tgAlbumRows"]){NSMutableArray *ids=[NSMutableArray new];for(NSDictionary *r in message[@"tgAlbumRows"])[ids addObject:r[@"id"]];key=[key stringByAppendingFormat:@":album:%@",ids];}
    if([message[@"document"][@"tgRoundVideo"] boolValue])key=[key stringByAppendingFormat:@":round:%d",[message[@"id"] isEqual:self.tgExpandedRoundID]];
    key=[key stringByAppendingFormat:@":date:%@:group:%d:%d:%d",message[@"tgDateSeparator"]?:@"",[message[@"tgGroupPresentation"] boolValue],[message[@"tgGroupPrev"] boolValue],[message[@"tgGroupNext"] boolValue]];
    key=[key stringByAppendingFormat:@":comments:%d:format:%lu:%lu",[message[@"tg93Comments"] boolValue],(unsigned long)[message[@"tg97Entities"] hash],(unsigned long)[message[@"text"] hash]];
    if(TGIsServiceRow(message))key=[key stringByAppendingFormat:@":service:%@",message[@"text"]?:@""];
    NSNumber *cached =
        [self.heightCache objectForKey:key];

    if (cached)
        return cached.doubleValue;

    CGFloat height =
        [TGMessageCell
            heightForMessage:[self tgReceiptRow:message]
            width:width];

    [self.heightCache setObject:@(height) forKey:key];

    return height;
}

- (UITableViewCell *)tableView:
    (UITableView *)tableView
    cellForRowAtIndexPath:
        (NSIndexPath *)indexPath
{
    double cellStart=TGPerfEnabled()?CACurrentMediaTime():0;
    TGMessageCell *cell =
        [tableView
            dequeueReusableCellWithIdentifier:
                @"Bubble"
            forIndexPath:indexPath];

    NSDictionary *display=[self tgDisplayRowAt:indexPath.row];
    [cell configureMessage:[self tgReceiptRow:display]];
    if(self.tgSearchActive)[cell tgSetSearchQuery:self.tgSearchQuery];
    __weak TGConversationController *weakSelf=self;
    __weak TGMessageCell *weakCell=cell;
    cell.tgBotAction=^(NSDictionary *button,uint32_t mid){TGConversationController *c=weakSelf;if(!c.tgSelectedIDs&&!c.tgNativeMenu)[c tgBotChoose:button message:mid];};[cell tgBotSetBusy:self.tgBotBusy];
    cell.tgOpenDocument=^(NSDictionary *doc){TGConversationController *c=weakSelf;if(c.view.window&&!c.tgLeaving&&!c.voiceState&&[c tgAdvancedValid]){NSMutableDictionary *origin=[TGDocumentExportOrigin(doc,nil,c.dialog) mutableCopy];if(c.dialog[@"peerKey"]&&c.dialog[@"peer"])origin[@"tgOriginDialog"]=@{@"peerKey":c.dialog[@"peerKey"],@"peer":c.dialog[@"peer"]};if([origin[@"tgRoundVideo"] boolValue]){origin[@"tgVoiceReceiptSlot"]=c.tgAdvancedSlot;for(NSDictionary *row in c.messages)if([row[@"id"] isEqual:origin[@"tgOriginMessage"]]){origin[@"tgVoiceReceiptEligible"]=@(!TGConversationIsSaved(c.dialog)&&![row[@"outgoing"] boolValue]&&TGVoiceUnread(row,c.dialog));origin[@"tgSender"]=[row[@"sender"] length]?row[@"sender"]:([row[@"outgoing"] boolValue]?@"You":c.dialog[@"name"]?:@"Video message");break;}}if([origin[@"tgRoundVideo"] boolValue]){[origin removeObjectForKey:@"tgStreamRequested"];origin[@"tgRoundInlineOnly"]=@YES;c.roundPendingPlayback=nil;NSString *path=TGDocumentReadyPath(origin);if(path)[weakCell tgPlayRoundPath:path document:origin];else{[TGMessageCell tgStopActiveRound];NSString *state=TGDocumentStatus(origin)[@"state"];if(![state isEqual:@"loading"])c.roundPendingPlayback=[origin copy];TGOpenDocument(origin,c);}return;}c.roundPendingPlayback=nil;[TGMessageCell tgStopActiveRound];if([origin[@"tgStreamRequested"] boolValue]){[origin removeObjectForKey:@"tgStreamRequested"];TGStreamDocument(origin,c);}else if(TGAudioIsAudio(origin)){[TGMessageCell tgStopActiveRound];NSMutableArray *next=[NSMutableArray array];BOOL after=NO;for(NSDictionary *row in c.messages){if([row[@"id"] isEqual:origin[@"tgOriginMessage"]]){after=YES;origin[@"tgVoiceReceiptEligible"]=@(![row[@"outgoing"] boolValue]&&TGVoiceUnread(row,c.dialog));origin[@"tgSender"]=[row[@"sender"] length]?row[@"sender"]:([row[@"outgoing"] boolValue]?@"You":c.dialog[@"name"]?:@"Voice message");continue;}if(!after||![origin[@"tgVoice"] boolValue])continue;NSDictionary *d=row[@"document"];if(![d[@"tgVoice"] boolValue])continue;NSMutableDictionary *item=[d mutableCopy];item[@"tgOriginMessage"]=row[@"id"];item[@"tgOriginDialog"]=origin[@"tgOriginDialog"];item[@"tgVoiceReceiptEligible"]=@(![row[@"outgoing"] boolValue]&&TGVoiceUnread(row,c.dialog));item[@"tgSender"]=[row[@"sender"] length]?row[@"sender"]:([row[@"outgoing"] boolValue]?@"You":c.dialog[@"name"]?:@"Voice message");[next addObject:item];}NSDictionary *selected=TGAudioSelect(origin,next,c);if(selected)TGOpenDocument(selected,c);}else TGOpenDocument(origin,c);}};
    cell.tgOpenPhoto=^(NSDictionary *photo){TGConversationController *c=weakSelf;if(!c||c.presentedViewController||!c.view.window)return;TGPhotoViewer *viewer=nil;
        NSArray *album=photo[@"tgViewerAlbumRows"];
        if(album.count){
            NSMutableArray *pages=[NSMutableArray arrayWithCapacity:album.count];
            NSUInteger selected=0,requested=[photo[@"tgViewerAlbumIndex"] unsignedIntegerValue];
            for(NSUInteger i=0;i<album.count;i++){
                NSDictionary *row=album[i],*doc=row[@"document"];
                if(i==requested)selected=pages.count;
                if(TGVideoIsVideo(doc)){
                    NSMutableDictionary *origin=[TGDocumentExportOrigin(doc,row,c.dialog) mutableCopy];if(row[@"id"])origin[@"tgOriginMessage"]=row[@"id"];
                    if(c.dialog[@"peerKey"]&&c.dialog[@"peer"])origin[@"tgOriginDialog"]=@{@"peerKey":c.dialog[@"peerKey"],@"peer":c.dialog[@"peer"]};
                    NSMutableDictionary *page=[TGVideoThumb(doc) mutableCopy]?:[NSMutableDictionary new];page[@"tgViewerVideo"]=origin;[pages addObject:page];
                }else if([row[@"photo"] count])[pages addObject:row[@"photo"]];
            }
            if(!pages.count)return;[TGMessageCell tgStopActiveRound];
            viewer=[[TGPhotoViewer alloc] initWithAlbum:pages index:MIN(selected,pages.count-1)];
        }else viewer=[[TGPhotoViewer alloc] initWithPhoto:photo];
        if(viewer)[c presentViewController:viewer animated:YES completion:nil];};

    cell.tgQuickForward=^(NSDictionary *row){TGConversationController *c=weakSelf;if(c.view.window&&!c.tgSelectedIDs&&!c.tgSearchActive&&!c.voiceState&&[c tgAdvancedValid])[c tgForwardRow:row];};
    cell.tgOpenReply=^(NSDictionary *row){[weakSelf tgOpenReplyMessage:row];};
    cell.tgOpenForwardOrigin=^(NSDictionary *row){TGConversationController *c=weakSelf;if([c tgAdvancedValid]&&!c.tgNativeMenu&&!c.tgSelectedIDs&&!c.tgSearchActive)TG36OpenForward(c,c.dialog,row,c.tgAdvancedSlot);};
    [self tgApplyReplyFlash:cell atRow:indexPath.row];
    cell.tgUploadAction=^(NSDictionary *row){[weakSelf tgInlineAction:row];};
    cell.tgPollVoters=^(NSDictionary *row){TGConversationController *c=weakSelf;uint32_t mid=[row[@"id"] unsignedIntValue];NSDictionary *poll=[c tgMessageForID:mid][@"tgPoll"];if(!c||![c tgAdvancedValid]||c.tgLeaving||c.tgSelectedIDs||c.tgNativeMenu||c.tgSearchActive||![poll[@"public"] boolValue]||![poll[@"id"] isEqual:row[@"tgPoll"][@"id"]])return;TG28OpenPollVotes(c,c.dialog,mid,c.tgAdvancedSlot);};
    cell.tgPollAction=^(NSDictionary *row,NSArray *options){
        TGConversationController *c=weakSelf;uint32_t mid=[row[@"id"] unsignedIntValue];NSDictionary *fresh=[c tgMessageForID:mid],*poll=fresh[@"tgPoll"];
        if(!c||!mid||!poll[@"id"]||![poll[@"id"] isEqual:row[@"tgPoll"][@"id"]]||c.tgSelectedIDs||c.tgSearchActive||c.tgNativeMenu||c.tgLeaving||c.presentedViewController||!c.view.window||c.navigationController.topViewController!=c||![c tgAdvancedValid])return;
        if(c.tgAMBusy)return;
        if(options&&!TG27PollOptionsValid(poll,options)){[c showSendError:@"Poll changed or voting unavailable"];return;}
        NSMutableDictionary *params=[@{@"id":@(mid),@"pollID":poll[@"id"]} mutableCopy];if(options)params[@"options"]=options;
        [c tgAMPerform:options?@"vote":@"results" parameters:params];
    };
    cell.tgToggleReaction=^(NSDictionary *row,id emoji){
        TGConversationController *c=weakSelf;uint32_t mid=[row[@"id"] unsignedIntValue];NSDictionary *fresh=[c tgMessageForID:mid];
        if(!c||!fresh||!mid||c.tgSelectedIDs||c.tgSearchActive||c.tgNativeMenu||![fresh[@"tgReactable"] boolValue]||![c tgAdvancedValid]||!TGAdvancedLayerSupported())return;
        if(TG75IsCustom(emoji)){[c tgSetReaction:emoji message:mid];return;}
        if(![[c tgReactionOptions] containsObject:emoji]){[c tgRefreshChatPolicy];return;}
        for(NSDictionary *r in fresh[@"tgReactions"])if([r[@"kind"] isEqual:@"reactionEmoji"]&&[r[@"emoji"] isEqual:emoji]&&[r[@"chosen"] boolValue]){emoji=@"";break;}
        [c tgSetReaction:emoji message:mid];
    };
    NSDictionary *senderPeer=display[@"tgSenderPeer"];NSString *senderAvatarKey=[TGChatAvatarService keyForRow:senderPeer];
    if([display[@"tgGroupPresentation"] boolValue]&&![display[@"tgGroupNext"] boolValue]&&![display[@"outgoing"] boolValue]&&senderAvatarKey&&![TGChatAvatarService cachedAvatarForRow:senderPeer]){
        [TGChatAvatarService fetchAvatarForRow:senderPeer completion:^(UIImage *image){TGConversationController *c=weakSelf;if(!c||!image||![c tgAdvancedValid])return;[weakCell tgSetGroupAvatar:image key:senderAvatarKey];}];
    }
    cell.tg93OpenComments=^(NSDictionary *row){TGConversationController *c=weakSelf;if(!c||!c.view.window||c.tgSelectedIDs||c.tgNativeMenu||c.presentedViewController||![c tgAdvancedValid])return;if(![c.dialog[@"peerKey"] hasPrefix:@"channel:"]||[c.dialog[@"peer"][@"megagroup"] boolValue]||![row[@"tg93DiscussionGroup"] unsignedLongLongValue])return;TG93DiscussionController *thread=[[TG93DiscussionController alloc]initWithChannel:c.dialog post:row[@"tg95CommentPost"]?:row];[c.navigationController pushViewController:thread animated:TGThemeMotion()];};
    cell.tgOpenMention=^(NSString *name){if([name hasPrefix:@"url:"])[weakSelf tg92OpenURL:[name substringFromIndex:4]];else if([name hasPrefix:@"#"])[weakSelf tgHashtagOpen:name];else [weakSelf tgOpenMentionName:name];};
    cell.tgOpenSender=^(NSDictionary *peer){TGConversationController *c=weakSelf;if(!c||!c.view.window||c.tgSelectedIDs||c.tgNativeMenu||c.tgSearchActive||c.presentedViewController||![c tgAdvancedValid])return;TGPeerProfile *profile=[[TGPeerProfile alloc]initWithDialog:peer jump:nil];[c.navigationController pushViewController:profile animated:TGThemeMotion()];};
    // At most one disk-only lookup per avatar key in this controller, not per cell.
    if([self.dialog[@"peerKey"] hasPrefix:@"user:"]&&!TGConversationIsSaved(self.dialog)&&[display[@"tgReactions"] count]){
        NSString *key=[TGChatAvatarService keyForRow:self.dialog];
        if(key&&![key isEqual:self.tgReactionAvatarRequestedKey]&&![TGChatAvatarService cachedAvatarForRow:self.dialog]){
            self.tgReactionAvatarRequestedKey=key;
            [TGChatAvatarService readCachedAvatarForRow:self.dialog completion:^(UIImage *image){TGConversationController *c=weakSelf;if(!c||!image||![c tgAdvancedValid]||![key isEqual:[TGChatAvatarService keyForRow:c.dialog]])return;for(TGMessageCell *visible in c.table.visibleCells)[visible tgSetReactionPeerAvatar:image];}];
        }
    }
    [self tgStyleSelectionCell:cell row:self.messages[indexPath.row]];
    if(cellStart){double ms=(CACurrentMediaTime()-cellStart)*1000;if(ms>=2)TGPerfMetric(@"conversation_cell_slow_ms",ms);}
    return cell;
}


- (NSDictionary *)tgReceiptRow:(NSDictionary *)row {
    NSMutableDictionary *r=[row mutableCopy];
    BOOL saved=TGConversationIsSaved(self.dialog);
    if(row[@"document"]&&self.dialog[@"peerKey"]&&self.dialog[@"peer"]&&self.tgAdvancedSlot)r[@"tg52StickerOrigin"]=@{@"peerKey":self.dialog[@"peerKey"],@"peer":self.dialog[@"peer"],@"tg93Slot":self.tgAdvancedSlot};
    // Presentation only: keep original sender/outgoing flags for RPC permissions.
    if(saved)r[@"tgSavedPresentation"]=@YES;
    if(!saved&&[self.dialog[@"peerKey"] hasPrefix:@"user:"]&&[row[@"tgReactions"] count]){
        r[@"tgReactionPrivate"]=@YES;UIImage *avatar=[TGChatAvatarService cachedAvatarForRow:self.dialog];if(avatar)r[@"tgReactionPeerAvatar"]=avatar;
    }
    r[@"noReceipt"]=@([self.dialog[@"peer"][@"broadcast"] boolValue]);
    r[@"tgVoiceUnreadDisplay"]=@(!saved&&TGVoiceUnread(row,self.dialog));
    if([row[@"document"][@"tgRoundVideo"] boolValue]){
        BOOL matches=[TGMessageCell tgRoundMatchesRow:row peer:self.dialog[@"peerKey"] slot:self.tgAdvancedSlot];
        r[@"tgRoundActive"]=@(matches);r[@"tgRoundExpanded"]=@([row[@"id"] isEqual:self.tgExpandedRoundID]);
    }
    uint32_t last=[row[@"tgAlbumRows"] lastObject]?[[row[@"tgAlbumRows"] lastObject][@"id"] unsignedIntValue]:[row[@"id"] unsignedIntValue];
    // Saved Messages have no remote reader; confirmed server messages show Sent.
    if(!last)last=[row[@"tgUploadConfirmedID"] unsignedIntValue];r[@"read"]=@(!saved&&last&&last<=TGReadOutbox(self.dialog));UIImage *roundThumb=(row[@"id"]&&[self.tgAdvancedSlot isEqual:TGForwardSlot()])?self.roundSentThumbs[row[@"id"]]:nil;if(roundThumb&&[row[@"document"][@"tgRoundVideo"] boolValue])r[@"tgRoundLocalThumb"]=roundThumb;return r;
}
// Explicitly opened reply keyboard. Only the newest non-selective markup in a private bot chat is eligible.
- (NSDictionary *)tgBotLatestReply {
    if(!self.tgServerHistory||self.tgDetachedHistory||![self.dialog[@"peerKey"] hasPrefix:@"user:"]||![self.dialog[@"peer"][@"bot"] boolValue])return nil;
    for(NSDictionary *row in [self.messages reverseObjectEnumerator]){
        if([row[@"outgoing"] boolValue])continue;NSDictionary *markup=row[@"tgBotMarkup"];
        if([markup[@"hide"] boolValue])return nil;
        if([markup[@"inline"] boolValue]||![markup[@"rows"] count])continue;
        uint32_t mid=[row[@"id"] unsignedIntValue];if(!mid||([markup[@"singleUse"] boolValue]&&mid==self.tgBotUsedReplyID))return nil;
        return row;
    }return nil;
}
- (void)tgBotCloseReply {
    if(!self.tgBotReplyPanel)return;
    if(self.input.inputView==self.tgBotReplyPanel){self.input.inputView=nil;if(self.input.isFirstResponder)[self.input reloadInputViews];}
    self.tgBotReplyPanel=nil;self.tgBotReplyItems=nil;self.tgBotReplyID=0;self.tgBotReplyMarkup=nil;
}
- (void)tgBotValidateReply {
    if(!self.tgBotReplyPanel)return;
    if(self.tgBotBlocked){[self tgBotCloseReply];return;}
    NSDictionary *latest=[self tgBotLatestReply];
    if(![self tgAdvancedValid]||self.tgLeaving||self.tgSelectedIDs||self.tgSearchActive||self.tgEditID||self.voiceState||self.tg523PolicyPending||!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"])||[latest[@"id"] unsignedIntValue]!=self.tgBotReplyID||![latest[@"tgBotMarkup"] isEqual:self.tgBotReplyMarkup])[self tgBotCloseReply];
}
- (void)tgBotShowReply {
    if(self.tgBotBlocked||![self tgAdvancedValid]||self.tgLeaving||!self.view.window||self.presentedViewController||self.tgSelectedIDs||self.tgSearchActive||self.tgEditID||self.voiceState||self.tgBotBusy||self.input.inputView||!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]))return;
    NSDictionary *row=[self tgBotLatestReply];NSArray *rows=row[@"tgBotMarkup"][@"rows"];if(!rows.count)return;
    CGFloat width=MAX(240,CGRectGetWidth(self.view.bounds));UIView *panel=[[UIView alloc]initWithFrame:CGRectMake(0,0,width,216)];panel.backgroundColor=TGThemeColor(@"surface");panel.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];close.frame=CGRectMake(0,0,width,40);close.autoresizingMask=UIViewAutoresizingFlexibleWidth;[close setTitle:@"ABC · Return to keyboard" forState:UIControlStateNormal];[close addTarget:self action:@selector(tgBotCloseReply) forControlEvents:UIControlEventTouchUpInside];[panel addSubview:close];
    UIScrollView *scroll=[[UIScrollView alloc]initWithFrame:CGRectMake(0,40,width,176)];scroll.autoresizingMask=UIViewAutoresizingFlexibleWidth;[panel addSubview:scroll];NSMutableArray *items=[NSMutableArray new];CGFloat y=0;
    for(NSArray *line in rows){CGFloat w=width/MAX((NSUInteger)1,line.count);NSUInteger col=0;for(NSDictionary *item in line){UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.frame=CGRectMake(col*w+3,y+2,MAX(1,w-6),40);b.titleLabel.font=[UIFont systemFontOfSize:14];b.titleLabel.numberOfLines=2;b.titleLabel.textAlignment=NSTextAlignmentCenter;b.backgroundColor=TGThemeColor(@"group");b.layer.cornerRadius=6;b.tag=100+(NSInteger)items.count;[items addObject:item];[b setTitle:item[@"text"] forState:UIControlStateNormal];b.enabled=[item[@"kind"] isEqual:@"reply"]||[item[@"kind"] isEqual:@"requestPeer"];[b addTarget:self action:@selector(tgBotReplyTap:) forControlEvents:UIControlEventTouchUpInside];[scroll addSubview:b];col++;}y+=44;}
    scroll.contentSize=CGSizeMake(width,y);self.tgBotReplyPanel=panel;self.tgBotReplyItems=items;self.tgBotReplyID=[row[@"id"] unsignedIntValue];self.tgBotReplyMarkup=row[@"tgBotMarkup"];
    [self tgCloseStickers];self.input.inputView=panel;[self.input becomeFirstResponder];[self.input reloadInputViews];
}
- (void)tgBotReplyTap:(UIButton *)sender {
    NSUInteger index=(NSUInteger)(sender.tag-100);[self tgBotValidateReply];if(!self.tgBotReplyPanel||index>=self.tgBotReplyItems.count||!sender.enabled)return;
    [self tgBotChoose:self.tgBotReplyItems[index] message:self.tgBotReplyID];
}
- (void)tgBotInsertCommand:(NSString *)command {
    if(![self tgAdvancedValid]||self.tgLeaving||!self.view.window||self.tgEditID||self.tgSelectedIDs||self.tgSearchActive||self.sending||self.loading||self.input.text.length||!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]))return;
    self.input.text=command;[self textViewDidChange:self.input];[self.input becomeFirstResponder];
}
- (void)tgBotCommandsMenu {
    if(![self tgAdvancedValid]||self.presentedViewController||self.tgLeaving||self.tgSelectedIDs||!self.view.window||self.tgBotBlocked||![self.dialog[@"peer"][@"bot"] boolValue])return;
    if(self.input.text.length){[self showSendError:@"Finish the current draft first."];return;}
    NSMutableArray *items=[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];
    for(NSDictionary *entry in self.tgBotCommands){NSString *cmd=entry[@"command"];if([seen containsObject:cmd])continue;[seen addObject:cmd];[items addObject:@{@"title":[@"/" stringByAppendingString:cmd],@"detail":entry[@"description"]?:@""}];}
    if(![seen containsObject:@"start"])[items insertObject:@{@"title":@"/start",@"detail":@"Start bot"} atIndex:0];
    TGAdvancedChoiceController *list=[[TGAdvancedChoiceController alloc]initWithStyle:UITableViewStylePlain];list.title=@"Bot commands";list.choices=items;__weak TGConversationController *weak=self;list.choose=^(NSDictionary *row){[weak tgBotInsertCommand:row[@"title"]];};[self presentViewController:[[UINavigationController alloc]initWithRootViewController:list] animated:TGThemeMotion() completion:nil];
}
- (void)tgBotSetBusy:(BOOL)busy {self.tgBotBusy=busy;for(TGMessageCell *cell in self.table.visibleCells)if([cell isKindOfClass:[TGMessageCell class]])[cell tgBotSetBusy:busy];}
- (void)tgBotConfirmURL:(NSString *)raw {
    if(TG26OpenLink(self,raw))return;
    NSURL *url=TGSharedValidatedURL(raw);
    if(!url||![@[@"https",@"http"] containsObject:[url.scheme lowercaseString]]){[self showSendError:@"Unsupported bot link"];return;}
    if(self.presentedViewController||![self tgAdvancedValid]||!self.view.window)return;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Open bot link?" message:url.absoluteString preferredStyle:UIAlertControllerStyleAlert];
    __weak TGConversationController *weak=self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Open" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weak;if([c tgAdvancedValid]&&c.view.window&&c.navigationController.topViewController==c){if(![[UIApplication sharedApplication] openURL:url])[c showSendError:@"Unable to open link"];}}]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)tgBotMenu:(uint32_t)mid {
    if(self.tgBotBusy||self.presentedViewController||![self tgAdvancedValid]||!self.view.window||self.tgLeaving||!self.tgServerHistory||tg_auth_store_disabled())return;
    NSDictionary *row=[self tgMessageForID:mid];NSArray *rows=row[@"tgBotMarkup"][@"rows"];if(!rows.count)return;
    UIAlertController *sheet=[UIAlertController alertControllerWithTitle:@"Bot buttons" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    __weak TGConversationController *weak=self;
    for(NSArray *line in rows)for(NSDictionary *button in line){
        NSString *kind=button[@"kind"];NSString *title=button[@"text"];
        if([kind isEqual:@"unsupported"])title=[title stringByAppendingString:@" (unsupported)"];
        UIAlertAction *action=[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *c=weak;if(c.presentedViewController)[c dismissViewControllerAnimated:NO completion:^{[weak tgBotChoose:button message:mid];}];else [c tgBotChoose:button message:mid];}];
        action.enabled=![kind isEqual:@"unsupported"];
        [sheet addAction:action];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView=self.view;sheet.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(self.view.bounds),CGRectGetMidY(self.view.bounds),1,1);
    [self presentViewController:sheet animated:YES completion:nil];
}
- (void)tgBotChoose:(NSDictionary *)button message:(uint32_t)mid {
    if(self.tgBotBlocked||self.tgBotBusy||self.presentedViewController||self.sending||self.loading||self.tgLeaving||!self.tgServerHistory||tg_auth_store_disabled()||!self.view.window||self.navigationController.topViewController!=self||![self tgAdvancedValid])return;
    NSDictionary *row=[self tgMessageForID:mid];BOOL found=NO;
    for(NSArray *line in row[@"tgBotMarkup"][@"rows"])if([line containsObject:button]){found=YES;break;}
    if(!found){[self showSendError:@"Bot keyboard changed. Open the message again."];return;}
    NSString *kind=button[@"kind"];
    if([kind isEqual:@"url"]){[self tgBotConfirmURL:button[@"url"]];return;}
    if([kind isEqual:@"requestPeer"]){
        if(self.tg523PolicyPending||self.tgEditID||!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"])){[self showSendError:@"Bot request requires a writable chat"];return;}
        if([row[@"outgoing"] boolValue]||![self.dialog[@"peer"][@"bot"] boolValue]||[[self tgBotLatestReply][@"id"] unsignedIntValue]!=mid){[self showSendError:@"Bot request is no longer active"];return;}
        [self tgBotCloseReply];[self.input resignFirstResponder];TG109OpenRequestedPeer(self,self.dialog,mid,button,self.tgAdvancedSlot);return;
    }

    if(![kind isEqual:@"callback"]&&![kind isEqual:@"reply"])return;
    if([kind isEqual:@"reply"]&&[[self tgBotLatestReply][@"id"] unsignedIntValue]!=mid){[self showSendError:@"Bot reply keyboard is no longer active"];return;}
    if([kind isEqual:@"reply"]&&(self.tg523PolicyPending||self.tgEditID||![self.dialog[@"peerKey"] hasPrefix:@"user:"]||![self.dialog[@"peer"][@"bot"] boolValue]||[row[@"outgoing"] boolValue]||!TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]))){[self showSendError:@"Reply keyboard is supported only in a writable private bot chat"];return;}
    [self tgBotSetBusy:YES];NSString *slot=[self.tgAdvancedSlot copy];__weak TGConversationController *weak=self;
    if([kind isEqual:@"reply"]){
        uint64_t random=0;if(RAND_bytes((unsigned char *)&random,sizeof(random))!=1||!random){[self tgBotSetBusy:NO];[self showSendError:@"Unable to generate message ID"];return;}
        NSMutableDictionary *target=[self.dialog mutableCopy];target[@"tgReplyID"]=@(mid);
        [TGSendService sendText:button[@"text"] toDialog:target randomID:random completion:^(NSDictionary *message,NSString *error){TGConversationController *c=weak;[c tgBotSetBusy:NO];if(![c tgAdvancedValid]||![slot isEqual:c.tgAdvancedSlot])return;if(error||!message)[c showSendError:error?:@"Delivery unconfirmed"];else if([row[@"tgBotMarkup"][@"singleUse"] boolValue]){c.tgBotUsedReplyID=mid;[c tgBotCloseReply];}c.updateDirty=YES;[c tgUpdate:nil];}];return;
    }
    TGBotCallback(self.dialog,slot,mid,button[@"data"],^(NSDictionary *answer,NSString *error){
        TGConversationController *c=weak;[c tgBotSetBusy:NO];if(![c tgAdvancedValid]||![slot isEqual:c.tgAdvancedSlot]||!c.view.window||c.navigationController.topViewController!=c)return;
        c.updateDirty=YES;[c tgUpdate:nil];if(error){[c showSendError:error];return;}
        NSString *text=answer[@"message"],*url=answer[@"url"];
        if(!text.length&&!url.length)return;
        if(c.presentedViewController)return;
        UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Bot response" message:text?:@"The bot returned a link." preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
        if(url.length)[alert addAction:[UIAlertAction actionWithTitle:@"Review link" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGConversationController *owner=weak;if(owner.presentedViewController)[owner dismissViewControllerAnimated:NO completion:^{[weak tgBotConfirmURL:url];}];else [owner tgBotConfirmURL:url];}]];
        [c presentViewController:alert animated:YES completion:nil];
    });
}
- (void)tg92OpenURL:(NSString *)raw {
    if(!raw.length||raw.length>4096||self.tgSelectedIDs||self.tgNativeMenu||self.presentedViewController||self.tgLeaving||!self.view.window||![self tgAdvancedValid])return;
    if(TG26OpenLink(self,raw))return;
    NSURL *url=TGSharedValidatedURL(raw);if(!url)return;
    if(![[UIApplication sharedApplication] openURL:url])[self showSendError:@"Unable to open link"];
}
- (void)tgOpenMentionName:(NSString *)name {[self tg92ResolveName:name post:0];}
- (void)tg92ResolveName:(NSString *)name post:(uint32_t)post {
    if(!name.length||self.tgMentionBusy||self.tgSelectedIDs||self.tgNativeMenu||self.presentedViewController||!self.view.window||self.navigationController.topViewController!=self||![self tgAdvancedValid])return;
    NSString *key=[name lowercaseString];NSString *slot=[self.tgAdvancedSlot copy];
    if(!self.tgMentionCache){self.tgMentionCache=[NSCache new];self.tgMentionCache.countLimit=64;}
    __weak TGConversationController *weak=self;
    void (^finish)(NSDictionary *,NSString *)=^(NSDictionary *dialog,NSString *error){
        TGConversationController *c=weak;if(!c)return;c.tgMentionBusy=NO;
        if(![c tgAdvancedValid]||![slot isEqual:c.tgAdvancedSlot]||c.navigationController.topViewController!=c||!c.view.window||c.presentedViewController||c.tgSelectedIDs||c.tgNativeMenu)return;
        if(!dialog){[c showSendError:error?:@"Username unavailable"];return;}
        [c.tgMentionCache setObject:@{@"dialog":dialog,@"time":@([[NSDate date] timeIntervalSince1970])} forKey:key];
        [c.input resignFirstResponder];[c tgCloseStickers];
        NSString *kind=dialog[@"peerKey"];
        UIViewController *next=(!post&&[kind hasPrefix:@"user:"]&&![dialog[@"peer"][@"bot"] boolValue])?[[TGPeerProfile alloc]initWithDialog:dialog jump:nil]:[[TGConversationController alloc]initWithDialog:dialog];
        if(post&&[next isKindOfClass:[TGConversationController class]]){TGConversationController *chat=(TGConversationController *)next;chat.tg92PendingPost=post;}
        [c.navigationController pushViewController:next animated:TGThemeMotion()];
    };
    NSDictionary *cached=[self.tgMentionCache objectForKey:key];if(cached&&[[NSDate date] timeIntervalSince1970]-[cached[@"time"] doubleValue]<60){finish(cached[@"dialog"],nil);return;}
    self.tgMentionBusy=YES;TGMentionResolve(name,slot,finish);
}

- (void)tgOpenPeerProfile {
    if(!self.dialog||self.tgSearchActive||self.tgSelectedIDs||self.sending||self.tgPinJumpID||self.presentedViewController||![self tgAdvancedValid])return;
    [self.input resignFirstResponder];[self tgCloseStickers];
    __weak TGConversationController *weakSelf=self;
    TGPeerProfile *profile=[[TGPeerProfile alloc]initWithDialog:self.dialog jump:^(uint32_t mid){TGConversationController *c=weakSelf;if(![c tgAdvancedValid])return;[c.navigationController popToViewController:c animated:NO];dispatch_async(dispatch_get_main_queue(),^{if(![c tgAdvancedValid])return;c.tgReplyNavigation=YES;c.tgPinAdvance=NO;[c tgJumpToPin:mid];});}];
    profile.search=^{TGConversationController *c=weakSelf;if(![c tgAdvancedValid])return;[c.navigationController popToViewController:c animated:NO];dispatch_async(dispatch_get_main_queue(),^{if([c tgAdvancedValid]&&c.navigationController.topViewController==c)[c tgSearchMessages];});};
    [self.navigationController pushViewController:profile animated:TGThemeMotion()];
}
- (NSString *)tgHeaderStatus {
    NSString *key=self.dialog[@"peerKey"];
    NSDictionary *peer=self.dialog[@"peer"];
    if(TGConversationIsSaved(self.dialog))return @"Personal storage";
    if([key hasPrefix:@"user:"]){
        if([peer[@"bot"] boolValue])return @"bot";
        NSDictionary *status=peer[@"status"]; NSString *kind=status[@"_"];
        if([kind isEqual:@"userStatusOnline"]&&[status[@"expires"] doubleValue]>[[NSDate date] timeIntervalSince1970])return @"online";
        if([kind isEqual:@"userStatusRecently"])return @"last seen recently";
        if([kind isEqual:@"userStatusLastWeek"])return @"last seen within a week";
        if([kind isEqual:@"userStatusLastMonth"])return @"last seen within a month";
        if([kind isEqual:@"userStatusOffline"]||[kind isEqual:@"userStatusOnline"])return @"last seen offline";
        return @"Profile";
    }
    BOOL channel=[key hasPrefix:@"channel:"]&&![peer[@"megagroup"] boolValue];
    NSNumber *count=self.tgHeaderFull[@"participants_count"]?:peer[@"participants_count"];
    NSNumber *online=self.tgHeaderFull[@"online_count"];
    if([count isKindOfClass:[NSNumber class]]){
        NSString *base=[NSString stringWithFormat:@"%@ %@",count,channel?@"subscribers":@"members"];
        if(!channel&&[online isKindOfClass:[NSNumber class]]&&online.integerValue>0)return [base stringByAppendingFormat:@", %@ online",online];
        return base;
    }
    return channel?@"Channel":@"Group";
}
- (BOOL)tgAMCanSend:(NSString *)kind {
    return [self tgAdvancedValid]&&!tg_auth_store_disabled()&&TGAdvancedLayerSupported()&&!self.tgAMBusy&&!self.tgBotBlocked&&!self.tg523PolicyPending&&!self.sending&&!self.loading&&!self.tgLeaving&&!self.tgSelectedIDs&&!self.tgSearchActive&&!self.tgEditID&&!self.voiceState&&!self.tgPinJumpID&&self.initialHistoryReady&&TGForwardWritable(self.dialog,[NSSet setWithObject:kind]);
}
- (void)tgAMPerform:(NSString *)operation parameters:(NSDictionary *)parameters {
    if(self.tgAMBusy||![self tgAdvancedValid]||tg_auth_store_disabled()||self.tgLeaving||!self.view.window||self.tgSelectedIDs||self.tgSearchActive)return;
    if([operation isEqual:@"poll"]&&![self tgAMCanSend:@"send_polls"])return;
    if(([operation isEqual:@"schedule"]||[operation isEqual:@"sendNow"]||[operation isEqual:@"reschedule"])&&![self tgAMCanSend:@"plain"])return;
    self.tgAMBusy=YES;self.tg89Scheduling=[operation isEqual:@"schedule"];NSString *slot=[self.tgAdvancedSlot copy],*peer=[self.dialog[@"peerKey"] copy];__weak TGConversationController *weak=self;
    TGAMRequest(self.dialog,slot,operation,parameters,^(NSDictionary *result,NSString *error){TGConversationController *c=weak;if(!c)return;c.tgAMBusy=NO;c.tg89Scheduling=NO;if(![c tgAdvancedValid]||![slot isEqual:c.tgAdvancedSlot]||![peer isEqual:c.dialog[@"peerKey"]]||c.tgLeaving)return;
        if(error||!result){if(c.view.window&&!c.presentedViewController)[c showSendError:error?:@"Request unconfirmed. Refresh before retrying."];return;}
        if([operation isEqual:@"schedule"]&&[parameters[@"consumeDraft"] boolValue]&&[c.input.text isEqual:parameters[@"draftText"]]&&[TG97Outgoing(c.input.attributedText) isEqual:parameters[@"draftEntities"]]&&c.tgReplyID==[parameters[@"replyID"] unsignedIntValue]){
            c.input.text=@"";[c tgReplyClear];[c tg23PreviewChanged];[c tgHashtagUpdateSuggestions];[c tgSaveDraft];[c tg28QueueDraft];[c updateComposer];
        }
        if([operation isEqual:@"vote"]||[operation isEqual:@"results"]){NSArray *events=result[@"updates"]?: (result[@"update"]?@[result[@"update"]]:@[]);[c tgAMApplyPollEvents:events];}
        if([operation isEqual:@"schedule"]||[operation isEqual:@"reschedule"]||[operation isEqual:@"delete"]||[operation isEqual:@"sendNow"]){if(c.view.window&&!c.presentedViewController)[c tgAMScheduledQueue];}
        if(![operation isEqual:@"schedule"]&&![operation isEqual:@"reschedule"]&&![operation isEqual:@"delete"]&&![operation isEqual:@"vote"]&&![operation isEqual:@"results"]){c.updateDirty=YES;[c tgUpdate:nil];}
    });
}
static NSString *TGAMTrim(NSString *s){return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]?:@"";}
static NSString *TGAMLocalDate(uint32_t stamp){NSDateFormatter *fmt=[NSDateFormatter new];fmt.dateStyle=NSDateFormatterMediumStyle;fmt.timeStyle=NSDateFormatterShortStyle;fmt.timeZone=[NSTimeZone localTimeZone];return [fmt stringFromDate:[NSDate dateWithTimeIntervalSince1970:stamp]];}
- (void)tg89SendPress:(UILongPressGestureRecognizer *)gesture{if(gesture.state==UIGestureRecognizerStateBegan)[self tg89SendOptions];}
- (BOOL)tg89AccessibleSendOptions:(UIAccessibilityCustomAction *)action{(void)action;[self tg89SendOptions];return YES;}
- (void)tg89SendOptions{
    if(![self tgAdvancedValid]||self.tgEditID||self.voiceState||self.tgLeaving||self.presentedViewController||!self.view.window||!self.input.text.length)return;
    if(self.tgHeaderContextMenu.superview){[self.tgHeaderContextMenu dismiss];return;}
    __weak TGConversationController *w=self;NSString *slot=[self.tgAdvancedSlot copy],*peer=[self.dialog[@"peerKey"] copy];
    self.tgHeaderContextMenu=[TGContextMenu showInView:self.navigationController.view?:self.view anchor:self.sendButton title:@"Send options" message:nil rows:@[@{@"key":@"silent",@"title":@"Send silently"},@{@"key":@"schedule",@"title":@"Schedule message"}] selection:^(NSString *key){
        TGConversationController *c=w;if(!c||![c tgAdvancedValid]||![slot isEqual:c.tgAdvancedSlot]||![peer isEqual:c.dialog[@"peerKey"]])return;
        if([key isEqual:@"schedule"])[c tgAMScheduleComposer];else if([key isEqual:@"silent"])[c tg33SendMessageSilent:YES];
    }];
}
- (void)tgAMScheduleComposer{[self tg89ScheduleEditorForID:0 date:0];}
- (void)tg89ScheduleEditorForID:(uint32_t)mid date:(uint32_t)date{
    if(![self tgAMCanSend:@"plain"]||self.presentedViewController||!self.view.window||self.tgDetachedHistory){if(self.view.window&&!self.presentedViewController)[self showSendError:@"Wait for the chat to finish loading or check your sending permissions."];return;}
    NSString *slot=[self.tgAdvancedSlot copy],*peer=[self.dialog[@"peerKey"] copy];NSAttributedString *draft=[self.input.attributedText copy];NSArray *draftEntities=TG97Outgoing(draft);uint32_t reply=self.tgReplyID;BOOL suppress=[self.tg23Suppressed length]&&[self.tg23Suppressed isEqual:[self tg23FirstURL]];
    [self.input resignFirstResponder];TG89ScheduleEditor *ed=[[TG89ScheduleEditor alloc]initWithStyle:UITableViewStyleGrouped];ed.initial=mid?nil:draft;ed.dateOnly=mid!=0;ed.initialDate=date;__weak TGConversationController *w=self;
    ed.submit=^(NSString *text,NSArray *entities,uint32_t stamp){
        TGConversationController *c=w;if(!c||![slot isEqual:c.tgAdvancedSlot]||![peer isEqual:c.dialog[@"peerKey"]]||![c tgAMCanSend:@"plain"]){if(c.view.window)[c showSendError:@"Chat or sending permission changed."];return;}
        if(mid){[c tgAMPerform:@"reschedule" parameters:@{@"id":@(mid),@"date":@(stamp)}];return;}
        [c tgAMPerform:@"schedule" parameters:@{@"text":text,@"date":@(stamp),@"entities":entities?:@[],@"replyID":@(reply),@"noWebpage":@(suppress),@"consumeDraft":@(draft.length>0&&[draft.string isEqual:text]&&[draftEntities isEqual:entities]),@"draftText":draft.string?:@"",@"draftEntities":draftEntities?:@[]}];
    };
    UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:ed];nav.modalPresentationStyle=UIModalPresentationFormSheet;nav.preferredContentSize=CGSizeMake(460,500);TGThemeApplyChrome(nav);[self presentViewController:nav animated:TGThemeMotion() completion:nil];
}
- (void)tgAMPollComposer {
    if(![self tgAMCanSend:@"send_polls"]||self.presentedViewController||!self.view.window)return;
    [self.input resignFirstResponder];TGAMPollEditor *editor=[[TGAMPollEditor alloc]initWithStyle:UITableViewStyleGrouped];__weak TGConversationController *weak=self;NSString *slot=[self.tgAdvancedSlot copy],*peer=[self.dialog[@"peerKey"] copy];
    editor.submit=^(NSDictionary *parameters){TGConversationController *c=weak;if(!c||![c tgAMCanSend:@"send_polls"]||![slot isEqual:c.tgAdvancedSlot]||![peer isEqual:c.dialog[@"peerKey"]])return;[c tgAMPerform:@"poll" parameters:parameters];};
    UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:editor];nav.modalPresentationStyle=UIModalPresentationFormSheet;nav.preferredContentSize=CGSizeMake(460,620);TGThemeApplyChrome(nav);nav.navigationBar.translucent=NO;[self presentViewController:nav animated:TGThemeMotion() completion:nil];
}
- (void)tgAMScheduledQueue {
    if(self.tgAMBusy||![self tgAdvancedValid]||tg_auth_store_disabled()||!TGAdvancedLayerSupported()||self.presentedViewController||!self.view.window||self.tgLeaving)return;
    self.tgAMBusy=YES;NSString *peer=[self.dialog[@"peerKey"] copy],*slot=[self.tgAdvancedSlot copy];__weak TGConversationController *weak=self;
    TGAMRequest(self.dialog,slot,@"history",@{},^(NSDictionary *value,NSString *error){TGConversationController *c=weak;if(!c)return;c.tgAMBusy=NO;if(![c tgAdvancedValid]||![peer isEqual:c.dialog[@"peerKey"]]||![slot isEqual:c.tgAdvancedSlot]||c.presentedViewController||c.tgLeaving||!c.view.window)return;
        if(error||!value){[c showSendError:error?:@"Unable to load scheduled messages"];return;}
        NSMutableArray *rows=[NSMutableArray new];for(NSDictionary *m in value[@"messages"]){uint32_t mid=[m[@"id"] unsignedIntValue],date=[m[@"date"] unsignedIntValue];if(!mid||!date||![TGAdvancedPeerKey(m[@"peer_id"]) isEqual:peer]||![m[@"_"] isEqual:@"message"])continue;NSString *text=m[@"message"];if(![text isKindOfClass:[NSString class]]||!text.length)text=@"[Scheduled media]";[rows addObject:@{@"id":@(mid),@"date":@(date),@"title":text,@"detail":date==0x7ffffffe?@"When online":TGAMLocalDate(date)}];}
        [rows sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"date"] compare:b[@"date"]];}];
        BOOL any=rows.count>0;if([c tgAMCanSend:@"plain"])[rows insertObject:@{@"newSchedule":@YES,@"title":@"Schedule new message",@"detail":@"Choose a date and time"} atIndex:0];
        [c tgPresentChoices:@"Scheduled messages" rows:rows footer:any?@"Select a message to manage it.":@"No scheduled messages in this chat." choose:^(NSDictionary *row){if([row[@"newSchedule"] boolValue])[weak tgAMScheduleComposer];else [weak tgAMScheduleAction:row];}];
    });
}
- (void)tgAMScheduleAction:(NSDictionary *)row {
    NSDictionary *p=TG26Peer(self.dialog);NSNumber *mid=row[@"id"];
    if(!p||!mid.unsignedIntValue||self.tgAMBusy||![self tgAdvancedValid]||self.presentedViewController||self.tgLeaving||!self.view.window)return;
    NSString *slot=[self.tgAdvancedSlot copy],*peer=[self.dialog[@"peerKey"] copy];self.tgAMBusy=YES;__weak TGConversationController *w=self;
    TG26RPC(@"messages.getScheduledMessages",@{@"peer":p,@"id":@[mid]},slot,NO,^(NSDictionary *v,NSString *e){
        TGConversationController *c=w;if(!c)return;c.tgAMBusy=NO;
        if(![c tgAdvancedValid]||![slot isEqual:c.tgAdvancedSlot]||![peer isEqual:c.dialog[@"peerKey"]]||c.presentedViewController||c.tgLeaving||!c.view.window)return;
        if(e){[c showSendError:e];return;}
        for(NSDictionary *m in v[@"messages"])if([m[@"_"] isEqual:@"message"]&&[m[@"id"] isEqual:mid]&&[TGAdvancedPeerKey(m[@"peer_id"]) isEqual:peer]&&[m[@"date"] unsignedIntValue]){
            uint32_t date=[m[@"date"] unsignedIntValue];NSString *text=m[@"message"];[c tg88ScheduleVerified:@{@"id":mid,@"date":@(date),@"title":text.length?text:@"[Scheduled media]",@"detail":date==0x7ffffffe?@"When online":TGAMLocalDate(date)}];return;
        }[c showSendError:@"Scheduled message is no longer in the server queue."];
    });
}
- (void)tg88ScheduleVerified:(NSDictionary *)row {
    if(![self tgAdvancedValid]||self.tgAMBusy||self.presentedViewController||!self.view.window||self.tgLeaving)return;
    uint32_t mid=[row[@"id"] unsignedIntValue];if(!mid)return;UIAlertController *menu=[UIAlertController alertControllerWithTitle:@"Scheduled message" message:[NSString stringWithFormat:@"%@\n%@",row[@"detail"],row[@"title"]] preferredStyle:UIAlertControllerStyleAlert];__weak TGConversationController *weak=self;
    [menu addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
    if([self tgAMCanSend:@"plain"])[menu addAction:[UIAlertAction actionWithTitle:@"Send now" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;[weak tgAMPerform:@"sendNow" parameters:@{@"id":@(mid)}];}]];
    if([self tgAMCanSend:@"plain"])[menu addAction:[UIAlertAction actionWithTitle:@"Change scheduled time…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;dispatch_async(dispatch_get_main_queue(),^{TGConversationController *c=weak;if(c.presentedViewController)[c dismissViewControllerAnimated:NO completion:^{[weak tg89ScheduleEditorForID:mid date:[row[@"date"] unsignedIntValue]];}];else [c tg89ScheduleEditorForID:mid date:[row[@"date"] unsignedIntValue]];});}]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancel scheduled message" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a){(void)a;[weak tgAMPerform:@"delete" parameters:@{@"id":@(mid)}];}]];
    [self presentViewController:menu animated:YES completion:nil];
}
- (void)tgAMReschedule:(uint32_t)mid{[self tg89ScheduleEditorForID:mid date:0];}
- (void)tgAMPollMenu:(uint32_t)mid {
    if(![self tgAdvancedValid]||tg_auth_store_disabled()||self.tgAMBusy||self.tgLeaving||self.presentedViewController||!self.view.window||!mid)return;
    NSDictionary *poll=[self tgMessageForID:mid][@"tgPoll"];if(![poll count]||![poll[@"id"] unsignedLongLongValue])return;
    BOOL readOnly=!TG27PollCanVote(poll);
    __weak TGConversationController *weak=self;void (^submit)(NSArray *)=^(NSArray *options){TGConversationController *c=weak;if(!c||![c tgAdvancedValid]||c.tgAMBusy)return;NSDictionary *latest=[c tgMessageForID:mid][@"tgPoll"];if(![latest[@"id"] isEqual:poll[@"id"]]||!TG27PollOptionsValid(latest,options)){[c showSendError:@"Poll changed. Reopen it before voting."];return;}if([latest[@"closeDate"] doubleValue]>0&&[latest[@"closeDate"] doubleValue]<=[[NSDate date] timeIntervalSince1970]){[c showSendError:@"Poll closed"];return;}[c tgAMPerform:@"vote" parameters:@{@"id":@(mid),@"options":options,@"pollID":poll[@"id"]}];};
    if(!readOnly&&[poll[@"multiple"] boolValue]){TGAMMultiVoteController *picker=[[TGAMMultiVoteController alloc]initWithStyle:UITableViewStylePlain];picker.title=poll[@"question"];picker.items=poll[@"answers"];picker.submit=submit;UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:picker];nav.modalPresentationStyle=UIModalPresentationFormSheet;nav.preferredContentSize=CGSizeMake(400,MIN(560,MAX(280,100+48*picker.items.count)));[self presentViewController:nav animated:YES completion:nil];return;}
    NSMutableArray *rows=[NSMutableArray new];for(NSDictionary *entry in poll[@"answers"]){NSMutableDictionary *r=[entry mutableCopy];r[@"title"]=entry[@"text"];r[@"detail"]=entry[@"voters"]?[NSString stringWithFormat:@"%@ votes%@",entry[@"voters"],[entry[@"correct"] boolValue]?@" · Correct":@""]:@"";r[@"disabled"]=@(readOnly);[rows addObject:r];}
    [rows addObject:@{@"title":@"Refresh poll results",@"detail":@"Fetch from server",@"refresh":@YES}];
    [self tgPresentChoices:poll[@"question"] rows:rows footer:readOnly?@"Read-only poll: closed, restricted, or already answered.":@"Select an answer to vote." choose:^(NSDictionary *row){if([row[@"refresh"] boolValue]){[weak tgAMPerform:@"results" parameters:@{@"id":@(mid),@"pollID":poll[@"id"]}];}else if(row[@"option"])submit(@[row[@"option"]]);}];
}

- (void)tgHeaderMenu {
    if(self.tgHeaderContextMenu.superview){[self.tgHeaderContextMenu dismiss];return;}
    if(self.tgSelectedIDs||self.tgSearchActive||self.presentedViewController||self.tgNativeMenu||self.voiceState||self.tgLeaving||![self tgAdvancedValid])return;
    __weak TGConversationController *weak=self;NSMutableArray *rows=[NSMutableArray new];NSMutableDictionary *actions=[NSMutableDictionary new];
    void (^add)(NSString *,NSString *,NSString *,void (^)(void))=^(NSString *key,NSString *title,NSString *detail,void (^action)(void)){(void)detail;NSString *group=([key isEqual:@"wallpaper"]||[key isEqual:@"refresh"])?@"appearance":([key isEqual:@"schedule"]||[key isEqual:@"poll"]||[key isEqual:@"scheduled"])?@"messaging":@"peer";[rows addObject:@{@"key":key,@"title":title,@"group":group}];actions[key]=[action copy];};
    add(@"profile",@"View Profile",@"Chat information",^{[weak tgOpenPeerProfile];});
    if(!self.sending&&!self.tgEditSubmitting)add(@"manage",@"Manage Chat",@"Chat actions",^{TGConversationController *c=weak;if(c)TG25PresentAnchoredManagement(c,c.dialog,c.tgAdvancedSlot,c.tgHeaderMoreItem.customView,nil,nil);});
    if([self.dialog[@"peerKey"] hasPrefix:@"user:"]&&[self.dialog[@"peer"][@"bot"] boolValue]){
        if([self tgBotLatestReply])add(@"keyboard",self.tgBotReplyPanel?@"Hide reply keyboard":@"Reply keyboard",@"Bot controls",^{TGConversationController *c=weak;if(c.tgBotReplyPanel)[c tgBotCloseReply];else [c tgBotShowReply];});
        add(@"commands",@"Bot commands",@"Available commands",^{[weak tgBotCommandsMenu];});
    }
    if([self.dialog[@"peerKey"] hasPrefix:@"channel:"]&&[self.dialog[@"peer"][@"left"] boolValue]&&[self.dialog[@"peer"][@"username"] length])add(@"join",@"Join public chat",nil,^{TGConversationController *c=weak;if(c)TG80JoinPublic(c,c.dialog,c.tgAdvancedSlot);});
    if([self tgBroadcastReadOnly]&&self.tgMuteUntil&&!self.tgMuteBusy){BOOL muted=self.tgMuteUntil.doubleValue>[[NSDate date] timeIntervalSince1970];add(@"mute",muted?@"Unmute Notifications":@"Mute Notifications",@"",^{[weak tgChannelMuteTap];});}
    if(TGAdvancedLayerSupported()&&!TGConversationIsSaved(self.dialog)){add(@"mentions",@"Unread mentions",nil,^{TGConversationController *c=weak;if(c)TG33OpenUnread(c,c.dialog,NO,c.tgAdvancedSlot);});add(@"reactions",@"Unread reactions",nil,^{TGConversationController *c=weak;if(c)TG33OpenUnread(c,c.dialog,YES,c.tgAdvancedSlot);});}
    if([self tgAMCanSend:@"plain"]&&self.input.text.length&&!self.tgEditID&&!self.tgDetachedHistory)add(@"silent",@"Send silently",nil,^{[weak tg33SendMessageSilent:YES];});
    if(TGAdvancedLayerSupported()&&!self.tgEditID&&!self.tgDetachedHistory&&TGForwardWritable(self.dialog,[NSSet setWithObject:@"plain"]))add(@"schedule",@"Schedule message",@"Send at a later time",^{[weak tgAMScheduleComposer];});
    if([self tgAMCanSend:@"plain"]){add(@"inline",@"Inline bot…",nil,^{TGConversationController *c=weak;if(c)TG36OpenInline(c,c.dialog,c.tgAdvancedSlot,c.input.text,NO);});}
    if([self tgAMCanSend:@"send_polls"])add(@"poll",@"Create poll / quiz",@"Ask a question and collect votes",^{[weak tgAMPollComposer];});
    if([self.dialog[@"peer"][@"forum"] boolValue])add(@"forumMode",@"Forum view",nil,^{TGConversationController *c=weak;TG88OpenForumMode(c,c.dialog,c.tgAdvancedSlot);});
    if(!self.tgAMBusy&&TGAdvancedLayerSupported())add(@"scheduled",@"Scheduled messages",@"Manage the server queue",^{[weak tgAMScheduledQueue];});
    if(TGAdvancedLayerSupported()){
        add(@"chatTools",@"Chat tools",nil,^{TGConversationController *c=weak;TG91OpenDialogTools(c,c.dialog,c.tgAdvancedSlot,^{TGConversationController *v=weak;if(v){v.tgPinsDirty=YES;v.tgPinsGeneration++;v.updateDirty=YES;}});});
        add(@"searchTools",@"Advanced search",nil,^{TGConversationController *c=weak;TG91OpenSearchTools(c,c.dialog,c.tgAdvancedSlot);});
        if([self.dialog[@"peerKey"] hasPrefix:@"user:"]&&!TGConversationIsSaved(self.dialog)&&![self.dialog[@"peer"][@"bot"] boolValue])add(@"screenNotice",self.tg91ScreenshotNotice?@"Screenshot notices: On":@"Screenshot notices: Off",nil,^{TGConversationController *c=weak;c.tg91ScreenshotNotice=!c.tg91ScreenshotNotice;});
    }
    add(@"wallpaper",@"Change Wallpaper",@"Chat appearance",^{[weak tgWallpaper];});
    if(!self.loading&&!self.sending)add(@"refresh",@"Refresh",@"Reload chat history",^{TGConversationController *c=weak;if(c&&!c.loading&&!c.sending)[c refreshHistory];});
    NSString *slot=[self.tgAdvancedSlot copy],*peer=[self.dialog[@"peerKey"] copy];
    UIView *anchor=self.tgHeaderMoreItem.customView,*host=self.navigationController.view?:self.view;
    self.tgHeaderContextMenu=[TGContextMenu showInView:host anchor:anchor rows:rows selection:^(NSString *key){TGConversationController *c=weak;if(!c||!c.view.window||c.tgLeaving||c.navigationController.topViewController!=c||c.presentedViewController||c.tgNativeMenu||c.tgSelectedIDs||c.tgSearchActive||![c tgAdvancedValid]||![slot isEqual:c.tgAdvancedSlot]||![peer isEqual:c.dialog[@"peerKey"]])return;void (^action)(void)=actions[key];if(action)action();}];
}
- (void)tgUpdateTypingTitle {
    if(self.tgSelectedIDs||self.tgSearchActive||!self.dialog)return;
    NSString *typing=TGTypingText(self.dialog[@"peerKey"]);
    NSString *name=self.navigationItem.title?:self.dialog[@"name"]?:@"Telegram";
    NSString *detail=typing.length?typing:[self tgHeaderStatus];
    UIView *header=self.tgHeaderProfileView;
    if(!header){
        header=[[UIView alloc]initWithFrame:CGRectMake(0,0,200,44)];header.tag=5101;
        header.userInteractionEnabled=YES;header.isAccessibilityElement=YES;header.accessibilityTraits=UIAccessibilityTraitButton;
        [header addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(tgOpenPeerProfile)]];
        UIImageView *avatar=[[UIImageView alloc]initWithFrame:CGRectMake(0,2,40,40)];avatar.tag=5104;avatar.contentMode=UIViewContentModeScaleAspectFill;avatar.clipsToBounds=YES;
        UILabel *initial=[[UILabel alloc]initWithFrame:avatar.bounds];initial.tag=5105;initial.textAlignment=NSTextAlignmentCenter;initial.font=[UIFont boldSystemFontOfSize:16];initial.textColor=[UIColor whiteColor];[avatar addSubview:initial];[header addSubview:avatar];
        UILabel *title=[[UILabel alloc]initWithFrame:CGRectMake(50,3,150,21)];title.tag=5102;title.font=[UIFont boldSystemFontOfSize:17];title.lineBreakMode=NSLineBreakByTruncatingTail;title.autoresizingMask=UIViewAutoresizingFlexibleWidth;[header addSubview:title];
        UILabel *status=[[UILabel alloc]initWithFrame:CGRectMake(50,24,150,16)];status.tag=5103;status.font=[UIFont systemFontOfSize:12];status.lineBreakMode=NSLineBreakByTruncatingTail;status.autoresizingMask=UIViewAutoresizingFlexibleWidth;[header addSubview:status];
        self.tgHeaderProfileView=header;
        self.tgHeaderProfileItem=[[UIBarButtonItem alloc]initWithCustomView:header];
    }
    if(self.navigationItem.leftBarButtonItem!=self.tgHeaderProfileItem){
        self.navigationItem.leftItemsSupplementBackButton=YES;
        self.navigationItem.leftBarButtonItem=self.tgHeaderProfileItem;
        self.navigationItem.titleView=[[UIView alloc]initWithFrame:CGRectMake(0,0,1,1)];
    }
    [self tgHeaderLayout];
    UILabel *title=(UILabel *)[header viewWithTag:5102],*status=(UILabel *)[header viewWithTag:5103];
    UIImageView *avatar=(UIImageView *)[header viewWithTag:5104];UILabel *initial=(UILabel *)[header viewWithTag:5105];
    title.text=name;title.textColor=TGThemeColor(@"text");status.text=detail;status.textColor=TGThemeColor(typing.length||[detail isEqual:@"online"]?@"accent":@"secondary");
    header.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",name,detail];header.accessibilityHint=@"Open profile";
    avatar.backgroundColor=TGThemeColor(@"accent");avatar.layer.cornerRadius=TGThemeSquareAvatar()?8:20;
    initial.text=TGConversationIsSaved(self.dialog)?@"★":name.length?[name substringWithRange:[name rangeOfComposedCharacterSequenceAtIndex:0]]:@"?";
    NSString *key=TGConversationIsSaved(self.dialog)?nil:[TGChatAvatarService keyForRow:self.dialog];
    if(!key||![key isEqual:self.tgHeaderAvatarKey]){
        self.tgHeaderAvatarKey=key;self.tgHeaderAvatarImage=key?[TGChatAvatarService cachedAvatarForRow:self.dialog]:nil;
        if(key&&!self.tgHeaderAvatarImage){__weak TGConversationController *weak=self;
            [TGChatAvatarService fetchAvatarForRow:self.dialog completion:^(UIImage *image){TGConversationController *c=weak;if(!c||![c tgAdvancedValid]||![key isEqual:c.tgHeaderAvatarKey]||!image)return;c.tgHeaderAvatarImage=image;[c tgUpdateTypingTitle];}];}
    }
    avatar.image=self.tgHeaderAvatarImage;initial.hidden=avatar.image!=nil;
}
- (void)tgHeaderSuspend {
    if(self.navigationItem.leftBarButtonItem==self.tgHeaderProfileItem)self.navigationItem.leftBarButtonItem=nil;
    self.navigationItem.titleView=nil;
}
- (void)tgHeaderLayout {
    UIView *header=self.tgHeaderProfileView;
    if(!header||self.tgSearchActive||self.tgSelectedIDs||self.navigationItem.leftBarButtonItem!=self.tgHeaderProfileItem)return;
    CGFloat width=CGRectGetWidth(self.navigationController.navigationBar.bounds);if(width<=0)width=CGRectGetWidth(self.view.bounds);
    // Preserve the native back item and reserve space for both 44pt actions.
    CGFloat reserve=self.navigationController.viewControllers.count>1?220:120;
    CGFloat available=MAX(76,MIN(340,floor(width-reserve)));
    if(fabs(self.tgHeaderProfileItem.width-available)>.5){CGRect f=header.frame;f.size=CGSizeMake(available,44);header.frame=f;self.tgHeaderProfileItem.width=available;}
    CGFloat textWidth=MAX(0,header.bounds.size.width-50);
    CGRect titleFrame=CGRectMake(50,3,textWidth,21),statusFrame=CGRectMake(50,24,textWidth,16);
    UIView *title=[header viewWithTag:5102],*status=[header viewWithTag:5103];
    if(!CGRectEqualToRect(title.frame,titleFrame))title.frame=titleFrame;
    if(!CGRectEqualToRect(status.frame,statusFrame))status.frame=statusFrame;
}
- (void)tgVoiceReceiptChanged:(NSNotification *)note {
    (void)note;if(![self tgAdvancedValid]||!self.isViewLoaded||!self.view.window)return;
    for(NSIndexPath *p in self.table.indexPathsForVisibleRows){if(p.row>=(NSInteger)self.messages.count)continue;NSDictionary *row=[self tgDisplayRowAt:p.row];if(![row[@"document"][@"tgVoice"] boolValue]&&![row[@"document"][@"tgRoundVideo"] boolValue])continue;[(TGMessageCell *)[self.table cellForRowAtIndexPath:p] tgUpdateVoiceReceipt:!TGConversationIsSaved(self.dialog)&&TGVoiceUnread(row,self.dialog)];}
}
- (void)tgReadChanged:(NSNotification *)note {
    if(![note.object isEqual:self.dialog[@"peerKey"]])return;
    [self tgUpdateTypingTitle];[self tgUpdateLatestBadge];
    if([note.userInfo[@"visualOnly"] boolValue])return;
    for(NSIndexPath *p in self.table.indexPathsForVisibleRows){if(p.row<(NSInteger)self.messages.count){TGMessageCell *cell=(TGMessageCell *)[self.table cellForRowAtIndexPath:p];[cell tgUpdateReceipt:[self tgReceiptRow:[self tgDisplayRowAt:p.row]]];}}
}
- (void)tgReadTick {
    if(!self.tgReadVisibleNow||!self.view.window||self.presentedViewController||[[UIApplication sharedApplication] applicationState]!=UIApplicationStateActive)return;
    double now=[NSDate timeIntervalSinceReferenceDate];
    if(self.tgTypingActive&&now-self.tgTypingAt>=5){self.tgTypingActive=NO;TGTypingSend(self.dialog,NO);}
    if(self.tgSearchActive||!self.initialHistoryReady||self.tgDetachedHistory||self.tgPinJumpID||self.tgHistoryApplying||self.table.dragging||self.table.decelerating){self.tgReadCandidate=0;return;}
    uint32_t mid=0;for(NSIndexPath *p in self.table.indexPathsForVisibleRows){if(p.row>=(NSInteger)self.messages.count)continue;NSDictionary *r=self.messages[p.row];mid=MAX(mid,[r[@"id"] unsignedIntValue]);NSRange group=[self tgAlbumRangeAt:p.row];if(group.length>1)mid=MAX(mid,[self.messages[NSMaxRange(group)-1][@"id"] unsignedIntValue]);}
    if(!self.tgServerHistory&&mid<[self.dialog[@"topMessage"] unsignedIntValue])return;
    if(mid!=self.tgReadCandidate){self.tgReadCandidate=mid;self.tgReadCandidateAt=now;self.tgReadAttemptAt=0;}
    if(mid&&now-self.tgReadAttemptAt>=1.6){self.tgReadAttemptAt=now;TGReadVisible(self.dialog,mid);}
}
- (NSDictionary *)tgRoundStateForChat {
    NSDictionary *state=[TGMessageCell tgRoundState],*doc=state[@"doc"];
    if(!doc||![doc[@"tgOriginDialog"][@"peerKey"] isEqual:self.dialog[@"peerKey"]]||![doc[@"tgVoiceReceiptSlot"] isEqual:self.tgAdvancedSlot])return nil;
    return state;
}
- (void)tgAudioToggle {if([self tgRoundStateForChat])[TGMessageCell tgToggleActiveRound];else TGAudioToggle();}
- (void)tgAudioRate {if([self tgRoundStateForChat])[self tgRoundBarJump];else TGAudioRate();}
- (void)tgAudioStop {if([self tgRoundStateForChat])[TGMessageCell tgStopActiveRound];else TGAudioStop();}
- (void)tgRoundBarJump {
    if(![self tgAdvancedValid]||self.tgLeaving||self.tgHistoryApplying||self.tgPinJumpID)return;
    uint32_t mid=[[self tgRoundStateForChat][@"doc"][@"tgOriginMessage"] unsignedIntValue];if(!mid)return;
    for(NSUInteger i=0;i<self.messages.count;i++)if([self.messages[i][@"id"] unsignedIntValue]==mid){[self.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0] atScrollPosition:UITableViewScrollPositionMiddle animated:TGThemeMotion()];return;}
    self.tgReplyNavigation=YES;self.tgPinAdvance=NO;[self tgJumpToPin:mid];
}
- (void)tgRoundPlaybackChanged:(NSNotification *)note {
    (void)note;
    if(self.tgLeaving||!self.isViewLoaded||!self.view.window||![self tgAdvancedValid])return;
    if(self.tgNativeMenu.roundRefresh)self.tgNativeMenu.roundRefresh(NO);
    NSDictionary *state=[self tgRoundStateForChat];NSNumber *mid=state[@"doc"][@"tgOriginMessage"];
    NSNumber *target=[state[@"expanded"] boolValue]?mid:nil;
    BOOL geometryChanged=(target!=self.tgExpandedRoundID&&![target isEqual:self.tgExpandedRoundID]);
    BOOL barChanged=(state!=nil)!=self.tgRoundBarMode;
    if(!geometryChanged&&!barChanged){self.tgRoundRefreshPending=NO;if(state)[self tgAudioChanged:nil];return;}
    // A busy history/keyboard transition is never interrupted by table updates. The existing visible timer retries.
    if(self.tgKeyboardTransition||self.tgHistoryApplying||self.tgNativeMenu||self.tgForwardPickerActive||self.table.dragging||self.table.decelerating||self.tgRoundGeometryApplying){self.tgRoundRefreshPending=YES;return;}
    self.tgRoundRefreshPending=NO;
    [self.view layoutIfNeeded];[self.table layoutIfNeeded];
    NSDictionary *anchor=[self tgCaptureHistoryAnchor];CGFloat oldY=self.table.contentOffset.y;
    self.tgRoundGeometryApplying=YES;self.tgExpandedRoundID=[target copy];
    NSTimeInterval duration=TGThemeMotion()?(target ? .25 : .22):0;
    void (^changes)(void)=^{
        if(geometryChanged){
            // Height cache includes the expansion state; no reloadData and no new player.
            [self.table beginUpdates];
            for(NSIndexPath *p in self.table.indexPathsForVisibleRows){
                if(p.row<0||(NSUInteger)p.row>=self.messages.count)continue;
                NSDictionary *r=self.messages[p.row];if(![r[@"document"][@"tgRoundVideo"] boolValue])continue;
                TGMessageCell *cell=(TGMessageCell *)[self.table cellForRowAtIndexPath:p];
                [cell tgSetRoundGeometry:[r[@"id"] isEqual:target] active:[r[@"id"] isEqual:mid] duration:duration];
            }
            [self.table endUpdates];
        }
        [self tgAudioChanged:nil];[self.view setNeedsLayout];[self.view layoutIfNeeded];[self.table layoutIfNeeded];
        [self tgRestoreHistoryAnchor:anchor inserted:0 fallbackY:oldY];
    };
    if(duration>0)[UIView animateWithDuration:duration delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction|(target?UIViewAnimationOptionCurveEaseOut:UIViewAnimationOptionCurveEaseInOut) animations:changes completion:^(BOOL finished){(void)finished;if(!self.tgAudioBarVisible)self.tgAudioBar.hidden=YES;}];else [UIView performWithoutAnimation:changes];
    self.tgRoundGeometryApplying=NO;
}
- (void)tgMediaBarTheme {
    self.tgAudioBar.backgroundColor=TGThemeColor(@"surface");
    self.tgAudioLabel.textColor=TGThemeColor(@"text");
    self.tgAudioDetail.textColor=TGThemeColor(@"secondary");
    UIColor *accent=TGThemeColor(@"accent");
    self.tgAudioToggleButton.tintColor=accent;self.tgAudioRateButton.tintColor=accent;
    [self.tgAudioRateButton setTitleColor:accent forState:UIControlStateNormal];
    [self.tgAudioBar viewWithTag:901].tintColor=accent;
    self.tgAudioProgressTrack.backgroundColor=TGThemeColor(@"pressed");
    self.tgAudioProgressFill.backgroundColor=accent;
}
- (void)tgAudioChanged:(NSNotification *)note {
    (void)note;if([TGMessageCell tgRoundStarting]||self.tgKeyboardTransition||self.tgNativeMenu||self.tgForwardPickerActive||!self.isViewLoaded||!self.dialog)return;
    NSDictionary *audio=TGAudioState();if([audio[@"playing"] boolValue]&&[TGMessageCell tgRoundState])[TGMessageCell tgStopActiveRound];
    NSDictionary *round=[self tgRoundStateForChat],*a=round?:audio,*d=a[@"doc"];BOOL show=(a!=nil);self.tgRoundBarMode=(round!=nil);
    if(show&&!self.tgAudioBar){
        self.tgAudioBar=[UIView new];self.tgAudioBar.hidden=YES;self.tgAudioBar.clipsToBounds=YES;
        self.tgAudioLabel=[UILabel new];self.tgAudioLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightMedium];self.tgAudioLabel.lineBreakMode=NSLineBreakByTruncatingTail;
        self.tgAudioDetail=[UILabel new];self.tgAudioDetail.font=[UIFont systemFontOfSize:11];self.tgAudioDetail.lineBreakMode=NSLineBreakByTruncatingTail;
        for(UILabel *label in @[self.tgAudioLabel,self.tgAudioDetail]){[self.tgAudioBar addSubview:label];[label addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(tgRoundBarJump)]];}
        self.tgAudioToggleButton=[UIButton buttonWithType:UIButtonTypeSystem];[self.tgAudioToggleButton addTarget:self action:@selector(tgAudioToggle) forControlEvents:UIControlEventTouchUpInside];[self.tgAudioBar addSubview:self.tgAudioToggleButton];
        self.tgAudioRateButton=[UIButton buttonWithType:UIButtonTypeSystem];self.tgAudioRateButton.titleLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightMedium];[self.tgAudioRateButton addTarget:self action:@selector(tgAudioRate) forControlEvents:UIControlEventTouchUpInside];[self.tgAudioBar addSubview:self.tgAudioRateButton];
        UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];close.tag=901;[close setImage:TGMediaBarSymbol(3) forState:UIControlStateNormal];close.accessibilityLabel=@"Close player";[close addTarget:self action:@selector(tgAudioStop) forControlEvents:UIControlEventTouchUpInside];[self.tgAudioBar addSubview:close];
        self.tgAudioProgressTrack=[UIView new];self.tgAudioProgressTrack.userInteractionEnabled=NO;self.tgAudioProgressFill=[UIView new];[self.tgAudioProgressTrack addSubview:self.tgAudioProgressFill];[self.tgAudioBar addSubview:self.tgAudioProgressTrack];
        [self.view addSubview:self.tgAudioBar];[self tgMediaBarTheme];
    }
    if(self.tgAudioBar&&self.tgAudioBarVisible!=show){
        self.tgAudioBarVisible=show;
        if(self.tgRoundGeometryApplying&&TGThemeMotion()){
            if(show&&self.tgAudioBar.hidden)[UIView performWithoutAnimation:^{self.tgAudioBar.alpha=0;self.tgAudioBar.hidden=NO;}];
            self.tgAudioBar.alpha=show?1:0;
        }else{self.tgAudioBar.hidden=!show;self.tgAudioBar.alpha=1;}
        [self.view setNeedsLayout];
    }
    if(show){
        int t=MAX(0,[a[@"time"] intValue]),dur=MAX(0,[a[@"duration"] intValue]);BOOL voice=[d[@"tgVoice"] boolValue];
        NSString *title=(round||voice)?(d[@"tgSender"]?: (round?@"Video message":@"Voice message")):(d[@"tgAudioTitle"]?:d[@"name"]?:@"Audio");
        NSString *type=round?@"Video message":(voice?@"Voice message":@"Audio");
        NSString *detail=[NSString stringWithFormat:@"%@ · %d:%02d / %d:%02d",type,t/60,t%60,dur/60,dur%60];
        if(![self.tgAudioLabel.text isEqual:title])self.tgAudioLabel.text=title;
        if(![self.tgAudioDetail.text isEqual:detail])self.tgAudioDetail.text=detail;
        NSInteger iconState=[a[@"playing"] boolValue]?2:1;
        if(self.tgAudioToggleButton.tag!=iconState){self.tgAudioToggleButton.tag=iconState;[self.tgAudioToggleButton setImage:TGMediaBarSymbol(iconState==2?1:0) forState:UIControlStateNormal];self.tgAudioToggleButton.accessibilityLabel=iconState==2?@"Pause":@"Play";}
        NSInteger actionMode=round?2:1;
        if(self.tgAudioRateButton.tag!=actionMode){self.tgAudioRateButton.tag=actionMode;[self.tgAudioRateButton setImage:round?TGMediaBarSymbol(2):nil forState:UIControlStateNormal];[self.tgAudioRateButton setTitle:nil forState:UIControlStateNormal];self.tgAudioRateButton.accessibilityLabel=round?@"Locate message":@"Playback speed";}
        if(!round){NSString *rate=[NSString stringWithFormat:@"%g×",[a[@"rate"] doubleValue]];if(![[self.tgAudioRateButton titleForState:UIControlStateNormal] isEqual:rate])[self.tgAudioRateButton setTitle:rate forState:UIControlStateNormal];}
        self.tgAudioLabel.userInteractionEnabled=(round!=nil);self.tgAudioDetail.userInteractionEnabled=(round!=nil);
        self.tgAudioProgressFraction=dur>0?MAX(0,MIN(1,[a[@"time"] doubleValue]/[a[@"duration"] doubleValue])):0;
        self.tgAudioProgressFill.frame=CGRectMake(0,0,CGRectGetWidth(self.tgAudioProgressTrack.bounds)*self.tgAudioProgressFraction,2);
    }
    if(self.view.window&&!round)for(TGMessageCell *cell in self.table.visibleCells){[cell tgAudioPlaybackChanged];}
}
- (void)tgRoundPlaybackRefresh {
    // Only attaches an already-running user-started session. Never starts a video.
    if(self.tgLeaving||![self tgAdvancedValid])return;
    if(self.tgRoundRefreshPending||self.tgExpandedRoundID||self.tgRoundBarMode)[self tgRoundPlaybackChanged:nil];
}
- (void)tgVisiblePhotos:(NSTimer *)timer {
    [self tg112SavedScrollState];
    [self tgReadTick];
    (void)timer;if(self.tgKeyboardTransition||!self.view.window||self.presentedViewController||self.table.dragging||self.table.decelerating||[[UIApplication sharedApplication] applicationState]!=UIApplicationStateActive)return;
    if(self.tgNativeMenu&&(!self.tgNativeMenu.roundPreview||self.tgNativeMenu.closing))return;
    if(self.roundPendingPlayback&&!self.voiceState&&!self.tgLeaving&&(!self.tgNativeMenu||[self.roundPendingPlayback[@"tgOriginMessage"] unsignedIntValue]==self.tgMenuSourceID)){NSDictionary *doc=self.roundPendingPlayback;NSString *state=TGDocumentStatus(doc)[@"state"];NSString *path=TGDocumentReadyPath(doc);if(path||[state isEqual:@"failed"]||[state isEqual:@"paused"]){self.roundPendingPlayback=nil;if(path&&[self tgAdvancedValid])for(NSIndexPath *index in self.table.indexPathsForVisibleRows){if(index.row>=self.messages.count||![self.messages[index.row][@"id"] isEqual:doc[@"tgOriginMessage"]])continue;TGMessageCell *cell=(TGMessageCell *)[self.table cellForRowAtIndexPath:index];[cell tgPlayRoundPath:path document:doc];break;}}}
    if(self.tgNativeMenu){if(self.tgNativeMenu.roundRefresh)self.tgNativeMenu.roundRefresh(YES);return;}
    for(TGMessageCell *cell in self.table.visibleCells)if([cell isKindOfClass:[TGMessageCell class]]){[cell tgLoadPhoto];[cell tgUpdateDocument];}
    [self tgRoundPlaybackRefresh];
}
- (void)didReceiveMemoryWarning {
    [super didReceiveMemoryWarning];TGPhotoClearMemory();[self.roundSentThumbs removeAllObjects];
}

- (void)tgSaveHistory {
    if(![self tgAdvancedValid]||self.tg24Removed||self.tgDetachedHistory||!self.dialog[@"peerKey"]||!self.initialHistoryReady)return;
    NSMutableArray *rows=[NSMutableArray arrayWithCapacity:80];for(NSDictionary *r in [self.messages reverseObjectEnumerator]){if([r[@"id"] unsignedIntValue])[rows addObject:r];if(rows.count==80)break;}NSArray *latest=[[rows reverseObjectEnumerator] allObjects];TGCacheWrite([([self.dialog[@"peerKey"] hasPrefix:@"channel:"]&&![self.dialog[@"peer"][@"megagroup"] boolValue]?@"history:v5198-comments:":@"history:v5198:") stringByAppendingString:self.dialog[@"peerKey"]],latest);
}
// The existing conversation table stays on screen. A lightweight row overlay
// intercepts media taps only during selection; scrolling remains native.
- (void)tgStyleSelectionCell:(TGMessageCell *)cell row:(NSDictionary *)row {
    const NSInteger overlayTag=45101, markTag=45102;
    UIButton *overlay=(UIButton *)[cell viewWithTag:overlayTag];
    NSNumber *mid=row[@"id"];
    if(!self.tgSelectedIDs||!mid.unsignedIntValue||TGIsServiceRow(row)){[overlay removeFromSuperview];return;}
    if(!overlay){
        overlay=[UIButton buttonWithType:UIButtonTypeCustom];overlay.tag=overlayTag;
        overlay.frame=cell.bounds;overlay.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
        [overlay addTarget:self action:@selector(tgToggleSelection:) forControlEvents:UIControlEventTouchUpInside];
        UILabel *mark=[UILabel new];mark.tag=markTag;mark.textAlignment=NSTextAlignmentCenter;
        mark.font=[UIFont boldSystemFontOfSize:15];mark.layer.cornerRadius=12;mark.layer.borderWidth=1.5;mark.clipsToBounds=NO;mark.userInteractionEnabled=NO;
        [overlay addSubview:mark];[cell addSubview:overlay];
    }
    BOOL selected=[self.tgSelectedIDs containsObject:mid];
    BOOL outgoing=[row[@"outgoing"] boolValue]||TGConversationIsSaved(self.dialog);
    UILabel *mark=(UILabel *)[overlay viewWithTag:markTag];
    // Use the free side opposite the bubble so its layout and height remain unchanged.
    mark.frame=CGRectMake(outgoing?8:MAX(0,CGRectGetWidth(cell.bounds)-32),MAX(0,(CGRectGetHeight(cell.bounds)-24)/2),24,24);
    mark.autoresizingMask=UIViewAutoresizingFlexibleTopMargin|UIViewAutoresizingFlexibleBottomMargin|(outgoing?UIViewAutoresizingFlexibleRightMargin:UIViewAutoresizingFlexibleLeftMargin);
    UIColor *accent=TGThemeColor(@"accent");mark.layer.borderColor=accent.CGColor;
    mark.layer.backgroundColor=(selected?accent:TGThemeColor(@"surface")).CGColor;mark.textColor=[UIColor whiteColor];mark.text=selected?@"✓":@"";
    overlay.backgroundColor=[UIColor clearColor];
    overlay.accessibilityLabel=selected?@"Deselect message":@"Select message";
    [cell bringSubviewToFront:overlay];
}
- (void)tgUpdateSelection {
    if(!self.tgSelectedIDs)return;
    self.tgSelectionCount.text=[NSString stringWithFormat:@"%lu selected",(unsigned long)self.tgSelectedIDs.count];
    BOOL ready=self.tgSelectedIDs.count>0&&!self.sending&&!self.loading;
    self.tgSelectionForward.enabled=ready;self.tgSelectionDelete.enabled=ready;
    NSUInteger revision=TGThemeRevision();if(self.tgSelectionBar.tag!=(NSInteger)revision){self.tgSelectionBar.tag=(NSInteger)revision;self.tgSelectionBar.backgroundColor=TGThemeColor(@"surface");self.tgSelectionCount.textColor=TGThemeColor(@"text");for(UIButton *b in @[self.tgSelectionForward,self.tgSelectionDelete]){[b setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];[b setTitleColor:TGThemeColor(@"disabled") forState:UIControlStateDisabled];}}
}
- (void)tgToggleSelection:(UIButton *)sender {
    if(!self.tgSelectedIDs)return;
    CGPoint point=[sender convertPoint:CGPointMake(CGRectGetMidX(sender.bounds),CGRectGetMidY(sender.bounds)) toView:self.table];
    NSIndexPath *p=[self.table indexPathForRowAtPoint:point];if(!p||p.row>=(NSInteger)self.messages.count)return;
    NSDictionary *row=self.messages[p.row];NSNumber *mid=row[@"id"];if(!mid.unsignedIntValue||TGIsServiceRow(row))return;
    if([self.tgSelectedIDs containsObject:mid])[self.tgSelectedIDs removeObject:mid];else if(self.tgSelectedIDs.count<100)[self.tgSelectedIDs addObject:mid];
    [self tgStyleSelectionCell:(TGMessageCell *)[self.table cellForRowAtIndexPath:p] row:row];[self tgUpdateSelection];
}
- (void)tgSelectBatch:(uint32_t)mid {
    if(!mid||self.tgSelectedIDs||!self.view.window||self.tgEditID||self.voiceState)return;
    NSUInteger selectedIndex=0;for(NSUInteger i=0;i<self.messages.count;i++)if([self.messages[i][@"id"] unsignedIntValue]==mid){selectedIndex=i;break;}
    [self tgClearReplyFlash];[self tgCloseStickers];BOOL wasAlbum=[self tgAlbumRangeAt:selectedIndex].length>1;self.tgSelectedIDs=[NSMutableSet setWithObject:@(mid)];
    [self tgHeaderSuspend];
    self.tgSavedRightItems=self.navigationItem.rightBarButtonItems;
    self.navigationItem.rightBarButtonItems=@[[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(tgEndSelection)]];
    [self.input resignFirstResponder];self.composer.hidden=YES;
    self.tgSelectionBar=[UIView new];self.tgSelectionBar.tag=-1;
    self.tgSelectionForward=[UIButton buttonWithType:UIButtonTypeSystem];[self.tgSelectionForward setTitle:@"Forward" forState:UIControlStateNormal];[self.tgSelectionForward addTarget:self action:@selector(tgSelectionForwardTap) forControlEvents:UIControlEventTouchUpInside];
    self.tgSelectionDelete=[UIButton buttonWithType:UIButtonTypeSystem];[self.tgSelectionDelete setTitle:@"Delete" forState:UIControlStateNormal];[self.tgSelectionDelete addTarget:self action:@selector(tgSelectionDeleteTap) forControlEvents:UIControlEventTouchUpInside];
    self.tgSelectionCount=[UILabel new];self.tgSelectionCount.font=[UIFont systemFontOfSize:14];self.tgSelectionCount.textAlignment=NSTextAlignmentCenter;
    [self.tgSelectionBar addSubview:self.tgSelectionForward];[self.tgSelectionBar addSubview:self.tgSelectionDelete];[self.tgSelectionBar addSubview:self.tgSelectionCount];[self.view addSubview:self.tgSelectionBar];
    if(wasAlbum||[self.messages indexOfObjectPassingTest:^BOOL(NSDictionary *r,NSUInteger i,BOOL *stop){(void)i;(void)stop;return [r[@"groupedID"] unsignedLongLongValue]!=0;}]!=NSNotFound)[self tgReloadAlbumPresentationAt:selectedIndex];
    for(NSIndexPath *p in self.table.indexPathsForVisibleRows)if(p.row<(NSInteger)self.messages.count)[self tgStyleSelectionCell:(TGMessageCell *)[self.table cellForRowAtIndexPath:p] row:self.messages[p.row]];
    [self tgUpdateSelection];[self tgUpdateLatestButton];[self.view setNeedsLayout];
}
- (void)tgEndSelection {
    if(!self.tgSelectedIDs)return;
    NSIndexPath *firstVisible=self.table.indexPathsForVisibleRows.firstObject;NSUInteger anchor=(NSUInteger)firstVisible.row;self.tgSelectedIDs=nil;
    if([self.messages indexOfObjectPassingTest:^BOOL(NSDictionary *r,NSUInteger i,BOOL *stop){(void)i;(void)stop;return [r[@"groupedID"] unsignedLongLongValue]!=0;}]!=NSNotFound)[self tgReloadAlbumPresentationAt:anchor];
    for(TGMessageCell *cell in self.table.visibleCells)[[cell viewWithTag:45101] removeFromSuperview];
    [self.tgSelectionBar removeFromSuperview];self.tgSelectionBar=nil;self.tgSelectionForward=nil;self.tgSelectionDelete=nil;self.tgSelectionCount=nil;
    self.navigationItem.rightBarButtonItems=self.tgSavedRightItems;self.tgSavedRightItems=nil;
    self.composer.hidden=NO;[self updateComposer];[self tgUpdateTypingTitle];[self tgUpdateLatestButton];[self.view setNeedsLayout];
}
- (NSArray *)tgCurrentSelection {
    NSMutableSet *valid=[NSMutableSet set];for(NSDictionary *row in self.messages)if([self.tgSelectedIDs containsObject:row[@"id"]?:@0])[valid addObject:row[@"id"]];
    return [[valid allObjects] sortedArrayUsingSelector:@selector(compare:)];
}
- (void)tgSelectionForwardTap {
    if(self.sending||self.loading||self.updateBusy||self.presentedViewController)return;
    NSArray *ids=[self tgCurrentSelection];if(!ids.count)return;[self tgForwardIDs:ids];
}
- (void)tgSelectionDeleteTap {
    if(self.sending||self.loading||self.presentedViewController)return;
    NSArray *ids=[self tgCurrentSelection];if(!ids.count)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Delete %lu messages?",(unsigned long)ids.count] message:nil preferredStyle:UIAlertControllerStyleAlert];
    __weak TGConversationController *weakSelf=self;
    if(![self.dialog[@"peerKey"] hasPrefix:@"channel:"])[a addAction:[UIAlertAction actionWithTitle:@"Delete for me" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){(void)x;[weakSelf tgConfirmBatch:ids revoke:NO];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Delete for everyone" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){(void)x;[weakSelf tgConfirmBatch:ids revoke:YES];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)tgConfirmBatch:(NSArray *)ids revoke:(BOOL)revoke {
    if(self.sending||self.loading||![self tgAdvancedValid]){[self showSendError:@"Another message operation is in progress. Please retry."];return;}
    self.sending=YES;[self updateComposer];__weak TGConversationController *weakSelf=self;
    TGLifecycleDeleteBatch(self.dialog,ids,revoke,^(NSString *error){
        TGConversationController *owner=weakSelf;if(!owner)return;owner.sending=NO;
        if(![owner tgAdvancedValid])return;
        if(error){[owner updateComposer];if(owner.view.window)[owner showSendError:error];return;}
        NSSet *deleted=[NSSet setWithArray:ids];NSIndexSet *indexes=[owner.messages indexesOfObjectsPassingTest:^BOOL(NSDictionary *r,NSUInteger i,BOOL *stop){(void)i;(void)stop;return [deleted containsObject:r[@"id"]];}];
        [owner.messages removeObjectsAtIndexes:indexes];[owner.seenMessages minusSet:deleted];[owner.heightCache removeAllObjects];[owner tgSaveHistory];[owner tgEndSelection];[owner.table reloadData];[owner updateComposer];owner.updateDirty=YES;
    });
}
- (void)tgForwardRow:(NSDictionary *)row { [self tgForwardIDs:@[row[@"id"]]]; }
- (void)tgForwardIDs:(NSArray *)ids {
    if(!ids.count||self.presentedViewController||self.sending||!self.view.window)return;
    if([self.dialog[@"peerKey"] isEqual:@"user:777000"]){NSSet *selected=[NSSet setWithArray:ids];NSMutableArray *rows=[NSMutableArray new];for(NSDictionary *r in self.messages)if([selected containsObject:r[@"id"]])[rows addObject:r];[self tg103InvalidateVisibleCodes:rows];}
    NSDictionary *source=[self.dialog copy];NSArray *messageIDs=[ids copy];NSString *slot=TGForwardSlot();
    __weak TGConversationController *weakSelf=self;
    TGForwardDestinationController *picker=[[TGForwardDestinationController alloc]initWithStyle:UITableViewStylePlain];
    NSMutableSet *kinds=[NSMutableSet new];NSSet *wanted=[NSSet setWithArray:ids];
    for(NSDictionary *row in self.messages){if(![wanted containsObject:row[@"id"]])continue;
        NSDictionary *doc=row[@"document"];if([row[@"photo"] count])[kinds addObject:@"send_photos"];
        else if(doc.count){NSString *mime=doc[@"tgAudioMime"]?:@"";
            if([doc[@"tgVoice"] boolValue])[kinds addObject:@"send_voices"];
            else if([doc[@"video"] boolValue]||[mime hasPrefix:@"video/"])[kinds addObject:@"send_videos"];
            else if([doc[@"tgAudio"] boolValue]||[mime hasPrefix:@"audio/"])[kinds addObject:@"send_audios"];
            else [kinds addObject:@"send_docs"];
        }else [kinds addObject:@"plain"];
    }
    picker.contentKinds=[kinds copy];
    picker.onClose=^{TGConversationController *owner=weakSelf;if(!owner)return;owner.tgForwardPickerActive=NO;[owner tgAudioChanged:nil];};
    picker.choice=^(NSArray *targets){TGConversationController *owner=weakSelf;if(!owner||!owner.view.window||owner.sending||![slot isEqualToString:TGForwardSlot()]||![source[@"peerKey"] isEqual:owner.dialog[@"peerKey"]])return;if(owner.tgSelectedIDs)[owner tgEndSelection];owner.sending=YES;[owner updateComposer];[owner tgForwardTargets:targets index:0 source:source ids:messageIDs slot:slot successes:0 failures:[NSMutableArray new]];};
    UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:picker];nav.modalPresentationStyle=UIModalPresentationFormSheet;nav.preferredContentSize=CGSizeMake(440,560);picker.preferredContentSize=CGSizeMake(440,560);nav.view.opaque=YES;nav.view.backgroundColor=TGThemeColor(@"surface");TGThemeApplyChrome(nav);nav.navigationBar.translucent=NO;[self.input resignFirstResponder];self.tgForwardPickerActive=YES;[self presentViewController:nav animated:TGThemeMotion() completion:nil];
}
- (void)tgForwardTargets:(NSArray *)targets index:(NSUInteger)index source:(NSDictionary *)source ids:(NSArray *)ids slot:(NSString *)slot successes:(NSUInteger)successes failures:(NSMutableArray *)failures {
    if(![slot isEqualToString:TGForwardSlot()])return;
    if(index>=targets.count){self.sending=NO;[self updateComposer];if(successes)self.updateDirty=YES;if(self.view.window){NSString *summary=[NSString stringWithFormat:@"Forwarded to %lu of %lu chats",(unsigned long)successes,(unsigned long)targets.count];if(failures.count)summary=[summary stringByAppendingFormat:@"\n%@",[failures componentsJoinedByString:@"\n"]];[self showSendError:summary];}return;}
    NSDictionary *target=targets[index];__weak TGConversationController *weakSelf=self;
    TGForwardBatch(source,target,ids,^(NSString *failure){TGConversationController *v=weakSelf;if(!v||![slot isEqualToString:TGForwardSlot()])return;if(failure)[failures addObject:[NSString stringWithFormat:@"%@: %@",target[@"name"]?:@"Chat",failure]];[v tgForwardTargets:targets index:index+1 source:source ids:ids slot:slot successes:successes+(failure?0:1) failures:failures];});
}

#pragma mark - Advanced messaging: reactions, pins and latest navigation

- (BOOL)tgAdvancedValid {return !self.tg24Removed&&self.tgAdvancedSlot.length&&tg_auth_store_matches(self.tgAdvancedSlot.UTF8String);}
- (void)tgSetupAdvanced {
    self.tgAdvancedSlot=[NSString stringWithUTF8String:tg_auth_store_slot()];self.tgDeferredReactions=[NSMutableDictionary new];
    self.tgPins=@[];self.tgPinsDirty=YES;
    self.tgLatestButton=[UIButton buttonWithType:UIButtonTypeCustom];self.tgLatestButton.hidden=YES;self.tgLatestButton.layer.cornerRadius=22;self.tgLatestButton.layer.borderWidth=1;self.tgLatestButton.accessibilityLabel=@"Go to latest messages";
    [self.tgLatestButton addTarget:self action:@selector(tgLatestTap) forControlEvents:UIControlEventTouchUpInside];
    self.tgLatestArrow=[CAShapeLayer layer];UIBezierPath *arrow=[UIBezierPath bezierPath];[arrow moveToPoint:CGPointMake(13,18)];[arrow addLineToPoint:CGPointMake(22,27)];[arrow addLineToPoint:CGPointMake(31,18)];self.tgLatestArrow.path=arrow.CGPath;self.tgLatestArrow.fillColor=[UIColor clearColor].CGColor;self.tgLatestArrow.lineWidth=2.6;self.tgLatestArrow.lineCap=kCALineCapRound;self.tgLatestArrow.lineJoin=kCALineJoinRound;[self.tgLatestButton.layer addSublayer:self.tgLatestArrow];
    self.tgLatestBadge=[[UILabel alloc]initWithFrame:CGRectMake(10,-8,30,18)];self.tgLatestBadge.font=[UIFont boldSystemFontOfSize:10];self.tgLatestBadge.textAlignment=NSTextAlignmentCenter;self.tgLatestBadge.layer.cornerRadius=9;self.tgLatestBadge.clipsToBounds=YES;self.tgLatestBadge.hidden=YES;self.tgLatestBadge.userInteractionEnabled=NO;[self.tgLatestButton addSubview:self.tgLatestBadge];[self.view addSubview:self.tgLatestButton];
    self.tgPinnedBar=[UIView new];self.tgPinnedBar.hidden=YES;self.tgPinnedBar.opaque=YES;
    self.tgPinnedPreview=[UIButton buttonWithType:UIButtonTypeCustom];self.tgPinnedPreview.accessibilityLabel=@"Go to pinned message";[self.tgPinnedPreview addTarget:self action:@selector(tgPinnedTap) forControlEvents:UIControlEventTouchUpInside];
    self.tgPinnedTitle=[UILabel new];self.tgPinnedTitle.font=[UIFont boldSystemFontOfSize:12];self.tgPinnedTitle.userInteractionEnabled=NO;
    self.tgPinnedText=[UILabel new];self.tgPinnedText.font=[UIFont systemFontOfSize:13];self.tgPinnedText.lineBreakMode=NSLineBreakByTruncatingTail;self.tgPinnedText.userInteractionEnabled=NO;
    UIView *pinAccent=[UIView new];pinAccent.tag=51901;pinAccent.userInteractionEnabled=NO;pinAccent.layer.cornerRadius=1.5;[self.tgPinnedPreview addSubview:pinAccent];
    [self.tgPinnedPreview addSubview:self.tgPinnedTitle];[self.tgPinnedPreview addSubview:self.tgPinnedText];[self.tgPinnedBar addSubview:self.tgPinnedPreview];
    [self.view addSubview:self.tgPinnedBar];
    [self tgApplyAdvancedAppearance];
    if(TGAdvancedLayerSupported()){
        __weak TGConversationController *weakSelf=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.5*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGConversationController *owner=weakSelf;if(!owner||owner.tgLeaving||!owner.view.window||![owner tgAdvancedValid])return;TGCacheRead([@"pins:v5191:" stringByAppendingString:owner.dialog[@"peerKey"]?:@""],^(NSArray *rows){TGConversationController *c=weakSelf;if(![c tgAdvancedValid]||c.tgLeaving||c.tgPinsFromServer||!rows.count)return;NSMutableArray *valid=[NSMutableArray array];for(NSDictionary *r in rows)if([r isKindOfClass:[NSDictionary class]]&&[r[@"id"] unsignedIntValue])[valid addObject:r];c.tgPins=valid;c.tgPinsMore=YES;[c tgUpdatePinnedBar];});});
    }
}
- (void)tgApplyAdvancedAppearance {
    self.tgLatestButton.backgroundColor=TGThemeColor(@"surface");self.tgLatestButton.layer.borderColor=TGThemeColor(@"pressed").CGColor;self.tgLatestArrow.strokeColor=TGThemeColor(@"accent").CGColor;
    self.tgLatestBadge.backgroundColor=TGThemeColor(@"accent");self.tgLatestBadge.textColor=TGThemeColor(@"surface");
    self.tgPinnedBar.backgroundColor=TGThemeColor(@"surface");[self.tgPinnedPreview viewWithTag:51901].backgroundColor=TGThemeColor(@"accent");self.tgPinnedTitle.textColor=TGThemeColor(@"accent");self.tgPinnedText.textColor=TGThemeColor(@"text");
}
- (NSUInteger)tgLastVisibleRow {
    UITableView *t=self.table;if(!t||!self.messages.count||CGRectGetHeight(t.bounds)<=0)return NSNotFound;
    CGFloat y=CGRectGetMaxY(t.bounds)-t.contentInset.bottom-1;
    NSIndexPath *p=[t indexPathForRowAtPoint:CGPointMake(CGRectGetMidX(t.bounds),y)];
    if(p)return NSMaxRange([self tgAlbumRangeAt:p.row])-1;
    /* Near header/footer only: no array allocation during ordinary scrolling. */
    NSUInteger last=NSNotFound;for(NSIndexPath *visible in t.indexPathsForVisibleRows)if(last==NSNotFound||visible.row>(NSInteger)last)last=(NSUInteger)visible.row;return last==NSNotFound?last:NSMaxRange([self tgAlbumRangeAt:last])-1;
}
- (BOOL)tgHasThreeBelow {NSUInteger last=[self tgLastVisibleRow];return last!=NSNotFound&&TGAShowLatest(self.messages.count,last);}
- (void)tgUpdateLatestButton {if(self.tg110InitialPresentation||!self.tgLatestButton)return;BOOL hide=self.tgSearchActive||self.tgSelectedIDs!=nil||self.tgForwardPickerActive||(!self.tgDetachedHistory&&![self tgHasThreeBelow]);if(self.tgLatestButton.hidden!=hide)self.tgLatestButton.hidden=hide;}
- (void)tgUpdateLatestBadge {if(!self.tgLatestBadge||!self.dialog)return;NSUInteger unread=[TGReadDecorate(self.dialog)[@"unread"] unsignedIntegerValue];NSString *text=unread>999?@"999+":(unread?[NSString stringWithFormat:@"%lu",(unsigned long)unread]:nil);if(![self.tgLatestBadge.text isEqual:text])self.tgLatestBadge.text=text;self.tgLatestBadge.hidden=!unread;}
- (void)tgLatestTap {if(self.tgSelectedIDs||self.loading||self.updateBusy||self.tgHistoryApplying||(!self.messages.count&&!self.tgDetachedHistory))return;if(self.tgDetachedHistory){[self tgReturnToLatest];return;}[self tgClearReplyFlash];self.tgReplyNavigation=NO;self.tgPinAdvance=NO;self.tgOlderIntent=NO;NSUInteger last=[self tgLastVisibleRow];BOOL nearby=last!=NSNotFound&&last<self.messages.count&&self.messages.count-last<=25;self.tgPinJumpID=0;[self scrollToLatest:TGThemeMotion()&&nearby];}
- (void)tgAutoOlder {
    if(self.tgSearchActive||self.tgSelectedIDs||self.tgKeyboardTransition||self.tgNativeMenu||!self.tgOlderIntent||!self.initialHistoryReady||!self.hasMore||self.loading||self.sending||self.updateBusy||self.tgHistoryApplying||self.tgHistoryFailed||self.tgPinJumpID||self.tgForwardPickerActive||self.presentedViewController||!self.view.window||![self tgAdvancedValid])return;
    UITableView *t=self.table; if(!t||!self.messages.count||[t numberOfRowsInSection:0]!=(NSInteger)self.messages.count)return;
    if(t.contentOffset.y>CGRectGetMaxY([t rectForRowAtIndexPath:[NSIndexPath indexPathForRow:MIN((NSUInteger)7,self.messages.count-1) inSection:0]])){self.tgOlderIntent=NO;return;}
    self.tgOlderIntent=NO;[self loadHistory];
}
- (void)tableView:(UITableView *)tableView didEndDisplayingCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {(void)tableView;(void)indexPath;if([cell isKindOfClass:[TGMessageCell class]])[(TGMessageCell *)cell tgDetachRound];}
- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    if(scrollView!=self.table)return;
    CGFloat y=scrollView.contentOffset.y;CGFloat delta=y-self.tgLastScrollY;self.tgLastScrollY=y;
    if(self.tgKeyboardTransition)return;
    [self tgUpdateLatestButton];
    if(self.tgNativeMenu||self.tgHistoryApplying||self.tgPinJumpID||(!scrollView.dragging&&!scrollView.decelerating))return;
    if(delta<-.1){self.tgOlderIntent=YES;[self tgAutoOlder];}
    else if(delta>.1){self.tgOlderIntent=NO;[self tgAutoNewer];}
}
// No message text, peer ID, or account data in scroll diagnostics.
- (void)tg112SavedScrollState {
    if(!TGPerfEnabled()||!TGConversationIsSaved(self.dialog)||!self.table||!self.view.window)return;
    UITableView *t=self.table;
    NSUInteger flags=(t.scrollEnabled?1:0)|(t.panGestureRecognizer.enabled?2:0)|(t.userInteractionEnabled?4:0)|(self.tgNativeMenu?8:0)|(self.tgKeyboardTransition?16:0)|(self.tgHistoryApplying?32:0)|(self.tg112MenuOwnsScroll?64:0)|(self.initialHistoryReady?128:0)|(self.hasMore?256:0);
    if(self.tg112HasScrollSample&&self.tg112LastScrollFlags==flags)return;
    self.tg112HasScrollSample=YES;self.tg112LastScrollFlags=flags;
    TGPerfMetric(@"saved_scroll_flags",flags);TGPerfMetric(@"saved_scroll_rows",self.messages.count);
    TGPerfMetric(@"saved_scroll_content_height",t.contentSize.height);TGPerfMetric(@"saved_scroll_viewport_height",t.bounds.size.height);
    TGPerfMetric(@"saved_scroll_offset_y",t.contentOffset.y);
}
- (void)tg112SavedPan:(UIPanGestureRecognizer *)pan {
    if(!TGPerfEnabled())return;
    if(pan.state==UIGestureRecognizerStateBegan||pan.state==UIGestureRecognizerStateEnded||pan.state==UIGestureRecognizerStateCancelled||pan.state==UIGestureRecognizerStateFailed){
        TGPerfMetric(@"chat_scroll_pan_state",pan.state);
        TGPerfMetric(@"chat_scroll_pan_dy",[pan translationInView:self.table].y);
        TGPerfMetric(@"chat_scroll_offset_y",self.table.contentOffset.y);
        if(pan.state==UIGestureRecognizerStateBegan){
            TGPerfMetric(@"chat_scroll_content_height",self.table.contentSize.height);
            TGPerfMetric(@"chat_scroll_viewport_height",self.table.bounds.size.height);
            TGPerfMetric(@"chat_scroll_enabled",self.table.scrollEnabled?1:0);
        }
        if(!TGConversationIsSaved(self.dialog))return;
        TGPerfMetric(@"saved_scroll_pan_state",pan.state);TGPerfMetric(@"saved_scroll_pan_dy",[pan translationInView:self.table].y);
        TGPerfMetric(@"saved_scroll_offset_y",self.table.contentOffset.y);
        if(pan.state==UIGestureRecognizerStateBegan){TGPerfMetric(@"saved_scroll_content_height",self.table.contentSize.height);TGPerfMetric(@"saved_scroll_viewport_height",self.table.bounds.size.height);}
        [self tg112SavedScrollState];
    }
}
- (void)scrollViewWillBeginDragging:(UIScrollView *)s {if(s==self.table){self.tgNewerFailed=NO;self.tgLastScrollY=s.contentOffset.y;if(TGConversationIsSaved(self.dialog))TGPerfMetric(@"saved_scroll_drag_begin",s.contentOffset.y);if(self.tgNativeMenu&&!self.tgNativeMenu.panel&&!self.tgNativeMenu.closing){self.tgMenuRestoreKeyboard=NO;[self.tgNativeMenu finish:nil animated:NO];}}}
- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d {if(s==self.table&&!d){[self tgReadTick];[self tgFlushDeferredReactions];[self tgAutoOlder];[self tgRoundPlaybackRefresh];}}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)s {if(s==self.table){[self tgReadTick];[self tgFlushDeferredReactions];[self tgAutoOlder];[self tgRoundPlaybackRefresh];}}
- (void)scrollViewDidEndScrollingAnimation:(UIScrollView *)s {if(s==self.table){[self tgReadTick];[self tgUpdateLatestButton];[self tgFlushDeferredReactions];}}

- (void)tgAfterMessageMenu:(void (^)(void))action {
    /* UIAlertController dismissal is a UIKit transition; don't present another modal on top of it. */
    UIViewController *presented=self.presentedViewController;id<UIViewControllerTransitionCoordinator> coordinator=presented.transitionCoordinator;
    if(coordinator&&[coordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> ctx){if(![ctx isCancelled]&&action)action();}])return;
    __weak TGConversationController *weakSelf=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TGConversationController *c=weakSelf;if(c.view.window&&!c.presentedViewController&&action)action();});
}
- (TGAdvancedChoiceController *)tgPresentChoices:(NSString *)title rows:(NSArray *)rows footer:(NSString *)footer choose:(void (^)(NSDictionary *))choose {
    if(self.presentedViewController||!self.view.window||self.tgSelectedIDs||![self tgAdvancedValid])return nil;
    TGAdvancedChoiceController *picker=[[TGAdvancedChoiceController alloc]initWithStyle:UITableViewStylePlain];picker.title=title;picker.choices=rows;picker.footerText=footer;picker.choose=choose;
    UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:picker];nav.modalPresentationStyle=UIModalPresentationFormSheet;nav.preferredContentSize=CGSizeMake(400,MIN(560,MAX(280,100+48*rows.count)));TGThemeApplyChrome(nav);nav.navigationBar.translucent=NO;[self presentViewController:nav animated:TGThemeMotion() completion:nil];return picker;
}
- (void)tgSearchTheme {
    if(!self.tgSearchActive)return;
    TGThemeSearch(self.tgSearchBar);
    self.tgSearchControls.backgroundColor=TGThemeColor(@"surface");
    self.tgSearchCount.textColor=TGThemeColor(@"secondary");
    for(UIButton *b in @[self.tgSearchOlder,self.tgSearchNewer,self.tgSearchRetry]){
        b.tintColor=TGThemeColor(@"accent");
        [b setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];
        [b setTitleColor:TGThemeColor(@"disabled") forState:UIControlStateDisabled];
    }
}
- (void)tgHashtagLoadRecent {
    NSString *slot=self.tgAdvancedSlot;if(!slot.length||![self tgAdvancedValid])return;
    if([self.tgHashtagSlot isEqual:slot]&&self.tgHashtagRecent)return;
    self.tgHashtagSlot=[slot copy];NSString *key=[@"tg.hashtags.v1." stringByAppendingString:slot];
    NSArray *saved=[[NSUserDefaults standardUserDefaults] arrayForKey:key];NSMutableArray *clean=[NSMutableArray array];
    for(id tag in saved){if([tag isKindOfClass:[NSString class]]&&[tag hasPrefix:@"#"]&&[tag length]<=128)[clean addObject:tag];if(clean.count>=64)break;}self.tgHashtagRecent=clean;
}
- (void)tgHashtagRememberText:(NSString *)text {
    if(!text.length||![self tgAdvancedValid])return;[self tgHashtagLoadRecent];if(!self.tgHashtagSlot.length)return;
    NSMutableArray *recent=[self.tgHashtagRecent mutableCopy]?:[NSMutableArray array];
    NSArray *matches=[TG90HashtagRegex() matchesInString:text options:0 range:NSMakeRange(0,text.length)];if(!matches.count)return;
    for(NSTextCheckingResult *match in matches){if(TG92RangeInURL(text,match.range))continue;NSString *tag=[text substringWithRange:match.range];if(tag.length>128)continue;
        for(NSInteger i=(NSInteger)recent.count-1;i>=0;i--)if([recent[(NSUInteger)i] caseInsensitiveCompare:tag]==NSOrderedSame)[recent removeObjectAtIndex:(NSUInteger)i];
        [recent insertObject:tag atIndex:0];if(recent.count>64)[recent removeLastObject];
    }
    if([recent isEqualToArray:self.tgHashtagRecent])return;self.tgHashtagRecent=recent;
    [[NSUserDefaults standardUserDefaults] setObject:recent forKey:[@"tg.hashtags.v1." stringByAppendingString:self.tgHashtagSlot]];
}
- (void)tgHashtagOpen:(NSString *)tag {
    if(tag.length<2||self.tgLeaving||self.tgSelectedIDs||self.tgNativeMenu||self.voiceState||self.presentedViewController||!self.view.window||self.navigationController.topViewController!=self||![self tgAdvancedValid])return;
    [self tgHashtagRememberText:tag];
    if(self.tgSearchActive){if([self.tgSearchQuery caseInsensitiveCompare:tag]!=NSOrderedSame){[self.tgSearchBar resignFirstResponder];self.tgSearchBar.text=tag;[self searchBar:self.tgSearchBar textDidChange:tag];}[self.tgSearchBar resignFirstResponder];return;}
    [self tgSearchBeginWithTag:tag];
}
- (NSRange)tgHashtagActivePrefix {
    NSString *text=self.input.text?:@"";NSRange selection=self.input.selectedRange;
    if(selection.location==NSNotFound||selection.length||selection.location>text.length||self.input.markedTextRange)return NSMakeRange(NSNotFound,0);
    NSUInteger end=selection.location,start=end;if(!end)return NSMakeRange(NSNotFound,0);
    static NSCharacterSet *letters,*outside;static dispatch_once_t once;dispatch_once(&once,^{NSMutableCharacterSet *set=[[NSCharacterSet alphanumericCharacterSet] mutableCopy];[set formUnionWithCharacterSet:[NSCharacterSet nonBaseCharacterSet]];[set addCharactersInString:@"_"];letters=[set copy];outside=letters.invertedSet;});
    while(start&&end-start<128){NSRange r=[text rangeOfComposedCharacterSequenceAtIndex:start-1];NSString *part=[text substringWithRange:r];if([part isEqual:@"#"]){start=r.location;break;}if([part rangeOfCharacterFromSet:outside].location!=NSNotFound)break;start=r.location;}
    if(start>=end||[text characterAtIndex:start]!='#')return NSMakeRange(NSNotFound,0);
    if(start){unichar previous=[text characterAtIndex:start-1];if([letters characterIsMember:previous]||previous=='#'||previous=='@'||previous=='/')return NSMakeRange(NSNotFound,0);}
    if(end<text.length&&[letters characterIsMember:[text characterAtIndex:end]])return NSMakeRange(NSNotFound,0);
    return NSMakeRange(start,end-start);
}
- (NSRange)tgBotCommandPrefix {
    if(![self.dialog[@"peer"][@"bot"] boolValue]||self.tgBotBlocked||self.tgEditID||self.input.inputView||self.input.markedTextRange)return NSMakeRange(NSNotFound,0);
    NSString *text=self.input.text?:@"";NSRange selection=self.input.selectedRange;
    if(selection.length||selection.location!=text.length||text.length<1||text.length>33||![text hasPrefix:@"/"])return NSMakeRange(NSNotFound,0);
    NSData *bytes=[text dataUsingEncoding:NSUTF8StringEncoding];if(!TGBotCommandPrefixValid(bytes.bytes,bytes.length))return NSMakeRange(NSNotFound,0);
    return NSMakeRange(0,text.length);
}
- (void)tgHashtagUpdateSuggestions {
    [self tgHashtagLoadRecent];NSRange command=[self tgBotCommandPrefix];BOOL bot=command.location!=NSNotFound;NSRange r=bot?command:[self tgHashtagActivePrefix];self.tgHashtagPrefixRange=r;
    NSMutableArray *choices=[NSMutableArray array],*commands=[NSMutableArray array];
    if([self tgAdvancedValid]&&self.input.isFirstResponder&&r.location!=NSNotFound&&!self.tgSearchActive&&!self.tgSelectedIDs&&!self.voiceState&&![self tgReadOnlyComposer]){
        NSString *prefix=[[self.input.text substringWithRange:r] lowercaseString];
        if(bot){NSMutableSet *seen=[NSMutableSet new];for(NSDictionary *entry in self.tgBotCommands){NSString *cmd=[@"/" stringByAppendingString:entry[@"command"]];if(TGBotCommandMatches([entry[@"command"] UTF8String],prefix.UTF8String)&&![seen containsObject:cmd]){[seen addObject:cmd];[commands addObject:entry];}}if(!commands.count&&[@"/start" hasPrefix:prefix])[commands addObject:@{@"command":@"start",@"description":@"Start bot"}];}
        else for(NSString *tag in self.tgHashtagRecent)if([[tag lowercaseString] hasPrefix:prefix]&&![[tag lowercaseString] isEqual:prefix]){[choices addObject:tag];if(choices.count==3)break;}
    }
    if(commands.count&&!self.tgAMCommandsPanel){self.tgAMCommandsPanel=[[TGAMCommandPanel alloc]initWithFrame:CGRectZero];__weak TGConversationController *weak=self;self.tgAMCommandsPanel.choose=^(NSDictionary *entry){TGConversationController *c=weak;if(!c||![c tgAdvancedValid]||c.tgBotBlocked)return;NSRange range=[c tgBotCommandPrefix];if(range.location==NSNotFound||!NSEqualRanges(range,c.tgHashtagPrefixRange))return;NSString *cmd=[@"/" stringByAppendingString:entry[@"command"]];if(!TGBotCommandMatches([entry[@"command"] UTF8String],[[c.input.text substringWithRange:range] UTF8String]))return;NSString *replacement=[cmd stringByAppendingString:@" "];c.input.text=[c.input.text stringByReplacingCharactersInRange:range withString:replacement];c.input.selectedRange=NSMakeRange(range.location+replacement.length,0);[c textViewDidChange:c.input];};[self.composer addSubview:self.tgAMCommandsPanel];}
    if(self.tgAMCommandsPanel&&![commands isEqualToArray:self.tgAMCommandsPanel.items]){[self.tgAMCommandsPanel applyItems:commands];[self.view setNeedsLayout];}
    if([choices isEqualToArray:self.tgHashtagChoices])return;self.tgHashtagChoices=choices;
    if(choices.count&&!self.tgHashtagStrip){self.tgHashtagStrip=[UIView new];NSMutableArray *buttons=[NSMutableArray array];for(NSUInteger i=0;i<3;i++){UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.tag=51900+i;b.titleLabel.font=[UIFont systemFontOfSize:14];b.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail;[b addTarget:self action:@selector(tgHashtagSuggestionTap:) forControlEvents:UIControlEventTouchUpInside];[self.tgHashtagStrip addSubview:b];[buttons addObject:b];}self.tgHashtagButtons=buttons;[self.composer addSubview:self.tgHashtagStrip];}
    self.tgHashtagStrip.backgroundColor=TGThemeColor(@"surface");for(NSUInteger i=0;i<self.tgHashtagButtons.count;i++){UIButton *b=self.tgHashtagButtons[i];b.hidden=i>=choices.count;[b setTitle:i<choices.count?choices[i]:nil forState:UIControlStateNormal];[b setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];}
    self.tgHashtagStrip.hidden=!choices.count;[self.view setNeedsLayout];
}
- (void)tgHashtagSuggestionTap:(UIButton *)button {
    NSUInteger index=(NSUInteger)(button.tag-51900);if(index>=self.tgHashtagChoices.count)return;NSRange r=[self tgBotCommandPrefix];if(r.location==NSNotFound)r=[self tgHashtagActivePrefix];if(r.location==NSNotFound||!NSEqualRanges(r,self.tgHashtagPrefixRange))return;
    NSString *tag=self.tgHashtagChoices[index];if(![[tag lowercaseString] hasPrefix:[[self.input.text substringWithRange:r] lowercaseString]])return;NSString *replacement=[tag stringByAppendingString:@" "];self.input.text=[self.input.text stringByReplacingCharactersInRange:r withString:replacement];self.input.selectedRange=NSMakeRange(r.location+replacement.length,0);[self textViewDidChange:self.input];
}
- (void)textViewDidChangeSelection:(UITextView *)textView {if(textView==self.input)[self tgHashtagUpdateSuggestions];}
- (void)textViewDidBeginEditing:(UITextView *)textView {if(textView==self.input)[self tgHashtagUpdateSuggestions];}
- (void)textViewDidEndEditing:(UITextView *)textView {if(textView==self.input){self.tgHashtagChoices=@[];self.tgHashtagStrip.hidden=YES;[self.tgAMCommandsPanel applyItems:@[]];self.tgAMCommandsPanel.hidden=YES;[self.view setNeedsLayout];}}
- (void)tgSearchMessages {[self tgSearchBeginWithTag:nil];}
- (void)tgSearchBeginWithTag:(NSString *)tag {
    if(self.tgSearchActive||self.presentedViewController||self.tgSelectedIDs||self.voiceState||self.tgNativeMenu||self.tgForwardPickerActive||self.tgPinJumpID||self.sending||self.tgEditSubmitting||![self tgAdvancedValid])return;
    [self tgCloseStickers];[self tgClearReplyFlash];self.tgSearchActive=YES;
    self.tgSearchGeneration++;self.tgSearchHashtag=NO;self.tgSearchIndex=-1;self.tgSearchIDs=[NSMutableArray array];self.tgSearchQuery=@"";self.tgSearchCursor=0;self.tgSearchTotal=0;self.tgSearchMore=NO;self.tgSearchFailed=NO;self.tgSearchQueued=NO;self.tgSearchDebouncing=NO;
    [self tgHeaderSuspend];
    self.tgSearchSavedItems=self.navigationItem.rightBarButtonItems;
    self.tgSearchBar=[[UISearchBar alloc]initWithFrame:CGRectMake(0,0,MAX(120,self.view.bounds.size.width-160),44)];
    self.tgSearchBar.delegate=self;self.tgSearchBar.placeholder=@"Search this chat";self.tgSearchBar.autocorrectionType=UITextAutocorrectionTypeNo;self.tgSearchBar.autocapitalizationType=UITextAutocapitalizationTypeNone;
    self.navigationItem.titleView=self.tgSearchBar;
    self.navigationItem.rightBarButtonItems=@[[[UIBarButtonItem alloc]initWithTitle:@"Cancel" style:UIBarButtonItemStylePlain target:self action:@selector(tgSearchClose)]];
    self.tgSearchControls=[UIView new];self.tgSearchCount=[UILabel new];self.tgSearchCount.font=[UIFont systemFontOfSize:14];self.tgSearchCount.textAlignment=NSTextAlignmentCenter;self.tgSearchCount.adjustsFontSizeToFitWidth=YES;self.tgSearchCount.minimumScaleFactor=.75;
    self.tgSearchOlder=[UIButton buttonWithType:UIButtonTypeSystem];self.tgSearchNewer=[UIButton buttonWithType:UIButtonTypeSystem];self.tgSearchRetry=[UIButton buttonWithType:UIButtonTypeSystem];
    // Native button glyphs; no per-frame drawing.
    [self.tgSearchOlder setImage:TGContextIcon(@"search older") forState:UIControlStateNormal];[self.tgSearchNewer setImage:TGContextIcon(@"search newer") forState:UIControlStateNormal];
    self.tgSearchOlder.accessibilityLabel=@"Older search result";self.tgSearchNewer.accessibilityLabel=@"Newer search result";
    [self.tgSearchOlder addTarget:self action:@selector(tgSearchOlderTap) forControlEvents:UIControlEventTouchUpInside];[self.tgSearchNewer addTarget:self action:@selector(tgSearchNewerTap) forControlEvents:UIControlEventTouchUpInside];
    [self.tgSearchRetry setTitle:@"Retry" forState:UIControlStateNormal];[self.tgSearchRetry addTarget:self action:@selector(tgSearchRetryTap) forControlEvents:UIControlEventTouchUpInside];
    for(UIView *v in @[self.tgSearchOlder,self.tgSearchNewer,self.tgSearchCount,self.tgSearchRetry])[self.tgSearchControls addSubview:v];
    [self.view addSubview:self.tgSearchControls];self.composer.hidden=YES;[self tgSearchTheme];[self tgSearchUpdateControls];[self tgUpdateLatestButton];[self.view setNeedsLayout];[self.view layoutIfNeeded];
    if(tag.length){self.tgSearchBar.text=tag;[self searchBar:self.tgSearchBar textDidChange:tag];[self.input resignFirstResponder];}
    else [self.tgSearchBar becomeFirstResponder];
}
- (void)tgSearchCancelJump {
    if(self.tgSearchJumpID&&self.tgPinJumpID==self.tgSearchJumpID){self.tgWindowGeneration++;self.tgPinJumpID=0;self.tgReplyNavigation=NO;self.tgPinAdvance=NO;}
    self.tgSearchJumpID=0;[self tgClearReplyFlash];
}
- (void)tgSearchClose {
    if(!self.tgSearchActive)return;
    self.tg91OlderPending=NO;self.tgSearchActive=NO;self.tgSearchHashtag=NO;self.tgSearchGeneration++;self.tgSearchQueued=NO;self.tgSearchDebouncing=NO;[self tgSearchCancelJump];
    [self.tgSearchBar resignFirstResponder];self.tgSearchBar.delegate=nil;self.tgSearchBar=nil;
    self.navigationItem.titleView=nil;self.navigationItem.rightBarButtonItems=self.tgSearchSavedItems;self.tgSearchSavedItems=nil;
    [self.tgSearchControls removeFromSuperview];self.tgSearchControls=nil;self.tgSearchOlder=nil;self.tgSearchNewer=nil;self.tgSearchCount=nil;self.tgSearchRetry=nil;self.tgSearchIDs=nil;self.tgSearchQuery=nil;
    self.composer.hidden=NO;[self tgSearchRefreshVisible];[self tgUpdateTypingTitle];[self updateComposer];[self.view setNeedsLayout];
}
- (void)tgSearchRefreshVisible {
    for(TGMessageCell *cell in self.table.visibleCells)[cell tgSetSearchQuery:self.tgSearchActive?self.tgSearchQuery:nil];
}
- (void)tgSearchUpdateControls {
    if(!self.tgSearchActive)return;
    BOOL busy=self.tgPinJumpID||self.sending||(!self.tgSearchHashtag&&self.tgSearchRunning);
    self.tgSearchOlder.enabled=!busy&&((self.tgSearchMore&&!self.tgSearchRunning)||(self.tgSearchIDs.count&&self.tgSearchIndex+1<(NSInteger)self.tgSearchIDs.count));
    self.tgSearchNewer.enabled=!busy&&self.tgSearchIndex>0;
    self.tgSearchRetry.hidden=!self.tgSearchFailed;self.tgSearchRetry.enabled=!busy&&!self.tgSearchRunning;
    NSString *label=nil;
    if(self.tgSearchFailed&&!self.tgSearchIDs.count)label=@"Search failed";
    else if(!self.tgSearchQuery.length)label=@"Search messages";
    else if((self.tgSearchRunning&&(!self.tgSearchHashtag||!self.tgSearchIDs.count))||self.tgSearchDebouncing||(!self.tgSearchIDs.count&&self.tgSearchQueued))label=@"Searching…";
    else if(!self.tgSearchIDs.count)label=(self.tgSearchHashtag&&self.tgSearchMore)?@"No matches on page · More":@"No results";
    else if(self.tgSearchHashtag)label=[NSString stringWithFormat:@"%ld of %lu%@%@",(long)self.tgSearchIndex+1,(unsigned long)self.tgSearchIDs.count,(self.tgSearchMore||self.tgSearchRunning||self.tgSearchQueued)?@"+":@"",self.tgPinJumpID?@" · Loading…":@""];
    else label=[NSString stringWithFormat:@"%ld of %lu%@",(long)self.tgSearchIndex+1,(unsigned long)MAX(self.tgSearchTotal,self.tgSearchIDs.count),self.tgPinJumpID?@" · Loading…":@""];
    if(![self.tgSearchCount.text isEqual:label])self.tgSearchCount.text=label;
}
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text {
    if(bar!=self.tgSearchBar||!self.tgSearchActive)return;
    self.tgSearchGeneration++;[self tgSearchCancelJump];self.tgSearchQuery=[text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];self.tgSearchHashtag=TG90IsHashtagQuery(self.tgSearchQuery);
    [self.tgSearchIDs removeAllObjects];self.tgSearchIndex=-1;self.tgSearchCursor=0;self.tgSearchTotal=0;self.tgSearchMore=NO;self.tgSearchFailed=NO;self.tgSearchQueued=NO;self.tgSearchDebouncing=self.tgSearchQuery.length>0;
    [self tgSearchRefreshVisible];
    self.tg91OlderPending=NO;self.tg91EmptyPages=0;
    if(self.tgSearchHashtag&&!bar.isFirstResponder){self.tgSearchDebouncing=NO;[self tg91SeedLocal];[self tgSearchFetch:NO];[self tgSearchUpdateControls];return;}
    NSUInteger generation=self.tgSearchGeneration;__weak TGConversationController *weak=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TGConversationController *c=weak;if(c.tgSearchActive&&c.tgSearchGeneration==generation&&c.tgSearchQuery.length){c.tgSearchDebouncing=NO;if(c.tgSearchHashtag)[c tg91SeedLocal];[c tgSearchFetch:NO];}});
    self.tgSearchCount.text=self.tgSearchQuery.length?@"Searching…":@"Search messages";self.tgSearchOlder.enabled=NO;self.tgSearchNewer.enabled=NO;self.tgSearchRetry.hidden=YES;
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar {
    if(bar==self.tgSearchBar){[bar resignFirstResponder];if(self.tgSearchFailed)[self tgSearchRetryTap];}
}
// Cache only pure text matches; message edits/deletes are read from the live window.
- (BOOL)tg91Matches:(NSString *)text {
    if(![text isKindOfClass:[NSString class]]||!text.length)return NO;
    if(text.length>4096)return TG90TextContainsTag(text,self.tgSearchQuery);
    if(!self.tg91MatchCache){self.tg91MatchCache=[NSCache new];self.tg91MatchCache.countLimit=256;self.tg91MatchCache.totalCostLimit=256*1024;}
    NSString *key=[NSString stringWithFormat:@"%@\n%@",[self.tgSearchQuery lowercaseString],text];
    NSNumber *cached=[self.tg91MatchCache objectForKey:key];if(cached)return cached.boolValue;
    BOOL match=TG90TextContainsTag(text,self.tgSearchQuery);[self.tg91MatchCache setObject:@(match) forKey:key cost:key.length*2+64];return match;
}
- (void)tg91SeedLocal {
    NSMutableSet *seen=[NSMutableSet set];
    for(NSDictionary *row in [self.messages reverseObjectEnumerator]){
        NSNumber *mid=row[@"id"];if(!mid.unsignedIntValue||[seen containsObject:mid]||![self tg91Matches:row[@"text"]])continue;
        [seen addObject:mid];[self.tgSearchIDs addObject:mid];if(self.tgSearchIDs.count>=3000)break;
    }
    [self.tgSearchIDs sortUsingComparator:^NSComparisonResult(NSNumber *a,NSNumber *b){return [b compare:a];}];
    if(self.tgSearchIDs.count)[self tgSearchGo:0];
}
- (void)tgSearchOlderTap {
    if(self.tgSearchIndex+1<(NSInteger)self.tgSearchIDs.count){[self tgSearchGo:self.tgSearchIndex+1];if(self.tgSearchHashtag&&self.tgSearchMore&&!self.tgSearchRunning&&self.tgSearchIDs.count-(NSUInteger)self.tgSearchIndex<=3)[self tgSearchFetch:YES];}
    else if(self.tgSearchMore&&!self.tgSearchRunning){self.tg91OlderPending=self.tgSearchHashtag;self.tg91EmptyPages=0;[self tgSearchFetch:YES];}
}
- (void)tgSearchNewerTap {if(self.tgSearchIndex>0)[self tgSearchGo:self.tgSearchIndex-1];}
- (void)tgSearchRetryTap {self.tg91EmptyPages=0;[self tgSearchFetch:self.tgSearchCursor>0&&self.tgSearchMore];}
- (void)tgSearchGo:(NSInteger)index {
    if(!self.tgSearchActive||index<0||index>=(NSInteger)self.tgSearchIDs.count||self.tgPinJumpID||self.sending)return;
    self.tgSearchIndex=index;uint32_t target=[self.tgSearchIDs[index] unsignedIntValue];if(!target)return;
    self.tgSearchJumpID=target;self.tgPinAdvance=NO;self.tgReplyNavigation=YES;[self tgJumpToPin:target];[self tgSearchUpdateControls];
}
- (void)tgSearchFetch:(BOOL)more {
    if(!self.tgSearchActive||!self.tgSearchQuery.length||![self tgAdvancedValid])return;
    if(self.tgSearchRunning){if(!more)self.tgSearchQueued=YES;return;}
    if(more&&(!self.tgSearchMore||!self.tgSearchCursor))return;
    self.tgSearchRunning=YES;self.tgSearchQueued=NO;self.tgSearchFailed=NO;NSUInteger generation=self.tgSearchGeneration;uint32_t before=more?self.tgSearchCursor:0;[self tgSearchUpdateControls];
    __weak TGConversationController *weak=self;
    [TGHistoryService searchDialog:self.dialog query:self.tgSearchQuery beforeID:before completion:^(NSArray *rows,BOOL hasMore,NSUInteger total,NSString *error){
        TGConversationController *c=weak;if(!c)return;c.tgSearchRunning=NO;
        if(!c.tgSearchActive||![c tgAdvancedValid])return;
        if(generation!=c.tgSearchGeneration){if(c.tgSearchQueued)[c tgSearchFetch:NO];else [c tgSearchUpdateControls];return;}
        if(error){c.tgSearchFailed=YES;[c tgSearchUpdateControls];return;}
        NSUInteger oldCount=c.tgSearchIDs.count;NSNumber *selected=(c.tgSearchIndex>=0&&c.tgSearchIndex<(NSInteger)oldCount)?c.tgSearchIDs[c.tgSearchIndex]:nil;
        NSMutableSet *seen=[NSMutableSet setWithArray:c.tgSearchIDs];uint32_t cursor=before;
        NSArray *sorted=c.tgSearchHashtag?rows:[rows sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [b[@"id"] compare:a[@"id"]];}];
        for(NSDictionary *row in sorted){NSNumber *mid=row[@"id"];uint32_t n=mid.unsignedIntValue;if(!n||(before&&n>=before))continue;if(!cursor||n<cursor)cursor=n;if([seen containsObject:mid])continue;[seen addObject:mid];if(c.tgSearchHashtag&&![c tg91Matches:row[@"text"]])continue;if(c.tgSearchIDs.count<3000)[c.tgSearchIDs addObject:mid];}
        c.tgSearchCursor=cursor;c.tgSearchTotal=total;c.tgSearchMore=hasMore&&cursor&&cursor!=before&&c.tgSearchIDs.count<3000&&(c.tgSearchHashtag||c.tgSearchIDs.count>oldCount);
        if(c.tgSearchHashtag){
            if(c.tgSearchIDs.count>oldCount)[c.tgSearchIDs sortUsingComparator:^NSComparisonResult(NSNumber *a,NSNumber *b){return [b compare:a];}];
            if(selected){NSUInteger i=[c.tgSearchIDs indexOfObject:selected];if(i!=NSNotFound)c.tgSearchIndex=(NSInteger)i;}
            if(!selected&&c.tgSearchIDs.count)[c tgSearchGo:0];
            else if(c.tg91OlderPending&&c.tgSearchIndex+1<(NSInteger)c.tgSearchIDs.count&&!c.tgPinJumpID){c.tg91OlderPending=NO;[c tgSearchGo:c.tgSearchIndex+1];}
            // Skip empty filtered pages automatically, but bound each burst to 3 extra RPCs.
            if(c.tgSearchMore&&(!c.tgSearchIDs.count||c.tg91OlderPending)&&c.tg91EmptyPages<3){c.tg91EmptyPages++;[c tgSearchFetch:YES];return;}
            c.tg91OlderPending=NO;
        }else if(c.tgSearchIDs.count>oldCount)[c tgSearchGo:more?(NSInteger)oldCount:0];
        [c tgSearchUpdateControls];
    }];
}
- (NSDictionary *)tgMessageForID:(uint32_t)mid {for(NSDictionary *r in self.messages)if([r[@"id"] unsignedIntValue]==mid)return r;return nil;}
- (void)tgShowReactionPicker:(NSDictionary *)row {
    uint32_t mid=[row[@"id"] unsignedIntValue];row=[self tgMessageForID:mid]?:row;
    if(!mid||self.tgSelectedIDs||self.sending||self.loading||self.tg72Intent||!TGAdvancedLayerSupported()||![row[@"tgReactable"] boolValue])return;
    NSArray *allowed=[self tgReactionOptions];if(!allowed.count)return;
    NSMutableArray *choices=[NSMutableArray array];NSMutableDictionary *counts=[NSMutableDictionary dictionary];BOOL mine=NO;
    for(NSDictionary *r in row[@"tgReactions"])if([r[@"kind"] isEqual:@"reactionEmoji"]&&[r[@"emoji"] length]){counts[r[@"emoji"]]=r;if([r[@"chosen"] boolValue])mine=YES;}
    for(NSString *emoji in allowed){NSDictionary *r=counts[emoji];BOOL chosen=[r[@"chosen"] boolValue];NSString *detail=r?[NSString stringWithFormat:@"%@ reactions%@",r[@"count"],chosen?@" · Yours":@""]:@"Set reaction";[choices addObject:@{@"title":emoji,@"emoji":emoji,@"detail":detail,@"chosen":@(chosen),@"tg69Reaction":@YES}];}
    if(mine)[choices addObject:@{@"title":@"Remove my reactions",@"emoji":@"",@"detail":@"Clear normal reactions"}];
    __weak TGConversationController *weakSelf=self;[self tgPresentChoices:@"Reactions" rows:choices footer:@"Available reactions are controlled by the chat." choose:^(NSDictionary *choice){NSString *emoji=[choice[@"chosen"] boolValue]?@"":choice[@"emoji"];TGConversationController *c=weakSelf;[c tgSetReaction:emoji message:mid];}];
}
- (void)tg72RefreshConversationReaction:(uint32_t)mid {
    NSDictionary *row=[self tgMessageForID:mid];NSUInteger i=[self.messages indexOfObjectIdenticalTo:row];if(!row||i==NSNotFound)return;
    NSUInteger head=[self tgAlbumHead:i];NSDictionary *display=[self tgDisplayRowAt:head];
    TG72RefreshVisibleRow(self.table,[NSIndexPath indexPathForRow:head inSection:0],[self tgReceiptRow:display],^CGFloat{return [self tg110HeightForDisplayRow:display width:CGRectGetWidth(self.table.bounds)];},self.messages.count);
}
- (void)tgSetReaction:(id)emoji message:(uint32_t)mid {
    if(TGConversationIsSaved(self.dialog)){if([self tgAdvancedValid]&&mid)TG33OpenSavedTagPicker(self,self.dialog,mid,self.tgAdvancedSlot);return;}
    NSDictionary *fresh=[self tgMessageForID:mid];
    if(![self tgAdvancedValid]||self.sending||self.loading||self.tgHistoryApplying||self.tg72Intent||!mid||![fresh[@"tgReactable"] boolValue])return;
    if(TG75IsCustom(emoji)){
        if(!TG75CanToggleCustom(self.dialog,self.tg75CustomPolicy,fresh,emoji)){
            if(!self.tg75CustomPolicy&&![self.dialog[@"peerKey"] hasPrefix:@"user:"]){[self tgRefreshChatPolicy];return;}
            if(self.view.window&&!self.presentedViewController)[self showSendError:@"Custom reaction unavailable in this chat"];return;
        }
        if([TG75FindCustomReaction(fresh,emoji)[@"chosen"] boolValue])emoji=@"";
    }else if(![emoji isKindOfClass:[NSString class]]||!TGSharedReactionAllowed([self tgReactionOptions],emoji))return;
    NSMutableDictionary *intent=[@{@"id":@(mid),@"emoji":emoji?:@""} mutableCopy];self.tg72Intent=intent;
    __weak TGConversationController *weakSelf=self;
    // Cold preparation never publishes a new count; the RPC runs concurrently.
    TG74PrepareReactionTap(self.table,mid,emoji,^{
        TGConversationController *owner=weakSelf;if(![owner tgAdvancedValid]||owner.tg72Intent!=intent)return;
        intent[@"tg74Committed"]=@YES;[owner tg72RefreshConversationReaction:mid];
    });
    TGAdvancedSetReaction(self.dialog,mid,emoji,^(NSArray *events,NSString *error){
        TGConversationController *c=weakSelf;if(![c tgAdvancedValid]||c.tg72Intent!=intent)return;
        if(error)TG72CancelReactionVisual(c.table);
        TG101ResolveReactionAck(c.dialog,c.tgAdvancedSlot,mid,events,error,^(NSArray *events,NSString *error){
        NSDictionary *ack=error?nil:TG72ConfirmedReaction(events,c.dialog[@"peerKey"],mid);
        TG73AfterVisual(c.table,CACurrentMediaTime()+7,TG73SameConfirmedReaction([c tgMessageForID:mid],intent,ack),^{
            TGConversationController *owner=weakSelf;if(![owner tgAdvancedValid]||owner.tg72Intent!=intent)return;
            NSDictionary *confirmed=error?nil:TG72ConfirmedReaction(events,owner.dialog[@"peerKey"],mid);
            NSDictionary *deferred=owner.tgDeferredReactions[@(mid)];if(!error&&!confirmed&&deferred)confirmed=TG72ConfirmedReaction(@[deferred],owner.dialog[@"peerKey"],mid);
            NSDictionary *old=[owner tgMessageForID:mid];NSUInteger i=[owner.messages indexOfObjectIdenticalTo:old];
            if(confirmed&&old&&i!=NSNotFound)owner.messages[i]=TGSharedReactionRow(old,confirmed);
            owner.tg72Intent=nil;
            if(confirmed)[owner.tgDeferredReactions removeObjectForKey:@(mid)];
            [owner tg72RefreshConversationReaction:mid];if(confirmed)[owner tgSaveHistory];
            [owner tgFlushDeferredReactions];if(!confirmed){owner.updateDirty=YES;[owner tgUpdate:nil];}
            if(error&&owner.view.window&&!owner.presentedViewController)[owner showSendError:error];
        });
        });
    });
}
- (void)tgSetPin:(uint32_t)mid unpin:(BOOL)unpin local:(BOOL)local {
    if(![self tgAdvancedValid]||self.sending||self.loading||self.updateBusy||!mid||!TGAdvancedCanPin(self.dialog))return;self.sending=YES;[self updateComposer];__weak TGConversationController *weakSelf=self;
    TGAdvancedSetPin(self.dialog,mid,unpin,local,^(NSArray *events,NSString *error){TGConversationController *c=weakSelf;if(![c tgAdvancedValid])return;c.sending=NO;[c updateComposer];if(error){if(c.view.window&&!c.presentedViewController)[c showSendError:error];return;}[c tgApplyAdvancedEvents:events];c.tgPinsDirty=YES;c.tgPinsGeneration++;c.updateDirty=YES;[c tgMaybeRefreshPins];[c tgUpdate:nil];});
}
- (void)tgApplyReactionEventsNow:(NSArray *)events {
    if(!events.count)return;NSMutableDictionary *byID=[NSMutableDictionary dictionary];for(NSDictionary *e in events)if(e[@"msg_id"])byID[e[@"msg_id"]]=e;
    NSMutableSet *changedIDs=[NSMutableSet new];
    for(NSUInteger i=0;i<self.messages.count;i++){NSDictionary *old=self.messages[i];NSDictionary *e=byID[old[@"id"]];if(!e||[e[@"reactions"][@"min"] boolValue])continue;NSDictionary *r=TGSharedReactionRow(old,e[@"reactions"]);if(r==old)continue;self.messages[i]=r;[changedIDs addObject:old[@"id"]];}
    if(changedIDs.count){for(NSNumber *mid in changedIDs)[self tg72RefreshConversationReaction:mid.unsignedIntValue];[self tgSaveHistory];[self tgUpdateLatestButton];}
}
- (void)tg71ScheduleReactionFlush {if(self.tg71FlushScheduled)return;self.tg71FlushScheduled=YES;__weak TGConversationController *weak=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.25*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGConversationController *c=weak;if(!c)return;c.tg71FlushScheduled=NO;if(!c.tgLeaving&&[c tgAdvancedValid]){[c tgFlushDeferredReactions];if(!TG71ReactionPlaying(c.table)&&c.updateDirty)[c tgUpdate:nil];}});}
- (void)tgFlushDeferredReactions {[self tgAMApplyPollEvents:nil];if(self.tg72Intent)return;if(TG72ReactionVisualBusy(self.table)){[self tg71ScheduleReactionFlush];return;}if(self.tgKeyboardTransition||self.tgNativeMenu||self.table.dragging||self.table.decelerating||!self.tgDeferredReactions.count)return;NSArray *events=self.tgDeferredReactions.allValues;[self.tgDeferredReactions removeAllObjects];[self tgApplyReactionEventsNow:events];}
- (void)tgAMApplyPollEvents:(NSArray *)events {
    if(![self tgAdvancedValid]||self.tgLeaving||!self.messages.count)return;
    NSMutableArray *pending=[NSMutableArray new];for(NSDictionary *e in events){if(![e[@"_"] isEqual:@"updateMessagePoll"]||![e[@"poll_id"] unsignedLongLongValue])continue;if(e[@"peer"]&&![TGAdvancedPeerKey(e[@"peer"]) isEqual:self.dialog[@"peerKey"]])continue;[pending addObject:e];}
    if(self.table.dragging||self.table.decelerating||self.tgKeyboardTransition||self.tgNativeMenu||self.tgHistoryApplying){if(pending.count){if(!self.tgAMDeferredPollEvents)self.tgAMDeferredPollEvents=[NSMutableArray new];[self.tgAMDeferredPollEvents addObjectsFromArray:pending];while(self.tgAMDeferredPollEvents.count>128)[self.tgAMDeferredPollEvents removeObjectAtIndex:0];}return;}
    if(self.tgAMDeferredPollEvents.count){[pending insertObjects:self.tgAMDeferredPollEvents atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(0,self.tgAMDeferredPollEvents.count)]];self.tgAMDeferredPollEvents=nil;}
    if(!pending.count)return;NSDictionary *anchor=[self tgCaptureHistoryAnchor];CGFloat y=self.table.contentOffset.y;BOOL bottom=!self.tgDetachedHistory&&self.table.contentSize.height-y-self.table.bounds.size.height<=2;NSMutableArray *paths=[NSMutableArray new];
    for(NSUInteger i=0;i<self.messages.count;i++){NSDictionary *row=self.messages[i],*old=row[@"tgPoll"],*value=old;if(![old[@"id"] unsignedLongLongValue])continue;for(NSDictionary *e in pending){if(e[@"msg_id"]&&![e[@"msg_id"] isEqual:row[@"id"]])continue;value=TGAMPollApplyEvent(value,e);}if([value isEqual:old])continue;NSMutableDictionary *next=[row mutableCopy];next[@"tgPoll"]=value;next[@"text"]=TGAMPollSummary(value);self.messages[i]=next;[paths addObject:[NSIndexPath indexPathForRow:i inSection:0]];}
    if(paths.count){/* Height cache includes the complete poll summary; unchanged rows remain valid. */[self tgSaveHistory];if([self.table numberOfRowsInSection:0]==(NSInteger)self.messages.count){[UIView performWithoutAnimation:^{[self.table reloadRowsAtIndexPaths:paths withRowAnimation:UITableViewRowAnimationNone];[self.table layoutIfNeeded];if(bottom)[self scrollToLatest:NO];else [self tgRestoreHistoryAnchor:anchor inserted:0 fallbackY:y];}];}else TG111ConversationReload(self.table);}
}
- (void)tgApplyAdvancedEvents:(NSArray *)events {
    [self tgAMApplyPollEvents:events];
    if(![self tgAdvancedValid]||!events.count)return;NSMutableArray *reactions=[NSMutableArray array];
    for(NSDictionary *e in events){NSString *kind=e[@"_"];NSString *peer=TGAdvancedPeerKey(e[@"peer"]);if(e[@"channel_id"])peer=[NSString stringWithFormat:@"channel:%@",e[@"channel_id"]];if(![peer isEqual:self.dialog[@"peerKey"]])continue;
        if([kind isEqual:@"updateMessageReactions"]&&!e[@"saved_peer_id"]&&e[@"reactions"]&&e[@"msg_id"]){[reactions addObject:e];}
        else if([kind isEqual:@"updatePinnedMessages"]||[kind isEqual:@"updatePinnedChannelMessages"]){self.tgPinsDirty=YES;self.tgPinsGeneration++;NSSet *ids=[NSSet setWithArray:e[@"messages"]?:@[]];BOOL pinned=[e[@"pinned"] boolValue];for(NSUInteger i=0;i<self.messages.count;i++){NSDictionary *r=self.messages[i];if([ids containsObject:r[@"id"]]){NSMutableDictionary *m=[r mutableCopy];m[@"tgPinned"]=@(pinned);self.messages[i]=m;}}}
    }
    if(reactions.count&&(self.tg72Intent||self.table.dragging||self.table.decelerating||TG72ReactionVisualBusy(self.table))){if(TG71ReactionPlaying(self.table))[self tg71ScheduleReactionFlush];for(NSDictionary *e in reactions){if(self.tgDeferredReactions.count>=128)[self.tgDeferredReactions removeObjectForKey:self.tgDeferredReactions.allKeys.firstObject];self.tgDeferredReactions[e[@"msg_id"]]=e;}}else [self tgApplyReactionEventsNow:reactions];
}
- (BOOL)tgMergeAdvancedOnly:(NSArray *)rows {
    if(rows.count!=self.messages.count)return NO;NSMutableArray *reload=[NSMutableArray array];NSArray *keys=@[@"tgReactions",@"tgReactionMin",@"tgReactionListVisible",@"tgPinned",@"tgReactable",@"tg93Comments",@"tg93CommentCount",@"tg93DiscussionGroup"];BOOL commentChanged=NO;
    for(NSUInteger i=0;i<rows.count;i++){NSDictionary *old=self.messages[i],*next=rows[i];if([old isEqual:next])continue;NSMutableDictionary *a=[old mutableCopy],*b=[next mutableCopy];[a removeObjectsForKeys:keys];[b removeObjectsForKeys:keys];if(![a isEqual:b])return NO;BOOL comments=![(old[@"tg93Comments"]?:@NO) isEqual:(next[@"tg93Comments"]?:@NO)]||![(old[@"tg93CommentCount"]?:@0) isEqual:(next[@"tg93CommentCount"]?:@0)]||![(old[@"tg93DiscussionGroup"]?:@0) isEqual:(next[@"tg93DiscussionGroup"]?:@0)];commentChanged|=comments;if(comments||![(old[@"tgReactions"]?:@[]) isEqual:(next[@"tgReactions"]?:@[])]){NSIndexPath *path=[NSIndexPath indexPathForRow:[self tgAlbumHead:i] inSection:0];if(![reload containsObject:path])[reload addObject:path];}}
    NSDictionary *anchor=commentChanged?[self tgCaptureHistoryAnchor]:nil;CGFloat y=self.table.contentOffset.y;BOOL bottom=self.table.contentSize.height-y-self.table.bounds.size.height<=2;self.messages=[rows mutableCopy];[self tgSaveHistory];if(!commentChanged){for(NSIndexPath *path in reload)[self tg72RefreshConversationReaction:[self.messages[path.row][@"id"] unsignedIntValue]];return YES;}[self.heightCache removeAllObjects];if(reload.count)[UIView performWithoutAnimation:^{[self.table reloadRowsAtIndexPaths:reload withRowAnimation:UITableViewRowAnimationNone];if(commentChanged){[self.table layoutIfNeeded];if(bottom)[self scrollToLatest:NO];else [self tgRestoreHistoryAnchor:anchor inserted:0 fallbackY:y];}}];return YES;
}

- (BOOL)tgPinnedContains:(uint32_t)mid {for(NSDictionary *r in self.tgPins)if([r[@"id"] unsignedIntValue]==mid)return YES;return NO;}
- (void)tgUpdatePinnedBar {
    BOOL show=self.tgPins.count>0;if(self.tgPinnedBar.hidden==show){self.tgPinnedBar.hidden=!show;[self.view setNeedsLayout];}
    if(!show)return;self.tgPinIndex=MIN(self.tgPinIndex,self.tgPins.count-1);NSDictionary *r=self.tgPins[self.tgPinIndex];self.tgPinnedTitle.text=[NSString stringWithFormat:@"Pinned message · %lu/%lu%@",(unsigned long)self.tgPinIndex+1,(unsigned long)self.tgPins.count,self.tgPinsMore?@"+":@""];self.tgPinnedText.text=TG5191PinPreview(r);
    [self tgRefreshPinPicker];
}
- (NSArray *)tgPinChoices {NSMutableArray *choices=[NSMutableArray array];for(NSDictionary *r in self.tgPins)[choices addObject:@{@"title":TG5191PinPreview(r),@"detail":[NSString stringWithFormat:@"%@ · %@",r[@"sender"]?:@"",r[@"time"]?:@""],@"id":r[@"id"]}];return choices;}
- (void)tgRefreshPinPicker {TGAdvancedChoiceController *picker=self.tgPinnedPicker;if(!picker)return;picker.choices=[self tgPinChoices];picker.hasMore=self.tgPinsMore;picker.waiting=self.tgPinsBusy;[picker.tableView reloadData];}
- (void)tgNextPin {[self tgPinnedTap];}
- (void)tgPinnedTap {
    if(self.tgSearchActive||self.tgSelectedIDs||!self.tgPins.count||self.tgPinJumpID||self.tgPinNextPage||self.sending||self.loading)return;
    self.tgPinAdvance=YES;[self tgJumpToPin:[self.tgPins[MIN(self.tgPinIndex,self.tgPins.count-1)][@"id"] unsignedIntValue]];
}
- (void)tgShowPins {if(self.tgSearchActive||self.tgSelectedIDs||!self.tgPins.count)return;__weak TGConversationController *weakSelf=self;TGAdvancedChoiceController *picker=[self tgPresentChoices:@"Pinned Messages" rows:[self tgPinChoices] footer:@"Tap a pinned message to go to it." choose:^(NSDictionary *choice){[weakSelf tgJumpToPin:[choice[@"id"] unsignedIntValue]];}];self.tgPinnedPicker=picker;picker.hasMore=self.tgPinsMore;picker.waiting=self.tgPinsBusy;picker.more=^{[weakSelf tgFetchPinsMore:YES];};[picker.tableView reloadData];}
- (void)tgMaybeRefreshPins {
    if([self.dialog[@"peerKey"] hasPrefix:@"channel:"]&&![self.dialog[@"peer"][@"megagroup"] boolValue]&&!self.tgServerHistory)return;
    if(self.tgKeyboardTransition||self.tgNativeMenu||!TGAdvancedLayerSupported()||![self tgAdvancedValid]||!self.tgPinsDirty||self.tgPinsBusy||!self.initialHistoryReady||!self.view.window||self.tgForwardPickerActive||self.loading||self.sending||self.table.dragging||self.table.decelerating)return;
    if([NSDate timeIntervalSinceReferenceDate]<self.tgPinsRetryAfter)return;
    [self tgFetchPinsMore:NO];
}
- (void)tgFetchPinsMore:(BOOL)more {
    if(![self tgAdvancedValid]||self.tgPinsBusy||(more&&(!self.tgPinsMore||!self.tgPins.count)))return;
    uint32_t before=more?[self.tgPins.lastObject[@"id"] unsignedIntValue]:0;if(more&&!before)return;self.tgPinsBusy=YES;if(!more)self.tgPinsDirty=NO;
    NSUInteger generation=self.tgPinsGeneration;self.tgPinsLastFetch=[NSDate timeIntervalSinceReferenceDate];[self tgRefreshPinPicker];__weak TGConversationController *weakSelf=self;
    [TGHistoryService fetchPinned:self.dialog beforeID:before completion:^(NSArray *rows,BOOL hasMore,NSString *error){TGConversationController *c=weakSelf;if(![c tgAdvancedValid])return;c.tgPinsBusy=NO;
        if(c.tgKeyboardTransition||c.tgNativeMenu){c.tgPinsDirty=YES;return;}
        if(generation!=c.tgPinsGeneration){c.tgPinNextPage=NO;c.tgPinsDirty=YES;[c tgRefreshPinPicker];[c tgMaybeRefreshPins];return;}
        if(error||!rows){c.tgPinNextPage=NO;c.tgPinsRetryAfter=[NSDate timeIntervalSinceReferenceDate]+30;c.tgPinsDirty=YES;[c tgRefreshPinPicker];if(more&&c.view.window&&!c.presentedViewController)[c showSendError:error?:@"Pinned messages unavailable"];return;}
        NSNumber *active=c.tgPins.count?c.tgPins[MIN(c.tgPinIndex,c.tgPins.count-1)][@"id"]:nil;
        NSMutableDictionary *unique=[NSMutableDictionary dictionary];if(more)for(NSDictionary *r in c.tgPins)unique[r[@"id"]]=r;NSUInteger added=0;
        for(NSDictionary *r in rows){NSNumber *mid=r[@"id"];if(!mid.unsignedIntValue||mid.unsignedIntValue<=c.tg53119ClearFloor||(more&&mid.unsignedIntValue>=before))continue;if(!unique[mid])added++;unique[mid]=r;}
        c.tgPins=[unique.allValues sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [b[@"id"] compare:a[@"id"]];}];c.tgPinsFromServer=YES;c.tgPinsMore=hasMore&&added>0;
        c.tgPinIndex=0;for(NSUInteger i=0;active&&i<c.tgPins.count;i++)if([c.tgPins[i][@"id"] isEqual:active]){c.tgPinIndex=i;break;}
        /* Persist compact first page only. Account is selected once on app startup. */
        NSMutableArray *compact=[NSMutableArray array];for(NSDictionary *r in c.tgPins){if(compact.count>=40)break;[compact addObject:@{@"id":r[@"id"],@"text":TG5191PinPreview(r),@"sender":r[@"sender"]?:@"",@"time":r[@"time"]?:@""}];}TGCacheWrite([@"pins:v5191:" stringByAppendingString:c.dialog[@"peerKey"]],compact);
        if(c.tgPinNextPage){c.tgPinNextPage=NO;c.tgPinIndex=(c.tgPinIndex+1)%MAX((NSUInteger)1,c.tgPins.count);}
        [c tgUpdatePinnedBar];[c tgRefreshPinPicker];
    }];
}
- (void)tgClearReplyFlash {
    self.tgReplyFlashGeneration++;self.tgReplyFlashID=0;self.tgReplyFlashUntil=0;
    for(TGMessageCell *cell in self.table.visibleCells)[cell tgSetReplyJumpHighlighted:NO];
}
- (void)tgApplyReplyFlash:(TGMessageCell *)cell atRow:(NSUInteger)row {
    BOOL match=NO;
    if(self.tgReplyFlashID&&CACurrentMediaTime()<self.tgReplyFlashUntil&&row<self.messages.count){
        NSRange group=[self tgAlbumRangeAt:row];
        if(group.location==row){for(NSUInteger i=row;i<NSMaxRange(group)&&i<self.messages.count;i++){
            if([self.messages[i][@"id"] unsignedIntValue]==self.tgReplyFlashID){match=YES;break;}
        }}
    }
    if(match)[cell tgShowReplyJumpHighlightRemaining:self.tgReplyFlashUntil-CACurrentMediaTime()];
    else [cell tgSetReplyJumpHighlighted:NO];
}
- (void)tgStartReplyFlash:(uint32_t)mid {
    [self tgClearReplyFlash];self.tgReplyFlashID=mid;self.tgReplyFlashUntil=CACurrentMediaTime()+0.8;
    NSUInteger generation=self.tgReplyFlashGeneration;
    for(NSIndexPath *path in self.table.indexPathsForVisibleRows)
        [self tgApplyReplyFlash:(TGMessageCell *)[self.table cellForRowAtIndexPath:path] atRow:path.row];
    __weak TGConversationController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,800*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        TGConversationController *c=weakSelf;if(c&&c.tgReplyFlashGeneration==generation)[c tgClearReplyFlash];
    });
}
- (void)tgOpenReplyMessage:(NSDictionary *)row {
    uint32_t target=[row[@"replyID"] unsignedIntValue];
    if(!target||self.tgSearchActive||self.tgLeaving||self.tgSelectedIDs||self.voiceState||self.tgNativeMenu||self.tgHistoryApplying||self.sending||self.tgPinJumpID||self.presentedViewController||!self.view.window||![self tgAdvancedValid])return;
    NSString *other=row[@"replyPeerKey"];
    if(other.length&&![other isEqual:self.dialog[@"peerKey"]]){[self showSendError:@"Original message belongs to another chat"];return;}
    [self tgClearReplyFlash];[self.tgPinFlash removeFromSuperview];self.tgPinFlash=nil;
    self.tgPinAdvance=NO;self.tgReplyNavigation=YES;[self tgJumpToPin:target];
}
- (void)tgJumpToPin:(uint32_t)mid {
    if(!mid||self.tgSelectedIDs||self.sending||self.tgPinJumpID)return;
    if(!self.tgReplyNavigation)[self tgClearReplyFlash];
    self.tgOlderIntent=NO;self.tgPinJumpID=mid;[self updateComposer];[self tgContinuePinJump];
}
- (void)tgFinishPinAtRow:(NSUInteger)row {
    uint32_t target=self.tgPinJumpID;if(self.tgSearchJumpID==target)self.tgSearchJumpID=0;BOOL advance=self.tgPinAdvance;BOOL reply=self.tgReplyNavigation;self.tgReplyNavigation=NO;self.tgPinJumpID=0;self.tgPinAdvance=NO;self.tgOlderIntent=NO;
    NSIndexPath *path=[NSIndexPath indexPathForRow:[self tgAlbumHead:row] inSection:0];
    [self.table scrollToRowAtIndexPath:path atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
    [self.table layoutIfNeeded];[self.tgPinFlash removeFromSuperview];
    if(reply){[self tgStartReplyFlash:target];}
    else if(TGThemeMotion()){
        UIView *flash=[[UIView alloc]initWithFrame:[self.table rectForRowAtIndexPath:path]];flash.userInteractionEnabled=NO;flash.backgroundColor=TGThemeColor(@"accent");flash.alpha=.18;[self.table addSubview:flash];self.tgPinFlash=flash;
        [UIView animateWithDuration:.45 delay:.12 options:UIViewAnimationOptionAllowUserInteraction animations:^{flash.alpha=0;} completion:^(BOOL finished){(void)finished;[flash removeFromSuperview];}];
    }
    if(advance&&self.tgPins.count){
        NSUInteger idx=NSNotFound;for(NSUInteger i=0;i<self.tgPins.count;i++)if([self.tgPins[i][@"id"] unsignedIntValue]==target){idx=i;break;}
        if(idx!=NSNotFound){self.tgPinIndex=idx;if(idx+1==self.tgPins.count&&self.tgPinsMore){if(!self.tgPinsBusy){self.tgPinNextPage=YES;[self tgFetchPinsMore:YES];}}else self.tgPinIndex=(idx+1)%self.tgPins.count;[self tgUpdatePinnedBar];}
    }
    [self updateComposer];
}
- (void)tgContinuePinJump {
    if(!self.tgPinJumpID||self.sending||self.tgHistoryApplying||!self.view.window||![self tgAdvancedValid])return;
    if(self.tgReplyNavigation||(!self.loading&&!self.updateBusy)){
        for(NSUInteger i=0;i<self.messages.count;i++)if([self.messages[i][@"id"] unsignedIntValue]==self.tgPinJumpID){[self tgFinishPinAtRow:i];return;}
    }
    if(self.loading||self.updateBusy)return;
    // A remote pin is an independent contiguous server window, never a splice into latest history.
    uint32_t target=self.tgPinJumpID;NSUInteger generation=++self.tgWindowGeneration;
    self.loading=YES;[self updateComposer];
    __weak TGConversationController *weakSelf=self;
    [TGHistoryService fetchAround:self.dialog messageID:target completion:^(NSArray *rows,BOOL more,NSString *error){
        (void)more;TGConversationController *c=weakSelf;if(![c tgAdvancedValid])return;c.loading=NO;
        if(generation!=c.tgWindowGeneration||c.tgPinJumpID!=target||!c.view.window){[c updateComposer];if(c.view.window)[c tgContinuePinJump];return;}
        BOOL found=NO;for(NSDictionary *r in rows)if([r[@"id"] unsignedIntValue]==target){found=YES;break;}
        if(error||!found){if(c.tgSearchJumpID==target)c.tgSearchJumpID=0;BOOL reply=c.tgReplyNavigation;c.tgReplyNavigation=NO;c.tgPinJumpID=0;c.tgPinAdvance=NO;[c updateComposer];if(!c.presentedViewController)[c showSendError:error?:(reply?@"Original message unavailable":@"Pinned message unavailable")];return;}
        if(!c.tgDetachedHistory){NSMutableArray *pending=[NSMutableArray array];for(NSDictionary *r in c.messages)if(![r[@"id"] unsignedIntValue])[pending addObject:r];c.tgDetachedPending=pending;}
        [c tgInstallWindow:rows detached:YES older:YES];
        c.tgNewerMore=YES;c.tgNewerFailed=NO;
        for(NSUInteger i=0;i<c.messages.count;i++)if([c.messages[i][@"id"] unsignedIntValue]==target){[c tgFinishPinAtRow:i];break;}
        [c updateComposer];
    }];
}
// Replace the visible window atomically. Latest history remains in its own SQLite key.
- (void)tgInstallWindow:(NSArray *)rows detached:(BOOL)detached older:(BOOL)older {
    self.tgHistoryApplying=YES;self.tgDetachedHistory=detached;self.tgOlderIntent=NO;
    NSMutableDictionary *unique=[NSMutableDictionary dictionary];for(NSDictionary *r in rows){NSNumber *mid=r[@"id"];if(mid.unsignedIntValue)unique[mid]=r;}
    self.messages=[[unique.allValues sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"id"] compare:b[@"id"]];}] mutableCopy];
    [self.seenMessages removeAllObjects];[self.heightCache removeAllObjects];self.oldestID=0;
    for(NSDictionary *r in self.messages){NSNumber *mid=r[@"id"];[self.seenMessages addObject:mid];if(!self.oldestID)self.oldestID=mid.unsignedIntValue;}
    if(!detached){if(self.tgDetachedPending.count)[self.messages addObjectsFromArray:self.tgDetachedPending];self.tgDetachedPending=nil;}
    self.hasMore=older&&self.oldestID!=0;self.initialHistoryReady=YES;self.tgServerHistory=YES;self.tgHistoryFailed=NO;
    self.stateLabel.text=self.messages.count?@"":@"No messages";
    [self.olderButton setTitle:self.hasMore?@"Older messages":@"Beginning of history" forState:UIControlStateNormal];
    TG111ConversationReload(self.table);[self.table layoutIfNeeded];self.tgHistoryApplying=NO;[self updateComposer];
}
- (void)tgReturnToLatest {[self tgReturnToLatestThenSend:NO];}
- (void)tgReturnToLatestThenSend:(BOOL)send {
    if(!self.tgDetachedHistory||self.loading||self.updateBusy||self.sending||self.tgSelectedIDs||![self tgAdvancedValid])return;
    NSString *draft=send?[self.input.text copy]:nil;uint32_t reply=self.tgReplyID;
    [self tgClearReplyFlash];self.tgReplyNavigation=NO;self.tgPinJumpID=0;self.tgPinAdvance=NO;self.loading=YES;NSUInteger generation=++self.tgWindowGeneration;[self updateComposer];
    __weak TGConversationController *weakSelf=self;
    [TGHistoryService fetchDialog:self.dialog beforeID:0 completion:^(NSArray *rows,BOOL more,NSString *error){
        TGConversationController *c=weakSelf;if(![c tgAdvancedValid])return;c.loading=NO;
        if(generation!=c.tgWindowGeneration||!c.view.window){[c updateComposer];return;}
        if(error||!rows){[c updateComposer];if(!c.presentedViewController)[c showSendError:error?:@"Latest messages unavailable"];return;}
        [c tgInstallWindow:rows detached:NO older:more];c.tgNewerMore=NO;c.tgNewerFailed=NO;
        [c tgSaveHistory];[c scrollToLatest:NO];c.updateDirty=YES;[c tgUpdateLatestButton];
        if(send&&[c.input.text isEqualToString:draft]&&c.tgReplyID==reply&&!c.presentedViewController)[c sendMessage];
    }];
}
- (void)tgAutoNewer {
    if(self.tgSearchActive||self.tgKeyboardTransition||self.tgNativeMenu||!self.tgDetachedHistory||!self.tgNewerMore||self.tgNewerFailed||self.loading||self.sending||self.updateBusy||self.tgPinJumpID||self.tgHistoryApplying||self.tgForwardPickerActive||self.presentedViewController||!self.view.window||![self tgAdvancedValid])return;
    NSUInteger last=[self tgLastVisibleRow];if(last==NSNotFound||last>=self.messages.count||self.messages.count-last>8)return;
    uint32_t boundary=[self.messages.lastObject[@"id"] unsignedIntValue];if(!boundary)return;
    self.loading=YES;NSUInteger generation=++self.tgWindowGeneration;[self updateComposer];
    __weak TGConversationController *weakSelf=self;
    [TGHistoryService fetchNewer:self.dialog afterID:boundary completion:^(NSArray *rows,BOOL more,NSString *error){
        TGConversationController *c=weakSelf;if(![c tgAdvancedValid])return;c.loading=NO;
        if(generation!=c.tgWindowGeneration||!c.tgDetachedHistory||!c.view.window){[c updateComposer];return;}
        if(error||!rows){c.tgNewerFailed=YES;[c updateComposer];[c tgContinuePinJump];if(!c.presentedViewController)[c showSendError:error?:@"Unable to load newer messages. Use the down button to return to latest."];return;}
        NSMutableDictionary *unique=[NSMutableDictionary dictionary];for(NSDictionary *r in rows){NSNumber *mid=r[@"id"];if(mid.unsignedIntValue>boundary&&![c.seenMessages containsObject:mid])unique[mid]=r;}
        NSArray *added=[unique.allValues sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"id"] compare:b[@"id"]];}];
        c.tgNewerMore=more&&added.count>0;c.tgHistoryApplying=YES;
        if(added.count){NSUInteger start=c.messages.count;NSMutableArray *paths=[NSMutableArray array];for(NSUInteger i=0;i<added.count;i++){[paths addObject:[NSIndexPath indexPathForRow:start+i inSection:0]];[c.seenMessages addObject:added[i][@"id"]];}BOOL albumBoundary=start&&[added.firstObject[@"groupedID"] unsignedLongLongValue]&&[added.firstObject[@"groupedID"] isEqual:c.messages[start-1][@"groupedID"]];[c.messages addObjectsFromArray:added];if(albumBoundary){[c.heightCache removeAllObjects];[UIView performWithoutAnimation:^{TG111ConversationReload(c.table);}];}else [UIView performWithoutAnimation:^{[c.table insertRowsAtIndexPaths:paths withRowAnimation:UITableViewRowAnimationNone];}];}
        c.tgHistoryApplying=NO;[c updateComposer];[c tgContinuePinJump];
    }];
}
@end

UIViewController *TGSharedOpenForumTopic(NSDictionary *dialog,NSDictionary *topic){if(![dialog[@"peer"][@"forum"] boolValue]||![dialog[@"peer"][@"megagroup"] boolValue]||![dialog[@"peerKey"] hasPrefix:@"channel:"]||![topic[@"_"] isEqual:@"forumTopic"]||![topic[@"id"] unsignedIntValue]||![topic[@"peer"][@"channel_id"] isEqual:dialog[@"peer"][@"id"]])return nil;return [[TG93DiscussionController alloc]initWithForum:dialog topic:topic];}

UIViewController *TGSharedOpenForumSearchResult(NSDictionary *dialog,NSDictionary *topic,uint32_t mid){
    TG93DiscussionController *c=(TG93DiscussionController *)TGSharedOpenForumTopic(dialog,topic);
    c.tg23SearchTarget=mid;return c;
}

UIViewController *TG28OpenDiscussionResult(NSDictionary *channel,NSDictionary *group,uint32_t post,uint32_t root,uint32_t comment){
 if(!post||!root||!comment||![group[@"peer"][@"megagroup"] boolValue]||![group[@"peer"][@"id"] unsignedLongLongValue])return nil;
 TG93DiscussionController *c=[[TG93DiscussionController alloc]initWithChannel:channel post:@{@"id":@(post),@"tg93DiscussionGroup":group[@"peer"][@"id"]}];
 c.dialog=group;c.root=root;c.tg23SearchTarget=comment;return c;
}
