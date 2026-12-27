#import "TGContextMenu.h"
#import "TGPerf5316.h"
#include "TGSidebarWork5318.h"
#include "TG28Policy.h"
#import "TGSidebarQuery5318.h"
#import "TGFolderQuery5318.h"
#import "TGAppearance.h"
#import "TGKeyboardWork.h"
#import "TGLocalCache.h"
#import "TGReadState.h"
#include "TG49ReadPolicy.h"
#include <math.h>
#import "TGUpdateService.h"
#import "TGChatAvatarService.h"
#import <QuartzCore/QuartzCore.h>
#import "TGChatsController.h"
#import "TGDialogsService.h"
#import "TGConversationController.h"
#import "TGForum.h"
#import "TGChatCell.h"
#import "TGBotService.h"
#import "TGOrganization.h"
#import "TGChatManagement53119.h"
#import "TGManagement53126.h"
#import "TGSearch53123.h"
#include "TGFolderPresentation.h"
#include "auth_store.h"

// Native text input; the leading accessory and text origin never depend on focus.
@interface TGFixedChatSearchField : UITextField
@end
@implementation TGFixedChatSearchField
- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event {
    BOOL wasFocused=self.isFirstResponder;
    UITouch *touch=[touches anyObject];
    BOOL inside=touch&&CGRectContainsPoint(self.bounds,[touch locationInView:self]);
    CFTimeInterval start=CACurrentMediaTime();
    if(!wasFocused&&inside)TGPerfBegin(@"search_tap");
    [super touchesEnded:touches withEvent:event];
    if(!wasFocused&&inside&&self.window&&self.enabled&&!self.isFirstResponder)[self becomeFirstResponder];
    if(!wasFocused&&inside){TGPerfMetric(@"search_responder_ms",(CACurrentMediaTime()-start)*1000);TGPerfMetric(@"search_focused",self.isFirstResponder?1:0);}
}
- (CGRect)textRectForBounds:(CGRect)b {return CGRectMake(30,0,MAX(0,CGRectGetWidth(b)-60),CGRectGetHeight(b));}
- (CGRect)editingRectForBounds:(CGRect)b {return [self textRectForBounds:b];}
- (CGRect)placeholderRectForBounds:(CGRect)b {return [self textRectForBounds:b];}
@end
static void TGFixedSearchTheme(TGFixedChatSearchField *f) {
    if(!f)return;
    TGThemeField(f);
    UIColor *color=TGThemeColor(@"secondary");
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(18,18),NO,0);
    UIBezierPath *p=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(2,2,10,10)];p.lineWidth=1.4;[color setStroke];[p stroke];
    p=[UIBezierPath bezierPath];[p moveToPoint:CGPointMake(11,11)];[p addLineToPoint:CGPointMake(16,16)];p.lineWidth=1.4;[p stroke];
    UIImage *icon=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();
    UIImageView *v=(UIImageView *)f.leftView;v.image=icon;
}
// Buttons must relinquish a touch when the horizontal scroll view starts dragging.
@interface TG29FolderScroll : UIScrollView
@end
@implementation TG29FolderScroll
- (BOOL)touchesShouldCancelInContentView:(UIView *)view {
    return YES;
}
@end
// Stable folder tab identity; labels and underline survive badge refreshes.
@interface TG28FolderButton : UIButton
@property(nonatomic,strong) NSNumber *folderID;
@property(nonatomic,strong) UILabel *badge;
@property(nonatomic,strong) UIView *underline;
@end
@implementation TG28FolderButton
@end
@interface TGChatsController () <UITextFieldDelegate, TGPerfFPSObserver, UIGestureRecognizerDelegate>
@property(nonatomic,strong) TGFixedChatSearchField *tgSearchBar;
@property(nonatomic,strong) UIView *tgHeader;
@property(nonatomic,strong) UIButton *tgOrganizationButton,*tg23MessageSearchButton;
@property(nonatomic,strong) TGContextMenu *tg27FolderMenu;
@property(nonatomic) BOOL tg46ReadAllBusy;
@property(nonatomic,copy) NSDictionary *tg49ReadOverlay;
@property(nonatomic,strong) NSMutableSet *tg50ReadVisualKeys;
@property(nonatomic) BOOL tg50ReadVisualScheduled;
- (void)tg50FlushReadVisuals;
- (NSDictionary *)tg49DisplayReadRow:(NSDictionary *)row;
@property(nonatomic,strong) UIScrollView *tgFolderTabs;
@property(nonatomic,strong) NSMutableDictionary *tg28FolderButtons;
@property(nonatomic,strong) UILongPressGestureRecognizer *tg28FolderGesture,*tg28ChatGesture;
@property(nonatomic,strong) NSNumber *tg28PressedFolderID;
@property(nonatomic,strong) NSArray *tgServerFolders;
@property(nonatomic,strong) NSDictionary *tgActiveFilter;
@property(nonatomic,strong) NSArray *tgFilteredRows;
@property(nonatomic,copy) NSString *tgFolderSlot;
@property(nonatomic) BOOL tgFoldersBusy;
@property(nonatomic) BOOL tgFoldersRefreshPending;
@property(nonatomic) BOOL tgFolderIndexComplete;
@property(nonatomic) CFTimeInterval tgFoldersNext;
@property(nonatomic) BOOL tgFolderRowsDirty;
@property(nonatomic) CFTimeInterval tgFolderRowsNext;
@property(nonatomic,copy) NSString *tgFolderCacheKey;
@property(nonatomic,strong) NSDictionary *tgFolderBadges;
@property(nonatomic) CFTimeInterval tgFolderBadgeNext;
- (void)tgPersistFolders;
- (void)tgUpdateFolderBadges;
- (void)tgRevealActiveTab;
- (NSArray *)tgDisplayedRows;
- (void)tgUpdateFolderRows;
- (void)tgRefreshFolderDefinitions;
- (void)tgRenderFolderTabs;
- (void)tgSelectFilter:(NSDictionary *)filter;
- (BOOL)tgFolderAccountValid;
@property(nonatomic,strong) UIView *tgOldHeader;
@property(nonatomic,strong) NSMutableArray *tgFullRows;
@property(nonatomic,strong) NSMutableDictionary *tgKnownRows;
@property(nonatomic) NSUInteger tgIndexRevision;
@property(nonatomic) NSUInteger tgSearchRevision;
@property(nonatomic) NSUInteger tgSearchAppliedGeneration;
@property(nonatomic) NSUInteger tgSearchAppliedRevision;
@property(nonatomic) BOOL tgSearchBusy;
@property(nonatomic) BOOL tgBadgeBusy;
@property(nonatomic) BOOL tgFolderWorkBusy;
@property(nonatomic) NSUInteger tgFolderWorkToken;
@property(nonatomic) BOOL tgSearchScheduled;
- (void)tgScheduleSearchIfNeeded;
- (void)tgScheduleFolderRows;
- (void)tgCommitFolderRows:(NSArray *)next;
@property(nonatomic) BOOL tgSearchHasApplied;
@property(nonatomic,strong) dispatch_queue_t tgSearchQueue;
@property(nonatomic,strong) dispatch_queue_t tgBadgeQueue;
- (NSDictionary *)tgRememberRow:(NSDictionary *)row;
- (void)tgIndexChanged;
@property(nonatomic,copy) NSString *tgQuery;
@property(nonatomic,strong) NSArray *tgGlobalRows;
@property(nonatomic) NSUInteger tgGlobalGeneration;
@property(nonatomic) BOOL tgGlobalBusy;
@property(nonatomic) BOOL tgGlobalPending;
@property(nonatomic,copy) NSString *tgGlobalSlot;
- (void)tgGlobalSchedule;
- (void)tgGlobalRun;
@property(nonatomic,assign) BOOL tgArchiveKnown;
@property(nonatomic,assign) BOOL tgArchiveExists;
@property(nonatomic,assign) BOOL tgArchiveBusy;
@property(nonatomic,assign) CFTimeInterval tgArchiveChecked;
@property(nonatomic,assign) BOOL tgOfflineRows;
@property(nonatomic,assign) NSUInteger tgCacheTick;
@property(nonatomic,assign) CGPoint tgSearchOffset;
@property(nonatomic,strong) NSArray *tgLastSavedRows;
@property(nonatomic,strong) NSMutableDictionary *tgIndexRows;
@property(nonatomic,strong) NSMutableSet *tgIndexCursors;
@property(nonatomic,strong) NSDictionary *tgIndexCursor;
@property(nonatomic,assign) NSInteger tgIndexFolder;
@property(nonatomic,assign) BOOL tgIndexActive;
@property(nonatomic,assign) BOOL tgIndexBusy;
@property(nonatomic,assign) CFTimeInterval tgForegroundUntil;
@property(nonatomic) NSUInteger tg19RouteToken;
@property(nonatomic) BOOL tg19RoutePending;
- (void)tg19RouteDialog:(NSDictionary *)row;
@property(nonatomic,assign) CFTimeInterval tgIndexNext;

@property(nonatomic, copy) NSString *tgSelectedPeerKey;
@property(nonatomic,assign) BOOL updateDirty;
@property(nonatomic,assign) BOOL updateBusy;
@property(nonatomic,assign) NSUInteger updateTicks;
@property(nonatomic,strong) NSMutableSet *pendingAvatars;
@property(nonatomic,strong) NSMutableSet *failedAvatars;
@property(nonatomic,strong) NSTimer *tgMaintenanceTimer;
@property(nonatomic) CFTimeInterval tgAvatarRetryAt;

@property(nonatomic, assign)
    CFTimeInterval fpsStart;
@property(nonatomic) CFTimeInterval tg28FrameLast,tg28FrameWorst;
@property(nonatomic) NSUInteger tg28FrameDrops;

@property(nonatomic, assign)
    NSUInteger fpsFrames;

@property(nonatomic, strong)
    UILabel *fpsLabel;


@property(nonatomic, strong)
    NSMutableArray *dialogs;

@property(nonatomic, strong)
    NSMutableSet *seenPeers;

@property(nonatomic, strong)
    NSMutableSet *seenCursors;

@property(nonatomic, strong)
    NSDictionary *cursor;

@property(nonatomic, strong)
    UILabel *stateLabel;

@property(nonatomic, strong)
    UIButton *footerButton;

@property(nonatomic, strong)
    UISegmentedControl *folderControl;

@property(nonatomic, assign)
    BOOL loading;

@property(nonatomic, assign)
    BOOL hasMore;

@property(nonatomic, assign)
    BOOL failed;

@property(nonatomic, assign)
    NSUInteger generation;

@property(nonatomic, assign)
    NSUInteger serverTotal;

@property(nonatomic, assign)
    NSUInteger folder;

@property(nonatomic) BOOL tg53119Busy;
@property(nonatomic) NSUInteger tg53119Epoch;
@property(nonatomic) NSUInteger tgAppearanceRevision;
@property(nonatomic) CFTimeInterval tgKeyboardQuietUntil;
@property(nonatomic) CFTimeInterval tgKeyboardProfileStart;
@property(nonatomic) CFTimeInterval tgKeyboardLastFrame;
@property(nonatomic) CFTimeInterval tgKeyboardMaxGap;
@property(nonatomic) NSUInteger tgKeyboardSamples;
@property(nonatomic) NSUInteger tgKeyboardSlowFrames;
- (BOOL)tgKeyboardQuiet;
- (void)tgKeyboardFrame:(NSNotification *)note;
- (void)tgApplySearchImpl;
@end

static inline void TG111SidebarReload(UITableView *table) { double start=TGPerfEnabled()?CACurrentMediaTime():0; TGPerfCountReload(); [table reloadData]; if(start)TGPerfMetric(@"sidebar_table_reload_ms",(CACurrentMediaTime()-start)*1000); }
@implementation TGChatsController
- (void)tgApplyAppearance{TGThemeApplyChrome(self);NSUInteger revision=TGThemeRevision();if(self.tgAppearanceRevision==revision)return;self.tgAppearanceRevision=revision;TGThemeTable(self.tableView);self.tableView.rowHeight=TGThemeDensity();self.fpsLabel.hidden=!TGThemeFPS();[self fpsReset];TGFixedSearchTheme(self.tgSearchBar);self.tg23MessageSearchButton.tintColor=TGThemeColor(@"accent");self.tgHeader.backgroundColor=TGThemeColor(@"group");self.stateLabel.textColor=TGThemeColor(@"secondary");[self tgRenderFolderTabs];TG111SidebarReload(self.tableView);}


