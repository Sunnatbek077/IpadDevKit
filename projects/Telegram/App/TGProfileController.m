#import "TGOrganization.h"
#import "TGManagement53126.h"
#import "TGChatManagement53119.h"
#import "TGPerf5316.h"
#import "TGAppearance.h"
#import "TGPrivacyController.h"
#import "TGStorageController.h"
#import "TGProfileEditController.h"
#import "TGActiveSessionsController.h"
#import "TGProfileController.h"
#import "TGProfileService.h"
#import "TGChatAvatarService.h"
#import "TGLocalCache.h"
#import "TGConversationController.h"
#import "TGAppDelegate.h"
#include "auth_store.h"

@interface TGAppDelegate (SettingsActions)
- (void)showAccounts;
- (void)addAccountFromSettings;
- (void)confirmLogout;
@end

#import <QuartzCore/QuartzCore.h>
#include <math.h>

// Original 28pt vector glyphs; no external assets or font dependency.
static NSArray *TG110RootSections(void) {
    return @[@[@"My Profile", @"Saved Messages", @"Chat Folders"],
             @[@"General", @"Notifications and Sounds", @"Privacy and Security", @"Data and Storage", @"Devices", @"Appearance", @"Stickers and Emoji"],
             @[@"Telegram Stars"], @[@"Help and Support", @"About Telegram Legacy"]];
}
static NSDictionary *TG110Groups(void) {
    return @{@"My Profile":@[@"Edit Profile",@"Profile settings"],
             @"Saved Messages":@[@"Open Saved Messages",@"Saved by Chat",@"Pinned saved chats",@"Saved Tags"],
             @"General":@[@"Auto-Correction",@"Cloud Drafts",@"Unread Activity",@"Manage Chats",@"Contacts and Suggestions"],
             @"Privacy and Security":@[@"Privacy controls",@"Chat Privacy",@"Telegram Passport"],
             @"Data and Storage":@[@"Storage and Downloads"],
             @"Devices":@[@"Active Sessions",@"Session preferences"],
             @"Stickers and Emoji":@[@"Sticker Library",@"Reactions and Emoji"],
             @"Help and Support":@[@"Help and information"],
             @"Account":@[@"Accounts",@"Add Account",@"Log Out"]};
}
static UIImage *TG110Icon(NSString *name) {
    static NSCache *cache;static dispatch_once_t once;
    dispatch_once(&once,^{cache=[NSCache new];cache.countLimit=45;});
    UIImage *img=[cache objectForKey:name];if(img)return img;
    NSDictionary *kinds=@{@"My Profile":@"person",@"Edit Profile":@"person",@"Profile settings":@"sliders",@"Account":@"person",@"Accounts":@"people",@"Add Account":@"plus",@"Saved Messages":@"bookmark",@"Open Saved Messages":@"bookmark",@"Saved by Chat":@"chat",@"Pinned saved chats":@"pin",@"Saved Tags":@"tag",@"Chat Folders":@"folder",@"General":@"sliders",@"Auto-Correction":@"check",@"Cloud Drafts":@"draft",@"Unread Activity":@"activity",@"Manage Chats":@"chat",@"Contacts and Suggestions":@"people",@"Notifications and Sounds":@"bell",@"Privacy and Security":@"shield",@"Privacy controls":@"shield",@"Chat Privacy":@"lock",@"Telegram Passport":@"card",@"Data and Storage":@"disk",@"Storage and Downloads":@"disk",@"Devices":@"devices",@"Active Sessions":@"devices",@"Session preferences":@"sliders",@"Appearance":@"sun",@"Stickers and Emoji":@"smile",@"Sticker Library":@"sticker",@"Reactions and Emoji":@"smile",@"Telegram Stars":@"star",@"Help and Support":@"help",@"Help and information":@"help",@"About Telegram Legacy":@"info",@"Log Out":@"exit"};
    NSString *kind=kinds[name];if(!kind)return nil;
    NSDictionary *colors=@{@"person":@0xa04f68,@"people":@0x507c9c,@"plus":@0x507c9c,@"bookmark":@0x477dc1,@"chat":@0x527e99,@"pin":@0x94734e,@"tag":@0x8466aa,@"folder":@0x4c8caa,@"sliders":@0x66748d,@"check":@0x4c896e,@"draft":@0x6e789c,@"activity":@0xad7950,@"bell":@0xb95556,@"shield":@0x7b6caa,@"lock":@0x7b6caa,@"card":@0x806b9a,@"disk":@0x35846e,@"devices":@0xac793f,@"sun":@0x397f9e,@"smile":@0x9a7643,@"sticker":@0x9a7643,@"star":@0xa77b31,@"help":@0x4d849b,@"info":@0x687481,@"exit":@0xb95556};
    NSUInteger rgb=[colors[kind] unsignedIntegerValue];
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28,28),NO,0);
    [[UIColor colorWithRed:((rgb>>16)&255)/255. green:((rgb>>8)&255)/255. blue:(rgb&255)/255. alpha:1] setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,0,28,28) cornerRadius:6] fill];
    CGContextRef c=UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(c,[UIColor whiteColor].CGColor);CGContextSetFillColorWithColor(c,[UIColor whiteColor].CGColor);
    CGContextSetLineWidth(c,1.65);CGContextSetLineCap(c,kCGLineCapRound);CGContextSetLineJoin(c,kCGLineJoinRound);
    void (^line)(CGFloat,CGFloat,CGFloat,CGFloat)=^(CGFloat x,CGFloat y,CGFloat X,CGFloat Y){CGContextMoveToPoint(c,x,y);CGContextAddLineToPoint(c,X,Y);CGContextStrokePath(c);};
    void (^oval)(CGFloat,CGFloat,CGFloat,CGFloat)=^(CGFloat x,CGFloat y,CGFloat w,CGFloat h){CGContextStrokeEllipseInRect(c,CGRectMake(x,y,w,h));};
    void (^rect)(CGFloat,CGFloat,CGFloat,CGFloat)=^(CGFloat x,CGFloat y,CGFloat w,CGFloat h){CGContextStrokeRect(c,CGRectMake(x,y,w,h));};
    if([kind isEqual:@"person"]||[kind isEqual:@"people"]){oval(10,5,8,8);CGContextMoveToPoint(c,6,23);CGContextAddQuadCurveToPoint(c,14,12,22,23);CGContextStrokePath(c);if([kind isEqual:@"people"]){line(5,9,7,9);line(22,9,24,9);}}
    else if([kind isEqual:@"plus"]){line(6,14,22,14);line(14,6,14,22);}
    else if([kind isEqual:@"bookmark"]){CGContextMoveToPoint(c,8,5);CGContextAddLineToPoint(c,20,5);CGContextAddLineToPoint(c,20,23);CGContextAddLineToPoint(c,14,18);CGContextAddLineToPoint(c,8,23);CGContextClosePath(c);CGContextStrokePath(c);}
    else if([kind isEqual:@"folder"]){CGContextMoveToPoint(c,5,9);CGContextAddLineToPoint(c,5,6);CGContextAddLineToPoint(c,12,6);CGContextAddLineToPoint(c,15,9);CGContextAddLineToPoint(c,23,9);CGContextAddLineToPoint(c,23,22);CGContextAddLineToPoint(c,5,22);CGContextClosePath(c);CGContextStrokePath(c);}
    else if([kind isEqual:@"sliders"]){for(int i=0;i<3;i++){CGFloat y=7+i*7,x=i==1?18:10;line(5,y,x-2,y);line(x+2,y,23,y);oval(x-2,y-2,4,4);}}
    else if([kind isEqual:@"bell"]){CGContextMoveToPoint(c,6,20);CGContextAddQuadCurveToPoint(c,9,16,9,11);CGContextAddQuadCurveToPoint(c,14,2,19,11);CGContextAddQuadCurveToPoint(c,19,16,22,20);CGContextClosePath(c);CGContextStrokePath(c);line(12,23,16,23);}
    else if([kind isEqual:@"shield"]){CGContextMoveToPoint(c,14,4);CGContextAddLineToPoint(c,22,8);CGContextAddLineToPoint(c,22,14);CGContextAddQuadCurveToPoint(c,22,20,14,24);CGContextAddQuadCurveToPoint(c,6,20,6,14);CGContextAddLineToPoint(c,6,8);CGContextClosePath(c);CGContextStrokePath(c);line(10,14,13,17);line(13,17,18,11);}
    else if([kind isEqual:@"lock"]){rect(8,13,12,10);CGContextMoveToPoint(c,10,13);CGContextAddLineToPoint(c,10,9);CGContextAddQuadCurveToPoint(c,14,2,18,9);CGContextAddLineToPoint(c,18,13);CGContextStrokePath(c);line(14,17,14,19);}
    else if([kind isEqual:@"disk"]){oval(6,5,16,6);line(6,8,6,20);line(22,8,22,20);for(int i=0;i<3;i++){CGFloat y=12+4*i;CGContextMoveToPoint(c,6,y);CGContextAddQuadCurveToPoint(c,14,y+6,22,y);CGContextStrokePath(c);}}
    else if([kind isEqual:@"devices"]){rect(4,6,16,12);line(8,21,16,21);line(12,18,12,21);rect(19,12,5,11);}
    else if([kind isEqual:@"sun"]){oval(9,9,10,10);for(int i=0;i<8;i++){CGFloat a=i*M_PI/4;line(14+7*cos(a),14+7*sin(a),14+10*cos(a),14+10*sin(a));}}
    else if([kind isEqual:@"smile"]||[kind isEqual:@"sticker"]){if([kind isEqual:@"smile"])oval(5,5,18,18);else {CGContextMoveToPoint(c,5,5);CGContextAddLineToPoint(c,23,5);CGContextAddLineToPoint(c,23,15);CGContextAddLineToPoint(c,15,23);CGContextAddLineToPoint(c,5,23);CGContextClosePath(c);CGContextStrokePath(c);line(15,23,15,15);line(15,15,23,15);}CGContextFillEllipseInRect(c,CGRectMake(9,10,2,2));CGContextFillEllipseInRect(c,CGRectMake(17,10,2,2));CGContextMoveToPoint(c,10,16);CGContextAddQuadCurveToPoint(c,14,20,18,16);CGContextStrokePath(c);}
    else if([kind isEqual:@"star"]){for(int i=0;i<10;i++){CGFloat a=-M_PI/2+i*M_PI/5,r=i%2?4.3:10;CGFloat x=14+r*cos(a),y=14+r*sin(a);if(!i)CGContextMoveToPoint(c,x,y);else CGContextAddLineToPoint(c,x,y);}CGContextClosePath(c);CGContextStrokePath(c);}
    else if([kind isEqual:@"info"]||[kind isEqual:@"help"]){oval(5,5,18,18);if([kind isEqual:@"info"]){line(14,13,14,20);CGContextFillEllipseInRect(c,CGRectMake(13,8,2,2));}else{CGContextMoveToPoint(c,10,10);CGContextAddQuadCurveToPoint(c,14,4,18,10);CGContextAddQuadCurveToPoint(c,20,13,14,15);CGContextAddLineToPoint(c,14,17);CGContextStrokePath(c);CGContextFillEllipseInRect(c,CGRectMake(13,19,2,2));}}
    else if([kind isEqual:@"exit"]){rect(5,5,10,18);line(11,14,24,14);line(20,10,24,14);line(20,18,24,14);}
    else if([kind isEqual:@"chat"]){CGContextMoveToPoint(c,5,6);CGContextAddLineToPoint(c,23,6);CGContextAddLineToPoint(c,23,19);CGContextAddLineToPoint(c,13,19);CGContextAddLineToPoint(c,8,23);CGContextAddLineToPoint(c,8,19);CGContextAddLineToPoint(c,5,19);CGContextClosePath(c);CGContextStrokePath(c);line(9,11,19,11);line(9,15,16,15);}
    else if([kind isEqual:@"pin"]){line(9,6,19,6);line(11,6,11,13);line(17,6,17,13);line(8,16,20,16);line(8,16,11,13);line(20,16,17,13);line(14,16,14,24);}
    else if([kind isEqual:@"tag"]){CGContextMoveToPoint(c,5,5);CGContextAddLineToPoint(c,15,5);CGContextAddLineToPoint(c,24,14);CGContextAddLineToPoint(c,14,24);CGContextAddLineToPoint(c,5,15);CGContextClosePath(c);CGContextStrokePath(c);oval(8,8,4,4);}
    else if([kind isEqual:@"check"]){oval(5,5,18,18);line(9,14,13,18);line(13,18,20,11);}
    else if([kind isEqual:@"draft"]){rect(6,5,12,18);line(10,10,15,10);line(10,14,15,14);line(15,20,23,12);line(15,20,15,16);}
    else if([kind isEqual:@"activity"]){line(5,15,9,15);line(9,15,12,7);line(12,7,16,21);line(16,21,19,15);line(19,15,23,15);}
    else if([kind isEqual:@"card"]){rect(5,7,18,14);oval(8,10,5,5);line(8,18,13,18);line(16,11,20,11);line(16,16,20,16);}
    img=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();if(img)[cache setObject:img forKey:name];return img;
}
@interface TG110SettingsGroup : UITableViewController
@property(nonatomic,strong) NSArray *rows;
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,copy) void (^open)(NSString *, UIViewController *);
@end
@implementation TG110SettingsGroup
- (void)viewDidLoad {[super viewDidLoad];self.tableView.rowHeight=53;self.tableView.tableFooterView=[UIView new];}
- (void)viewWillAppear:(BOOL)animated {[super viewWillAppear:animated];TGThemeApplyChrome(self);TGThemeTable(self.tableView);[self.tableView reloadData];}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {return self.rows.count;}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"group"];if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"group"];
    NSString *name=self.rows[path.row];TGThemeCell(cell);cell.textLabel.text=name;cell.imageView.image=TG110Icon(name);cell.accessoryView=nil;cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;cell.selectionStyle=UITableViewCellSelectionStyleDefault;
    if([name isEqual:@"Log Out"])cell.textLabel.textColor=TGThemeColor(@"danger");
    if([name isEqual:@"Auto-Correction"]){UISwitch *toggle=[UISwitch new];toggle.on=[[NSUserDefaults standardUserDefaults] boolForKey:@"TGComposerAutoCorrection"];toggle.accessibilityLabel=name;[toggle addTarget:self action:@selector(correction:) forControlEvents:UIControlEventValueChanged];cell.accessoryView=toggle;cell.accessoryType=UITableViewCellAccessoryNone;cell.selectionStyle=UITableViewCellSelectionStyleNone;}
    return cell;
}
- (void)correction:(UISwitch *)toggle {if(TGCMSlotValid(self.slot))[[NSUserDefaults standardUserDefaults] setBool:toggle.on forKey:@"TGComposerAutoCorrection"];}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];if(!TGCMSlotValid(self.slot)||self.navigationController.topViewController!=self||!self.view.window||path.row>=self.rows.count)return;
    NSString *name=self.rows[path.row];if(![name isEqual:@"Auto-Correction"]&&self.open)self.open(name,self);
}
@end

