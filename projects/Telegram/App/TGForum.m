#import "TGManagement53126.h"
#import "TGPerf5316.h"
#import <QuartzCore/QuartzCore.h>
#import "TGForum.h"
#import "TGChatManagement53119.h"
#import "TGForumWire.h"
#import "TGAppearance.h"
#import "TGAdvancedMessage.h"
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#import "TGInputPeer.h"
#import "TGSchemaDecoder.h"
#import "TGConversationController.h"
#import "TGChatCell.h"
#include "auth_store.h"
#include "rpc.h"
#include <unistd.h>
#include <math.h>

BOOL TGForumIsDialog(NSDictionary *d){return [d[@"peerKey"] hasPrefix:@"channel:"]&&[d[@"peer"][@"forum"] boolValue]&&[d[@"peer"][@"megagroup"] boolValue];}
static BOOL Valid(NSString *slot){return slot.length&&!tg_auth_store_disabled()&&tg_auth_store_matches(slot.UTF8String);}
static NSArray *Arr(id x){return [x isKindOfClass:[NSArray class]]?x:@[];}
@interface TGForumResult:NSObject
@property(nonatomic,strong) id object;
@property(nonatomic,copy) NSString *type;
@end
@implementation TGForumResult
@end
static bool DecodeForum(const uint8_t *p,size_t n,void *ctx){TGForumResult *r=(__bridge TGForumResult *)ctx;r.object=[[TGSchemaDecoder new] decodeData:[NSData dataWithBytes:p length:n] type:r.type];return [r.object isKindOfClass:[NSDictionary class]];}
static void Request(NSData *body,NSString *type,NSString *slot,void (^done)(NSDictionary *,NSString *)){
 dispatch_async(TGNetworkQueue(),^{@autoreleasepool{
  TGAuthKey auth={0};TGRPCClient c={0};int fd=-1;int64_t clock=0;NSString *error=@"Forum request failed";TGForumResult *r=[TGForumResult new];r.type=type;
  if(!body.length||!Valid(slot)||!TGAdvancedLayerSupported()||tg_auth_store_load(&auth,&clock)!=TG_STORE_OK)goto end;
  fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
  if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&c,fd,&auth,clock)||!Valid(slot))goto end;
  tg_auth_clear(&auth);
  if(tg_rpc_call(&c,body.bytes,body.length,DecodeForum,(__bridge void *)r))error=nil;else if(c.last_error[0])error=[NSString stringWithUTF8String:c.last_error];
 end:
  if(c.usable&&Valid(slot))tg_rpc_persist(&c);if(fd>=0){TGSharedClear(&c);close(fd);}tg_auth_clear(&auth);
  NSDictionary *value=r.object;
  dispatch_async(dispatch_get_main_queue(),^{done(Valid(slot)?value:nil,Valid(slot)?error:@"Account changed");});
 }});
}
@interface TGForumController:UITableViewController
@property(nonatomic,strong) NSDictionary *dialog;
@property(nonatomic,strong) NSMutableDictionary *previews;
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) NSMutableArray *rows;
@property(nonatomic,strong) NSMutableSet *seen;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL more;
@property(nonatomic) uint32_t date,mid,topicID;
@property(nonatomic,copy) NSString *status;
@property(nonatomic,strong) UILabel *statusLabel;
@property(nonatomic) BOOL started,removed;
@property(nonatomic) CFTimeInterval openAt;
@end
@implementation TGForumController
- (void)viewDidLoad{[super viewDidLoad];TGPerfBegin(@"forum_load");self.openAt=CACurrentMediaTime();self.title=self.dialog[@"name"]?:@"Topics";NSLog(@"[TGForumRoute] list=TGForumController cell=TGChatCell version=%@",[[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"]);TGThemeApplyChrome(self);TGThemeTable(self.tableView);self.tableView.rowHeight=TGThemeDensity();self.tableView.estimatedRowHeight=0;[self.tableView registerClass:[TGChatCell class] forCellReuseIdentifier:@"ForumTopic"];self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];UIBarButtonItem *manage=[[UIBarButtonItem alloc]initWithTitle:@"Manage" style:UIBarButtonItemStylePlain target:self action:@selector(tg24Manage)];UIBarButtonItem *add=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(tg26NewTopic)];UIBarButtonItem *mode=[[UIBarButtonItem alloc]initWithTitle:@"View" style:UIBarButtonItemStylePlain target:self action:@selector(tg89ViewMode)];self.navigationItem.rightBarButtonItems=@[mode,manage,add];UIRefreshControl *pull=[UIRefreshControl new];[pull addTarget:self action:@selector(tg89RefreshPull:) forControlEvents:UIControlEventValueChanged];self.refreshControl=pull;UILongPressGestureRecognizer *press=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(tg26TopicPress:)];[self.tableView addGestureRecognizer:press];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg24Changed:) name:TG24DialogChanged object:nil];[self show:@"Loading…"];TGPerfMetric(@"forum_setup_ms",(CACurrentMediaTime()-self.openAt)*1000);}
- (void)tg89RefreshPull:(UIRefreshControl *)pull{[self refresh];[pull endRefreshing];}
- (void)tg89ViewMode{if(!self.removed&&Valid(self.slot))TG88OpenForumMode(self,self.dialog,self.slot);}
- (void)tg26NewTopic{__weak TGForumController *weak=self;TG26Topics(self,self.dialog,nil,self.rows,self.slot,^{[weak refresh];});}
- (void)tg26TopicPress:(UILongPressGestureRecognizer *)g{if(g.state!=UIGestureRecognizerStateBegan||self.busy)return;NSIndexPath *p=[self.tableView indexPathForRowAtPoint:[g locationInView:self.tableView]];if(!p||p.row>=self.rows.count)return;__weak TGForumController *weak=self;TG26Topics(self,self.dialog,self.rows[p.row],self.more?nil:self.rows,self.slot,^{[weak refresh];});}
- (void)dealloc{[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)tg24Manage{if(!self.removed&&Valid(self.slot))TG25PresentAnchoredManagement(self,self.dialog,self.slot,self.navigationController.navigationBar,nil,nil);}
- (void)viewWillDisappear:(BOOL)animated{TG24CancelPendingManagement(self);[super viewWillDisappear:animated];}
- (void)tg24Changed:(NSNotification *)note{
    if(!Valid(self.slot)||![note.object isEqual:self.dialog[@"peerKey"]]||![note.userInfo[@"slot"] isEqual:self.slot]||![note.userInfo[@"removed"] boolValue])return;
    self.removed=YES;self.more=NO;[self.rows removeAllObjects];[self.tableView reloadData];UINavigationController *nav=self.navigationController;NSUInteger i=[nav.viewControllers indexOfObjectIdenticalTo:self];if(!nav||i==NSNotFound)return;
    if(i)[nav setViewControllers:[nav.viewControllers subarrayWithRange:NSMakeRange(0,i)] animated:NO];else [nav setViewControllers:@[[[TGConversationController alloc]initWithDialog:nil]] animated:NO];
}
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];if(!self.started&&Valid(self.slot)){self.started=YES;TGPerfMetric(@"forum_appear_ms",(CACurrentMediaTime()-self.openAt)*1000);[self refresh];}}
- (void)show:(NSString *)text{self.status=text;if(!self.statusLabel){UILabel *l=[[UILabel alloc]initWithFrame:CGRectMake(0,0,320,52)];l.autoresizingMask=UIViewAutoresizingFlexibleWidth;l.textAlignment=NSTextAlignmentCenter;l.numberOfLines=0;l.font=[UIFont systemFontOfSize:13];self.statusLabel=l;self.tableView.tableFooterView=l;}self.statusLabel.textColor=TGThemeColor(@"secondary");self.statusLabel.text=text;}
- (void)tgApplyAppearance{TGThemeApplyChrome(self);TGThemeTable(self.tableView);self.tableView.rowHeight=TGThemeDensity();self.statusLabel.textColor=TGThemeColor(@"secondary");(TGPerfCountReload(),[self.tableView reloadData]);}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];if(!Valid(self.slot)){[self.rows removeAllObjects];self.more=NO;(TGPerfCountReload(),[self.tableView reloadData]);[self show:@"Account changed"];}}
- (void)refresh{if(self.busy)return;self.rows=[NSMutableArray new];self.previews=[NSMutableDictionary new];self.seen=[NSMutableSet new];self.date=0;self.mid=0;self.topicID=0;self.more=YES;(TGPerfCountReload(),[self.tableView reloadData]);[self load];}
- (void)load{if(self.removed||self.busy||!self.more||!Valid(self.slot))return;uint8_t bytes[128];TLWriter w;tl_writer_init(&w,bytes,sizeof(bytes));BOOL ok=TGForumListStart(&w)&&TGWriteInputPeer(&w,self.dialog)&&TGForumListEnd(&w,self.date,self.mid,self.topicID);if(!ok){[self show:@"Invalid forum peer or topic"];return;}self.busy=YES;[self show:@"Loading…"];__weak TGForumController *weak=self;
 Request([NSData dataWithBytes:bytes length:w.offset],@"messages.ForumTopics",self.slot,^(NSDictionary *obj,NSString *error){TGForumController *c=weak;if(!c||c.removed)return;c.busy=NO;if(!Valid(c.slot)){[c.rows removeAllObjects];c.more=NO;[c.tableView reloadData];[c show:@"Account changed"];return;}if(error||![obj isKindOfClass:[NSDictionary class]]){[c show:error?:@"Invalid response · tap Load more to retry"];return;}
 NSString *field=@"topics";if(![obj[field] isKindOfClass:[NSArray class]]||![obj[@"_"] isEqual:@"messages.forumTopics"]){[c show:@"Unexpected forum response"];return;}NSArray *page=obj[field];NSUInteger added=0;uint32_t oldTopic=c.topicID;uint64_t group=[c.dialog[@"peer"][@"id"] unsignedLongLongValue];
 NSMutableDictionary *dates=[NSMutableDictionary new];for(NSDictionary *m in Arr(obj[@"messages"]))if([m[@"peer_id"][@"channel_id"] unsignedLongLongValue]==group&&m[@"id"]&&m[@"date"]){dates[m[@"id"]]=m[@"date"];NSString *text=[m[@"message"] isKindOfClass:[NSString class]]?m[@"message"]:@"";if(text.length>160)text=[[text substringWithRange:[text rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,160)]] stringByAppendingString:@"…"];c.previews[m[@"id"]]=@{@"message":text,@"date":m[@"date"],@"hasMedia":@([m[@"media"] isKindOfClass:[NSDictionary class]]&&![m[@"media"][@"_"] isEqual:@"messageMediaEmpty"])};}
 NSDictionary *last=nil;for(NSDictionary *t in page){if(![t isKindOfClass:[NSDictionary class]]||![t[@"_"] isEqual:@"forumTopic"]||[t[@"peer"][@"channel_id"] unsignedLongLongValue]!=group||![t[@"id"] unsignedIntValue])continue;last=t;if([c.seen containsObject:t[@"id"]])continue;[c.seen addObject:t[@"id"]];[c.rows addObject:t];added++;}c.topicID=[last[@"id"] unsignedIntValue];c.mid=[last[@"top_message"] unsignedIntValue];c.date=[([obj[@"order_by_create_date"] boolValue]?last[@"date"]:dates[last[@"top_message"]?:@0]) unsignedIntValue];c.more=page.count>0&&c.topicID&&c.date&&c.mid&&c.topicID!=oldTopic&&added>0&&c.rows.count<[obj[@"count"] unsignedIntegerValue];
 [c.tableView reloadData];[c show:[NSString stringWithFormat:@"%lu %@%@",(unsigned long)c.rows.count,@"topics",c.more?@" · more available":@""]];
 });}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{(void)t;(void)s;return Valid(self.slot)?self.rows.count+(self.more?1:0):0;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{
 if(p.row>=self.rows.count){UITableViewCell *cell=[t dequeueReusableCellWithIdentifier:@"ForumMore"];if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"ForumMore"];TGThemeCell(cell);cell.textLabel.text=@"Load more";cell.textLabel.textColor=TGThemeColor(@"accent");return cell;}
 NSDictionary *topic=self.rows[p.row],*message=self.previews[topic[@"top_message"]?:@0];NSString *name=topic[@"title"]?:@"Topic";NSString *preview=[message[@"message"] isKindOfClass:[NSString class]]?message[@"message"]:@"";if(!preview.length)preview=[message[@"hasMedia"] boolValue]?@"Media attachment":@"Topic";
 NSMutableArray *parts=[NSMutableArray new];if([topic[@"pinned"] boolValue])[parts addObject:@"Pinned"];if([topic[@"closed"] boolValue])[parts addObject:@"Closed"];if([topic[@"hidden"] boolValue])[parts addObject:@"Hidden"];[parts addObject:preview];NSUInteger unread=[topic[@"unread_count"] unsignedIntegerValue];NSString *initial=name.length?[name substringWithRange:[name rangeOfComposedCharacterSequenceAtIndex:0]]:@"#";
 static NSDateFormatter *formatter;static dispatch_once_t once;dispatch_once(&once,^{formatter=[NSDateFormatter new];formatter.dateFormat=@"HH:mm";});NSString *time=[message[@"date"] doubleValue]>0?[formatter stringFromDate:[NSDate dateWithTimeIntervalSince1970:[message[@"date"] doubleValue]]]:@"";
 NSDictionary *row=@{@"displayTime":time?:@"",@"peerKey":[NSString stringWithFormat:@"forum:%@:%@",self.dialog[@"peerKey"]?:@"",topic[@"id"]],@"name":name,@"preview":[parts componentsJoinedByString:@" · "],@"initial":initial,@"unreadText":unread?[NSString stringWithFormat:@"%lu",(unsigned long)unread]:@"",@"tgForumPresentation":@YES};
 TGChatCell *cell=[t dequeueReusableCellWithIdentifier:@"ForumTopic" forIndexPath:p];[cell configure:row];[cell tgSetPersistentSelected:NO];return cell;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{[t deselectRowAtIndexPath:p animated:NO];if(!Valid(self.slot))return;if(p.row>=self.rows.count){[self load];return;}UIViewController *next=TGSharedOpenForumTopic(self.dialog,self.rows[p.row]);if(next){NSLog(@"[TGForumRoute] topic=%@ controller=%@",self.rows[p.row][@"id"],NSStringFromClass([next class]));[self.navigationController pushViewController:next animated:TGThemeMotion()];}}

@end
static NSString *TG88ForumKey(NSDictionary *dialog,NSString *slot){
    if(!Valid(slot)||!TGForumIsDialog(dialog)||![dialog[@"peer"][@"id"] unsignedLongLongValue])return nil;
    return [NSString stringWithFormat:@"TG88ForumMode:%@:%@",slot,dialog[@"peer"][@"id"]];
}
void TG88RememberForumMode(NSDictionary *dialog,NSString *slot,BOOL all){
    NSString *key=TG88ForumKey(dialog,slot);if(key)[[NSUserDefaults standardUserDefaults] setBool:all forKey:key];
}
UIViewController *TGForumOpen(NSDictionary *dialog){
    const char *rawSlot=tg_auth_store_slot();NSString *slot=rawSlot?[NSString stringWithUTF8String:rawSlot]:nil;
    NSString *key=TG88ForumKey(dialog,slot);if(key&&[[NSUserDefaults standardUserDefaults] boolForKey:key])return [[TGConversationController alloc]initWithDialog:dialog];
TGForumController *c=[[TGForumController alloc]initWithStyle:UITableViewStylePlain];c.dialog=dialog;const char *raw=tg_auth_store_slot();c.slot=raw?[NSString stringWithUTF8String:raw]:nil;return c;}
