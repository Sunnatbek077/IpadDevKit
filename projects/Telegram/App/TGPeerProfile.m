#import "TGAnimatedSticker53145.h"
#import "TGManagement53126.h"
#import "TGConversationController.h"
#import "TGPeerProfile.h"
#import "TGChatManagement53119.h"
#import "TGAppearance.h"
#import "TGHistoryService.h"
#import "TGLocalCache.h"
#import "TGPhotoService.h"
#import "TGPhotoViewer.h"
#import "TGChatAvatarService.h"
#import "TGDocument.h"
#import "TGVideo.h"
#import "TGAudio.h"
#import "TGReadState.h"
#import "TGSchemaDecoder.h"
#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#import "TGReadRPC53153.h"
#import "TGAdvancedMessage.h"
#import "TGInputPeer.h"
#include <limits.h>
#import <QuartzCore/QuartzCore.h>
#include "auth_store.h"
#include "rpc.h"
#include "tl.h"
#include <unistd.h>
#include <math.h>

@interface TGPeerReply : NSObject
@property(nonatomic,strong) NSDictionary *value;
@property(nonatomic,copy) NSString *type,*error;
@end
@implementation TGPeerReply
@end
static BOOL TGPeerScope(NSString *slot){return slot.length&&!tg_auth_store_disabled()&&tg_auth_store_matches(slot.UTF8String);}
static bool TGPeerDecode(const uint8_t *bytes,size_t size,void *context){TGPeerReply *r=(__bridge TGPeerReply *)context;TGSchemaDecoder *d=[TGSchemaDecoder new];id o=[d decodeData:[NSData dataWithBytes:bytes length:size] type:r.type];if(![o isKindOfClass:[NSDictionary class]]){r.error=d.error;return false;}r.value=o;return true;}
static BOOL TGPeerInputUser(TLWriter *w,NSDictionary *p){if([p[@"self"] boolValue])return tl_write_u32(w,0xf7c1b13f);return [p[@"id"] unsignedLongLongValue]&&p[@"access_hash"]&&tl_write_u32(w,0xf21158c6)&&tl_write_u64(w,[p[@"id"] unsignedLongLongValue])&&tl_write_u64(w,[p[@"access_hash"] unsignedLongLongValue]);}
static void TGPeerRequest(NSDictionary *dialog,NSString *slot,BOOL photos,NSUInteger offset,void (^done)(NSDictionary *,NSString *)){
    TGNetworkBackground(^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient c={0};int64_t clock=0;int fd=-1;uint8_t body[128];TLWriter w;tl_writer_init(&w,body,sizeof(body));
        NSDictionary *p=dialog[@"peer"];NSString *key=dialog[@"peerKey"];TGPeerReply *r=[TGPeerReply new];NSString *error=nil;BOOL ok=NO;
        if(!TGPeerScope(slot)||!TGAdvancedLayerSupported()){error=@"Account or API layer unavailable";goto end;}
        if([key hasPrefix:@"user:"]){r.type=photos?@"photos.Photos":@"users.UserFull";ok=tl_write_u32(&w,photos?0x91cd32a8:0xb60f5918)&&TGPeerInputUser(&w,p);if(photos)ok=ok&&tl_write_u32(&w,(uint32_t)offset)&&tl_write_u64(&w,0)&&tl_write_u32(&w,20);}
        else if(!photos&&[key hasPrefix:@"chat:"]){r.type=@"messages.ChatFull";ok=tl_write_u32(&w,0xaeb00b34)&&tl_write_u64(&w,[p[@"id"] unsignedLongLongValue]);}
        else if(!photos&&[key hasPrefix:@"channel:"]){r.type=@"messages.ChatFull";ok=p[@"access_hash"]&&tl_write_u32(&w,0x08736a09)&&tl_write_u32(&w,0xf35aec28)&&tl_write_u64(&w,[p[@"id"] unsignedLongLongValue])&&tl_write_u64(&w,[p[@"access_hash"] unsignedLongLongValue]);}
        if(!ok||tg_auth_store_load(&auth,&clock)!=TG_STORE_OK){error=@"Profile unavailable";goto end;}
        fd=TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&c,fd,&auth,clock)){error=@"Connection failed";goto end;}tg_auth_clear(&auth);
        if(!TG53ReadRPC(&c,body,w.offset,TGPeerDecode,(__bridge void *)r))error=r.error?:@"Profile request failed";
        if(!error&&offset==NSUIntegerMax&&!photos&&([key hasPrefix:@"user:"]||[r.value[@"full_chat"][@"available_reactions"][@"_"] isEqual:@"chatReactionsAll"])){
            TGPeerReply *catalog=[TGPeerReply new];catalog.type=@"messages.AvailableReactions";uint8_t cb[8];TLWriter cw;tl_writer_init(&cw,cb,sizeof(cb));
            if(TGPeerScope(slot)&&tl_write_u32(&cw,0x18dea0acu)&&tl_write_u32(&cw,0)&&TG53ReadRPC(&c,cb,cw.offset,TGPeerDecode,(__bridge void *)catalog)){
                NSMutableDictionary *value=[r.value mutableCopy];value[@"tgReactionCatalog"]=catalog.value[@"reactions"]?:@[];r.value=value;
            }
        }
        if(c.usable&&TGPeerScope(slot))tg_rpc_persist(&c);
    end: TGSharedClear(&c);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(),^{if(TGPeerScope(slot)){if([r.value[@"tgReactionCatalog"] isKindOfClass:[NSArray class]])TG66RememberReactionCatalog(r.value[@"tgReactionCatalog"],slot);if(done)done(r.value,error);}});
    }});
}

// Profile actions share the authenticated serial network queue; never retry a mutation blindly.
static bool TGPeerBool(const uint8_t *bytes,size_t size,void *context){(void)context;TLReader reader;bool ok=false;tl_reader_init(&reader,bytes,size);return tl_read_bool(&reader,&ok)&&ok&&!tl_reader_remaining(&reader);}
static void TGPeerAction(NSDictionary *dialog,NSString *slot,NSUInteger action,BOOL enabled,uint64_t cursor,BOOL alwaysComplete,void (^done)(NSDictionary *,NSString *)){
    dispatch_async(TGNetworkQueue(), ^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient c={0};int64_t clock=0;int fd=-1;uint8_t body[128];TLWriter w;tl_writer_init(&w,body,sizeof(body));
        TGPeerReply *reply=[TGPeerReply new];NSString *error=nil;BOOL ok=NO;
        if(!TGPeerScope(slot)||!TGAdvancedLayerSupported()){error=@"Account or API layer unavailable";goto end;}
        if(action==0)ok=tl_write_u32(&w,0x84be5b93u)&&tl_write_u32(&w,0xb8bc5b0cu)&&TGWriteInputPeer(&w,dialog)&&tl_write_u32(&w,0xcacb6ae2u)&&tl_write_u32(&w,4)&&tl_write_u32(&w,enabled?INT32_MAX:0);
        else if(action==1&&[dialog[@"peerKey"] hasPrefix:@"user:"]&&![dialog[@"peer"][@"self"] boolValue])ok=tl_write_u32(&w,enabled?0x2e2e8734u:0xb550d328u)&&tl_write_u32(&w,0)&&TGWriteInputPeer(&w,dialog);
        else if(action==2&&[dialog[@"peerKey"] hasPrefix:@"user:"]&&![dialog[@"peer"][@"self"] boolValue]){reply.type=@"messages.Chats";ok=tl_write_u32(&w,0xe40ca104u)&&TGPeerInputUser(&w,dialog[@"peer"])&&tl_write_u64(&w,cursor)&&tl_write_u32(&w,30);}
        if(!ok||w.error||tg_auth_store_load(&auth,&clock)!=TG_STORE_OK){error=@"Profile action unavailable";goto end;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&c,fd,&auth,clock)||!TGPeerScope(slot)){error=@"Connection or account unavailable";goto end;}tg_auth_clear(&auth);
        if(!tg_rpc_call(&c,body,w.offset,action==2?TGPeerDecode:TGPeerBool,(__bridge void *)reply))error=action==2?@"Unable to load mutual groups":@"Change not confirmed. Reopen profile to verify.";
        if(c.usable&&TGPeerScope(slot))tg_rpc_persist(&c);
    end: TGSharedClear(&c);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(),^{BOOL valid=TGPeerScope(slot);if(done&&(valid||alwaysComplete))done(valid?reply.value:nil,valid?error:@"Account changed");});
    }});
}