- (void)viewDidLoad
{
    [super viewDidLoad];TGPerfBegin(@"sidebar_load");

    self.title = @"Chats";
    self.pendingAvatars = [NSMutableSet set];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgUpdate:) name:TGUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg27FoldersChanged:) name:TG27FoldersChanged object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg53119ContactsChanged:) name:TGCMContactsChanged object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg24DialogChanged:) name:TG24DialogChanged object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgReadChanged:) name:TGReadStateNotification object:nil];
    self.failedAvatars = [NSMutableSet set];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgKeyboardFrame:) name:UIKeyboardWillChangeFrameNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgKeyboardFrame:) name:UIKeyboardWillHideNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tgKeyboardDidShow:) name:UIKeyboardDidShowNotification object:nil];

    self.clearsSelectionOnViewWillAppear = NO;

    self.tableView.allowsSelection = YES;
    self.tableView.allowsMultipleSelection = NO;
    self.tableView.delaysContentTouches = NO;
    UILongPressGestureRecognizer *manage=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(tg24LongPress:)];manage.minimumPressDuration=.32;manage.allowableMovement=8;manage.delaysTouchesBegan=NO;manage.delaysTouchesEnded=NO;
    manage.delegate=self;self.tg28ChatGesture=manage;[self.tableView addGestureRecognizer:manage];


    self.tableView.opaque = YES;

    self.tableView.estimatedRowHeight = 0;

    self.fpsLabel =
        [[UILabel alloc]
            initWithFrame:
                CGRectMake(0, 0, 55, 24)];

    self.fpsLabel.font =
        [UIFont boldSystemFontOfSize:12];

    self.fpsLabel.textColor =
        [UIColor colorWithRed:.10
                        green:.60
                         blue:.30 alpha:1];

    self.fpsLabel.text = @"FPS --";

    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc]
            initWithCustomView:self.fpsLabel];


    self.dialogs =
        [NSMutableArray array];

    self.seenPeers =
        [NSMutableSet set];

    self.seenCursors =
        [NSMutableSet set];

    self.tableView.rowHeight = 76;

    self.tableView.separatorInset =
        UIEdgeInsetsMake(0, 70, 0, 0);

    self.tableView.backgroundColor =
        [UIColor whiteColor];

    [self.tableView
        registerClass:[TGChatCell class]
        forCellReuseIdentifier:@"Dialog"];

    self.folderControl =
        [[UISegmentedControl alloc]
            initWithItems:@[
                @"Chats",
                @"Archive"
            ]];

    self.folderControl.selectedSegmentIndex = 0;

    [self.folderControl
        addTarget:self
        action:@selector(folderChanged)
        forControlEvents:
            UIControlEventValueChanged];

    UIView *header =
        [[UIView alloc]
            initWithFrame:
                CGRectMake(0, 0, 320, 46)];

    self.folderControl.frame =
        CGRectMake(10, 8, 300, 30);

    self.folderControl.autoresizingMask =
        UIViewAutoresizingFlexibleWidth;

    [header addSubview:self.folderControl];

    self.tableView.tableHeaderView = header;

    self.stateLabel =
        [[UILabel alloc] init];

    self.stateLabel.numberOfLines = 0;

    self.stateLabel.textAlignment =
        NSTextAlignmentCenter;

    self.stateLabel.textColor =
        [UIColor grayColor];

    self.stateLabel.font =
        [UIFont systemFontOfSize:14];

    self.tableView.backgroundView =
        self.stateLabel;

    self.footerButton =
        [UIButton
            buttonWithType:UIButtonTypeSystem];

    self.footerButton.frame =
        CGRectMake(0, 0, 320, 52);

    [self.footerButton
        addTarget:self
        action:@selector(loadNextPage)
        forControlEvents:
            UIControlEventTouchUpInside];

    self.tableView.tableFooterView =
        self.footerButton;

    self.refreshControl =
        [[UIRefreshControl alloc] init];

    [self.refreshControl
        addTarget:self
        action:@selector(reloadDialogs)
        forControlEvents:
            UIControlEventValueChanged];

    self.navigationItem.rightBarButtonItems = @[
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCompose target:self action:@selector(tg53119Contacts)],
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(reloadDialogs)]
    ];

    [self reloadDialogs];
    [self tgSetupNavigation];
}


- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];[self tgApplyAppearance];[self tgRefreshFolderDefinitions];

    [self fpsReset];

    if (!self.tgMaintenanceTimer) {
        self.tgMaintenanceTimer=[NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(tgMaintenanceTick:) userInfo:nil repeats:YES];
    }
    [self requestVisibleAvatars];
    TGPerfAttachFPS(self);
}

- (void)viewWillDisappear:(BOOL)animated
{
    [self.tg27FolderMenu dismiss];self.tg27FolderMenu=nil;TG24CancelPendingManagement(self);[super viewWillDisappear:animated];
    self.tg19RouteToken++;self.tg19RoutePending=NO;

    [self.tgMaintenanceTimer invalidate];self.tgMaintenanceTimer=nil;
    TGPerfDetachFPS(self);
    self.tgKeyboardProfileStart=0;self.tgKeyboardLastFrame=0;self.tgKeyboardQuietUntil=0;
}

- (void)tgKeyboardDidShow:(NSNotification *)note {(void)note;if(self.tgSearchBar.isFirstResponder)TGPerfBegin(@"search_keyboard_did_show");}
- (BOOL)tgKeyboardQuiet {return CACurrentMediaTime()<self.tgKeyboardQuietUntil;}
- (void)tgKeyboardFrame:(NSNotification *)note {
    if(!self.isViewLoaded||!self.view.window)return;
    TGPerfBegin(@"sidebar_keyboard");
    CFTimeInterval now=CACurrentMediaTime();
    NSTimeInterval duration=[note.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    if(!isfinite(duration))duration=0;
    self.tgKeyboardQuietUntil=MAX(self.tgKeyboardQuietUntil,now+MIN(1.0,MAX(0,duration))+.08);
    if(!self.tgKeyboardProfileStart&&TGThemeFPS()&&TGPerfEnabled()){self.tgKeyboardProfileStart=now;self.tgKeyboardLastFrame=0;self.tgKeyboardMaxGap=0;self.tgKeyboardSamples=0;self.tgKeyboardSlowFrames=0;}
}
- (void)fpsReset {self.fpsStart=0;self.fpsFrames=0;self.tg28FrameLast=0;self.tg28FrameWorst=0;self.tg28FrameDrops=0;self.tgKeyboardProfileStart=0;self.tgKeyboardLastFrame=0;}
- (void)fpsTick:(CADisplayLink *)link
{
    if(self.tgKeyboardProfileStart){
        if(self.tgKeyboardLastFrame){CFTimeInterval gap=link.timestamp-self.tgKeyboardLastFrame;if(gap>0){self.tgKeyboardSamples++;self.tgKeyboardMaxGap=MAX(self.tgKeyboardMaxGap,gap);if(gap>.025)self.tgKeyboardSlowFrames++;}}
        self.tgKeyboardLastFrame=link.timestamp;
        if(![self tgKeyboardQuiet]){TGPerfMetric(@"sidebar_keyboard_samples",self.tgKeyboardSamples);TGPerfMetric(@"sidebar_keyboard_slow_gt25ms",self.tgKeyboardSlowFrames);TGPerfMetric(@"sidebar_keyboard_max_gap_ms",self.tgKeyboardMaxGap*1000);TGPerfMetric(@"sidebar_keyboard_elapsed_ms",(CACurrentMediaTime()-self.tgKeyboardProfileStart)*1000);self.tgKeyboardProfileStart=0;self.tgKeyboardLastFrame=0;}
    }
    if(self.tg28FrameLast){CFTimeInterval gap=link.timestamp-self.tg28FrameLast;if(gap>0){self.tg28FrameWorst=MAX(self.tg28FrameWorst,gap);self.tg28FrameDrops+=TGPerfDropped(gap,link.duration);}}self.tg28FrameLast=link.timestamp;
    if (!self.fpsStart) {

        self.fpsStart = link.timestamp;
        self.fpsFrames = 0;

        return;
    }

    self.fpsFrames++;

    CFTimeInterval elapsed =
        link.timestamp - self.fpsStart;

    if (elapsed < 1.0)
        return;

    double fps =
        self.fpsFrames / elapsed;

    self.fpsLabel.text =
        [NSString stringWithFormat:
            @"%.0f FPS", fps];

    self.fpsLabel.textColor =
        !TG28FrameNeedsAttention(fps,self.tg28FrameWorst*1000)
        ? [UIColor colorWithRed:.10
                          green:.60
                           blue:.30 alpha:1]
        : [UIColor orangeColor];

    self.fpsLabel.accessibilityValue=[NSString stringWithFormat:@"Worst %.1f ms, estimated dropped %lu",self.tg28FrameWorst*1000,(unsigned long)self.tg28FrameDrops];
    if(TGPerfEnabled()){TGPerfMetric(@"fps_window_worst_ms",self.tg28FrameWorst*1000);TGPerfMetric(@"fps_window_dropped_est",self.tg28FrameDrops);}
    self.tg28FrameWorst=0;self.tg28FrameDrops=0;
    self.fpsStart = link.timestamp;
    self.fpsFrames = 0;
}

- (void)tgMaintenanceTick:(NSTimer *)timer {
    (void)timer;if(!self.view.window||[self tgKeyboardQuiet])return;
    if(CACurrentMediaTime()>=self.tgAvatarRetryAt){[self.failedAvatars removeAllObjects];self.tgAvatarRetryAt=CACurrentMediaTime()+30;}
    BOOL measure=TGPerfEnabled();double t=measure?CACurrentMediaTime():0;
    [self tgNavigationTick];if(measure){TGPerfMetric(@"maintenance_navigation_ms",(CACurrentMediaTime()-t)*1000);t=CACurrentMediaTime();}
    [self tgRefreshDialogs];if(measure){TGPerfMetric(@"maintenance_refresh_ms",(CACurrentMediaTime()-t)*1000);t=CACurrentMediaTime();}
    [self requestVisibleAvatars];if(measure)TGPerfMetric(@"maintenance_avatars_ms",(CACurrentMediaTime()-t)*1000);
}


- (void)tgReadChanged:(NSNotification *)note {
    NSString *key=note.object;if(!key.length||![self tgFolderAccountValid])return;
    if(![note.userInfo[@"visualOnly"] boolValue]){
    NSMutableArray *visible=self.dialogs,*full=self.tgFullRows;
    for(NSUInteger pass=0;pass<2;pass++){
        NSMutableArray *rows=pass?full:visible;
        if(pass&&full==visible)break;
        for(NSUInteger i=0;i<rows.count;i++){NSDictionary *r=rows[i];if([r[@"peerKey"] isEqual:key]){NSDictionary *merged=TGReadMerge(r);if(merged!=r)rows[i]=merged;}}
    }
    if(self.tgFilteredRows){NSMutableArray *updated=nil;
        for(NSUInteger i=0;i<self.tgFilteredRows.count;i++){NSDictionary *r=self.tgFilteredRows[i];if([r[@"peerKey"] isEqual:key]){NSDictionary *merged=TGReadMerge(r);if(merged!=r){if(!updated)updated=[self.tgFilteredRows mutableCopy];updated[i]=merged;}}}
        if(updated)self.tgFilteredRows=[updated copy];
    }
    NSDictionary *known=self.tgKnownRows[key];if(known)[self tgRememberRow:known];
    NSDictionary *indexed=self.tgIndexRows[key];if(indexed){NSDictionary *merged=TGReadMerge(indexed);if(merged!=indexed)self.tgIndexRows[key]=TG18ImmutableDialogRow(merged);}
    }
    // Authoritative rows remain synchronous; only cell reconfiguration is coalesced.
    if(!self.tg50ReadVisualKeys)self.tg50ReadVisualKeys=[NSMutableSet new];
    [self.tg50ReadVisualKeys addObject:key];
    if(self.tg50ReadVisualScheduled)return;
    self.tg50ReadVisualScheduled=YES;
    __weak TGChatsController *weakSelf=self;
    dispatch_async(dispatch_get_main_queue(),^{[weakSelf tg50FlushReadVisuals];});
}
- (void)tg50FlushReadVisuals {
    self.tg50ReadVisualScheduled=NO;
    NSSet *keys=self.tg50ReadVisualKeys;self.tg50ReadVisualKeys=nil;
    if(!keys.count||![self tgFolderAccountValid]||!self.isViewLoaded||!self.view.window)return;
    CFTimeInterval start=CACurrentMediaTime();
    NSArray *rows=[self tgDisplayedRows];
    for(NSIndexPath *path in self.tableView.indexPathsForVisibleRows){
        if(path.row<0||path.row>=(NSInteger)rows.count)continue;
        NSDictionary *row=rows[path.row];NSString *key=row[@"peerKey"];
        if(!key||![keys containsObject:key])continue;
        TGChatCell *cell=(TGChatCell *)[self.tableView cellForRowAtIndexPath:path];
        [cell configure:[self tg49DisplayReadRow:row]];
        [cell tgSetPersistentSelected:[self.tgSelectedPeerKey isEqual:key]];
    }
    TGPerfMetric(@"sidebar_read_batch_keys",keys.count);
    TGPerfMetric(@"sidebar_read_batch_ms",(CACurrentMediaTime()-start)*1000);
}
- (void)tgUpdate:(NSNotification *)note {
    self.updateTicks++;
    if ([note.userInfo[@"changed"] boolValue] || self.updateTicks % 3 == 0) self.updateDirty=YES;
    [self tgRefreshDialogs];
}
- (void)tgRefreshDialogs {
    if (self.tg53119Busy || self.tableView.editing || [self tgKeyboardQuiet] || CACurrentMediaTime()<self.tgForegroundUntil || self.tgFullRows || self.tgOfflineRows) return;
    if (!self.updateDirty || self.updateBusy || self.loading || !self.view.window || !self.dialogs.count || self.tableView.dragging || self.tableView.decelerating) return;
    self.updateDirty=NO;self.updateBusy=YES;
    NSUInteger generation=self.generation;
    __weak TGChatsController *weakSelf=self;
    [TGDialogsService fetchPageAfter:nil folder:self.folder completion:^(NSArray *rows,NSDictionary *cursor,BOOL more,NSUInteger total,NSString *error){
        (void)cursor;(void)more;(void)total;
        TGChatsController *c=weakSelf;if(!c)return;c.updateBusy=NO;
        if(generation!=c.generation||![c tgFolderAccountValid])return;
        if(error||!rows||c.loading||[c tgKeyboardQuiet]||c.tableView.dragging||c.tableView.decelerating){c.updateDirty=YES;return;}
        NSMutableArray *merged=[NSMutableArray array];NSMutableSet *seen=[NSMutableSet set];
        for(NSArray *source in @[rows,c.dialogs])for(NSDictionary *row in source){NSString *key=row[@"peerKey"];if(key&&![seen containsObject:key]){[seen addObject:key];[merged addObject:row];}}
        if([merged isEqualToArray:c.dialogs])return;
        NSString *selectedKey=c.tgSelectedPeerKey;
        CGPoint offset=c.tableView.contentOffset;
        // Fixed-height rows: retain existing cells when peer order is unchanged.
        NSArray *previous=c.dialogs;
        BOOL stable=previous.count==merged.count;
        if(stable)for(NSUInteger i=0;i<merged.count;i++){if(![previous[i][@"peerKey"] isEqual:merged[i][@"peerKey"]]){stable=NO;break;}}
        c.dialogs=merged;c.seenPeers=seen;
        for(NSDictionary *row in rows)if(row[@"peerKey"])[c tgRememberRow:row];
        c.tgFolderRowsDirty=YES;
        if(c.tgActiveFilter){[c tgUpdateFolderRows];[c requestVisibleAvatars];return;}
        if(stable && [c.tableView numberOfRowsInSection:0]==(NSInteger)merged.count){
            for(NSIndexPath *p in c.tableView.indexPathsForVisibleRows){
                if(p.row>=(NSInteger)merged.count||[previous[p.row] isEqual:merged[p.row]])continue;
                TGChatCell *cell=(TGChatCell *)[c.tableView cellForRowAtIndexPath:p];
                [cell configure:[c tg49DisplayReadRow:merged[p.row]]];[cell tgSetPersistentSelected:[selectedKey isEqual:merged[p.row][@"peerKey"]]];
            }
        }else{TG111SidebarReload(c.tableView);[c.tableView setContentOffset:offset animated:NO];}
        if(selectedKey)for(NSUInteger i=0;i<merged.count;i++)if([merged[i][@"peerKey"] isEqualToString:selectedKey]){[c.tableView selectRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0] animated:NO scrollPosition:UITableViewScrollPositionNone];break;}
        [c requestVisibleAvatars];
    }];
}