@interface TGProfileController () <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) UIView *header;
@property(nonatomic,strong) NSDictionary *profile;
@property(nonatomic,strong) NSArray *sections;
@property(nonatomic,strong) UISearchBar *search;
@property(nonatomic,strong) UIButton *accountButton;
@property(nonatomic,copy) NSString *selectedSetting;
@property(nonatomic,copy) NSString *settingsSlot;
- (void)tg110OpenRoot:(NSString *)name;
- (void)tg110OpenLeaf:(NSString *)name owner:(UIViewController *)owner;

@property(nonatomic, strong) UIView *panel;
@property(nonatomic, strong) UIImageView *avatar;
@property(nonatomic,strong) TGProfileEditController *cachedEditor;
@property(nonatomic, strong) UILabel *initial;
@property(nonatomic, strong) UILabel *nameLabel;
@property(nonatomic, strong) UILabel *usernameLabel;
@property(nonatomic, strong) UILabel *statusLabel;
@property(nonatomic, strong) UILabel *detailsLabel;
@property(nonatomic, strong) UILabel *footerLabel;

@property(nonatomic, strong)
    UIActivityIndicatorView *spinner;

@property(nonatomic, strong)
    UIBarButtonItem *refreshButton;

@property(nonatomic, assign) BOOL loading;
@property(nonatomic,assign) NSUInteger tg93Selection;
- (void)tg93OpenSetting:(NSString *)name owner:(UIViewController *)owner;
- (void)tg105ApplyProfile:(NSDictionary *)profile avatar:(UIImage *)avatar;
- (void)tg105LoadAvatar;