void TGFetchChatPolicy(NSDictionary *dialog,NSString *slot,void (^done)(NSDictionary *,NSString *)){
    TGPeerRequest(dialog,slot,NO,NSUIntegerMax,done);
}
void TGFetchPeerDetails(NSDictionary *dialog,NSString *slot,void (^done)(NSDictionary *,NSString *)){
    TGPeerRequest(dialog,slot,NO,0,done);
}
void TGSetPeerBlocked(NSDictionary *dialog,NSString *slot,BOOL blocked,void (^done)(NSString *)){
    TGPeerAction(dialog,slot,1,blocked,0,YES,^(NSDictionary *value,NSString *error){(void)value;if(done)done(error);});
}
void TGSetChatMute(NSDictionary *dialog,NSString *slot,BOOL mute,void (^done)(NSString *)){
    TGPeerAction(dialog,slot,0,mute,0,YES,^(NSDictionary *value,NSString *error){(void)value;if(done)done(error);});
}
static NSDictionary *TGPeerPhoto(NSDictionary *p){return p?TGPhotoMetadata(@{@"_":@"messageMediaPhoto",@"photo":p}):nil;}
static UILabel *TGPeerLabel(CGFloat size,BOOL bold){UILabel *l=[UILabel new];l.font=bold?[UIFont boldSystemFontOfSize:size]:[UIFont systemFontOfSize:size];l.textColor=TGThemeColor(@"text");l.numberOfLines=0;return l;}
static UIImage *TG96MediaGlyph(BOOL video){static UIImage *play,*photo;static dispatch_once_t once;dispatch_once(&once,^{for(NSUInteger i=0;i<2;i++){UIGraphicsBeginImageContextWithOptions(CGSizeMake(20,20),NO,0);[[UIColor whiteColor] setStroke];[[UIColor whiteColor] setFill];UIBezierPath *p=[UIBezierPath bezierPath];if(i==0){[p moveToPoint:CGPointMake(6,3)];[p addLineToPoint:CGPointMake(17,10)];[p addLineToPoint:CGPointMake(6,17)];[p closePath];[p fill];play=UIGraphicsGetImageFromCurrentImageContext();}else{p=[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2,3,16,14) cornerRadius:2];p.lineWidth=1.5;[p stroke];p=[UIBezierPath bezierPath];[p moveToPoint:CGPointMake(3,14)];[p addLineToPoint:CGPointMake(8,9)];[p addLineToPoint:CGPointMake(12,13)];[p addLineToPoint:CGPointMake(15,10)];[p addLineToPoint:CGPointMake(18,13)];p.lineWidth=1.5;[p stroke];photo=UIGraphicsGetImageFromCurrentImageContext();}UIGraphicsEndImageContext();}});return video?play:photo;}
@interface TGPeerMediaCell : UICollectionViewCell
@property(nonatomic,strong) UIImageView *picture;
@property(nonatomic,strong) UILabel *label;
@property(nonatomic,copy) NSString *key;
@property(nonatomic,strong) UIView *badge;
@property(nonatomic,strong) UIImageView *glyph;
@property(nonatomic,strong) UILabel *duration;
- (void)tg96Media:(BOOL)video duration:(NSString *)duration;
@end
@implementation TGPeerMediaCell
- (instancetype)initWithFrame:(CGRect)frame{if((self=[super initWithFrame:frame])){self.picture=[UIImageView new];self.picture.contentMode=UIViewContentModeScaleAspectFill;self.picture.clipsToBounds=YES;[self.contentView addSubview:self.picture];self.label=TGPeerLabel(14,NO);[self.contentView addSubview:self.label];self.badge=[UIView new];self.badge.backgroundColor=[UIColor colorWithWhite:0 alpha:.65];self.badge.layer.cornerRadius=5;self.badge.userInteractionEnabled=NO;self.badge.hidden=YES;[self.contentView addSubview:self.badge];self.glyph=[UIImageView new];[self.badge addSubview:self.glyph];self.duration=TGPeerLabel(12,NO);self.duration.numberOfLines=1;self.duration.textColor=[UIColor whiteColor];[self.badge addSubview:self.duration];}return self;}
- (void)prepareForReuse{[super prepareForReuse];self.key=nil;self.picture.image=nil;self.label.text=nil;self.badge.hidden=YES;self.duration.text=nil;}
- (void)layoutSubviews{[super layoutSubviews];self.picture.frame=self.contentView.bounds;self.label.frame=CGRectInset(self.contentView.bounds,10,5);CGFloat dw=self.duration.text.length?ceil([self.duration.text sizeWithAttributes:@{NSFontAttributeName:self.duration.font}].width)+5:0;CGFloat bw=26+dw;self.badge.frame=CGRectMake(5,MAX(0,self.contentView.bounds.size.height-29),bw,24);self.glyph.frame=CGRectMake(3,2,20,20);self.duration.frame=CGRectMake(25,0,dw,24);}
- (void)tg96Media:(BOOL)video duration:(NSString *)duration {self.label.text=nil;self.badge.hidden=!video&&self.picture.image!=nil;self.glyph.image=TG96MediaGlyph(video);self.duration.text=video?duration:nil;[self setNeedsLayout];}
@end

@interface TGPeerMutual : UITableViewController
@property(nonatomic,strong) NSDictionary *dialog;
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) NSMutableArray *groups;
@property(nonatomic,strong) NSMutableSet *seen;
@property(nonatomic) BOOL loading,more;
@property(nonatomic) uint64_t cursor;
@property(nonatomic,copy) NSString *status;
@end
@implementation TGPeerMutual
- (void)viewDidLoad{[super viewDidLoad];self.title=@"Mutual Groups";self.groups=[NSMutableArray new];self.seen=[NSMutableSet new];self.more=YES;TGThemeApplyChrome(self);TGThemeTable(self.tableView);[self load];}
- (void)load{if(self.loading||!self.more||!TGPeerScope(self.slot))return;self.loading=YES;self.status=@"Loading…";[self.tableView reloadData];__weak TGPeerMutual *weak=self;TGPeerAction(self.dialog,self.slot,2,NO,self.cursor,NO,^(NSDictionary *o,NSString *error){TGPeerMutual *c=weak;if(!c)return;c.loading=NO;if(error){c.status=@"Unable to load · Tap to retry";[c.tableView reloadData];return;}NSArray *rows=o[@"chats"];uint64_t next=0;for(NSDictionary *row in rows){NSNumber *ident=row[@"id"];if(![ident unsignedLongLongValue])continue;next=[ident unsignedLongLongValue];if([c.seen containsObject:ident]||c.groups.count>=3000)continue;[c.seen addObject:ident];[c.groups addObject:row[@"title"]?:@"Group"]; }c.more=rows.count>=30&&next&&next!=c.cursor&&c.groups.count<3000;c.cursor=next;c.status=c.groups.count?@"Load more":@"No mutual groups";[c.tableView reloadData];});}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{return self.groups.count+(self.more||!self.groups.count?1:0);}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{UITableViewCell *cell=[t dequeueReusableCellWithIdentifier:@"group"];if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"group"];TGThemeCell(cell);BOOL footer=p.row>=self.groups.count;cell.textLabel.text=footer?(self.status?:@"Load more"):self.groups[p.row];cell.textLabel.textColor=TGThemeColor(footer?@"accent":@"text");cell.selectionStyle=footer&&self.more&&!self.loading?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;return cell;}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{[t deselectRowAtIndexPath:p animated:NO];if(p.row==self.groups.count)[self load];}
@end