- (void)requestVisibleAvatars
{
    if ([self tgKeyboardQuiet] || CACurrentMediaTime()<self.tgForegroundUntil || !self.view.window || self.loading || self.tableView.dragging || self.tableView.decelerating || self.pendingAvatars.count >= 2) return;
    for (NSIndexPath *path in self.tableView.indexPathsForVisibleRows) {
        if (path.row >= (NSInteger)[self tgDisplayedRows].count) continue;
        NSDictionary *row = [self tgDisplayedRows][path.row];
        NSString *key = [TGChatAvatarService keyForRow:row];
        if (!key || [self.pendingAvatars containsObject:key] || [self.failedAvatars containsObject:key]) continue;
        UIImage *cached = [TGChatAvatarService cachedAvatarForRow:row];
        TGChatCell *cell = (TGChatCell *)[self.tableView cellForRowAtIndexPath:path];
        if (cached) { [cell applyRealAvatar:cached forKey:key]; continue; }
        [self.pendingAvatars addObject:key];
        __weak TGChatsController *weakSelf = self;
        [TGChatAvatarService fetchAvatarForRow:row completion:^(UIImage *image){
            TGChatsController *c = weakSelf;
            if (!c) return;
            [c.pendingAvatars removeObject:key];
            if (!image) [c.failedAvatars addObject:key];
            for (TGChatCell *visible in c.tableView.visibleCells) [visible applyRealAvatar:image forKey:key];
            [c requestVisibleAvatars];
        }];
        if (self.pendingAvatars.count >= 2) break;
    }
}

- (void)folderChanged
{
    self.tgActiveFilter=nil;self.tgFilteredRows=nil;
    self.folder=self.folderControl.selectedSegmentIndex;
    [self tgPersistFolders];[self tgRenderFolderTabs];

    [self reloadDialogs];
}

- (void)reloadDialogs
{
    [self tgEndSearch]; self.tgOfflineRows=NO;
    self.tgFoldersNext=0;[self tgRefreshFolderDefinitions];
    [self.failedAvatars removeAllObjects];
    self.generation++;

    self.loading = NO;
    self.failed = NO;
    self.hasMore = YES;
    self.cursor = nil;
    self.serverTotal = 0;

    [self.dialogs removeAllObjects];
    [self.seenPeers removeAllObjects];
    [self.seenCursors removeAllObjects];

    TG111SidebarReload(self.tableView);

    self.stateLabel.text =
        @"Loading Telegram chats...";
    self.tgFolderRowsDirty=YES;[self tgUpdateFolderRows];

    NSUInteger cacheGeneration=self.generation;__weak TGChatsController *weak=self;
    if(!self.folder)TGCacheRead(@"dialogs:main",^(NSArray *rows){
        TGChatsController *c=weak;if(!c||cacheGeneration!=c.generation||![c tgFolderAccountValid]||c.dialogs.count||c.folder||c.tgFullRows||!rows.count||(!c.loading&&!c.failed))return;
        c.tgOfflineRows=YES;c.dialogs=[rows mutableCopy];for(NSDictionary *row in rows)if(row[@"peerKey"]&&!c.tgKnownRows[row[@"peerKey"]])[c tgRememberRow:row];
        c.stateLabel.text=@"";c.tgFolderRowsDirty=YES;[c tgUpdateFolderRows];TG111SidebarReload(c.tableView);[c updateFooter];
    });
    [self loadNextPage];
}

- (void)updateFooter
{
    if(self.tgActiveFilter&&!self.tgFullRows){
        NSString *status=self.tgFolderIndexComplete? [NSString stringWithFormat:@"%lu chats · indexed",(unsigned long)self.tgFilteredRows.count]:[NSString stringWithFormat:@"%lu chats · syncing…",(unsigned long)self.tgFilteredRows.count];
        [self.footerButton setTitle:status forState:UIControlStateNormal];
        [self.footerButton setTitleColor:TGThemeColor(@"secondary") forState:UIControlStateDisabled];self.footerButton.enabled=NO;return;
    }
    NSString *title;

    if (self.loading) {

        title = @"Loading more...";

    } else if (self.failed) {

        title = @"Load failed — tap to retry";

    } else if (self.hasMore) {

        if (self.serverTotal > 0) {

            title = [NSString stringWithFormat:
                @"%lu / %lu loaded · Load more",
                (unsigned long)self.dialogs.count,
                (unsigned long)self.serverTotal];

        } else {

            title = [NSString stringWithFormat:
                @"%lu loaded · Load more",
                (unsigned long)self.dialogs.count];
        }

    } else {

        title = [NSString stringWithFormat:
            @"%lu chats loaded",
            (unsigned long)self.dialogs.count];
    }

    [self.footerButton
        setTitle:title
        forState:UIControlStateNormal];

    self.footerButton.enabled =
        !self.loading &&
        (self.hasMore || self.failed);
}

- (void)loadNextPage
{
    if (self.tgFullRows) return;
    if(self.tgOfflineRows&&!self.loading){[self reloadDialogs];return;}
    if (self.loading)
        return;

    if (!self.hasMore && self.failed) {
        [self reloadDialogs];
        return;
    }

    if (!self.hasMore)
        return;

    self.loading = YES;
    self.failed = NO;

    [self updateFooter];

    NSUInteger generation = self.generation;

    __weak TGChatsController *weakSelf = self;

    [TGDialogsService
        fetchVisiblePageAfter:self.cursor
        folder:self.folder
        completion:^(
            NSArray *rows,
            NSDictionary *nextCursor,
            BOOL hasMore,
            NSUInteger total,
            NSString *error
        ) {

            TGKeyboardApplyWhenQuiet(^BOOL{TGChatsController *c=weakSelf;return c&&generation==c.generation&&[c tgFolderAccountValid]&&[c tgKeyboardQuiet];}, ^{
            TGChatsController *controller =
                weakSelf;

            if (!controller ||
                generation != controller.generation || ![controller tgFolderAccountValid])
                return;

            controller.loading = NO;

            [controller.refreshControl endRefreshing];

            if (error || !rows) {

                controller.failed = YES;

                if (!controller.dialogs.count) {

                    controller.stateLabel.text =
                        error ?: @"Unable to load chats";
                }

                NSLog(
                    @"[Pagination] %@",
                    error
                );

                [controller updateFooter];
                return;
            }

            BOOL replacingCache=controller.tgOfflineRows;controller.tgOfflineRows=NO;
            if(replacingCache){[controller.dialogs removeAllObjects];[controller.seenPeers removeAllObjects];}
            controller.serverTotal = total;

            NSMutableArray *newPaths =
                [NSMutableArray array];

            for (NSDictionary *row in rows) {

                NSString *key = row[@"peerKey"];

                if (!key ||
                    [controller.seenPeers
                        containsObject:key])
                    continue;

                [controller.seenPeers
                    addObject:key];

                NSIndexPath *path =
                    [NSIndexPath
                        indexPathForRow:
                            controller.dialogs.count
                        inSection:0];

                [controller.dialogs addObject:row];
                [controller tgRememberRow:row];
                [newPaths addObject:path];
            }

            if (hasMore && nextCursor) {

                NSString *signature =
                    [NSString stringWithFormat:
                        @"%@:%@:%@",
                        nextCursor[@"peerKey"],
                        nextCursor[@"topMessage"],
                        nextCursor[@"date"]];

                if ([controller.seenCursors
                    containsObject:signature]) {

                    controller.failed = YES;
                    controller.hasMore = NO;

                    NSLog(
                        @"[Pagination] Repeated cursor blocked"
                    );

                } else {

                    [controller.seenCursors
                        addObject:signature];

                    controller.cursor = nextCursor;
                    controller.hasMore = YES;
                }

            } else {

                controller.hasMore = NO;
            }

            controller.stateLabel.text =
                controller.dialogs.count
                ? @""
                : @"No chats";

            controller.title =
                [NSString stringWithFormat:
                    @"%@ (%lu)",
                    controller.folder
                    ? @"Archive" : @"Chats",
                    (unsigned long)
                        controller.dialogs.count];

            controller.tgFolderRowsDirty=YES;
            if(controller.tgActiveFilter){[controller tgUpdateFolderRows];}
            else if(replacingCache)TG111SidebarReload(controller.tableView);
            else if (newPaths.count) {

                [controller.tableView
                    insertRowsAtIndexPaths:newPaths
                    withRowAnimation:
                        UITableViewRowAnimationNone];
            }

            if(!controller.folder&&controller.dialogs.count)TGCacheWrite(@"dialogs:main",controller.dialogs);
            [controller updateFooter];

            NSLog(
                @"[Pagination] Unique=%lu total=%lu",
                (unsigned long)
                    controller.dialogs.count,
                (unsigned long)total
            );
            },CACurrentMediaTime()+2.0);
        }
    ];
}