@end

@implementation TGProfileController
- (void)viewWillAppear:(BOOL)animated{TGPerfBegin(@"settings_will_appear");[super viewWillAppear:animated];[self tgApplyAppearance];}
- (void)viewDidAppear:(BOOL)animated{
    [super viewDidAppear:animated];TGPerfBegin(@"settings_did_appear");
    UISplitViewController *split=self.splitViewController;
    if(!self.selectedSetting&&split&&!split.collapsed&&self.tabBarController.selectedViewController==split){
        __weak TGProfileController *weak=self;
        dispatch_async(dispatch_get_main_queue(),^{TGProfileController *c=weak;if(c&&!c.selectedSetting&&c.view.window&&c.tabBarController.selectedViewController==split&&!split.collapsed)[c tg110OpenRoot:@"General"];});
    }
}
- (void)tgApplyAppearance{TGThemeApplyChrome(self);TGThemeTable(self.table);TGThemeSearch(self.search);[self.accountButton setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];self.view.backgroundColor=TGThemeColor(@"group");self.panel.backgroundColor=TGThemeColor(@"surface");self.nameLabel.textColor=TGThemeColor(@"text");self.usernameLabel.textColor=TGThemeColor(@"secondary");self.statusLabel.textColor=TGThemeColor(@"secondary");self.detailsLabel.textColor=TGThemeColor(@"secondary");self.footerLabel.textColor=TGThemeColor(@"secondary");self.table.separatorColor=TGThemeColor(@"pressed");[self.table reloadData];}