@interface TGPeerProfile () <UICollectionViewDataSource,UICollectionViewDelegateFlowLayout,UIGestureRecognizerDelegate>
@property(nonatomic,strong) NSDictionary *dialog,*peer,*full;
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,copy) void (^jump)(uint32_t);
@property(nonatomic,strong) UICollectionView *grid;
@property(nonatomic,strong) UIImageView *avatar;
@property(nonatomic,strong) UILabel *name,*detail,*status,*initial;
@property(nonatomic,strong) UIView *infoCard,*actionBar;
@property(nonatomic,strong) NSArray *infoRows,*actionButtons;
@property(nonatomic) CGFloat infoHeight;
@property(nonatomic) BOOL profileInfoPending,actionBusy,mediaApplying,restoreHeaderTop;
@property(nonatomic,strong) NSMutableArray *monthStarts,*monthTitles;
@property(nonatomic,strong) NSDateFormatter *monthFormatter;
@property(nonatomic,strong) UIView *tabs;
@property(nonatomic,strong) NSArray *tabButtons;
@property(nonatomic,strong) UIView *tabIndicator;
@property(nonatomic) BOOL avatarOpening,avatarExpanded,avatarPhotoBusy;
@property(nonatomic) NSUInteger avatarIndex,avatarGeneration;
@property(nonatomic,strong) UIImage *compactAvatar;
@property(nonatomic,strong) UILabel *photoIndicator;
@property(nonatomic,strong) UITapGestureRecognizer *avatarTap;
@property(nonatomic,strong) UIPanGestureRecognizer *headerPan,*photoPan;
@property(nonatomic) CGFloat expansionProgress,gestureStart,settleStart,settleEnd,settleDuration;
@property(nonatomic) CFTimeInterval settleTime;
@property(nonatomic,strong) CADisplayLink *settleLink;
@property(nonatomic) UIEdgeInsets baseInsets;
@property(nonatomic) CGFloat transitionExtra;
@property(nonatomic,strong) UIView *pagingStrip;
@property(nonatomic,strong) UIImageView *pagingCurrent,*pagingNeighbor;
@property(nonatomic) NSInteger pagingDirection;
@property(nonatomic) NSUInteger pagingToken;
@property(nonatomic) BOOL pagingBusy;
@property(nonatomic) BOOL profileActive;
@property(nonatomic,copy) void (^deferredMedia)(void);
@property(nonatomic,weak) UICollectionReusableView *profileHeader;
@property(nonatomic,strong) UIView *sticky;
@property(nonatomic,strong) NSMutableArray *rows,*photos;
@property(nonatomic,strong) NSMutableSet *seen,*failed;
@property(nonatomic) NSUInteger category,generation,photoOffset,photoCount;
@property(nonatomic) uint32_t before;
@property(nonatomic) BOOL loading,more,photoLoading,photoMore,thumbBusy,thumbScheduled,tg107CachedMedia;
@property(nonatomic,strong) NSDictionary *currentPhoto;
@end
@implementation TGPeerProfile
- (instancetype)initWithDialog:(NSDictionary *)dialog jump:(void (^)(uint32_t))jump{if((self=[super init])){self.dialog=dialog;self.peer=dialog[@"peer"];self.slot=[NSString stringWithUTF8String:tg_auth_store_slot()];self.jump=jump;self.rows=[NSMutableArray new];self.monthStarts=[NSMutableArray new];self.monthTitles=[NSMutableArray new];self.monthFormatter=[NSDateFormatter new];self.monthFormatter.dateFormat=@"MMMM yyyy";self.photos=[NSMutableArray new];self.seen=[NSMutableSet new];self.failed=[NSMutableSet new];self.more=YES;self.photoMore=YES;}return self;}
- (BOOL)valid{return TGPeerScope(self.slot);}
- (void)viewDidLoad{[super viewDidLoad];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg24Changed:) name:TG24DialogChanged object:nil];self.title=@"Profile";self.view.backgroundColor=TGThemeColor(@"group");TGThemeApplyChrome(self);self.automaticallyAdjustsScrollViewInsets=NO;
    UICollectionViewFlowLayout *layout=[UICollectionViewFlowLayout new];layout.minimumInteritemSpacing=2;layout.minimumLineSpacing=2;layout.sectionInset=UIEdgeInsetsMake(2,2,2,2);
    self.grid=[[UICollectionView alloc]initWithFrame:self.view.bounds collectionViewLayout:layout];self.grid.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.grid.backgroundColor=TGThemeColor(@"group");self.grid.delegate=self;self.grid.dataSource=self;self.grid.alwaysBounceVertical=YES;[self.grid addGestureRecognizer:[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(mediaLongPress:)]];[self.grid registerClass:[TGPeerMediaCell class] forCellWithReuseIdentifier:@"media"];[self.grid registerClass:[UICollectionReusableView class] forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"header"];[self.grid registerClass:[UICollectionReusableView class] forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"month"];[self.view addSubview:self.grid];
    self.sticky=[UIView new];self.sticky.backgroundColor=TGThemeColor(@"group");self.sticky.hidden=YES;[self.view addSubview:self.sticky];
    self.avatar=[UIImageView new];self.avatar.backgroundColor=TGThemeColor(@"surface");self.avatar.contentMode=UIViewContentModeScaleAspectFill;self.avatar.clipsToBounds=YES;self.avatar.layer.cornerRadius=52;self.avatar.userInteractionEnabled=YES;self.avatarTap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(openAvatar)];[self.avatar addGestureRecognizer:self.avatarTap];
    self.headerPan=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(trackHeader:)];self.headerPan.delegate=self;self.headerPan.maximumNumberOfTouches=1;[self.grid addGestureRecognizer:self.headerPan];[self.grid.panGestureRecognizer requireGestureRecognizerToFail:self.headerPan];
    self.photoPan=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(trackPhoto:)];self.photoPan.delegate=self;self.photoPan.maximumNumberOfTouches=1;[self.avatar addGestureRecognizer:self.photoPan];[self.avatarTap requireGestureRecognizerToFail:self.photoPan];[self.headerPan requireGestureRecognizerToFail:self.photoPan];
    self.photoIndicator=TGPeerLabel(12,YES);self.photoIndicator.textColor=[UIColor whiteColor];self.photoIndicator.textAlignment=NSTextAlignmentCenter;self.photoIndicator.backgroundColor=[UIColor colorWithWhite:0 alpha:.55];self.photoIndicator.layer.cornerRadius=10;self.photoIndicator.clipsToBounds=YES;self.photoIndicator.hidden=YES;self.photoIndicator.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin;[self.avatar addSubview:self.photoIndicator];
    self.initial=TGPeerLabel(32,YES);self.initial.textAlignment=NSTextAlignmentCenter;self.initial.textColor=TGThemeColor(@"accent");self.initial.frame=CGRectMake(0,0,104,104);self.initial.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[self.avatar addSubview:self.initial];[self.avatar bringSubviewToFront:self.photoIndicator];self.name=TGPeerLabel(24,YES);self.name.textAlignment=NSTextAlignmentCenter;self.detail=TGPeerLabel(14,NO);self.detail.textAlignment=NSTextAlignmentCenter;self.detail.textColor=TGThemeColor(@"secondary");self.infoCard=[UIView new];self.infoCard.backgroundColor=TGThemeColor(@"surface");self.infoCard.layer.cornerRadius=12;self.infoCard.clipsToBounds=YES;
    self.actionBar=[UIView new];NSMutableArray *actions=[NSMutableArray new];for(NSString *title in @[@"Message",@"Mute",@"Search",@"More"]){UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.tag=actions.count;b.titleLabel.font=[UIFont boldSystemFontOfSize:14];b.backgroundColor=TGThemeColor(@"surface");b.layer.cornerRadius=10;[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];[b addTarget:self action:@selector(profileAction:) forControlEvents:UIControlEventTouchUpInside];[self.actionBar addSubview:b];[actions addObject:b];}self.actionButtons=actions;
    self.tabs=[UIView new];self.tabs.backgroundColor=TGThemeColor(@"group");NSMutableArray *buttons=[NSMutableArray new];NSArray *titles=@[@"Media",@"Files",@"Links",@"Music",@"Voice"];for(NSUInteger i=0;i<titles.count;i++){UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];button.tag=i;button.titleLabel.font=[UIFont systemFontOfSize:14];[button setTitle:titles[i] forState:UIControlStateNormal];[button addTarget:self action:@selector(changeTab:) forControlEvents:UIControlEventTouchUpInside];[self.tabs addSubview:button];[buttons addObject:button];}self.tabButtons=buttons;self.tabIndicator=[UIView new];self.tabIndicator.backgroundColor=TGThemeColor(@"accent");self.tabIndicator.layer.cornerRadius=1;[self.tabs addSubview:self.tabIndicator];self.status=TGPeerLabel(13,NO);self.status.textAlignment=NSTextAlignmentCenter;self.status.textColor=TGThemeColor(@"secondary");self.status.userInteractionEnabled=YES;[self.status addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(loadMore)]];
    [self refreshHeader];self.compactAvatar=[TGChatAvatarService cachedAvatarForRow:self.dialog];self.avatar.image=self.compactAvatar;self.initial.hidden=self.avatar.image!=nil;__weak TGPeerProfile *weak=self;
    [self loadMore];
    [TGChatAvatarService fetchAvatarForRow:self.dialog completion:^(UIImage *im){TGPeerProfile *c=weak;if([c valid]&&im){c.compactAvatar=im;if(!c.avatarExpanded||(!c.avatarIndex&&!c.avatar.image)){c.avatar.image=im;c.initial.hidden=YES;}}}];
    TGPeerRequest(self.dialog,self.slot,NO,0,^(NSDictionary *o,NSString *error){TGPeerProfile *c=weak;if(!c||![c valid])return;if(o){c.full=o[@"full_user"]?:o[@"full_chat"];for(NSDictionary *p in (o[@"users"]?:@[]))if([p[@"id"] isEqual:c.peer[@"id"]]&&[c.dialog[@"peerKey"] hasPrefix:@"user:"]){if(![p[@"min"] boolValue]){NSMutableDictionary *merged=[c.peer mutableCopy];[merged addEntriesFromDictionary:p];c.peer=merged;NSMutableDictionary *target=[c.dialog mutableCopy];target[@"peer"]=merged;c.dialog=target;}break;}c.currentPhoto=TGPeerPhoto(c.full[@"profile_photo"]?:c.full[@"chat_photo"]);[c refreshHeader];if(c.avatarExpanded&&!c.photos.count&&c.currentPhoto){[c.photos addObject:c.currentPhoto];[c displayAvatarPhoto:0];}}else if(error&&!c.detail.text.length)c.detail.text=error;});
}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];CGFloat top=self.topLayoutGuide.length;CGRect b=self.view.bounds;CGRect next=CGRectMake(0,top,b.size.width,MAX(0,b.size.height-top-self.bottomLayoutGuide.length));BOOL resized=!CGSizeEqualToSize(next.size,self.grid.frame.size);if(resized&&self.avatarOpening)[self finishHeader:self.avatarExpanded];if(resized&&self.pagingBusy){self.pagingToken++;[self.pagingStrip removeFromSuperview];self.pagingStrip=nil;self.pagingCurrent=nil;self.pagingNeighbor=nil;self.pagingBusy=NO;}self.grid.frame=next;if(resized){if(self.mediaApplying)self.profileInfoPending=YES;else [self rebuildInfo];}self.sticky.frame=CGRectMake(0,top,b.size.width,44);[self updateSticky];}
- (void)refreshHeader{self.name.text=self.dialog[@"name"]?:@"Profile";self.initial.text=self.name.text.length?[self.name.text substringWithRange:[self.name.text rangeOfComposedCharacterSequenceAtIndex:0]]:@"?";NSDictionary *s=self.peer[@"status"];NSString *status=s[@"_"];if([status isEqual:@"userStatusOnline"]&&[s[@"expires"] doubleValue]>[[NSDate date] timeIntervalSince1970])self.detail.text=@"online";else if([status isEqual:@"userStatusRecently"])self.detail.text=@"last seen recently";else if([status isEqual:@"userStatusOffline"]&&s[@"was_online"]){NSDateFormatter *f=[NSDateFormatter new];f.dateStyle=NSDateFormatterMediumStyle;f.timeStyle=NSDateFormatterShortStyle;self.detail.text=[@"last seen " stringByAppendingString:[f stringFromDate:[NSDate dateWithTimeIntervalSince1970:[s[@"was_online"] doubleValue]]]];}else if(self.full[@"participants_count"])self.detail.text=[NSString stringWithFormat:@"%@ members",self.full[@"participants_count"]];else self.detail.text=@"";
    if(self.avatarOpening||self.mediaApplying){self.profileInfoPending=YES;return;}[self rebuildInfo];}