- (void)tg53119ContactsChanged:(NSNotification *)note {
    if(![self tgFolderAccountValid]||![note.object isEqual:self.tgFolderSlot])return;
    self.tg53119Epoch++;self.tgIndexActive=NO;self.tgIndexBusy=NO;self.tgIndexRows=nil;self.tgIndexCursor=nil;self.tgIndexNext=0;self.tgFolderIndexComplete=NO;
    self.tgArchiveBusy=NO;self.tgArchiveChecked=0;self.updateDirty=YES;[self tgIndexChanged];
}
- (void)tg53119Contacts {
    if(self.tg53119Busy||![self tgFolderAccountValid])return;
    [self tgEndSearch];self.tg19RouteToken++;self.tg19RoutePending=NO;
    __weak TGChatsController *weak=self;
    TG80OpenCompose(self,self.tgFolderSlot,^(NSDictionary *row){
        [weak tgOpenContactDialog:row];
    });
}
- (void)tgOpenContactDialog:(NSDictionary *)row {
    (void)self.view; // Initialize the account-scoped sidebar if not loaded yet.
    if(![self tgFolderAccountValid]||!row[@"peerKey"])return;
    [self.tgSearchBar resignFirstResponder];[self tgEndSearch];
    self.tgSelectedPeerKey=row[@"peerKey"];
    NSArray *visibleRows=[self tgDisplayedRows];
    for(NSIndexPath *path in self.tableView.indexPathsForVisibleRows){
        if(path.row<0||path.row>=(NSInteger)visibleRows.count)continue;
        UITableViewCell *cell=[self.tableView cellForRowAtIndexPath:path];
        if([cell isKindOfClass:[TGChatCell class]])[(TGChatCell *)cell tgSetPersistentSelected:[visibleRows[path.row][@"peerKey"] isEqual:self.tgSelectedPeerKey]];
    }
    [self tg19RouteDialog:row];self.updateDirty=YES;self.tgIndexNext=0;
}
- (NSDictionary *)tg24RowAt:(NSIndexPath *)p {
    if(!p||self.tgOfflineRows||![self tgFolderAccountValid]||self.tableView.dragging||self.tableView.decelerating)return nil;
    NSArray *rows=[self tgDisplayedRows];if(p.row<0||p.row>=(NSInteger)rows.count)return nil;
    NSDictionary *row=rows[p.row];return row[@"peerKey"]?[row copy]:nil;
}
- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)p {
    (void)tableView;return [self tg24RowAt:p]!=nil;
}
- (void)tg24LongPress:(UILongPressGestureRecognizer *)g {
    if(g.state!=UIGestureRecognizerStateBegan||self.presentedViewController)return;
    NSIndexPath *p=[self.tableView indexPathForRowAtPoint:[g locationInView:self.tableView]];
    NSDictionary *row=[self tg24RowAt:p];if(row)TG25PresentAnchoredManagement(self,row,self.tgFolderSlot,[self.tableView cellForRowAtIndexPath:p],nil,nil);
}
- (void)tg24DialogChanged:(NSNotification *)note {
    if(![self tgFolderAccountValid]||![note.userInfo[@"slot"] isEqual:self.tgFolderSlot])return;
    NSString *key=note.object;if(![key isKindOfClass:[NSString class]])return;BOOL removed=[note.userInfo[@"removed"] boolValue];
    [self.tgKnownRows removeObjectForKey:key];[self.tgIndexRows removeObjectForKey:key];
    self.tg53119Epoch++;self.tgIndexActive=NO;self.tgIndexBusy=NO;self.tgIndexNext=0;self.tgIndexRows=nil;self.tgIndexCursor=nil;self.tgFolderIndexComplete=NO;self.tgFolderBadgeNext=0;
    self.tgArchiveBusy=NO;self.tgArchiveChecked=0;self.tgArchiveKnown=NO;self.tgArchiveExists=YES;
    self.tgCacheTick=1;self.tgLastSavedRows=nil;self.tgFolderRowsDirty=YES;
    if(removed){
        // Invalidate all visible row snapshots before search teardown restores its base.
        for(NSMutableArray *rows in @[self.dialogs?:[NSMutableArray array],self.tgFullRows?:[NSMutableArray array]]){
            NSIndexSet *matches=[rows indexesOfObjectsPassingTest:^BOOL(NSDictionary *r,NSUInteger i,BOOL *stop){(void)i;(void)stop;return [r[@"peerKey"] isEqual:key];}];[rows removeObjectsAtIndexes:matches];
        }
        if([self.tgSelectedPeerKey isEqual:key])self.tgSelectedPeerKey=nil;
        self.tg19RouteToken++;self.tg19RoutePending=NO;
    }
    [self tgIndexChanged];[self reloadDialogs];[self tgLayoutHeader];
}
- (NSArray *)tableView:(UITableView *)tableView editActionsForRowAtIndexPath:(NSIndexPath *)p {
    (void)tableView;NSDictionary *row=[self tg24RowAt:p];if(!row)return @[];__weak TGChatsController *weak=self;
    UITableViewRowAction *more=[UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:@"Manage" handler:^(UITableViewRowAction *action,NSIndexPath *path){(void)action;(void)path;TGChatsController *c=weak;if(!c)return;UIView *anchor=[c.tableView cellForRowAtIndexPath:path];[c.tableView setEditing:NO animated:YES];TG25PresentAnchoredManagement(c,row,c.tgFolderSlot,anchor,nil,nil);}];
    if([row[@"peer"][@"self"] boolValue]||[row[@"tgGlobalResult"] boolValue])return @[more];
    BOOL archived=[row[@"tgFolderArchive"] boolValue];UITableViewRowAction *archive=[UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:archived?@"Unarchive":@"Archive" handler:^(UITableViewRowAction *item,NSIndexPath *path){(void)item;(void)path;TGChatsController *c=weak;if(!c)return;UIView *anchor=[c.tableView cellForRowAtIndexPath:path];[c.tableView setEditing:NO animated:YES];TG25QuickAnchoredManagement(c,row,c.tgFolderSlot,anchor,archived?TGCMUnarchive:TGCMArchive);}];archive.backgroundColor=TGThemeColor(@"accent");
    if([row[@"peerKey"] hasPrefix:@"user:"]&&[row[@"topMessage"] unsignedIntValue]){
        UITableViewRowAction *remove=[UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleDestructive title:@"Delete" handler:^(UITableViewRowAction *item,NSIndexPath *path){(void)item;(void)path;TGChatsController *c=weak;if(!c)return;UIView *anchor=[c.tableView cellForRowAtIndexPath:path];[c.tableView setEditing:NO animated:YES];TG25QuickAnchoredManagement(c,row,c.tgFolderSlot,anchor,TGCMDeleteChat);}];
        return @[remove,archive,more];
    }
    return @[archive,more];
}
// iOS 8 UITableView editing hook, all destructive operations require confirmation.
- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)p {(void)tableView;(void)style;(void)p;}
- (NSInteger)tableView:
    (UITableView *)tableView
    numberOfRowsInSection:
        (NSInteger)section
{
    return [self tgDisplayedRows].count;
}

- (UITableViewCell *)tableView:
    (UITableView *)tableView
    cellForRowAtIndexPath:
        (NSIndexPath *)indexPath
{
    TGChatCell *cell =
        [tableView
            dequeueReusableCellWithIdentifier:
                @"Dialog"
            forIndexPath:indexPath];

    double start=TGPerfEnabled()?CACurrentMediaTime():0;
    [cell configure:
        [self tg49DisplayReadRow:[self tgDisplayedRows][indexPath.row]]];
    if(start){double ms=(CACurrentMediaTime()-start)*1000;if(ms>=2)TGPerfMetric(@"sidebar_cell_configure_slow_ms",ms);}
    return cell;
}

- (void)scrollViewDidScroll:
    (UIScrollView *)scrollView
{
    if(scrollView!=self.tableView)return;
    if (self.tgActiveFilter&&!self.tgFullRows)return;
    if (self.loading ||
        self.failed ||
        !self.hasMore ||
        ![self tgDisplayedRows].count)
        return;

    CGFloat remaining =
        scrollView.contentSize.height -
        scrollView.contentOffset.y -
        CGRectGetHeight(scrollView.bounds);

    if (remaining < 380)
        [self loadNextPage];
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    if(self.tgQuery.length&&(!self.tgSearchHasApplied||self.tgSearchAppliedGeneration!=self.tgGlobalGeneration))return nil;
    return indexPath;
}
- (void)tableView:
    (UITableView *)tableView
    didSelectRowAtIndexPath:
        (NSIndexPath *)indexPath
{
    NSUInteger routeToken=++self.tg19RouteToken;
    BOOL wasPending=self.tg19RoutePending;self.tg19RoutePending=NO;
    TGPerfBegin(@"chat_select");
    if(self.tgQuery.length&&(!self.tgSearchHasApplied||self.tgSearchAppliedGeneration!=self.tgGlobalGeneration))return;
    double selectStart=CACurrentMediaTime();
    if (indexPath.row >= 0 && indexPath.row < (NSInteger)[self tgDisplayedRows].count) {
        NSArray *visibleRows=[self tgDisplayedRows];NSString *previous=self.tgSelectedPeerKey;
        self.tgSelectedPeerKey=visibleRows[indexPath.row][@"peerKey"];
        for(NSIndexPath *visiblePath in tableView.indexPathsForVisibleRows){
            if(visiblePath.row>=(NSInteger)visibleRows.count)continue;
            NSString *key=visibleRows[visiblePath.row][@"peerKey"];
            if(![key isEqual:previous]&&![key isEqual:self.tgSelectedPeerKey])continue;
            TGChatCell *cell=(TGChatCell *)[tableView cellForRowAtIndexPath:visiblePath];
            [cell tgSetPersistentSelected:[key isEqual:self.tgSelectedPeerKey]];
        }
    }

    if(indexPath.row<0||indexPath.row>=(NSInteger)[self tgDisplayedRows].count)return;
    self.tgForegroundUntil=CACurrentMediaTime()+3;
    NSDictionary *row = [self tgDisplayedRows][indexPath.row];
    if([row[@"tgGlobalResult"] boolValue]&&(!self.tgGlobalSlot.length||tg_auth_store_disabled()||!tg_auth_store_matches(self.tgGlobalSlot.UTF8String)))return;
    TGPerfMetric(@"chat_select_input_ms",(CACurrentMediaTime()-selectStart)*1000);
    BOOL deferForSearchKeyboard=(self.tgSearchBar.isFirstResponder||wasPending)&&self.splitViewController&&!self.splitViewController.collapsed;
    [self.tgSearchBar resignFirstResponder];
    if(deferForSearchKeyboard&&!self.tgSearchBar.isFirstResponder){
        self.tg19RoutePending=YES;
        NSUInteger queryGeneration=self.tgGlobalGeneration;
        NSDictionary *snapshot=[row copy];
        CFTimeInterval requested=CACurrentMediaTime();
        __weak TGChatsController *weakSelf=self;
        // Let the native keyboard hide before constructing a second controller.
        // One pending route per tap; subsequent taps invalidate older routes.
        dispatch_async(dispatch_get_main_queue(),^{
            TGKeyboardApplyWhenQuiet(^BOOL{
                TGChatsController *c=weakSelf;
                return c&&c.tg19RouteToken==routeToken&&[c tgKeyboardQuiet];
            },^{
                TGChatsController *c=weakSelf;
                if(!c||c.tg19RouteToken!=routeToken)return;
                c.tg19RoutePending=NO;
                if(c.tgGlobalGeneration!=queryGeneration||!c.isViewLoaded||!c.view.window||c.tgSearchBar.isFirstResponder||![c tgFolderAccountValid]||![c.tgSelectedPeerKey isEqual:snapshot[@"peerKey"]]||c.presentedViewController||c.navigationController.topViewController!=c)return;
                TGPerfMetric(@"chat_select_keyboard_wait_ms",(CACurrentMediaTime()-requested)*1000);
                [c tg19RouteDialog:snapshot];
            },requested+.65);
        });
        TGPerfMetric(@"chat_select_deferred",1);
        return;
    }
    self.tg19RoutePending=NO;
    [self tg19RouteDialog:row];
}
- (void)tg19RouteDialog:(NSDictionary *)row {
    TG24CancelPendingManagement(self);double selectStart=CACurrentMediaTime();
    if(![self tgFolderAccountValid])return;
    if([row[@"tgGlobalResult"] boolValue]&&(!self.tgGlobalSlot.length||tg_auth_store_disabled()||!tg_auth_store_matches(self.tgGlobalSlot.UTF8String)))return;
    BOOL forum=TGForumIsDialog(row);
    if(forum&&![self tgFolderAccountValid])return;
    if(!forum&&self.splitViewController&&!self.splitViewController.collapsed&&[self tgFolderAccountValid]){
        UIViewController *detail=self.splitViewController.viewControllers.lastObject;
        if([detail isKindOfClass:[UINavigationController class]]){
            UINavigationController *nav=(UINavigationController *)detail;
            UIViewController *root=nav.viewControllers.firstObject;
            if(nav.viewControllers.count==1&&nav.topViewController==root&&root.isViewLoaded&&root.view.window&&!nav.presentedViewController&&!root.presentedViewController&&[root isKindOfClass:[TGConversationController class]]&&[(TGConversationController *)root tg96MatchesDialog:row]){TGPerfMetric(@"chat_select_reuse",1);[(TGConversationController *)root tg107RecoverVisibleHistory];return;}
        }
    }
    UIViewController *conversation = forum ? TGForumOpen(row) :
        [[TGConversationController alloc] initWithDialog:row];

    if (!conversation) return;
    TGPerfMetric(@"chat_select_prepare_ms",(CACurrentMediaTime()-selectStart)*1000);
    double routeStart=CACurrentMediaTime();
    if (self.splitViewController) {
        UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:conversation];

        [self.splitViewController
            showDetailViewController:navigation
            sender:self];

    } else {

        [self.navigationController
            pushViewController:conversation
            animated:YES];
    }
    TGPerfMetric(@"chat_select_route_ms",(CACurrentMediaTime()-routeStart)*1000);
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if ([cell isKindOfClass:[TGChatCell class]] && indexPath.row < (NSInteger)[self tgDisplayedRows].count) {
        [(TGChatCell *)cell tgSetPersistentSelected:[self.tgSelectedPeerKey isEqualToString:[self tgDisplayedRows][indexPath.row][@"peerKey"]]];
    }
}