- (UILabel *)makeLabel:
    (CGFloat)size
    color:(UIColor *)color
    bold:(BOOL)bold
{
    UILabel *label = [[UILabel alloc] init];

    label.textAlignment = NSTextAlignmentCenter;

    label.textColor = color;

    label.font = bold
        ? [UIFont boldSystemFontOfSize:size]
        : [UIFont systemFontOfSize:size];

    label.numberOfLines = 1;

    label.adjustsFontSizeToFitWidth = YES;
    label.minimumScaleFactor = 0.65;

    return label;
}

- (void)viewDidLoad
{
    TGPerfBegin(@"settings_load");[super viewDidLoad];

    self.navigationItem.title = @"Settings";
    self.navigationItem.leftBarButtonItem = nil;
    self.automaticallyAdjustsScrollViewInsets = NO;

    self.view.backgroundColor =
        [UIColor colorWithWhite:0.95 alpha:1.0];

    self.refreshButton = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:
            UIBarButtonSystemItemRefresh
        target:self
        action:@selector(refreshProfile)];

    self.navigationItem.rightBarButtonItem =
        self.refreshButton;

    self.panel = [[UIView alloc] init];

    self.panel.backgroundColor =
        [UIColor whiteColor];

    self.panel.layer.cornerRadius = 10;

    self.table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    self.table.dataSource = self; self.table.delegate = self;
    self.table.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    self.table.backgroundColor = [UIColor clearColor];
    self.table.rowHeight = 48; self.table.sectionHeaderHeight = 12;
    self.table.sectionFooterHeight = 5;
    self.table.autoresizingMask = UIViewAutoresizingNone;
    [self.view addSubview:self.table];
    self.settingsSlot=TGCMCurrentSlot();
    self.sections = TG110RootSections();
    self.header = [[UIView alloc] initWithFrame:CGRectMake(0,0,320,158)];
    [self.header addSubview:self.panel];
    self.search=[[UISearchBar alloc] initWithFrame:CGRectZero];self.search.delegate=self;
    self.search.placeholder=@"Search settings";self.search.searchBarStyle=UISearchBarStyleMinimal;
    self.search.autocapitalizationType=UITextAutocapitalizationTypeNone;
    [self.header addSubview:self.search];
    self.accountButton=[UIButton buttonWithType:UIButtonTypeSystem];
    [self.accountButton setTitle:@"Manage account" forState:UIControlStateNormal];
    self.accountButton.titleLabel.font=[UIFont systemFontOfSize:14];
    [self.accountButton addTarget:self action:@selector(tg110Account) forControlEvents:UIControlEventTouchUpInside];
    [self.panel addSubview:self.accountButton];
    self.table.tableHeaderView = self.header;
    self.avatar = [[UIImageView alloc] init];

    self.avatar.backgroundColor =
        [UIColor colorWithRed:0.16
                        green:0.57
                         blue:0.85
                        alpha:1.0];

    self.avatar.contentMode =
        UIViewContentModeScaleAspectFill;

    self.avatar.clipsToBounds = YES;
    self.avatar.layer.cornerRadius = 29;

    [self.panel addSubview:self.avatar];

    self.initial = [self makeLabel:32
        color:[UIColor whiteColor]
        bold:NO];

    self.initial.text = @"T";

    [self.avatar addSubview:self.initial];

    self.nameLabel = [self makeLabel:18
        color:TGThemeColor(@"text")
        bold:YES];

    self.nameLabel.text = @"Connecting...";

    [self.panel addSubview:self.nameLabel];

    self.usernameLabel = [self makeLabel:13
        color:TGThemeColor(@"secondary")
        bold:NO];

    [self.panel addSubview:self.usernameLabel];

    self.statusLabel = [self makeLabel:11
        color:TGThemeColor(@"secondary")
        bold:NO];

    self.statusLabel.numberOfLines = 2;
    self.statusLabel.text = @"Establishing session";

    [self.panel addSubview:self.statusLabel];

    self.detailsLabel = [self makeLabel:15
        color:[UIColor darkGrayColor]
        bold:NO];

    self.detailsLabel.numberOfLines = 3;

    self.detailsLabel.text =
        @"MTProto 2.0  ·  API Layer 225\n"
         "ARMv7s  ·  iOS 8.4.1";

    [self.panel addSubview:self.detailsLabel];

    self.footerLabel = [self makeLabel:13
        color:TGThemeColor(@"secondary")
        bold:NO];

    self.footerLabel.text =
        [NSString stringWithFormat:@"Telegram Legacy v%@", [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"Unknown"];

    self.footerLabel.frame = CGRectMake(0,0,320,44);
    self.table.tableFooterView = self.footerLabel;

    self.spinner = [[UIActivityIndicatorView alloc]
        initWithActivityIndicatorStyle:
            UIActivityIndicatorViewStyleGray];

    self.spinner.hidesWhenStopped = YES;

    [self.panel addSubview:self.spinner];

    if(self.initialProfile){[self tg105ApplyProfile:self.initialProfile avatar:nil];self.initialProfile=nil;[self tg105LoadAvatar];}
    else {
        NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
        __weak TGProfileController *weak=self;
        TGCacheRead(@"profile:self:v105",^(NSArray *rows){
            TGProfileController *c=weak;NSDictionary *seed=rows.firstObject;
            if(c&&!c.profile&&tg_auth_store_matches(slot.UTF8String)&&!tg_auth_store_disabled()&&[seed isKindOfClass:[NSDictionary class]]&&[seed[@"id"] isKindOfClass:[NSNumber class]]&&[seed[@"id"] longLongValue]>0){[c tg105ApplyProfile:seed avatar:nil];[c tg105LoadAvatar];}
        });
    }
    [self refreshProfile];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];

    CGFloat width = CGRectGetWidth(self.view.bounds);
    CGFloat height = CGRectGetHeight(self.view.bounds);
    CGFloat top = self.topLayoutGuide.length, bottom = self.bottomLayoutGuide.length;
    CGFloat w = MIN(MAX(width - 20, 1), 620);
    self.table.frame = CGRectMake((width-w)/2,top,w,MAX(0,height-top-bottom));
    if (fabs(CGRectGetWidth(self.header.frame)-w)>0.5) {
        self.header.frame = CGRectMake(0,0,w,158);
        self.table.tableHeaderView = self.header;
    }
    self.search.frame=CGRectMake(0,0,w,44);
    self.panel.frame=CGRectMake(0,46,w,106);
    self.avatar.frame=CGRectMake(10,12,58,58);
    self.initial.frame=self.avatar.bounds;
    self.nameLabel.textAlignment=NSTextAlignmentLeft;
    self.usernameLabel.textAlignment=NSTextAlignmentLeft;
    self.statusLabel.textAlignment=NSTextAlignmentLeft;
    self.nameLabel.frame=CGRectMake(78,9,MAX(1,w-88),25);
    self.usernameLabel.frame=CGRectMake(78,34,MAX(1,w-88),18);
    self.statusLabel.frame=CGRectMake(78,52,MAX(1,w-88),20);
    self.accountButton.frame=CGRectMake(78,72,MAX(1,w-88),32);
    self.accountButton.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;
    self.detailsLabel.hidden=YES;
    self.spinner.center=CGPointMake(39,86);
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {return self.sections.count;}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {return [self.sections[section] count];}
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text {
    NSString *query=[text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSMutableArray *sections=[NSMutableArray array];
    for(NSArray *section in TG110RootSections()){
        NSMutableArray *matches=[NSMutableArray array];
        for(NSString *name in section){
            BOOL match=!query.length||[name rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound;
            if(!match)for(NSString *leaf in TG110Groups()[name])if([leaf rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound){match=YES;break;}
            if(match)[matches addObject:name];
        }
        if(matches.count)[sections addObject:matches];
    }
    if(query.length){for(NSString *name in TG110Groups()[@"Account"])if([name rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound){[sections insertObject:@[@"Account"] atIndex:0];break;}}
    self.sections=sections;
    if(!sections.count){UILabel *empty=[self makeLabel:14 color:TGThemeColor(@"secondary") bold:NO];empty.text=@"No matching settings";self.table.backgroundView=empty;}else self.table.backgroundView=nil;
    [self.table reloadData];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {[searchBar resignFirstResponder];}
- (void)tg110Account {[self tg110OpenRoot:@"Account"];}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"settings"];
    if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"settings"];
    TGThemeCell(cell);NSString *name=self.sections[path.section][path.row];BOOL active=[name isEqual:self.selectedSetting];
    cell.textLabel.text=name;cell.textLabel.font=[UIFont systemFontOfSize:16];
    cell.imageView.image=TG110Icon(name);cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    cell.backgroundColor=active?TGThemeColor(@"pressed"):TGThemeColor(@"surface");
    cell.textLabel.textColor=active?TGThemeColor(@"accent"):TGThemeColor(@"text");
    cell.accessibilityTraits=UIAccessibilityTraitButton|(active?UIAccessibilityTraitSelected:0);
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    TGPerfBegin(@"settings_select");[tableView deselectRowAtIndexPath:path animated:YES];
    if(path.section>=self.sections.count||path.row>=[self.sections[path.section] count])return;
    [self tg110OpenRoot:self.sections[path.section][path.row]];
}
- (void)tg110OpenRoot:(NSString *)name {
    if(!TGCMSlotValid(self.settingsSlot)||!self.view.window)return;
    [self.search resignFirstResponder];
    NSUInteger token=++self.tg93Selection;
    self.selectedSetting=name;[self.table reloadData];
    UISplitViewController *split=self.splitViewController;
    if(split&&!split.collapsed&&split.viewControllers.count==2){
        UINavigationController *detail=(id)split.viewControllers.lastObject;
        if(![detail isKindOfClass:[UINavigationController class]]||detail.presentedViewController)return;
        UIViewController *host=detail.viewControllers.firstObject;
        if(!host)return;
        [detail.view endEditing:YES];
        if(detail.topViewController!=host)[detail popToRootViewControllerAnimated:NO];
        NSString *slot=TGCMCurrentSlot();__weak TGProfileController *weak=self;
        dispatch_async(dispatch_get_main_queue(),^{
            TGProfileController *c=weak;
            if(!c||c.tg93Selection!=token||!TGCMSlotValid(slot)||
               c.tabBarController.selectedViewController!=split||
               split.collapsed||split.viewControllers.lastObject!=detail||
               detail.topViewController!=host||!host.view.window)return;
            [c tg93OpenSetting:name owner:host];
        });return;
    }
    [self tg93OpenSetting:name owner:self];
}

- (void)tg93OpenSetting:(NSString *)name owner:(UIViewController *)owner {
    NSArray *rows=TG110Groups()[name];
    if(rows.count){
        TG110SettingsGroup *group=[[TG110SettingsGroup alloc]initWithStyle:UITableViewStyleGrouped];
        group.title=name;group.rows=rows;group.slot=TGCMCurrentSlot();
        __weak TGProfileController *weak=self;
        group.open=^(NSString *leaf,UIViewController *host){TGProfileController *c=weak;if(c)[c tg110OpenLeaf:leaf owner:host];};
        [owner.navigationController pushViewController:group animated:YES];return;
    }
    [self tg110OpenLeaf:name owner:owner];
}
- (void)tg110ProfileUnavailable:(UIViewController *)owner {
    [self refreshProfile];
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Profile not ready" message:@"Wait for your account to load, then try again." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    if(!owner.presentedViewController)[owner presentViewController:alert animated:YES completion:nil];
}
- (void)tg110OpenLeaf:(NSString *)name owner:(UIViewController *)owner {
    if(!TGCMSlotValid(self.settingsSlot)||!owner.view.window)return;
    if([name isEqual:@"Edit Profile"])name=@"My Profile";
    if([name isEqual:@"Open Saved Messages"])name=@"Saved Messages";
    if([name isEqual:@"Privacy controls"])name=@"Privacy and Security";
    if([name isEqual:@"Storage and Downloads"])name=@"Data and Storage";

    TGAppDelegate *app=(TGAppDelegate *)[UIApplication sharedApplication].delegate;
    if([name isEqualToString:@"My Profile"]){
        if(![self.profile[@"id"] unsignedLongLongValue]){[self tg110ProfileUnavailable:owner];return;}
        __weak TGProfileController *weakSelf=self;
        if(!self.cachedEditor||self.cachedEditor.navigationController)self.cachedEditor=[[TGProfileEditController alloc] initWithUserID:self.profile[@"id"] onChange:^{[weakSelf refreshProfile];}];
        TGProfileEditController *editor=self.cachedEditor;[editor tg105SeedProfile:self.profile avatar:self.avatar.image];
        [owner.navigationController pushViewController:editor animated:YES];return;
    }
    if([name isEqualToString:@"Telegram Stars"]){TG109OpenStars(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Telegram Passport"]){TG109OpenPassport(owner,TGCMCurrentSlot());return;}
    // TG109OpenExport remains internal; the crash-prone preview is intentionally not exposed.
    if([name isEqualToString:@"Profile settings"]){TG103OpenProfile(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Pinned saved chats"]){TG103OpenPinnedSaved(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Session preferences"]){TG103OpenSessions(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Help and information"]){TG103OpenSupport(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Chat Folders"]){TG27OpenFolderManager(owner);return;}
    if([name isEqualToString:@"Saved by Chat"]){TG27OpenSavedSources(owner);return;}
    if([name isEqualToString:@"Manage Chats"]){TG89OpenChatManagement(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Contacts and Suggestions"]){TG99OpenContacts(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Reactions and Emoji"]){TG99OpenReactions(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Chat Privacy"]){TG99OpenPrivacy(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Sticker Library"]){TG91OpenStickerLibrary(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Cloud Drafts"]){TG33OpenDrafts(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Unread Activity"]){TG33OpenActivity(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Saved Tags"]){TG26SavedTags(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Appearance"]){[owner.navigationController pushViewController:[[TGAppearanceController alloc] initWithStyle:UITableViewStyleGrouped] animated:YES];return;}
    if([name isEqualToString:@"Notifications and Sounds"]){TG80OpenNotifications(owner,TGCMCurrentSlot());return;}
    if([name isEqualToString:@"Privacy and Security"]){[owner.navigationController pushViewController:[[TGPrivacyController alloc] initWithStyle:UITableViewStyleGrouped] animated:YES];return;}
    if([name isEqualToString:@"Data and Storage"]){[owner.navigationController pushViewController:[[TGStorageController alloc] initWithStyle:UITableViewStyleGrouped] animated:YES];return;}
    if([name isEqualToString:@"Active Sessions"]){[owner.navigationController pushViewController:[[TGActiveSessionsController alloc] initWithStyle:UITableViewStyleGrouped] animated:YES];return;}
    if([name isEqualToString:@"Accounts"]){[app showAccounts];return;}
    if([name isEqualToString:@"Add Account"]){[app addAccountFromSettings];return;}
    if([name isEqualToString:@"Log Out"]){[app confirmLogout];return;}
    if([name isEqualToString:@"Saved Messages"]){
        NSNumber *uid=self.profile[@"id"]; if(!uid || ![uid unsignedLongLongValue]){[self tg110ProfileUnavailable:owner];return;}
        NSDictionary *dialog=@{@"name":@"Saved Messages",@"peerKey":[NSString stringWithFormat:@"user:%@",uid],@"peer":@{@"_":@"user",@"id":uid,@"self":@YES}};
        [owner.navigationController pushViewController:[[TGConversationController alloc] initWithDialog:dialog] animated:YES];return;
    }
    if([name isEqual:@"About Telegram Legacy"]){
        UIViewController *about=[UIViewController new];about.title=name;about.view.backgroundColor=TGThemeColor(@"group");
        UILabel *label=[UILabel new];label.textColor=TGThemeColor(@"text");label.font=[UIFont systemFontOfSize:17];label.numberOfLines=0;label.textAlignment=NSTextAlignmentCenter;
        label.text=[NSString stringWithFormat:@"%@\n\nMTProto 2.0 · API Layer 225\nARMv7s · Native UIKit",self.footerLabel.text?:@"Telegram Legacy"];
        label.frame=CGRectInset(about.view.bounds,20,30);label.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[about.view addSubview:label];
        [owner.navigationController pushViewController:about animated:YES];
    }
}

- (void)refreshProfile
{
    if (self.loading)
        return;

    self.loading = YES;
    self.refreshButton.enabled = NO;

    self.statusLabel.text = self.profile?@"Refreshing profile…":@"Connecting to Telegram";
    self.statusLabel.textColor = TGThemeColor(@"secondary");

    [self.spinner startAnimating];

    __weak TGProfileController *weakSelf = self;

    NSString *profileSlot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    [TGProfileService fetchProfile:
        ^(
            NSDictionary *profile,
            UIImage *avatar,
            NSString *error
        ) {

            TGProfileController *controller =
                weakSelf;

            if (!controller||!tg_auth_store_matches(profileSlot.UTF8String)||tg_auth_store_disabled())
                return;

            controller.loading = NO;

            controller.refreshButton.enabled = YES;

            [controller.spinner stopAnimating];

            if (error || !profile) {

                controller.statusLabel.text =
                    error ? error : @"Connection failed";

                controller.statusLabel.textColor =
                    TGThemeColor(@"danger");

                if (!controller.profile)
                    controller.nameLabel.text =
                        @"Offline";

                return;
            }

            TGCacheWrite(@"profile:self:v105",@[profile]);
            [controller tg105ApplyProfile:profile avatar:avatar];
            [controller tg105LoadAvatar];

            controller.statusLabel.text =
                @"Connected to Telegram";

            controller.statusLabel.textColor =
                [UIColor colorWithRed:0.12
                                green:0.65
                                 blue:0.35
                                alpha:1.0];

            controller.detailsLabel.text =
                [NSString stringWithFormat:
                    @"MTProto 2.0  ·  API Layer 225\n"
                     "DC %u  ·  %@\n"
                     "ARMv7s  ·  Native UIKit",
                    tg_auth_home_dc(), avatar
                    ? @"Live avatar"
                    : @"Profile loaded"];

            NSLog(
                @"[TelegramLegacy] Profile interface ready"
            );
        }
    ];
}

- (void)tg105ApplyProfile:(NSDictionary *)profile avatar:(UIImage *)avatar {
            BOOL sameAvatar=[self.profile[@"id"] isEqual:profile[@"id"]]&&[self.profile[@"photoID"] isEqual:profile[@"photoID"]]&&[self.profile[@"photoDC"] isEqual:profile[@"photoDC"]];
            if(!avatar&&sameAvatar&&[profile[@"hasPhoto"] boolValue])avatar=self.avatar.image;
            self.profile = profile;
            [self.table reloadData];

            NSString *first =
                profile[@"firstName"];

            NSString *last =
                profile[@"lastName"];

            NSString *username =
                profile[@"username"];

            NSString *name =
                [[NSString stringWithFormat:
                    @"%@ %@", first, last]
                    stringByTrimmingCharactersInSet:
                        [NSCharacterSet
                            whitespaceCharacterSet]];

            if (!name.length)
                name = @"Telegram User";

            self.nameLabel.text = name;

            self.usernameLabel.text =
                username.length
                ? [@"@" stringByAppendingString:
                    username]
                : @"No username";

            self.avatar.image = avatar;

            self.initial.hidden =
                avatar != nil;

            if (!avatar && name.length) {

                NSRange range =
                    [name
                        rangeOfComposedCharacterSequenceAtIndex:0];

                self.initial.text =
                    [[name substringWithRange:range]
                        uppercaseString];
            }

}

- (void)tg105LoadAvatar {
    NSDictionary *profile=self.profile;
    if(self.avatar.image||![profile[@"hasPhoto"] boolValue]||![profile[@"photoID"] unsignedLongLongValue]||![profile[@"id"] longLongValue])return;
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    NSDictionary *row=@{@"peerKey":[NSString stringWithFormat:@"user:%@",profile[@"id"]],@"peer":@{@"_":@"user",@"id":profile[@"id"],@"self":@YES,@"photo":@{@"photo_id":profile[@"photoID"],@"dc_id":profile[@"photoDC"]}}};
    __weak TGProfileController *weak=self;
    [TGChatAvatarService fetchAvatarForRow:row completion:^(UIImage *image){
        TGProfileController *c=weak;if(!c||!image||tg_auth_store_disabled()||!tg_auth_store_matches(slot.UTF8String))return;
        for(NSString *key in @[@"id",@"photoID",@"photoDC"])if(![c.profile[key] isEqual:profile[key]])return;
        c.avatar.image=image;c.initial.hidden=YES;
    }];
}

@end