- (BOOL)isOtherUser{return [self.dialog[@"peerKey"] hasPrefix:@"user:"]&&![self.peer[@"self"] boolValue];}
- (BOOL)isMuted{return [self.full[@"notify_settings"][@"mute_until"] doubleValue]>[[NSDate date] timeIntervalSince1970];}
- (void)updateActions{UIButton *message=self.actionButtons[0];BOOL broadcast=[self.dialog[@"peerKey"] hasPrefix:@"channel:"]&&![self.peer[@"megagroup"] boolValue];[message setTitle:broadcast?@"Channel":@"Message" forState:UIControlStateNormal];UIButton *mute=self.actionButtons[1];[mute setTitle:[self isMuted]?@"Unmute":@"Mute" forState:UIControlStateNormal];mute.enabled=self.full[@"notify_settings"]!=nil&&!self.actionBusy&&![self.peer[@"self"] boolValue];((UIButton *)self.actionButtons[2]).enabled=self.search!=nil;((UIButton *)self.actionButtons[3]).enabled=!self.actionBusy;}
- (void)rebuildInfo{
    for(UIView *v in [self.infoCard.subviews copy])[v removeFromSuperview];
    NSMutableArray *rows=[NSMutableArray new];NSString *phone=self.peer[@"phone"],*username=self.peer[@"username"],*bio=self.full[@"about"];if(!bio.length&&[self.peer[@"bot"] boolValue])bio=self.full[@"bot_info"][@"description"];
    if(phone.length)[rows addObject:@{@"label":@"Phone",@"value":[@"+" stringByAppendingString:phone]}];
    if(username.length)[rows addObject:@{@"label":@"Username",@"value":[@"@" stringByAppendingString:username]}];
    if(bio.length)[rows addObject:@{@"label":[self isOtherUser]?@"Bio":@"About",@"value":bio}];
    if([self isOtherUser]&&self.full[@"common_chats_count"])[rows addObject:@{@"label":@"Mutual Groups",@"value":[self.full[@"common_chats_count"] stringValue],@"groups":@YES}];
    self.infoRows=rows;CGFloat width=MAX(1,self.grid.bounds.size.width-32),y=0;
    for(NSUInteger i=0;i<rows.count;i++){
        NSDictionary *row=rows[i];NSString *value=row[@"value"];BOOL groups=[row[@"groups"] boolValue];
        CGFloat textWidth=MAX(1,width-92);CGFloat valueHeight=MAX(20,MIN(100,ceil([value boundingRectWithSize:CGSizeMake(textWidth,1000) options:NSStringDrawingUsesLineFragmentOrigin|NSStringDrawingUsesFontLeading attributes:@{NSFontAttributeName:[UIFont systemFontOfSize:16]} context:nil].size.height)));
        CGFloat height=MAX(62,valueHeight+36);UILabel *label=TGPeerLabel(12,NO);label.textColor=TGThemeColor(@"secondary");label.text=row[@"label"];label.frame=CGRectMake(14,y+8,width-28,16);[self.infoCard addSubview:label];
        UILabel *text=TGPeerLabel(16,NO);text.text=value;text.lineBreakMode=NSLineBreakByTruncatingTail;text.frame=CGRectMake(14,y+28,textWidth,valueHeight);[self.infoCard addSubview:text];
        UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];button.tag=i;button.titleLabel.font=[UIFont systemFontOfSize:13];[button setTitle:groups?@"Open":@"Copy" forState:UIControlStateNormal];[button setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];button.frame=CGRectMake(width-70,y+(height-44)*.5,62,44);[button addTarget:self action:@selector(infoAction:) forControlEvents:UIControlEventTouchUpInside];[self.infoCard addSubview:button];
        if(i+1<rows.count){UIView *line=[[UIView alloc]initWithFrame:CGRectMake(14,y+height-1,width-28,.5)];line.backgroundColor=TGThemeColor(@"pressed");[self.infoCard addSubview:line];}y+=height;
    }
    self.infoHeight=y;self.infoCard.hidden=!rows.count;[self updateActions];[self.grid.collectionViewLayout invalidateLayout];[self layoutProfileHeader];
}
- (CGFloat)tabBase{return 254+(self.infoHeight>0?self.infoHeight+12:0);}
- (void)infoAction:(UIButton *)sender{if(!self.profileActive||![self valid]||self.avatarOpening||self.mediaApplying||sender.tag>=self.infoRows.count)return;NSDictionary *row=self.infoRows[sender.tag];if([row[@"groups"] boolValue]){[self openMutual];return;}[UIPasteboard generalPasteboard].string=row[@"value"];[sender setTitle:@"Copied" forState:UIControlStateNormal];__weak UIButton *weak=sender;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{[weak setTitle:@"Copy" forState:UIControlStateNormal];});}
- (void)openMutual{if(![self valid]||![self isOtherUser]||self.navigationController.topViewController!=self)return;TGPeerMutual *vc=[[TGPeerMutual alloc]initWithStyle:UITableViewStylePlain];vc.dialog=self.dialog;vc.slot=self.slot;[self.navigationController pushViewController:vc animated:TGThemeMotion()];}
- (void)dealloc{[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)tg24Changed:(NSNotification *)note{
    if(![self valid]||![note.object isEqual:self.dialog[@"peerKey"]]||![note.userInfo[@"slot"] isEqual:self.slot])return;
    if([note.userInfo[@"removed"] boolValue]){UINavigationController *nav=self.navigationController;if(nav.topViewController==self){NSUInteger i=[nav.viewControllers indexOfObjectIdenticalTo:self];if(i!=NSNotFound&&i>0)[nav setViewControllers:[nav.viewControllers subarrayWithRange:NSMakeRange(0,i)] animated:NO];}return;}
    __weak TGPeerProfile *weak=self;TGFetchPeerDetails(self.dialog,self.slot,^(NSDictionary *result,NSString *error){TGPeerProfile *c=weak;if(!c||![c valid]||error)return;c.full=result[@"full_user"]?:result[@"full_chat"];for(NSDictionary *p in result[@"users"])if([p[@"id"] isEqual:c.peer[@"id"]]&&[c.dialog[@"peerKey"] hasPrefix:@"user:"]&&![p[@"min"] boolValue]){NSMutableDictionary *r=[c.dialog mutableCopy];r[@"peer"]=p;c.peer=p;NSString *name=[[NSString stringWithFormat:@"%@ %@",p[@"first_name"]?:@"",p[@"last_name"]?:@""] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];if(name.length)r[@"name"]=name;c.dialog=r;break;}[c refreshHeader];});
}
- (void)profileError:(NSString *)error{if(!self.profileActive||!self.view.window||self.presentedViewController)return;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Profile" message:error preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:a animated:YES completion:nil];}
- (void)changeProfileAction:(NSUInteger)action enabled:(BOOL)enabled{
    if(self.actionBusy||![self valid]||!self.full)return;self.actionBusy=YES;[self updateActions];__weak TGPeerProfile *weak=self;
    TGPeerAction(self.dialog,self.slot,action,enabled,0,NO,^(NSDictionary *o,NSString *error){(void)o;TGPeerProfile *c=weak;if(!c)return;c.actionBusy=NO;if(error){[c updateActions];[c profileError:error];return;}NSMutableDictionary *full=[c.full mutableCopy];if(action==0){NSMutableDictionary *notify=[full[@"notify_settings"] mutableCopy]?:[NSMutableDictionary new];notify[@"mute_until"]=@(enabled?INT32_MAX:0);full[@"notify_settings"]=notify;}else full[@"blocked"]=@(enabled);c.full=full;[c updateActions];});
}
- (void)confirmBlock{if(!self.profileActive||self.presentedViewController||![self valid]||![self isOtherUser]||!self.full)return;BOOL block=![self.full[@"blocked"] boolValue];UIAlertController *a=[UIAlertController alertControllerWithTitle:block?@"Block this user?":@"Unblock this user?" message:self.name.text preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];__weak TGPeerProfile *weak=self;[a addAction:[UIAlertAction actionWithTitle:block?@"Block":@"Unblock" style:block?UIAlertActionStyleDestructive:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[weak changeProfileAction:1 enabled:block];}]];[self presentViewController:a animated:YES completion:nil];}
- (void)profileAction:(UIButton *)button{
    if(!self.profileActive||![self valid]||self.avatarOpening||self.pagingBusy||self.mediaApplying||self.presentedViewController)return;
    if(button.tag==0){
        UINavigationController *nav=self.navigationController;if(nav.topViewController!=self)return;
        for(UIViewController *vc in [nav.viewControllers reverseObjectEnumerator])if([vc isKindOfClass:[TGConversationController class]]&&[(TGConversationController *)vc tg96MatchesDialog:self.dialog]){[nav popToViewController:vc animated:TGThemeMotion()];return;}
        if(![self.dialog[@"peerKey"] hasPrefix:@"user:"]){[self profileError:@"Open this chat from the chat list"];return;}
        NSMutableDictionary *target=[self.dialog mutableCopy];target[@"peer"]=self.peer?:self.dialog[@"peer"];
        NSDictionary *peer=target[@"peer"];if(![peer[@"id"] unsignedLongLongValue]||[peer[@"deleted"] boolValue]||[peer[@"min"] boolValue]||(![peer[@"self"] boolValue]&&!peer[@"access_hash"])){[self profileError:@"User information unavailable. Reopen the group and try again."];return;}
        [nav pushViewController:[[TGConversationController alloc]initWithDialog:target] animated:TGThemeMotion()];return;
    }
    if(button.tag==1){[self changeProfileAction:0 enabled:![self isMuted]];return;}
    if(button.tag==2){if(self.search)self.search();return;}
    NSMutableDictionary *target=[self.dialog mutableCopy];if(self.peer)target[@"peer"]=self.peer;if(self.full){target[@"tg24Full"]=self.full;if(self.full[@"notify_settings"])target[@"tgFolderNotify"]=self.full[@"notify_settings"];}
    NSMutableArray *extras=[NSMutableArray new];
    if([self isOtherUser]&&self.full)[extras addObject:@{@"key":@"profile-mutual",@"title":@"Mutual Groups",@"icon":@"members",@"group":@"profile"}];
    [extras addObject:@{@"key":@"profile-copy",@"title":@"Copy Name",@"icon":@"copy",@"group":@"profile"}];__weak TGPeerProfile *weak=self;
    TG25PresentAnchoredManagement(self,target,self.slot,button,extras,^(NSString *key){TGPeerProfile *c=weak;if(![c valid]||!c.profileActive)return;if([key isEqual:@"profile-mutual"])[c openMutual];else if([key isEqual:@"profile-copy"])[UIPasteboard generalPasteboard].string=c.name.text;});
}

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)v{return 1+self.monthStarts.count;}
- (NSInteger)collectionView:(UICollectionView *)v numberOfItemsInSection:(NSInteger)section{if(!section||section>self.monthStarts.count)return 0;NSUInteger start=[self.monthStarts[section-1] unsignedIntegerValue];NSUInteger end=section<self.monthStarts.count?[self.monthStarts[section] unsignedIntegerValue]:self.rows.count;return end-start;}
- (NSDictionary *)rowAt:(NSIndexPath *)p{if(!p||p.section<1||p.section>self.monthStarts.count)return nil;NSUInteger idx=[self.monthStarts[p.section-1] unsignedIntegerValue]+p.item;return idx<self.rows.count&&p.item<[self collectionView:self.grid numberOfItemsInSection:p.section]?self.rows[idx]:nil;}