- (void)tgSetupNavigation {
    self.tgKnownRows=[NSMutableDictionary dictionary];
    self.tgSearchQueue=dispatch_queue_create("legacy.sidebar.search",DISPATCH_QUEUE_SERIAL);
    self.tgBadgeQueue=dispatch_queue_create("legacy.sidebar.badges",DISPATCH_QUEUE_SERIAL);
    dispatch_set_target_queue(self.tgBadgeQueue,dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW,0));
    const char *raw=tg_auth_store_slot();self.tgFolderSlot=raw?[NSString stringWithUTF8String:raw]:nil;
    self.tgFolderTabs=[[TG29FolderScroll alloc]initWithFrame:CGRectZero];self.tgFolderTabs.showsHorizontalScrollIndicator=NO;self.tgFolderTabs.alwaysBounceHorizontal=NO;self.tgFolderTabs.directionalLockEnabled=YES;
    self.tgFolderTabs.delaysContentTouches=NO;self.tgFolderTabs.canCancelContentTouches=YES;
    self.tg28FolderButtons=[NSMutableDictionary new];
    self.tg28FolderGesture=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(tg27FolderPress:)];
    self.tg28FolderGesture.minimumPressDuration=.35;self.tg28FolderGesture.allowableMovement=10;
    self.tg28FolderGesture.cancelsTouchesInView=YES;self.tg28FolderGesture.delegate=self;
    [self.tgFolderTabs addGestureRecognizer:self.tg28FolderGesture];
    self.tgOldHeader=self.tableView.tableHeaderView;
    self.tgHeader=[[UIView alloc] initWithFrame:CGRectMake(0,0,320,88)];
    self.tgSearchBar=[[TGFixedChatSearchField alloc] initWithFrame:CGRectMake(8,9,304,26)];
    self.tgSearchBar.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    self.tgSearchBar.borderStyle=UITextBorderStyleNone;self.tgSearchBar.layer.cornerRadius=5;
    self.tgSearchBar.font=[UIFont systemFontOfSize:14];self.tgSearchBar.returnKeyType=UIReturnKeySearch;
    self.tgSearchBar.autocorrectionType=UITextAutocorrectionTypeNo;self.tgSearchBar.autocapitalizationType=UITextAutocapitalizationTypeNone;
    self.tgSearchBar.clearButtonMode=UITextFieldViewModeWhileEditing;
    UIImageView *icon=[[UIImageView alloc]initWithFrame:CGRectMake(0,0,28,26)];icon.contentMode=UIViewContentModeCenter;
    icon.userInteractionEnabled=NO;self.tgSearchBar.leftView=icon;self.tgSearchBar.leftViewMode=UITextFieldViewModeAlways;
    self.tgSearchBar.placeholder=@"Search chats or @username";self.tgSearchBar.delegate=self;TGFixedSearchTheme(self.tgSearchBar);
    [self.tgSearchBar addTarget:self action:@selector(tgSearchChanged:) forControlEvents:UIControlEventEditingChanged];
    [self.tgHeader addSubview:self.tgSearchBar];[self.tgHeader addSubview:self.tgFolderTabs];
    self.tg23MessageSearchButton=[UIButton buttonWithType:UIButtonTypeSystem];
    [self.tg23MessageSearchButton setTitle:@"Messages" forState:UIControlStateNormal];
    self.tg23MessageSearchButton.titleLabel.font=[UIFont systemFontOfSize:13];
    self.tg23MessageSearchButton.accessibilityLabel=@"Search messages in all chats";
    [self.tg23MessageSearchButton addTarget:self action:@selector(tg23OpenMessageSearch) forControlEvents:UIControlEventTouchUpInside];
    [self.tgHeader addSubview:self.tg23MessageSearchButton];
    if(self.tgOldHeader)[self.tgHeader addSubview:self.tgOldHeader];
    self.tgOrganizationButton=[UIButton buttonWithType:UIButtonTypeSystem];
    [self.tgOrganizationButton setTitle:@"+" forState:UIControlStateNormal];
    self.tgOrganizationButton.titleLabel.font=[UIFont boldSystemFontOfSize:25];
    [self.tgOrganizationButton addTarget:self action:@selector(tgOpenOrganization) forControlEvents:UIControlEventTouchUpInside];
    [self.tgHeader addSubview:self.tgOrganizationButton];
    self.tgOrganizationButton.accessibilityLabel=@"Create folder";
    // Capture the current authorization namespace before reading cached rules.
    TGAuthKey auth={0};int64_t offset=0;
    if([self tgFolderAccountValid]&&tg_auth_store_load(&auth,&offset)==TG_STORE_OK){
        NSMutableString *owner=[NSMutableString stringWithString:@"TGOrganization.5302."];
        for(unsigned i=0;i<8;i++)[owner appendFormat:@"%02x",(unsigned)auth.auth_key_id[i]];
        self.tgFolderCacheKey=[owner copy];
    }
    tg_auth_clear(&auth);
    NSDictionary *cached=self.tgFolderCacheKey?[[NSUserDefaults standardUserDefaults] dictionaryForKey:self.tgFolderCacheKey]:nil;
    NSArray *rules=cached[@"filters"];
    if([rules isKindOfClass:[NSArray class]]&&rules.count<=256){
        NSMutableArray *valid=[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];
        for(id f in rules)if([f isKindOfClass:[NSDictionary class]]&&[f[@"id"] isKindOfClass:[NSNumber class]]&&([f[@"_"] isEqual:@"dialogFilter"]||[f[@"_"] isEqual:@"dialogFilterChatlist"])&&![seen containsObject:f[@"id"]]){[valid addObject:f];[seen addObject:f[@"id"]];}
        self.tgServerFolders=[valid copy];
        for(NSDictionary *f in valid)if([f[@"id"] isEqual:cached[@"selected"]]){self.tgActiveFilter=f;self.tgFolderRowsDirty=YES;break;}
    }
    [self tgRenderFolderTabs];[self tgLayoutHeader];[self tgRevealActiveTab];[self tgUpdateFolderRows];
    __weak TGChatsController *weakSelf=self;
    NSUInteger cacheEpoch=self.tg53119Epoch;
    TGCacheRead(@"dialogs:known",^(NSArray *rows){TGChatsController *c=weakSelf;if(!c||cacheEpoch!=c.tg53119Epoch||![c tgFolderAccountValid])return;for(NSDictionary *r in rows)if(r[@"peerKey"]&&!c.tgKnownRows[r[@"peerKey"]])[c tgRememberRow:r];});
    TGCacheRead(@"dialogs:main",^(NSArray *rows){TGChatsController *c=weakSelf;if(!c||cacheEpoch!=c.tg53119Epoch||![c tgFolderAccountValid]||!rows.count)return;for(NSDictionary *r in rows)if(r[@"peerKey"]&&!c.tgKnownRows[r[@"peerKey"]])[c tgRememberRow:r];});
}
- (void)tgScheduleSearchIfNeeded {
    if(!self.tgQuery.length||self.tgSearchScheduled||self.tgSearchBusy)return;
    self.tgSearchScheduled=YES;__weak TGChatsController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.06*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        TGChatsController *c=weakSelf;if(!c)return;c.tgSearchScheduled=NO;
        if(c.tgQuery.length&&c.view.window&&!c.tgSearchBusy&&TG18SearchNeedsWork(c.tgSearchHasApplied,c.tgSearchAppliedRevision,c.tgSearchRevision))[c tgApplySearch];
    });
}
- (void)tgIndexChanged {self.tgIndexRevision++;self.tgSearchRevision++;self.tgFolderRowsDirty=YES;self.tgFolderBadgeNext=0;[self tgScheduleSearchIfNeeded];}
- (NSDictionary *)tgRememberRow:(NSDictionary *)row {
    NSString *key=row[@"peerKey"];if(!key.length)return row;
    row=TGReadMerge(row); // prevent stale server pages from resurrecting confirmed badges
    NSDictionary *old=self.tgKnownRows[key];if([old isEqual:row])return old;
    NSDictionary *snapshot=TG18ImmutableDialogRow(row);
    self.tgKnownRows[key]=snapshot;[self tgIndexChanged];return snapshot;
}
- (BOOL)tgFolderAccountValid{return self.tgFolderSlot.length&&!tg_auth_store_disabled()&&tg_auth_store_matches(self.tgFolderSlot.UTF8String);}
- (NSArray *)tgDisplayedRows {if(self.tgActiveFilter&&!self.tgFullRows)return [self tgFolderAccountValid]?(self.tgFilteredRows?:@[]):@[];return self.dialogs;}
- (void)tgUpdateFolderRows {
    if([self tgKeyboardQuiet]){self.tgFolderRowsDirty=YES;return;}
    if(!self.tgActiveFilter||self.tgFullRows||![self tgFolderAccountValid])return;
    if(!self.tgFolderRowsDirty&&self.tgFilteredRows&&CACurrentMediaTime()<self.tgFolderRowsNext)return;
    self.tgFolderWorkToken++;
    double filterStart=CACurrentMediaTime();
    NSMutableDictionary *index=[self.tgKnownRows mutableCopy]?:[NSMutableDictionary new];
    if(!self.tgFolderIndexComplete)for(NSDictionary *row in self.dialogs)if(row[@"peerKey"]&&!index[row[@"peerKey"]])index[row[@"peerKey"]]=row;
    NSArray *next=TGOFilterIndexedRows(self.tgActiveFilter,index.allValues);
    TGPerfMetric(@"folder_rows_compute_ms",(CACurrentMediaTime()-filterStart)*1000);
    [self tgCommitFolderRows:next];
}
- (void)tgCommitFolderRows:(NSArray *)next {
    self.tgFolderRowsDirty=NO;self.tgFolderRowsNext=CACurrentMediaTime()+30;
    if(![self.tgFilteredRows isEqualToArray:next]){self.tgFilteredRows=next;TG111SidebarReload(self.tableView);}
    self.title=TGOFolderTitle(self.tgActiveFilter);self.stateLabel.text=next.count?@"":(self.tgFolderIndexComplete?@"No matching chats":@"Syncing folder chats…");[self updateFooter];
}
// Periodic refresh of an already-presented folder never filters/sorts on main.
// Explicit folder selection remains synchronous, to avoid a transient mismatch
// between the table's displayed rows and its data source.
- (void)tgScheduleFolderRows {
    if(self.tgFolderWorkBusy||!self.tgActiveFilter||self.tgFullRows||self.tgQuery.length||![self tgFolderAccountValid]||[self tgKeyboardQuiet]||CACurrentMediaTime()<self.tgForegroundUntil||self.tableView.dragging||self.tableView.decelerating)return;
    if(!self.tgFolderRowsDirty&&self.tgFilteredRows&&CACurrentMediaTime()<self.tgFolderRowsNext)return;
    if(!self.tgFilteredRows){[self tgUpdateFolderRows];return;}
    NSMutableDictionary *index=[self.tgKnownRows mutableCopy]?:[NSMutableDictionary new];
    if(!self.tgFolderIndexComplete)for(NSDictionary *row in self.dialogs)if(row[@"peerKey"]&&!index[row[@"peerKey"]])index[row[@"peerKey"]]=TG18ImmutableDialogRow(row);
    NSArray *rows=index.allValues;NSDictionary *filter=[self.tgActiveFilter copy];
    NSUInteger token=++self.tgFolderWorkToken,revision=self.tgIndexRevision;
    self.tgFolderWorkBusy=YES;__weak TGChatsController *weakSelf=self;
    dispatch_async(self.tgBadgeQueue,^{@autoreleasepool{
        double start=CACurrentMediaTime();NSArray *next=TGOFilterIndexedRows(filter,rows);
        double elapsed=(CACurrentMediaTime()-start)*1000;
        dispatch_async(dispatch_get_main_queue(),^{
            TGChatsController *c=weakSelf;if(!c)return;c.tgFolderWorkBusy=NO;
            TGPerfMetric(@"folder_rows_worker_ms",elapsed);
            if(![c tgFolderAccountValid]||!TG18SnapshotCurrent(token,c.tgFolderWorkToken,revision,c.tgIndexRevision)||![filter isEqual:c.tgActiveFilter]||c.tgFullRows||c.tgQuery.length||!c.view.window||[c tgKeyboardQuiet]||CACurrentMediaTime()<c.tgForegroundUntil||c.tableView.dragging||c.tableView.decelerating)return;
            double apply=CACurrentMediaTime();[c tgCommitFolderRows:next];
            TGPerfMetric(@"folder_rows_commit_ms",(CACurrentMediaTime()-apply)*1000);
        });
    }});
}
- (void)tgPersistFolders {
    if(!self.tgFolderCacheKey||![self tgFolderAccountValid]||!self.tgServerFolders)return;
    NSDictionary *snapshot=@{@"filters":self.tgServerFolders,@"selected":self.tgActiveFilter[@"id"]?:@0};
    if(![NSPropertyListSerialization propertyList:snapshot isValidForFormat:NSPropertyListBinaryFormat_v1_0])return;
    NSData *bytes=[NSPropertyListSerialization dataWithPropertyList:snapshot format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
    if(bytes.length&&bytes.length<=256*1024){NSUserDefaults *defaults=[NSUserDefaults standardUserDefaults];if(![[defaults dictionaryForKey:self.tgFolderCacheKey] isEqual:snapshot])[defaults setObject:snapshot forKey:self.tgFolderCacheKey];}
}
// Projection is UI-only; the original row remains the authority for RPCs/cache.
static BOOL TG49ReadCovered(NSDictionary *row,NSDictionary *overlay){
    NSNumber *mid=overlay[row[@"peerKey"]?:@""];
    return TG29VisualReadCovers(mid!=nil,mid.unsignedIntValue,[row[@"topMessage"] unsignedIntValue]);
}
static NSArray *TG49ReadBadgeRows(NSArray *rows,NSDictionary *overlay){
    NSArray *candidates=TG19BadgeCandidateRows(rows);
    if(!overlay.count)return candidates;
    NSMutableArray *result=[NSMutableArray arrayWithCapacity:candidates.count];
    for(NSDictionary *row in candidates)if(!TG49ReadCovered(row,overlay)||[row[@"peer"][@"self"] boolValue])[result addObject:row];
    return result;
}
- (NSDictionary *)tg49DisplayReadRow:(NSDictionary *)row {
    if(![self tgFolderAccountValid]||!TG49ReadCovered(row,self.tg49ReadOverlay))return row;
    NSMutableDictionary *visual=[row mutableCopy];visual[@"tg49ReadThrough"]=self.tg49ReadOverlay[row[@"peerKey"]];return visual;
}
- (void)tgUpdateFolderBadges {
    if([self tgKeyboardQuiet]||self.tgBadgeBusy||CACurrentMediaTime()<self.tgForegroundUntil)return;
    if(![self tgFolderAccountValid]||!self.tgServerFolders.count||self.tgFolderTabs.dragging||self.tgFolderTabs.decelerating||self.tableView.dragging||self.tableView.decelerating)return;
    CFTimeInterval now=CACurrentMediaTime();if(now<self.tgFolderBadgeNext)return;
    self.tgFolderBadgeNext=now+10;self.tgBadgeBusy=YES;
    NSArray *rows=self.tgKnownRows.allValues,*filters=[self.tgServerFolders copy];NSDictionary *overlay=[self.tg49ReadOverlay copy];
    NSUInteger revision=self.tgIndexRevision;__weak TGChatsController *weakSelf=self;
    dispatch_async(self.tgBadgeQueue,^{@autoreleasepool{
        double start=CACurrentMediaTime();NSMutableDictionary *counts=[NSMutableDictionary new];
        NSArray *badgeRows=TG49ReadBadgeRows(rows,overlay);
        for(NSDictionary *f in filters){NSUInteger count=TGOCountUnreadIndexedRows(f,badgeRows);if(count)counts[f[@"id"]]=@(count);}
        double elapsed=(CACurrentMediaTime()-start)*1000;
        dispatch_async(dispatch_get_main_queue(),^{
            TGChatsController *c=weakSelf;if(!c)return;c.tgBadgeBusy=NO;
            TGPerfMetric(@"folder_badge_worker_ms",elapsed);
            if(![c tgFolderAccountValid])return;
            if(revision!=c.tgIndexRevision||![filters isEqualToArray:c.tgServerFolders]||!c.view.window||[c tgKeyboardQuiet]||CACurrentMediaTime()<c.tgForegroundUntil||c.tableView.dragging||c.tableView.decelerating||c.tgFolderTabs.dragging||c.tgFolderTabs.decelerating){c.tgFolderBadgeNext=0;return;}
            double apply=CACurrentMediaTime();
            if(![c.tgFolderBadges isEqual:counts]){c.tgFolderBadges=[counts copy];[c tgRenderFolderTabs];}
            TGPerfMetric(@"folder_badge_apply_ms",(CACurrentMediaTime()-apply)*1000);
        });
    }});
}
- (void)tgRevealActiveTab {
    for(UIView *v in self.tgFolderTabs.subviews)if([v isKindOfClass:[UIButton class]]&&(v.accessibilityTraits&UIAccessibilityTraitSelected)){[self.tgFolderTabs scrollRectToVisible:CGRectInset(v.frame,-4,0) animated:NO];break;}
}
- (void)tgRenderFolderTabs {
    if(!self.tgFolderTabs)return;
    CFTimeInterval started=CACurrentMediaTime();CGFloat previous=self.tgFolderTabs.contentOffset.x,x=4;
    NSMutableSet *seen=[NSMutableSet new];NSArray *filters=[@[@{}] arrayByAddingObjectsFromArray:self.tgServerFolders?:@[]];
    for(NSUInteger i=0;i<filters.count;i++){
        NSDictionary *f=filters[i];NSNumber *fid=i?f[@"id"]:@0;if(!fid||[seen containsObject:fid])continue;[seen addObject:fid];
        TG28FolderButton *b=self.tg28FolderButtons[fid];
        if(!b){b=[[TG28FolderButton alloc]initWithFrame:CGRectZero];b.folderID=fid;b.titleLabel.font=[UIFont systemFontOfSize:14];b.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail;
            b.badge=[UILabel new];b.badge.font=[UIFont boldSystemFontOfSize:11];b.badge.textAlignment=NSTextAlignmentCenter;b.badge.layer.cornerRadius=10;b.badge.clipsToBounds=YES;b.badge.userInteractionEnabled=NO;[b addSubview:b.badge];
            b.underline=[UIView new];b.underline.userInteractionEnabled=NO;[b addSubview:b.underline];[b addTarget:self action:@selector(tgFolderTabPressed:) forControlEvents:UIControlEventTouchUpInside];[self.tgFolderTabs addSubview:b];self.tg28FolderButtons[fid]=b;}
        NSString *title=i?TGOFolderTitle(f):@"All";NSUInteger unread=i?[self.tgFolderBadges[fid] unsignedIntegerValue]:0;
        NSString *badge=unread?(TGOFolderBadgeOverflow(unread)?@"99+":[NSString stringWithFormat:@"%lu",(unsigned long)unread]):nil;
        BOOL active=i?[fid isEqual:self.tgActiveFilter[@"id"]]:!self.tgActiveFilter&&!self.folder;
        // Fixed badge reservation prevents shifting the tab under a stationary finger.
        CGFloat badgeWidth=i?32:0,w=MAX(52,MIN(180,ceil([title sizeWithAttributes:@{NSFontAttributeName:b.titleLabel.font}].width)+24)+badgeWidth);
        b.tag=(NSInteger)i;CGRect frame=CGRectMake(x,0,w,44);if(!CGRectEqualToRect(b.frame,frame))b.frame=frame;
        if(![[b titleForState:UIControlStateNormal] isEqual:title])[b setTitle:title forState:UIControlStateNormal];
        [b setTitleColor:TGThemeColor(active?@"accent":@"secondary") forState:UIControlStateNormal];b.contentEdgeInsets=UIEdgeInsetsMake(0,8,0,badgeWidth+8);
        b.accessibilityTraits=UIAccessibilityTraitButton|(active?UIAccessibilityTraitSelected:0);b.accessibilityValue=unread?[NSString stringWithFormat:@"%lu unread chats%@",(unsigned long)unread,self.tgFolderIndexComplete?@"":@", partial index"]:nil;
        b.badge.hidden=!badge;b.badge.text=badge;b.badge.textColor=[UIColor whiteColor];b.badge.backgroundColor=TGThemeColor(@"accent");b.badge.frame=CGRectMake(w-33,12,28,20);
        b.underline.hidden=!active;b.underline.backgroundColor=TGThemeColor(@"accent");b.underline.frame=CGRectMake(8,41,w-16,3);x+=w;
    }
    for(NSNumber *fid in [self.tg28FolderButtons.allKeys copy])if(![seen containsObject:fid]){[self.tg28FolderButtons[fid] removeFromSuperview];[self.tg28FolderButtons removeObjectForKey:fid];}
    CGSize size=CGSizeMake(x+4,44);if(!CGSizeEqualToSize(size,self.tgFolderTabs.contentSize))self.tgFolderTabs.contentSize=size;
    if(!self.tgFolderTabs.tracking&&!self.tgFolderTabs.dragging&&!self.tgFolderTabs.decelerating){CGPoint offset=CGPointMake(TGOFolderClampOffset(previous,x+4,CGRectGetWidth(self.tgFolderTabs.bounds)),0);if(!CGPointEqualToPoint(offset,self.tgFolderTabs.contentOffset))[self.tgFolderTabs setContentOffset:offset animated:NO];}
    TGPerfMetric(@"folder_tabs_apply_ms",(CACurrentMediaTime()-started)*1000);
}
- (NSDictionary *)tg28FolderForID:(NSNumber *)fid {
    for(NSDictionary *f in self.tgServerFolders)if([f[@"id"] isEqual:fid])return f;return nil;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldReceiveTouch:(UITouch *)touch {
    // The ancestor table's earlier .32s chat-menu recognizer must not
    // recognize header touches before the folder's .35s recognizer.
    if(gesture==self.tg28ChatGesture){
        for(UIView *v=touch.view;v&&v!=self.tableView;v=v.superview)if(v==self.tgHeader||v==self.tgFolderTabs)return NO;
        NSIndexPath *row=[self.tableView indexPathForRowAtPoint:[touch locationInView:self.tableView]];return row!=nil;
    }
    if(gesture!=self.tg28FolderGesture)return YES;
    self.tg28PressedFolderID=nil;
    for(UIView *v=touch.view;v&&v!=self.tgFolderTabs;v=v.superview)if([v isKindOfClass:[TG28FolderButton class]]){self.tg28PressedFolderID=((TG28FolderButton *)v).folderID;break;}
    if(!self.tg28PressedFolderID){CGPoint point=[touch locationInView:self.tgFolderTabs];for(TG28FolderButton *b in self.tg28FolderButtons.allValues)if(CGRectContainsPoint(b.frame,point)){self.tg28PressedFolderID=b.folderID;break;}}
    return self.tg28PressedFolderID!=nil;
}
- (void)tgFolderTabPressed:(TG28FolderButton *)b {if(self.tg27FolderMenu.superview)return;NSNumber *fid=b.folderID;if([fid isEqual:@0])[self tgSelectFilter:nil];else{NSDictionary *f=[self tg28FolderForID:fid];if(f)[self tgSelectFilter:f];}}
- (void)tgSelectFilter:(NSDictionary *)filter {
    self.tg19RouteToken++;self.tg19RoutePending=NO;
    if(![self tgFolderAccountValid])return;filter=TG18ImmutableFolder(filter);[self.tgSearchBar resignFirstResponder];[self tgEndSearch];
    if(filter&&self.folder){self.folder=0;self.folderControl.selectedSegmentIndex=0;self.tgActiveFilter=filter;self.tgFilteredRows=nil;[self reloadDialogs];}
    else {self.tgActiveFilter=filter;self.tgFilteredRows=nil;if(!filter){if(self.folder){self.folder=0;self.folderControl.selectedSegmentIndex=0;[self reloadDialogs];}else{self.title=[NSString stringWithFormat:@"Chats (%lu)",(unsigned long)self.dialogs.count];self.stateLabel.text=self.dialogs.count?@"":@"No chats";TG111SidebarReload(self.tableView);[self updateFooter];}}else [self tgUpdateFolderRows];}
    [self tgPersistFolders];[self tgRenderFolderTabs];for(UIView *v in self.tgFolderTabs.subviews)if([v isKindOfClass:[UIButton class]]){NSUInteger i=(NSUInteger)v.tag;BOOL active=i?(i<=self.tgServerFolders.count&&[self.tgServerFolders[i-1][@"id"] isEqual:filter[@"id"]]):!filter;if(active){[self.tgFolderTabs scrollRectToVisible:v.frame animated:TGThemeMotion()];break;}}[self.tableView setContentOffset:CGPointMake(0,-self.tableView.contentInset.top) animated:NO];[self requestVisibleAvatars];
}
- (void)tgRefreshFolderDefinitions {
    if(![self tgFolderAccountValid])return;if(self.tgFoldersBusy){if(!self.tgFoldersNext)self.tgFoldersRefreshPending=YES;return;}
    if(CACurrentMediaTime()<self.tgFoldersNext)return;self.tgFoldersBusy=YES;self.tgFoldersNext=CACurrentMediaTime()+60;NSString *slot=self.tgFolderSlot;__weak TGChatsController *weakSelf=self;
    TGOFetchServerFolders(slot,^(NSArray *filters,NSString *error){TGChatsController *c=weakSelf;if(!c)return;c.tgFoldersBusy=NO;if(![c tgFolderAccountValid])return;if(filters){BOOL changed=![c.tgServerFolders isEqualToArray:filters];c.tgServerFolders=filters;if(c.tgActiveFilter){NSDictionary *match=nil;for(NSDictionary *f in filters)if([f[@"id"] isEqual:c.tgActiveFilter[@"id"]]){match=f;break;}if(match){if(![match isEqual:c.tgActiveFilter])c.tgFolderRowsDirty=YES;c.tgActiveFilter=match;if(!c.tableView.dragging&&!c.tableView.decelerating)[c tgUpdateFolderRows];}else [c tgSelectFilter:nil];}if(changed){c.tgFolderBadgeNext=0;[c tgUpdateFolderBadges];[c tgRenderFolderTabs];[c tgPersistFolders];}}else{c.tgFoldersNext=CACurrentMediaTime()+15;NSLog(@"[Folders] %@",error);}if(c.tgFoldersRefreshPending){c.tgFoldersRefreshPending=NO;c.tgFoldersNext=0;[c tgRefreshFolderDefinitions];}});
}
- (void)tg27FoldersChanged:(NSNotification *)n {if(![self tgFolderAccountValid]||![n.object isEqual:self.tgFolderSlot])return;self.tgFoldersNext=0;[self tgRefreshFolderDefinitions];}
- (void)tgOpenOrganization {if(![self tgFolderAccountValid])return;[self.tgSearchBar resignFirstResponder];TG27OpenNewFolder(self);}
// Read All: snapshot the already-loaded peers and update UI in the same tap.
- (NSMutableDictionary *)tg49KnownSnapshot {
    NSMutableDictionary *rows=[self.tgKnownRows mutableCopy]?:[NSMutableDictionary new];
    for(NSArray *source in @[self.dialogs?:@[],self.tgFullRows?:@[],self.tgFilteredRows?:@[]]){
        for(NSDictionary *row in source){
            NSString *key=row[@"peerKey"];if(!key.length||[row[@"tgGlobalResult"] boolValue])continue;
            NSDictionary *old=rows[key];
            if(!old||[row[@"topMessage"] unsignedIntValue]>[old[@"topMessage"] unsignedIntValue])rows[key]=row;
        }
    }
    return rows;
}
- (NSArray *)tg49SelectReadRows:(NSDictionary *)folder rows:(NSArray *)rows {
    NSArray *unreadCandidates=TG19BadgeCandidateRows(rows);
    NSArray *matches=folder?TGOFilterIndexedRows(folder,unreadCandidates):unreadCandidates;
    NSMutableArray *selected=[NSMutableArray new];
    for(NSDictionary *row in matches){
        if(!folder&&[row[@"tgFolderArchive"] boolValue])continue;
        if([row[@"peer"][@"self"] boolValue]||[row[@"tgGlobalResult"] boolValue])continue;
        if([row[@"unread"] unsignedIntValue]||[row[@"tgFolderUnreadMark"] boolValue])[selected addObject:row];
    }
    return selected;
}
- (void)tg49RefreshReadUI {
    [self.tg50ReadVisualKeys removeAllObjects];
    // Invalidate badge work that was captured before this UI-only projection.
    self.tgIndexRevision++;self.tgFolderBadgeNext=0;
    NSArray *badgeRows=TG49ReadBadgeRows([self tg49KnownSnapshot].allValues,self.tg49ReadOverlay);
    NSMutableDictionary *counts=[NSMutableDictionary new];
    for(NSDictionary *f in self.tgServerFolders){NSUInteger count=TGOCountUnreadIndexedRows(f,badgeRows);if(count)counts[f[@"id"]]=@(count);}
    self.tgFolderBadges=[counts copy];[self tgRenderFolderTabs];
    NSArray *display=[self tgDisplayedRows];
    for(NSIndexPath *path in self.tableView.indexPathsForVisibleRows){
        if(path.row>=display.count)continue;
        NSDictionary *row=display[path.row];TGChatCell *cell=(TGChatCell *)[self.tableView cellForRowAtIndexPath:path];
        [cell configure:[self tg49DisplayReadRow:row]];[cell tgSetPersistentSelected:[self.tgSelectedPeerKey isEqual:row[@"peerKey"]]];
    }
}
- (void)tg49PresentReadRows:(NSArray *)rows {
    NSMutableDictionary *overlay=[NSMutableDictionary new];
    for(NSDictionary *row in rows){NSString *key=row[@"peerKey"];if(key.length&&TG49CanReadFolderRow(row))overlay[key]=row[@"topMessage"]?:@0;}
    self.tg49ReadOverlay=[overlay copy];[self tg49RefreshReadUI];
}
- (void)tg47ReadAllFinish:(NSString *)slot success:(NSUInteger)success failed:(NSUInteger)failed error:(NSString *)error {
    self.tg46ReadAllBusy=NO;self.tg49ReadOverlay=nil;
    if(![self tgFolderAccountValid]||![slot isEqual:self.tgFolderSlot])return;
    // Failed or unconfirmed reads reappear; only server-confirmed state survives.
    [self tg49RefreshReadUI];self.tgFolderRowsDirty=YES;self.updateDirty=YES;
    [self tgScheduleFolderRows];[self tgUpdateFolderBadges];[self tgRefreshDialogs];
    NSLog(@"[ReadAll] finished: %lu read, %lu unconfirmed, %@",(unsigned long)success,(unsigned long)failed,error?:@"OK");
}
// Slow fallback is ONLY for peers absent from an incomplete local index. Known
// peers, including already-read ones, retain their exact tap-time membership.
- (void)tg49ScanMissing:(NSDictionary *)folder slot:(NSString *)slot known:(NSSet *)known tapped:(NSTimeInterval)tapped archive:(NSInteger)archive cursor:(NSDictionary *)cursor rows:(NSMutableDictionary *)rows cursors:(NSMutableSet *)cursors pages:(NSUInteger)pages success:(NSUInteger)success failed:(NSUInteger)failed previousError:(NSString *)previousError {
    if(!self.tg46ReadAllBusy||![self tgFolderAccountValid]||![slot isEqual:self.tgFolderSlot]){self.tg46ReadAllBusy=NO;self.tg49ReadOverlay=nil;return;}
    if(pages>=400){[self tg47ReadAllFinish:slot success:success failed:failed error:@"Missing-peer scan limit"];return;}
    __weak TGChatsController *weak=self;
    [TGDialogsService fetchPageAfter:cursor folder:archive limit:50 completion:^(NSArray *page,NSDictionary *next,BOOL more,NSUInteger total,NSString *error){
        (void)total;TGChatsController *c=weak;if(!c||!c.tg46ReadAllBusy)return;
        if(![c tgFolderAccountValid]||![slot isEqual:c.tgFolderSlot]){c.tg46ReadAllBusy=NO;c.tg49ReadOverlay=nil;return;}
        if(error||!page){[c tg47ReadAllFinish:slot success:success failed:failed error:error?:@"Missing-peer scan failed"];return;}
        for(NSDictionary *row in page){NSString *key=row[@"peerKey"];if(key.length&&!rows[key]){rows[key]=row;TGReadSeed(row);}}
        if(more){
            NSString *signature=next?[NSString stringWithFormat:@"%ld:%@:%@:%@",(long)archive,next[@"peerKey"],next[@"topMessage"],next[@"date"]]:nil;
            if(!signature||[cursors containsObject:signature]){[c tg47ReadAllFinish:slot success:success failed:failed error:@"Missing-peer pagination stalled"];return;}
            [cursors addObject:signature];
            dispatch_async(dispatch_get_main_queue(),^{[c tg49ScanMissing:folder slot:slot known:known tapped:tapped archive:archive cursor:next rows:rows cursors:cursors pages:pages+1 success:success failed:failed previousError:previousError];});return;
        }
        if(folder&&archive==0){dispatch_async(dispatch_get_main_queue(),^{[c tg49ScanMissing:folder slot:slot known:known tapped:tapped archive:1 cursor:nil rows:rows cursors:cursors pages:pages+1 success:success failed:failed previousError:previousError];});return;}
        if(folder&&![[c tg28FolderForID:folder[@"id"]] isEqual:folder]){[c tg47ReadAllFinish:slot success:success failed:failed error:@"Folder changed during sync"];return;}
        NSMutableArray *selected=[NSMutableArray new];
        for(NSDictionary *row in [c tg49SelectReadRows:folder rows:rows.allValues]){
            // A peer unknown at the tap cannot supply a reliable watermark if its
            // latest message is newer than the tap or its timestamp is missing.
            NSTimeInterval date=[row[@"date"] doubleValue];if(!TG49MissingPeerEligible([known containsObject:row[@"peerKey"]],date,tapped))continue;
            [selected addObject:row];
        }
        [c tg49PresentReadRows:selected];
        TG46ReadFolderRows(selected,slot,^(NSUInteger n,NSUInteger f,NSString *e){[weak tg47ReadAllFinish:slot success:success+n failed:failed+f error:previousError?:e];});
    }];
}
- (void)tg46ReadAllFolder:(NSDictionary *)folder {
    if(self.tg46ReadAllBusy||![self tgFolderAccountValid]||self.presentedViewController)return;
    double started=CACurrentMediaTime();NSTimeInterval tapped=[[NSDate date] timeIntervalSince1970];
    NSString *slot=[self.tgFolderSlot copy];NSDictionary *snapshot=[folder copy];
    BOOL complete=self.tgFolderIndexComplete;
    NSMutableDictionary *known=[self tg49KnownSnapshot];
    NSArray *selected=[self tg49SelectReadRows:snapshot rows:known.allValues];
    NSSet *knownKeys=[NSSet setWithArray:known.allKeys];
    self.tg46ReadAllBusy=YES;[self tg49PresentReadRows:selected];
    TGPerfMetric(@"read_all_local_ui_ms",(CACurrentMediaTime()-started)*1000);
    NSLog(@"[ReadAll] Local UI: %.1f ms, %lu selected, index complete=%d",(CACurrentMediaTime()-started)*1000,(unsigned long)selected.count,complete);
    __weak TGChatsController *weak=self;
    // Yield to UIKit before any server work. Never block the tap on a full scan.
    dispatch_async(dispatch_get_main_queue(), ^{
        TGChatsController *c=weak;if(!c)return;
        TG46ReadFolderRows(selected,slot,^(NSUInteger success,NSUInteger failed,NSString *error){
            TGChatsController *v=weak;if(!v)return;
            if(![v tgFolderAccountValid]||![slot isEqual:v.tgFolderSlot]){v.tg46ReadAllBusy=NO;v.tg49ReadOverlay=nil;return;}
            if(complete||error){[v tg47ReadAllFinish:slot success:success failed:failed error:error];return;}
            // Known rows no longer need the optimistic mask; start tail scan.
            v.tg49ReadOverlay=nil;[v tg49RefreshReadUI];
            [v tg49ScanMissing:snapshot slot:slot known:knownKeys tapped:tapped archive:0 cursor:nil rows:[NSMutableDictionary new] cursors:[NSMutableSet new] pages:0 success:success failed:failed previousError:error];
        });
    });
}
- (void)tg27FolderPress:(UILongPressGestureRecognizer *)g {
 if(g.state!=UIGestureRecognizerStateBegan||![self tgFolderAccountValid]||self.presentedViewController||self.navigationController.topViewController!=self||self.tgFolderTabs.dragging||self.tgFolderTabs.decelerating)return;
 NSNumber *fid=self.tg28PressedFolderID;TG28FolderButton *b=self.tg28FolderButtons[fid?:@(-1)];if(!b||!b.window)return;NSDictionary *f=[self tg28FolderForID:fid];if(![fid isEqual:@0]&&!f)return;
 UIView *host=self.tabBarController.view?:self.splitViewController.view?:self.navigationController.view?:self.view;if(!host.window||host.window!=b.window)host=self.view;
 [self.tg27FolderMenu dismiss];NSMutableArray *rows=[NSMutableArray new];[rows addObject:@{@"key":@"readAll",@"title":@"Read All",@"icon":@"read",@"group":@"chat"}];if(f)[rows addObject:@{@"key":@"edit",@"title":@"Edit Folder",@"icon":@"edit",@"group":@"folder"}];[rows addObject:@{@"key":@"reorder",@"title":@"Manage / Reorder Folders",@"icon":@"manage",@"group":@"folder"}];[rows addObject:@{@"key":@"new",@"title":@"Create Folder",@"icon":@"plus",@"group":@"folder"}];
 __weak TGChatsController *weak=self;NSString *slot=[self.tgFolderSlot copy];self.tg27FolderMenu=[TGContextMenu showInView:host anchor:b title:f?TGOFolderTitle(f):@"Chat folders" message:nil rows:rows selection:^(NSString *key){TGChatsController *c=weak;if(!c||![c tgFolderAccountValid]||![slot isEqual:c.tgFolderSlot]||c.navigationController.topViewController!=c)return;c.tg27FolderMenu=nil;[c.tgSearchBar resignFirstResponder];if([key isEqual:@"readAll"]){dispatch_async(dispatch_get_main_queue(),^{[c tg46ReadAllFolder:f];});}else if([key isEqual:@"edit"])TG27OpenFolderDetail(c,f);else if([key isEqual:@"new"])TG27OpenNewFolder(c);else TG27OpenFolderManager(c);}];
}
- (void)tgLayoutHeader {
    CGFloat width=MAX(1,CGRectGetWidth(self.tableView.bounds));
    BOOL show=!self.tgArchiveKnown||self.tgArchiveExists||self.folder!=0;
    CGFloat oldHeight=self.tgOldHeader?MAX(32,CGRectGetHeight(self.tgOldHeader.frame)):0;
    self.tgOldHeader.hidden=!show;self.tgOldHeader.frame=CGRectMake(0,44,width,oldHeight);
    CGFloat top=44+(show?oldHeight:0);
    self.tgFolderTabs.frame=CGRectMake(0,top,MAX(1,width-44),44);
    self.tgOrganizationButton.frame=CGRectMake(MAX(0,width-44),top,44,44);
    self.tgOrganizationButton.tintColor=TGThemeColor(@"accent");
    CGRect header=CGRectMake(0,0,width,top+44);
    BOOL changed=!CGRectEqualToRect(self.tgHeader.frame,header)||self.tableView.tableHeaderView!=self.tgHeader;
    TGKeyboardSetFrame(self.tgHeader,header);
    CGFloat searchButtonWidth=78;
    TGKeyboardSetFrame(self.tgSearchBar,CGRectMake(8,9,MAX(1,width-16-searchButtonWidth),26));
    self.tg23MessageSearchButton.frame=CGRectMake(MAX(0,width-searchButtonWidth-4),0,searchButtonWidth,44);
    self.tg23MessageSearchButton.tintColor=TGThemeColor(@"accent");
    if(changed)self.tableView.tableHeaderView=self.tgHeader;
}
- (void)tg23OpenMessageSearch {
    if(![self tgFolderAccountValid])return;
    NSString *query=[self.tgSearchBar.text copy];[self.tgSearchBar resignFirstResponder];
    self.tg19RouteToken++;self.tg19RoutePending=NO;
    TG23OpenSearch(self,self.tgFolderSlot,query);
}
- (void)tgEndSearch {
    self.tg19RouteToken++;self.tg19RoutePending=NO;
    if(self.tgFullRows){self.dialogs=self.tgFullRows;self.tgFullRows=nil;TG111SidebarReload(self.tableView);[self.tableView setContentOffset:self.tgSearchOffset animated:NO];}
    self.tgFolderRowsDirty=YES;[self tgUpdateFolderRows];
    self.tgGlobalGeneration++;self.tgSearchRevision++;self.tgSearchHasApplied=NO;self.tgGlobalRows=nil;self.tgGlobalPending=NO;self.tgGlobalSlot=nil;self.tgSearchBar.accessibilityHint=nil;self.tgSearchBar.placeholder=@"Search chats or @username";self.tgQuery=nil;self.tgSearchBar.text=@"";
}
- (void)tgSearchChanged:(UITextField *)field {
    self.tg19RouteToken++;self.tg19RoutePending=NO;
    TGPerfBegin(@"search_input");
    self.tgQuery=[field.text copy];self.tgGlobalRows=nil;self.tgGlobalGeneration++;self.tgSearchRevision++;self.tgSearchHasApplied=NO;[self tgApplySearch];[self tgGlobalSchedule];
}
- (void)textFieldDidBeginEditing:(UITextField *)field {if(field==self.tgSearchBar){self.tg19RouteToken++;self.tg19RoutePending=NO;}}
- (BOOL)textFieldShouldReturn:(UITextField *)field {[field resignFirstResponder];if(self.tgGlobalPending)[self tgGlobalRun];return YES;}
- (BOOL)textFieldShouldClear:(UITextField *)field {field.text=@"";[self tgSearchChanged:field];return NO;}
- (void)tgGlobalSchedule {
    NSString *q=[self.tgQuery stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if([q hasPrefix:@"@"])q=[q substringFromIndex:1];
    self.tgGlobalPending=q.length>=3&&[q lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=256;
    if(!self.tgGlobalPending)return;
    NSUInteger generation=self.tgGlobalGeneration;__weak TGChatsController *weak=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.45*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGChatsController *c=weak;if(c&&c.tgGlobalGeneration==generation)[c tgGlobalRun];});
}
- (void)tgGlobalRun {
    if(self.tgGlobalBusy||!self.tgGlobalPending||!self.view.window||tg_auth_store_disabled())return;
    NSString *q=[self.tgQuery stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if([q hasPrefix:@"@"])q=[q substringFromIndex:1];
    const char *raw=tg_auth_store_slot();if(!raw||q.length<3)return;NSString *slot=[NSString stringWithUTF8String:raw];if(!slot.length)return;
    self.tgGlobalPending=NO;self.tgGlobalBusy=YES;self.tgSearchBar.accessibilityHint=@"Searching Telegram";NSUInteger generation=self.tgGlobalGeneration;__weak TGChatsController *weak=self;
    TGDiscoverySearch(q,slot,^(NSArray *rows,NSString *error){TGChatsController *c=weak;if(!c)return;c.tgGlobalBusy=NO;
        if(c.tgGlobalGeneration==generation&&c.view.window&&!tg_auth_store_disabled()&&tg_auth_store_matches(slot.UTF8String)){NSMutableArray *snapshot=[NSMutableArray arrayWithCapacity:rows.count];for(NSDictionary *r in rows)[snapshot addObject:TG18ImmutableDialogRow(r)];c.tgGlobalRows=[snapshot copy];c.tgGlobalSlot=slot;c.tgSearchRevision++;if(![c tgKeyboardQuiet])[c tgApplySearch];c.tgSearchBar.accessibilityHint=error?@"Global search unavailable; local results only":@"Global search complete";if(error){NSLog(@"[Discovery] %@",error);}}
        if(c.tgGlobalPending)[c tgGlobalRun];
    });
}
- (void)tgApplySearch {
    if(!TGPerfEnabled()){[self tgApplySearchImpl];return;}
    double start=CACurrentMediaTime();[self tgApplySearchImpl];
    TGPerfMetric(@"search_apply_ms",(CACurrentMediaTime()-start)*1000);
    TGPerfMetric(@"search_known_rows",self.tgKnownRows.count);
}
- (void)tgApplySearchImpl {
    if(self.loading||self.updateBusy)return;
    NSString *query=TG18SearchTerm(self.tgQuery);
    if(!query.length){if(self.tgFullRows||self.tgQuery.length)[self tgEndSearch];return;}
    if(self.tgSearchBusy||![self tgFolderAccountValid])return;
    if(!TG18SearchNeedsWork(self.tgSearchHasApplied,self.tgSearchAppliedRevision,self.tgSearchRevision))return;
    if(!self.tgFullRows){
        for(NSDictionary *r in self.dialogs)if(r[@"peerKey"]&&!self.tgKnownRows[r[@"peerKey"]]&&!self.tgFolderIndexComplete)[self tgRememberRow:r];
    }
    NSArray *rows=self.tgKnownRows.allValues;
    NSArray *global=(self.tgGlobalSlot.length&&tg_auth_store_matches(self.tgGlobalSlot.UTF8String))?[self.tgGlobalRows copy]:nil;
    NSUInteger revision=self.tgSearchRevision,generation=self.tgGlobalGeneration;
    self.tgSearchBusy=YES;__weak TGChatsController *weakSelf=self;
    dispatch_async(self.tgSearchQueue,^{@autoreleasepool{
        double start=CACurrentMediaTime();NSMutableArray *found=TG18SearchRows(rows,query,global);
        double elapsed=(CACurrentMediaTime()-start)*1000;
        dispatch_async(dispatch_get_main_queue(),^{
            TGPerfMetric(@"search_worker_ms",elapsed);
            // Hold one result across keyboard transitions. The predicate exits early
            // if input/data/account changed, and the apply block checks again.
            TGKeyboardApplyWhenQuiet(^BOOL{
                TGChatsController *c=weakSelf;
                return c&&[c tgFolderAccountValid]&&TG18SnapshotCurrent(generation,c.tgGlobalGeneration,revision,c.tgSearchRevision)&&[c tgKeyboardQuiet];
            },^{
                TGChatsController *c=weakSelf;if(!c)return;c.tgSearchBusy=NO;
                if(![c tgFolderAccountValid]||!c.view.window)return;
                if(!TG18SnapshotCurrent(generation,c.tgGlobalGeneration,revision,c.tgSearchRevision)){[c tgScheduleSearchIfNeeded];return;}
                if(c.loading||c.updateBusy||[c tgKeyboardQuiet])return;
                double apply=CACurrentMediaTime();BOOL first=!c.tgFullRows;
                if(first){c.tgSearchOffset=c.tableView.contentOffset;c.tgFullRows=c.dialogs;}
                BOOL changed=![found isEqualToArray:c.dialogs]||(first&&c.tgActiveFilter);
                // Never alias the saved base rows, even when all rows match.
                if(first||changed)c.dialogs=found;
                if(changed){TG111SidebarReload(c.tableView);}
                c.tgSearchAppliedRevision=revision;c.tgSearchAppliedGeneration=generation;c.tgSearchHasApplied=YES;
                TGPerfMetric(@"search_commit_ms",(CACurrentMediaTime()-apply)*1000);
            },CACurrentMediaTime()+1.2);
        });
    }});
}
- (void)tgNavigationTick {
    if(![self tgFolderAccountValid]||!self.view.window||!self.tgSearchBar||self.tg53119Busy||self.tableView.editing||[self tgKeyboardQuiet])return;
    BOOL measure=TGPerfEnabled();double phase=CACurrentMediaTime();
    if(!self.tg46ReadAllBusy&&!self.loading&&!self.updateBusy&&!self.tgIndexBusy&&!self.tableView.dragging&&!self.tableView.decelerating&&CACurrentMediaTime()>=self.tgForegroundUntil)[self tgRefreshFolderDefinitions];
    if(measure)TGPerfMetric(@"nav_definitions_ms",(CACurrentMediaTime()-phase)*1000);phase=CACurrentMediaTime();
    if(!self.tg46ReadAllBusy&&!self.tgFoldersBusy)[self tgIndexTick];
    if(measure)TGPerfMetric(@"nav_index_ms",(CACurrentMediaTime()-phase)*1000);phase=CACurrentMediaTime();
    [self tgUpdateFolderBadges];
    if(measure)TGPerfMetric(@"nav_badges_ms",(CACurrentMediaTime()-phase)*1000);phase=CACurrentMediaTime();
    if(self.tgQuery.length&&!self.tgSearchBusy&&TG18SearchNeedsWork(self.tgSearchHasApplied,self.tgSearchAppliedRevision,self.tgSearchRevision))[self tgApplySearch];
    if(measure)TGPerfMetric(@"nav_search_ms",(CACurrentMediaTime()-phase)*1000);phase=CACurrentMediaTime();
    if(fabs(CGRectGetWidth(self.tgHeader.frame)-CGRectGetWidth(self.tableView.bounds))>1)[self tgLayoutHeader];
    if(!self.tgFullRows&&!self.loading&&!self.updateBusy&&self.dialogs.count&&!self.tgOfflineRows){
        if(++self.tgCacheTick%5==1&&![self.tgLastSavedRows isEqualToArray:self.dialogs]){self.tgLastSavedRows=[self.dialogs copy];for(NSDictionary *r in self.dialogs)if(r[@"peerKey"]&&!self.tgKnownRows[r[@"peerKey"]]&&!self.tgFolderIndexComplete)[self tgRememberRow:r];TGCacheWrite(@"dialogs:known",[self.tgKnownRows allValues]);if(!self.folder)TGCacheWrite(@"dialogs:main",self.dialogs);}
    }
    if(!self.tgFullRows&&!self.loading&&!self.updateBusy&&!self.dialogs.count&&!self.folder&&self.tgCacheTick==0){self.tgCacheTick=1;NSUInteger cacheEpoch=self.tg53119Epoch;__weak TGChatsController *weakSelf=self;TGCacheRead(@"dialogs:main",^(NSArray *rows){TGChatsController *c=weakSelf;if(!c||cacheEpoch!=c.tg53119Epoch||![c tgFolderAccountValid]||c.loading||c.updateBusy||c.dialogs.count||c.folder||c.tgFullRows||!rows.count)return;c.tgOfflineRows=YES;c.dialogs=[rows mutableCopy];c.tgFolderRowsDirty=YES;[c tgUpdateFolderRows];TG111SidebarReload(c.tableView);});}
    if(measure)TGPerfMetric(@"nav_cache_layout_ms",(CACurrentMediaTime()-phase)*1000);phase=CACurrentMediaTime();
    if(self.tgActiveFilter)[self tgScheduleFolderRows];
    if(measure)TGPerfMetric(@"nav_folder_rows_ms",(CACurrentMediaTime()-phase)*1000);
    if(self.tgArchiveKnown&&!self.tgArchiveExists&&!self.folder&&!self.tgOldHeader.hidden)[self tgLayoutHeader];
    if(self.tg46ReadAllBusy||CACurrentMediaTime()<self.tgForegroundUntil||self.tgArchiveBusy||self.loading||self.updateBusy||self.tgFullRows||self.tableView.dragging||self.tableView.decelerating)return;
    if(self.tgArchiveChecked&&CACurrentMediaTime()-self.tgArchiveChecked<30)return;
    NSUInteger archiveEpoch=self.tg53119Epoch;double archiveStart=CACurrentMediaTime();self.tgArchiveBusy=YES;self.tgArchiveChecked=CACurrentMediaTime();__weak TGChatsController *weakSelf=self;
    [TGDialogsService fetchPageAfter:nil folder:1 completion:^(NSArray *rows,NSDictionary *cursor,BOOL more,NSUInteger total,NSString *error){(void)cursor;TGChatsController *c=weakSelf;if(!c||archiveEpoch!=c.tg53119Epoch)return;c.tgArchiveBusy=NO;if(![c tgFolderAccountValid]||error||!rows)return;BOOL exists=rows.count>0||total>0||more;BOOL changed=!c.tgArchiveKnown||c.tgArchiveExists!=exists;c.tgArchiveKnown=YES;c.tgArchiveExists=exists;for(NSDictionary *r in rows)if(r[@"peerKey"])[c tgRememberRow:r];if(changed)[c tgLayoutHeader];}];
    if(measure)TGPerfMetric(@"nav_archive_ms",(CACurrentMediaTime()-archiveStart)*1000);
}

- (void)tgIndexTick {
    if(CACurrentMediaTime()<self.tgForegroundUntil||!self.view.window||self.tgIndexBusy||self.loading||self.updateBusy||self.tgArchiveBusy||self.tableView.dragging||self.tableView.decelerating)return;
    CFTimeInterval now=CACurrentMediaTime();
    if(now<self.tgIndexNext)return;
    if(!self.tgIndexActive){
        self.tgIndexActive=YES;self.tgIndexFolder=0;self.tgIndexCursor=nil;
        self.tgIndexRows=[NSMutableDictionary dictionary];self.tgIndexCursors=[NSMutableSet set];
    }
    self.tgIndexBusy=YES;NSUInteger indexEpoch=self.tg53119Epoch;
    __weak TGChatsController *weakSelf=self;
    [TGDialogsService fetchPageAfter:self.tgIndexCursor folder:self.tgIndexFolder completion:^(NSArray *rows,NSDictionary *cursor,BOOL more,NSUInteger total,NSString *error){
        (void)total;TGChatsController *c=weakSelf;if(!c||indexEpoch!=c.tg53119Epoch)return;c.tgIndexBusy=NO;
        if(![c tgFolderAccountValid])return;
        if(error||!rows){c.tgIndexNext=CACurrentMediaTime()+10;return;}
        for(NSDictionary *r in rows){NSString *key=r[@"peerKey"];if(key.length){c.tgIndexRows[key]=[c tgRememberRow:TGReadMerge(r)];}}
        if(![c tgKeyboardQuiet]){if(c.tgQuery.length)[c tgApplySearch];else [c tgScheduleFolderRows];}
        if(more){
            NSString *signature=cursor?[NSString stringWithFormat:@"%@:%@:%@",cursor[@"peerKey"],cursor[@"topMessage"],cursor[@"date"]]:nil;
            if(!signature||[c.tgIndexCursors containsObject:signature]){c.tgIndexActive=NO;c.tgIndexNext=CACurrentMediaTime()+60;NSLog(@"[SearchIndex] Pagination incomplete; retry scheduled");return;}
            [c.tgIndexCursors addObject:signature];c.tgIndexCursor=cursor;c.tgIndexNext=CACurrentMediaTime()+0.25;return;
        }
        if(c.tgIndexFolder==0){c.tgIndexFolder=1;c.tgIndexCursor=nil;[c.tgIndexCursors removeAllObjects];c.tgIndexNext=CACurrentMediaTime()+0.25;return;}
        c.tgIndexActive=NO;c.tgIndexNext=CACurrentMediaTime()+120;
        c.tgKnownRows=c.tgIndexRows;[c tgIndexChanged];c.tgIndexRows=nil;c.tgFolderIndexComplete=YES;c.tgFolderRowsDirty=YES;
        TGCacheWrite(@"dialogs:known",[c.tgKnownRows allValues]);
        if(![c tgKeyboardQuiet]){if(c.tgQuery.length)[c tgApplySearch];else [c tgScheduleFolderRows];}
        NSLog(@"[SearchIndex] Both folders indexed: %lu dialogs",(unsigned long)c.tgKnownRows.count);
    }];
}
@end