- (CGFloat)expandedAvatarHeight {return MAX(104,MIN(self.grid.bounds.size.width,MAX(180,self.grid.bounds.size.height*.64)));}
- (CGFloat)avatarExtra {return self.avatarExpanded?[self expandedAvatarHeight]-104:0;}
- (void)applyHeaderGeometry:(CGFloat)progress origin:(CGFloat)origin {
    if(!self.profileHeader)return;
    CGFloat w=self.grid.bounds.size.width,h=104+([self expandedAvatarHeight]-104)*progress;
    CGFloat width=104+(w-104)*progress;
    self.avatar.transform=CGAffineTransformIdentity;
    self.avatar.frame=CGRectMake((w-width)*.5,origin+16*(1-progress),width,h);
    self.avatar.layer.cornerRadius=52*(1-progress);
    self.avatar.contentMode=UIViewContentModeScaleAspectFit;
    self.photoIndicator.frame=CGRectMake(MAX(0,width-86),10,76,22);
    self.photoIndicator.hidden=progress<.99;
    CGFloat extra=h-104;
    self.name.frame=CGRectMake(16,origin+130+extra,w-32,34);
    self.detail.frame=CGRectMake(16,origin+164+extra,w-32,22);
    self.actionBar.frame=CGRectMake(16,origin+196+extra,w-32,44);CGFloat aw=MAX(1,(w-32-18)/4);for(UIButton *b in self.actionButtons)b.frame=CGRectMake(b.tag*(aw+6),0,aw,44);
    self.infoCard.frame=CGRectMake(16,origin+250+extra,w-32,self.infoHeight);
    self.status.frame=CGRectMake(12,origin+[self tabBase]+44+extra,w-24,20);
    if(self.tabs.superview!=self.profileHeader)[self.profileHeader addSubview:self.tabs];
    CGRect f=CGRectMake(0,origin+[self tabBase]+extra,w,44);
    if(!CGSizeEqualToSize(f.size,self.tabs.frame.size)){self.tabs.frame=f;[self layoutTabs];}else self.tabs.frame=f;
}
- (void)layoutProfileHeader {
    if(!self.profileHeader||self.avatarOpening)return;
    self.expansionProgress=self.avatarExpanded?1:0;
    [self applyHeaderGeometry:self.expansionProgress origin:0];
    self.avatar.contentMode=self.avatarExpanded?UIViewContentModeScaleAspectFit:UIViewContentModeScaleAspectFill;
    [self updateSticky];
}
- (CGSize)collectionView:(UICollectionView *)v layout:(UICollectionViewLayout *)l referenceSizeForHeaderInSection:(NSInteger)s{return CGSizeMake(v.bounds.size.width,s==0?[self tabBase]+64+[self avatarExtra]:28);}
- (UICollectionReusableView *)collectionView:(UICollectionView *)v viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)p{
    if(p.section){UICollectionReusableView *month=[v dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:@"month" forIndexPath:p];UILabel *l=(UILabel *)[month viewWithTag:515];if(!l){l=TGPeerLabel(13,YES);l.tag=515;l.textColor=TGThemeColor(@"secondary");l.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[month addSubview:l];}l.frame=CGRectInset(month.bounds,12,0);l.text=self.monthTitles[p.section-1];month.backgroundColor=TGThemeColor(@"group");return month;}
    UICollectionReusableView *h=[v dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:@"header" forIndexPath:p];self.profileHeader=h;h.clipsToBounds=NO;
    for(UIView *item in @[self.avatar,self.name,self.detail,self.actionBar,self.infoCard,self.status])[h addSubview:item];[self layoutProfileHeader];return h;
}
- (CGSize)collectionView:(UICollectionView *)v layout:(UICollectionViewLayout *)l sizeForItemAtIndexPath:(NSIndexPath *)p{CGFloat w=v.bounds.size.width;if(self.category)return CGSizeMake(MAX(1,w-4),64);NSUInteger columns=MAX(3,MIN(6,(NSUInteger)(w/110)));CGFloat n=floor((w-4-(columns-1)*2)/columns);return CGSizeMake(n,n);}
- (NSDictionary *)thumbnail:(NSDictionary *)row{NSDictionary *p=row[@"photo"];return p.count?p:TGVideoThumb(row[@"document"]);}
- (UICollectionViewCell *)collectionView:(UICollectionView *)v cellForItemAtIndexPath:(NSIndexPath *)p{TGPeerMediaCell *c=[v dequeueReusableCellWithReuseIdentifier:@"media" forIndexPath:p];NSDictionary *r=[self rowAt:p],*d=r[@"document"];c.backgroundColor=TGThemeColor(@"surface");c.key=[r[@"id"] stringValue];c.picture.image=nil;c.label.textColor=TGThemeColor(@"text");c.label.textAlignment=NSTextAlignmentNatural; if(!self.category){NSDictionary *photo=[self thumbnail:r];c.picture.image=TGPhotoCached(photo,NO);[c tg96Media:TGVideoIsVideo(d) duration:TGVideoIsVideo(d)?TGVideoDuration(d):nil];c.label.textAlignment=NSTextAlignmentCenter;}else {c.badge.hidden=YES;c.label.text=[NSString stringWithFormat:@"%@\n%@",d[@"name"]?:r[@"text"]?:@"Message",r[@"time"]?:@""];}[self scheduleThumb];return c;}
- (void)changeTab:(UIButton *)sender{if(self.avatarOpening||self.pagingBusy||self.mediaApplying||(NSUInteger)sender.tag==self.category)return;self.category=(NSUInteger)sender.tag;[self layoutTabs];self.generation++;self.loading=NO;self.more=YES;self.before=0;self.tg107CachedMedia=NO;[self.rows removeAllObjects];[self.monthStarts removeAllObjects];[self.monthTitles removeAllObjects];[self.seen removeAllObjects];[self.failed removeAllObjects];[self.grid reloadData];[self loadMore];}
- (NSString *)tg107MediaKey {
    return [NSString stringWithFormat:@"history:v531107-media%lu:%@",(unsigned long)self.category,self.dialog[@"peerKey"]?:@""];
}
- (void)tg107ShowMediaCache:(NSArray *)rows generation:(NSUInteger)generation {
    if(!rows.count||generation!=self.generation||![self valid]||self.rows.count||(!self.loading&&![self.status.text hasSuffix:@"retry"])||self.mediaApplying||self.avatarOpening)return;
    for(NSDictionary *row in rows){
        NSNumber *mid=row[@"id"];if(!mid.unsignedIntValue||[self.seen containsObject:mid]||self.rows.count>=80)continue;
        NSTimeInterval stamp=[row[@"timestamp"] doubleValue];NSString *month=stamp>0?[self.monthFormatter stringFromDate:[NSDate dateWithTimeIntervalSince1970:stamp]]:@"Unknown date";
        if(![self.monthTitles.lastObject isEqual:month]){[self.monthStarts addObject:@(self.rows.count)];[self.monthTitles addObject:month];}
        [self.rows addObject:row];[self.seen addObject:mid];
    }
    if(self.rows.count){self.tg107CachedMedia=YES;self.status.text=self.loading?@"Shared media · updating…":@"Cached media · Tap to retry";[self.grid reloadData];[self scheduleThumb];}
}
- (void)loadMore{
    if(self.loading||!self.more||![self valid]||self.rows.count>=3000)return;self.loading=YES;self.status.text=@"Loading…";NSUInteger g=self.generation;__weak TGPeerProfile *weak=self;
    BOOL first=self.before==0;NSString *cacheKey=[self tg107MediaKey];
    if(first&&!self.rows.count)TGCacheRead(cacheKey,^(NSArray *cached){
        TGPeerProfile *c=weak;if(!c||g!=c.generation||![c valid]||(!c.loading&&![c.status.text hasSuffix:@"retry"])||c.rows.count)return;
        if(cached.count){[c tg107ShowMediaCache:cached generation:g];return;}
        if(c.category==0){
            NSString *history=[([c.dialog[@"peerKey"] hasPrefix:@"channel:"]&&![c.dialog[@"peer"][@"megagroup"] boolValue]?@"history:v5198-comments:":@"history:v5198:") stringByAppendingString:c.dialog[@"peerKey"]?:@""];
            TGCacheRead(history,^(NSArray *historyRows){TGPeerProfile *v=weak;if(!v||v.category!=0||g!=v.generation||![v valid]||(!v.loading&&![v.status.text hasSuffix:@"retry"])||v.rows.count)return;NSMutableArray *media=[NSMutableArray new];for(NSDictionary *row in [historyRows reverseObjectEnumerator])if([row[@"photo"] count]||(TGVideoIsVideo(row[@"document"])&&!TGVideoIsGIF(row[@"document"])))[media addObject:row];[v tg107ShowMediaCache:media generation:g];});
        }
    });
    [TGHistoryService sharedMedia:self.dialog category:self.category beforeID:self.before completion:^(NSArray *rows,BOOL more,NSString *error){
        TGPeerProfile *c=weak;if(!c||![c valid]||g!=c.generation)return;if(![c.navigationController.viewControllers containsObject:c]){c.loading=NO;return;}
        void (^apply)(void)=^{TGPeerProfile *c=weak;if(!c||g!=c.generation||![c valid])return;
            if(error){c.loading=NO;c.status.text=c.rows.count?@"Cached media · Tap to retry":@"Unable to load · Tap to retry";return;}
            BOOL replace=first&&c.tg107CachedMedia;c.tg107CachedMedia=NO;
            if(replace){[c.rows removeAllObjects];[c.seen removeAllObjects];[c.monthStarts removeAllObjects];[c.monthTitles removeAllObjects];}
            if(first&&rows)TGCacheWrite(cacheKey,rows);
            uint32_t next=c.before;NSUInteger oldSections=c.monthStarts.count,added=0;NSMutableArray *paths=[NSMutableArray new],*newRows=[NSMutableArray new],*starts=[c.monthStarts mutableCopy],*titles=[c.monthTitles mutableCopy];NSMutableSet *pageIDs=[NSMutableSet new];NSMutableIndexSet *sections=[NSMutableIndexSet indexSet];
            for(NSDictionary *r in rows){uint32_t mid=[r[@"id"] unsignedIntValue];if(!mid)continue;if(!next||mid<next)next=mid;if([c.seen containsObject:r[@"id"]]||[pageIDs containsObject:r[@"id"]]||c.rows.count+added>=3000)continue;
                NSTimeInterval stamp=[r[@"timestamp"] doubleValue];NSString *month=stamp>0?[c.monthFormatter stringFromDate:[NSDate dateWithTimeIntervalSince1970:stamp]]:@"Unknown date";
                if(![titles.lastObject isEqual:month]){[starts addObject:@(c.rows.count+added)];[titles addObject:month];[sections addIndex:starts.count];}
                NSUInteger section=starts.count;if(section<=oldSections)[paths addObject:[NSIndexPath indexPathForItem:c.rows.count+added-[starts.lastObject unsignedIntegerValue] inSection:section]];
                [pageIDs addObject:r[@"id"]];[newRows addObject:r];added++;
            }
            c.more=more&&next&&next!=c.before&&added&&c.rows.count+added<3000;c.before=next;c.status.text=c.rows.count+added?@"Shared media":@"No items";
            if(replace){[c.rows addObjectsFromArray:newRows];[c.seen unionSet:pageIDs];c.monthStarts=starts;c.monthTitles=titles;c.loading=NO;[c.grid reloadData];[c scheduleThumb];return;}
            if(!added){c.loading=NO;return;}
            c.mediaApplying=YES;[UIView performWithoutAnimation:^{[c.grid performBatchUpdates:^{[c.rows addObjectsFromArray:newRows];[c.seen unionSet:pageIDs];c.monthStarts=starts;c.monthTitles=titles;if(sections.count)[c.grid insertSections:sections];if(paths.count)[c.grid insertItemsAtIndexPaths:paths];} completion:^(BOOL finished){(void)finished;c.mediaApplying=NO;if(g==c.generation){c.loading=NO;if(c.profileInfoPending&&c.profileActive){c.profileInfoPending=NO;[c rebuildInfo];}[c scheduleThumb];}}];}];
        };if(c.avatarOpening)c.deferredMedia=apply;else apply();
    }];
}
- (void)layoutTabs {CGFloat width=self.tabs.bounds.size.width/5.0;for(UIButton *button in self.tabButtons){button.frame=CGRectMake(button.tag*width,0,width,42);[button setTitleColor:TGThemeColor((NSUInteger)button.tag==self.category?@"accent":@"secondary") forState:UIControlStateNormal];}self.tabIndicator.frame=CGRectMake(self.category*width+width*.18,40,width*.64,2);}
- (void)updateSticky{if(!self.tabs||self.avatarOpening)return;CGFloat tabY=[self tabBase]+[self avatarExtra];BOOL pin=self.grid.contentOffset.y>=tabY;self.sticky.hidden=!pin;UIView *host=pin?self.sticky:self.profileHeader;if(host&&self.tabs.superview!=host)[host addSubview:self.tabs];if(host){CGRect frame=CGRectMake(0,pin?0:tabY,MAX(0,self.grid.bounds.size.width),44);if(!CGRectEqualToRect(self.tabs.frame,frame)){self.tabs.frame=frame;[self layoutTabs];}}}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if(g==self.headerPan){CGPoint v=[self.headerPan velocityInView:self.grid];return self.profileActive&&!self.mediaApplying&&!self.avatarOpening&&!self.pagingBusy&&self.profileHeader&&fabs(v.y)>fabs(v.x)*1.15&&fabs(self.grid.contentOffset.y+self.grid.contentInset.top)<3&&((!self.avatarExpanded&&v.y>0&&(self.avatar.image||self.currentPhoto))||(self.avatarExpanded&&v.y<0));}
    if(g==self.photoPan){CGPoint v=[self.photoPan velocityInView:self.avatar];return self.avatarExpanded&&!self.avatarOpening&&!self.pagingBusy&&fabs(v.x)>fabs(v.y)*1.15;}
    return YES;
}
- (void)scrollViewDidScroll:(UIScrollView *)s {
    if(s!=self.grid||self.avatarOpening||!self.profileActive)return;[self updateSticky];
    if(self.rows.count&&s.contentOffset.y+s.bounds.size.height>s.contentSize.height-220&&(s.dragging||s.decelerating))[self loadMore];[self scheduleThumb];
}
- (void)scheduleThumb{if(!self.profileActive||self.mediaApplying||self.thumbScheduled||self.thumbBusy||self.category||!self.view.window||self.presentedViewController||self.avatarOpening||self.avatarPhotoBusy)return;self.thumbScheduled=YES;__weak TGPeerProfile *weak=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,150*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TGPeerProfile *c=weak;if(!c)return;c.thumbScheduled=NO;[c loadThumb];});}
- (void)loadThumb{if(!self.profileActive||self.mediaApplying||self.thumbBusy||self.category||![self valid]||!self.view.window||self.presentedViewController||self.grid.dragging||self.grid.decelerating||self.avatarOpening||self.avatarPhotoBusy)return;for(NSIndexPath *p in self.grid.indexPathsForVisibleItems){NSDictionary *r=[self rowAt:p];if(!r)continue;NSDictionary *photo=[self thumbnail:r];NSString *key=TGPhotoKey(photo,NO);if(!key||[self.failed containsObject:key])continue;TGPeerMediaCell *cell=(id)[self.grid cellForItemAtIndexPath:p];if(cell.picture.image)continue;UIImage *hit=TGPhotoCached(photo,NO);if(hit){cell.picture.image=hit;[cell tg96Media:TGVideoIsVideo(r[@"document"]) duration:TGVideoIsVideo(r[@"document"])?TGVideoDuration(r[@"document"]):nil];continue;}self.thumbBusy=YES;NSUInteger gen=self.generation;__weak TGPeerProfile *weak=self;BOOL started=TGPhotoFetch(photo,NO,^(UIImage *im,NSString *error){TGPeerProfile *c=weak;if(!c)return;c.thumbBusy=NO;if(!c.profileActive||![c valid])return;if(gen==c.generation){if(!im)[c.failed addObject:key];for(TGPeerMediaCell *v in c.grid.visibleCells)if([v.key isEqual:[r[@"id"] stringValue]]&&im){v.picture.image=im;[v tg96Media:TGVideoIsVideo(r[@"document"]) duration:TGVideoIsVideo(r[@"document"])?TGVideoDuration(r[@"document"]):nil];}}[c scheduleThumb];});if(!started){self.thumbBusy=NO;__weak TGPeerProfile *retry=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,400*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[retry scheduleThumb];});}return;}}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)s{[self scheduleThumb];}
- (void)scrollViewDidEndDragging:(UIScrollView *)s willDecelerate:(BOOL)d {if(!d)[self scheduleThumb];}
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];self.profileActive=YES;if(self.restoreHeaderTop){self.restoreHeaderTop=NO;[self.grid setContentOffset:CGPointMake(0,-self.grid.contentInset.top) animated:NO];}if(self.profileInfoPending){self.profileInfoPending=NO;[self rebuildInfo];}[self layoutProfileHeader];if(self.avatarExpanded)[self prepareAvatarHistory];if(!self.rows.count||(!self.loading&&self.more&&self.grid.contentOffset.y+self.grid.bounds.size.height>self.grid.contentSize.height-220))[self loadMore];[self scheduleThumb];}
- (void)viewWillDisappear:(BOOL)animated{TG24CancelPendingManagement(self);[super viewWillDisappear:animated];self.profileActive=NO;if(self.avatarOpening){[self.settleLink invalidate];self.settleLink=nil;self.grid.contentInset=self.baseInsets;self.restoreHeaderTop=YES;self.avatarOpening=NO;self.expansionProgress=self.avatarExpanded?1:0;[self.grid.collectionViewLayout invalidateLayout];}if(self.deferredMedia){self.deferredMedia=nil;self.loading=NO;}self.avatarGeneration++;self.avatarPhotoBusy=NO;self.pagingToken++;[self.pagingStrip removeFromSuperview];self.pagingStrip=nil;self.pagingCurrent=nil;self.pagingNeighbor=nil;self.pagingBusy=NO;}
- (void)beginHeaderTransition {
    self.avatarOpening=YES;self.gestureStart=self.avatarExpanded?1:0;self.expansionProgress=self.gestureStart;
    self.baseInsets=self.grid.contentInset;self.transitionExtra=MAX(1,[self expandedAvatarHeight]-104);
    self.sticky.hidden=YES;
    if(!self.avatarExpanded&&self.currentPhoto){UIImage *cached=TGPhotoCached(self.currentPhoto,YES);if(cached){self.avatar.image=cached;self.initial.hidden=YES;}else TGPhotoFetch(self.currentPhoto,YES,nil);}
    // Reserve overscroll space once; native scrolling moves media without reloading cells.
    UIEdgeInsets inset=self.baseInsets;inset.top+=self.transitionExtra;self.grid.contentInset=inset;
    [self renderHeaderProgress:self.gestureStart];
}
- (void)renderHeaderProgress:(CGFloat)p {
    p=MAX(0,MIN(1,p));self.expansionProgress=p;
    CGFloat offset=(self.gestureStart-p)*self.transitionExtra;
    [self.grid setContentOffset:CGPointMake(0,offset-self.baseInsets.top) animated:NO];
    // Counteract the scroll offset for the header; media cells move naturally with it.
    [self applyHeaderGeometry:p origin:offset];
}
- (void)finishHeader:(BOOL)expanded {
    [self.settleLink invalidate];self.settleLink=nil;
    if(!self.avatarOpening)return;
    self.avatarExpanded=expanded;self.expansionProgress=expanded?1:0;
    if(!expanded){self.avatarGeneration++;self.avatarPhotoBusy=NO;self.avatarIndex=0;self.avatar.image=self.compactAvatar?:TGPhotoCached(self.photos.firstObject,NO);self.initial.hidden=self.avatar.image!=nil;}
    [UIView performWithoutAnimation:^{self.grid.contentInset=self.baseInsets;[self.grid.collectionViewLayout invalidateLayout];[self.grid setContentOffset:CGPointMake(0,-self.baseInsets.top) animated:NO];[self.grid layoutIfNeeded];self.avatarOpening=NO;[self layoutProfileHeader];}];
    if(self.profileInfoPending){self.profileInfoPending=NO;if(self.profileActive)[self rebuildInfo];}
    if(self.deferredMedia){void (^apply)(void)=self.deferredMedia;self.deferredMedia=nil;if(self.profileActive)apply();else self.loading=NO;}if(expanded&&self.profileActive)[self prepareAvatarHistory];[self scheduleThumb];
}
- (void)headerTick:(CADisplayLink *)link {
    if(!self.profileActive||!self.view.window){[self finishHeader:self.avatarExpanded];return;}
    CGFloat t=MIN(1,(CACurrentMediaTime()-self.settleTime)/self.settleDuration);CGFloat eased=1-pow(1-t,3);
    [self renderHeaderProgress:self.settleStart+(self.settleEnd-self.settleStart)*eased];
    if(t>=1)[self finishHeader:self.settleEnd>.5];
}
- (void)settleHeader:(BOOL)expanded {
    self.settleStart=self.expansionProgress;self.settleEnd=expanded?1:0;
    CGFloat distance=fabs(self.settleEnd-self.settleStart);if(distance<.005){[self finishHeader:expanded];return;}
    self.settleDuration=MAX(.085,(expanded?.25:.20)*distance);self.settleTime=CACurrentMediaTime();
    [self.settleLink invalidate];self.settleLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(headerTick:)];[self.settleLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}
- (void)trackHeader:(UIPanGestureRecognizer *)g {
    if(g.state==UIGestureRecognizerStateBegan){[self beginHeaderTransition];[g setTranslation:CGPointZero inView:self.view];}
    else if(g.state==UIGestureRecognizerStateChanged&&self.avatarOpening){[self renderHeaderProgress:self.gestureStart+[g translationInView:self.view].y/self.transitionExtra];}
    else if(g.state==UIGestureRecognizerStateEnded&&self.avatarOpening){CGFloat velocity=[g velocityInView:self.view].y;CGFloat projected=self.expansionProgress+velocity*.14/self.transitionExtra;[self settleHeader:projected>(self.gestureStart>.5?.76:.24)];}
    else if((g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed)&&self.avatarOpening)[self settleHeader:self.avatarExpanded];
}
- (void)setHeaderExpanded:(BOOL)expanded {
    if(self.avatarExpanded==expanded||self.mediaApplying||self.avatarOpening||self.pagingBusy||!self.profileHeader||!self.profileActive)return;
    [self beginHeaderTransition];[self settleHeader:expanded];
}
- (void)prepareAvatarHistory {
    if(!self.avatarExpanded||!self.profileActive||![self valid])return;
    if(self.currentPhoto&&!self.photos.count)[self.photos addObject:self.currentPhoto];
    [self displayAvatarPhoto:MIN(self.avatarIndex,self.photos.count?self.photos.count-1:0)];
    if([self.dialog[@"peerKey"] hasPrefix:@"user:"]&&!self.photoOffset&&self.photoMore&&!self.photoLoading){
        __weak TGPeerProfile *weak=self;[self fetchPhotos:^(NSString *error){TGPeerProfile *c=weak;if(c.avatarExpanded&&[c valid])[c displayAvatarPhoto:MIN(c.avatarIndex,c.photos.count?c.photos.count-1:0)];}];
    }
}
- (void)displayAvatarPhoto:(NSUInteger)index {
    if(!self.avatarExpanded||!self.profileActive||![self valid])return;
    self.initial.text=self.name.text.length?[self.name.text substringWithRange:[self.name.text rangeOfComposedCharacterSequenceAtIndex:0]]:@"?";self.avatarIndex=index;NSUInteger token=++self.avatarGeneration;self.avatarPhotoBusy=NO;
    NSUInteger count=MAX(self.photos.count,self.photoCount);self.photoIndicator.text=count?[NSString stringWithFormat:@"%lu / %lu",(unsigned long)index+1,(unsigned long)count]:@"1";
    if(index>=self.photos.count)return;
    NSDictionary *photo=self.photos[index];UIImage *hit=TGPhotoCached(photo,YES)?:TGPhotoCached(photo,NO);
    self.avatar.image=hit?:(index==0?self.compactAvatar:nil);self.initial.hidden=self.avatar.image!=nil;
    if(TGPhotoCached(photo,YES)){[self prefetchAvatarNeighbor];[self scheduleThumb];return;}
    [self loadAvatarPhoto:photo token:token attempts:0];
}
- (void)loadAvatarPhoto:(NSDictionary *)photo token:(NSUInteger)token attempts:(NSUInteger)attempts {
    if(!self.avatarExpanded||!self.profileActive||token!=self.avatarGeneration||![self valid]||!self.view.window)return;
    self.avatarPhotoBusy=YES;__weak TGPeerProfile *weak=self;
    BOOL started=TGPhotoFetch(photo,YES,^(UIImage *im,NSString *error){TGPeerProfile *c=weak;if(!c||token!=c.avatarGeneration||!c.avatarExpanded||![c valid])return;c.avatarPhotoBusy=NO;if(im){c.avatar.image=im;c.initial.hidden=YES;[c prefetchAvatarNeighbor];}else if(!c.avatar.image){c.initial.text=@"Photo unavailable";}[c scheduleThumb];});
    if(!started){if(attempts<8){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,400*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[weak loadAvatarPhoto:photo token:token attempts:attempts+1];});}else{self.avatarPhotoBusy=NO;[self scheduleThumb];}}
}
- (void)prefetchAvatarNeighbor {
    if(!self.avatarExpanded||!self.profileActive||![self valid]||!self.view.window)return;
    NSUInteger next=self.avatarIndex+1;if(next>=self.photos.count)return;
    NSDictionary *photo=self.photos[next];if(!TGPhotoCached(photo,YES)&&!TGPhotoCached(photo,NO))TGPhotoFetch(photo,NO,nil);
}
- (void)trackPhoto:(UIPanGestureRecognizer *)g {
    CGFloat w=MAX(1,self.avatar.bounds.size.width),h=self.avatar.bounds.size.height;
    if(g.state==UIGestureRecognizerStateBegan){self.pagingBusy=YES;self.pagingDirection=0;self.pagingToken++;[g setTranslation:CGPointZero inView:self.avatar];return;}
    if(!self.pagingBusy)return;
    CGFloat x=[g translationInView:self.avatar].x;
    if(g.state==UIGestureRecognizerStateChanged){
        NSInteger dir=x<0?1:-1;NSInteger next=(NSInteger)self.avatarIndex+dir;
        BOOL available=next>=0&&next<(NSInteger)self.photos.count;
        if(!self.pagingStrip){self.pagingStrip=[[UIView alloc]initWithFrame:self.avatar.bounds];self.pagingStrip.backgroundColor=self.avatar.backgroundColor;self.pagingStrip.clipsToBounds=YES;self.pagingStrip.userInteractionEnabled=NO;self.pagingCurrent=[UIImageView new];self.pagingNeighbor=[UIImageView new];for(UIImageView *v in @[self.pagingCurrent,self.pagingNeighbor]){v.contentMode=UIViewContentModeScaleAspectFit;[self.pagingStrip addSubview:v];}[self.avatar addSubview:self.pagingStrip];[self.avatar bringSubviewToFront:self.photoIndicator];self.pagingCurrent.image=self.avatar.image;}
        if(dir!=self.pagingDirection){self.pagingDirection=dir;NSDictionary *photo=available?self.photos[(NSUInteger)next]:nil;self.pagingNeighbor.image=photo?(TGPhotoCached(photo,YES)?:TGPhotoCached(photo,NO)):nil;}
        CGFloat shift=available?MAX(-w,MIN(w,x)):MAX(-w*.12,MIN(w*.12,x*.2));
        self.pagingCurrent.frame=CGRectMake(shift,0,w,h);self.pagingNeighbor.frame=CGRectMake(shift+dir*w,0,w,h);return;
    }
    if(g.state==UIGestureRecognizerStateEnded||g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed){
        NSInteger dir=self.pagingDirection,next=(NSInteger)self.avatarIndex+dir;CGFloat velocity=[g velocityInView:self.avatar].x;
        BOOL commit=g.state==UIGestureRecognizerStateEnded&&dir&&next>=0&&next<(NSInteger)self.photos.count&&fabs(x+velocity*.12)>w*.28&&(x+velocity*.12)*dir<0;
        if(!self.pagingStrip){self.pagingBusy=NO;return;}
        CGFloat dest=commit?-dir*w:0;NSUInteger token=self.pagingToken;__weak TGPeerProfile *weak=self;
        [UIView animateWithDuration:.18 delay:0 options:UIViewAnimationOptionCurveEaseOut|UIViewAnimationOptionBeginFromCurrentState animations:^{self.pagingCurrent.frame=CGRectMake(dest,0,w,h);self.pagingNeighbor.frame=CGRectMake(dest+dir*w,0,w,h);} completion:^(BOOL finished){TGPeerProfile *c=weak;if(!c||token!=c.pagingToken)return;c.pagingBusy=NO;if(commit)[c displayAvatarPhoto:(NSUInteger)next];[c.pagingStrip removeFromSuperview];c.pagingStrip=nil;c.pagingCurrent=nil;c.pagingNeighbor=nil;if(c.avatarIndex+2>=c.photos.count&&c.photoMore&&!c.photoLoading&&[c.dialog[@"peerKey"] hasPrefix:@"user:"]){[c fetchPhotos:^(NSString *error){if(c.avatarExpanded)c.photoIndicator.text=[NSString stringWithFormat:@"%lu / %lu",(unsigned long)c.avatarIndex+1,(unsigned long)MAX(c.photos.count,c.photoCount)];}];}}];
    }
}
- (void)fetchPhotos:(void (^)(NSString *))done{if(self.photoLoading){if(done)done(@"Photos loading");return;}self.photoLoading=YES;__weak TGPeerProfile *weak=self;TGPeerRequest(self.dialog,self.slot,YES,self.photoOffset,^(NSDictionary *o,NSString *error){TGPeerProfile *c=weak;if(!c)return;c.photoLoading=NO;if(!error){NSArray *raw=o[@"photos"];c.photoOffset+=raw.count;c.photoCount=o[@"count"]?[o[@"count"] unsignedIntegerValue]:c.photoOffset;c.photoMore=raw.count>=20&&c.photoOffset<c.photoCount&&c.photos.count<3000;for(NSDictionary *p in raw){NSDictionary *meta=TGPeerPhoto(p);if(!meta)continue;BOOL exists=NO;for(NSDictionary *old in c.photos)if([old[@"id"] isEqual:meta[@"id"]]){exists=YES;break;}if(!exists&&c.photos.count<3000)[c.photos addObject:meta];}}if(done)done(error);});}
- (void)openAvatar {if(![self valid]||self.presentedViewController||self.avatarOpening||!self.view.window)return;if(!self.avatarExpanded&&!self.avatar.image&&!self.currentPhoto)return;[self setHeaderExpanded:!self.avatarExpanded];}
- (void)showPhotos:(NSArray *)photos index:(NSUInteger)index source:(UIImageView *)source{if(index>=photos.count||self.presentedViewController||!self.view.window||self.navigationController.topViewController!=self)return;__block NSUInteger at=index;NSMutableArray *items=[photos mutableCopy];TGPhotoViewer *viewer=[[TGPhotoViewer alloc]initWithPhoto:items[at]];[viewer setExpansionSource:source];__weak TGPeerProfile *weak=self;
    NSString *(^caption)(void)=^NSString *{NSUInteger count=items.count;return [NSString stringWithFormat:@"%lu of %lu",(unsigned long)at+1,(unsigned long)count];};
    [viewer configureGalleryNeighbors:^NSDictionary *(NSInteger dir){NSInteger n=(NSInteger)at+dir;return n>=0&&n<(NSInteger)items.count?items[n]:nil;}];
    [viewer setGalleryNavigation:^(NSInteger dir,TGGalleryReply reply){TGPeerProfile *c=weak;if(![c valid]){reply(nil,nil,@"Account changed");return;}NSInteger n=(NSInteger)at+dir;if(n<0){reply(nil,nil,nil);return;}if(n<(NSInteger)items.count){at=n;reply(items[at],caption(),nil);return;}reply(nil,nil,nil);} caption:caption()];
    [self presentViewController:viewer animated:NO completion:nil];
}
- (void)mediaLongPress:(UILongPressGestureRecognizer *)g {if(g.state!=UIGestureRecognizerStateBegan||self.presentedViewController)return;NSIndexPath *p=[self.grid indexPathForItemAtPoint:[g locationInView:self.grid]];NSDictionary *row=[self rowAt:p];if(row)[self showMediaActions:row];}
- (void)openDocumentRow:(NSDictionary *)r {NSMutableDictionary *d=[TGDocumentExportOrigin(r[@"document"],r,self.dialog) mutableCopy];if(!d.count||![self valid])return;d[@"tgOriginMessage"]=r[@"id"];d[@"tgVoiceReceiptEligible"]=@(![r[@"outgoing"] boolValue]&&TGVoiceUnread(r,self.dialog));d[@"tgOriginDialog"]=@{@"peerKey":self.dialog[@"peerKey"],@"peer":self.dialog[@"peer"]};if(TGVideoIsVideo(d)){TGStreamDocument(d,self);return;}if(TGAudioIsAudio(d)){NSDictionary *selected=TGAudioSelect(d,@[],self);if(selected)TGOpenDocument(selected,self);return;}TGOpenDocument(d,self);}
- (void)showMediaActions:(NSDictionary *)r {if(![self valid])return;NSDictionary *d=r[@"document"];UIAlertController *a=[UIAlertController alertControllerWithTitle:d[@"name"]?:@"Shared message" message:nil preferredStyle:UIAlertControllerStyleAlert];if(d.count)[a addAction:[UIAlertAction actionWithTitle:@"Open" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self openDocumentRow:r];}]];if(self.category==2){NSString *text=r[@"text"]?:@"";NSDataDetector *det=[NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:NULL];NSTextCheckingResult *hit=[det firstMatchInString:text options:0 range:NSMakeRange(0,text.length)];NSURL *url=hit.URL;NSString *scheme=url.scheme.lowercaseString;if([scheme isEqual:@"https"]||[scheme isEqual:@"http"])[a addAction:[UIAlertAction actionWithTitle:@"Open Link" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){if([self valid])dispatch_async(dispatch_get_main_queue(),^{if(self.presentedViewController)[self dismissViewControllerAnimated:NO completion:^{if(!TG26OpenLink(self,url.absoluteString))[[UIApplication sharedApplication] openURL:url];}];else if(!TG26OpenLink(self,url.absoluteString))[[UIApplication sharedApplication] openURL:url];});}]];}[a addAction:[UIAlertAction actionWithTitle:@"Go to Message" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){if(self.jump)self.jump([r[@"id"] unsignedIntValue]);}]];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];}
- (void)collectionView:(UICollectionView *)v didSelectItemAtIndexPath:(NSIndexPath *)p {if(self.presentedViewController||![self valid])return;NSDictionary *r=[self rowAt:p];if(!r)return;NSDictionary *d=r[@"document"];if(!self.category&&[r[@"photo"] count]){NSMutableArray *photos=[NSMutableArray new];NSUInteger idx=0;for(NSDictionary *row in self.rows)if([row[@"photo"] count]){if(row==r)idx=photos.count;[photos addObject:row[@"photo"]];}TGPeerMediaCell *cell=(id)[v cellForItemAtIndexPath:p];[self showPhotos:photos index:idx source:cell.picture];return;}
    if(d.count){[self openDocumentRow:r];return;}[self showMediaActions:r];}
@end
