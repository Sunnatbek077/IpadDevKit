#import "TGChatManagement53119.h"
#import "TGManagement53126.h"
#import "TGOrganization.h"
#import "TGOrganizationWire.h"
#import "TGFolderQuery5318.h"
#import "TGSidebarQuery5318.h"
#import "TGAppearance.h"
#import "TGAdvancedMessage.h"
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#import "TGInputPeer.h"
#import "TGSchemaDecoder.h"
#import "TGDialogsService.h"
#import "TGConversationController.h"
#import "TGForum.h"
#import "TGChatCell.h"
#import "TGLocalCache.h"
#include "TG28Policy.h"
#include "auth_store.h"
#include "rpc.h"
#include <unistd.h>
#include <math.h>

NSString *const TG27FoldersChanged=@"TG27FoldersChanged";
static BOOL SlotOK(NSString *slot){return slot.length&&!tg_auth_store_disabled()&&tg_auth_store_matches(slot.UTF8String);}
@interface TGOResult : NSObject
@property(nonatomic,strong) id value;
@property(nonatomic,copy) NSString *type;
@end
@implementation TGOResult
@end
static bool Decode(const uint8_t *p,size_t n,void *ctx){TGOResult *r=(__bridge TGOResult *)ctx;r.value=[[TGSchemaDecoder new] decodeData:[NSData dataWithBytes:p length:n] type:r.type];return r.value!=nil;}
static void RPC(NSData *body,NSString *type,NSString *slot,void (^done)(id,NSString *)){
    dispatch_async(TGNetworkQueue(),^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient c={0};int fd=-1;int64_t clock=0;NSString *error=@"Request unconfirmed; refresh before retrying.";TGOResult *r=[TGOResult new];r.type=type;
        if(!body.length||!SlotOK(slot)||!TGAdvancedLayerSupported()||tg_auth_store_load(&auth,&clock)!=TG_STORE_OK)goto end;
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&c,fd,&auth,clock)||!SlotOK(slot))goto end;
        tg_auth_clear(&auth);
        if(tg_rpc_call(&c,body.bytes,body.length,Decode,(__bridge void *)r))error=nil;else if(c.last_error[0])error=[NSString stringWithUTF8String:c.last_error];
    end:
        if(c.usable&&SlotOK(slot))tg_rpc_persist(&c);if(fd>=0){TGSharedClear(&c);close(fd);}tg_auth_clear(&auth);
        dispatch_async(dispatch_get_main_queue(),^{if(done)done(SlotOK(slot)?r.value:nil,SlotOK(slot)?error:@"Account changed");});
    }});
}
static BOOL Contains(NSArray *peers,NSString *key,NSDictionary *selfPeer){for(NSDictionary *p in TGFolderArray(peers))if([TGFolderInputKey(p,selfPeer) isEqual:key])return YES;return NO;}
static NSString *Title(NSDictionary *f){id t=f[@"title"];if([t isKindOfClass:[NSDictionary class]])t=t[@"text"];return [t isKindOfClass:[NSString class]]&&[t length]?t:@"Folder";}
static BOOL Match(NSDictionary *f,NSDictionary *row,NSDictionary *selfPeer){NSString *key=row[@"peerKey"];return TGFolderMatchFields(row,Contains(f[@"exclude_peers"],key,selfPeer),Contains(f[@"include_peers"],key,selfPeer)||Contains(f[@"pinned_peers"],key,selfPeer),TGFolderFlags(f),[[NSDate date] timeIntervalSince1970]);}

NSString *TGOFolderTitle(NSDictionary *filter){return Title(filter);}
void TGOFetchServerFolders(NSString *slot,void (^completion)(NSArray *,NSString *)){
    uint8_t b[8];TLWriter w;tl_writer_init(&w,b,sizeof(b));TGOFetchFolders(&w);
    RPC([NSData dataWithBytes:b length:w.offset],@"messages.DialogFilters",slot,^(id result,NSString *error){
        if(error||![result isKindOfClass:[NSDictionary class]]||![result[@"_"] isEqual:@"messages.dialogFilters"]||![result[@"filters"] isKindOfClass:[NSArray class]]){if(completion)completion(nil,error?:@"Invalid folder response");return;}
        NSMutableArray *filters=[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];
        for(id f in result[@"filters"])if([f isKindOfClass:[NSDictionary class]]&&([f[@"_"] isEqual:@"dialogFilter"]||[f[@"_"] isEqual:@"dialogFilterChatlist"])&&[f[@"id"] isKindOfClass:[NSNumber class]]&&![seen containsObject:f[@"id"]]){[seen addObject:f[@"id"]];[filters addObject:TG18ImmutableFolder(f)];}
        if(completion)completion([filters copy],nil);
    });
}

NSArray *TGOFilterIndexedRows(NSDictionary *filter,NSArray *rows){return TGFolderFilterRows(filter,rows,NULL);}
NSUInteger TGOCountUnreadIndexedRows(NSDictionary *filter,NSArray *rows){NSUInteger count=0;TGFolderFilterRows(filter,rows,&count);return count;}

static UIImage *TG27FolderIcon(BOOL shared){static UIImage *icons[2];static NSUInteger revision;if(revision!=TGThemeRevision()){icons[0]=nil;icons[1]=nil;revision=TGThemeRevision();}if(icons[shared?1:0])return icons[shared?1:0];UIGraphicsBeginImageContextWithOptions(CGSizeMake(34,34),NO,0);[TGThemeColor(@"accent") setFill];[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,0,34,34) cornerRadius:10] fill];[[UIColor whiteColor] setStroke];UIBezierPath *p=[UIBezierPath bezierPath];p.lineWidth=1.8;[p moveToPoint:CGPointMake(7,12)];[p addLineToPoint:CGPointMake(7,8)];[p addLineToPoint:CGPointMake(15,8)];[p addLineToPoint:CGPointMake(18,12)];[p addLineToPoint:CGPointMake(27,12)];[p addLineToPoint:CGPointMake(27,25)];[p addLineToPoint:CGPointMake(7,25)];[p closePath];[p stroke];if(shared){UIBezierPath *q=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(12,15,6,6)];q.lineWidth=1.4;[q stroke];q=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(17,15,6,6)];q.lineWidth=1.4;[q stroke];}UIImage *img=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();icons[shared?1:0]=img;return img;}
static void TG27NotifyFolders(NSString *slot){if(SlotOK(slot))[[NSNotificationCenter defaultCenter] postNotificationName:TG27FoldersChanged object:slot];}
@interface TGOController : UITableViewController
@property(nonatomic,copy) NSString *slot;
@property(nonatomic) NSInteger mode; // 0 folders, 1 matching chats, 2 saved sources, 3 saved messages, 4 create
@property(nonatomic,strong) NSArray *rows;
@property(nonatomic,strong) NSArray *filters;
@property(nonatomic,strong) NSDictionary *filter;
@property(nonatomic,strong) NSDictionary *savedPeer;
@property(nonatomic,strong) NSMutableDictionary *index;
@property(nonatomic,strong) NSMutableSet *cursors;
@property(nonatomic,strong) UITextField *nameField;
@property(nonatomic,strong) NSArray *tg28Included;
@property(nonatomic) uint32_t flags;
@property(nonatomic) BOOL busy,orderDirty,tg89PinnedComplete;
@property(nonatomic) NSUInteger generation;
@property(nonatomic,copy) NSString *status;
@property(nonatomic,copy) void (^selection)(NSDictionary *);
@property(nonatomic,copy) void (^closed)(void);
@end
@implementation TGOController
- (void)viewDidLoad{[super viewDidLoad];TGThemeTable(self.tableView);TGThemeApplyChrome(self);self.tableView.rowHeight=54;self.tableView.tableFooterView=[UIView new];if(self.mode==0){self.title=@"Chat Folders";self.tableView.rowHeight=64;self.tableView.sectionHeaderHeight=26;self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Reorder" style:UIBarButtonItemStylePlain target:self action:@selector(tg27Order)];if(self.navigationController.viewControllers.firstObject==self&&self.navigationController.presentingViewController)self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(close)];[self reload];}else if(self.mode==1){self.title=Title(self.filter);[self reload];}else if(self.mode==2){self.title=@"Saved by Chat";self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Reorder" style:UIBarButtonItemStylePlain target:self action:@selector(tg27Order)];self.navigationItem.rightBarButtonItem.enabled=NO;UILongPressGestureRecognizer *press=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(tg26SavedPress:)];[self.tableView addGestureRecognizer:press];[self reload];}else if(self.mode==3){self.title=self.savedPeer[@"name"];self.tableView.rowHeight=90;self.tableView.estimatedRowHeight=0;[self reload];}else{self.title=@"New Folder";self.flags=0;self.tg28Included=@[];self.nameField=[[UITextField alloc]initWithFrame:CGRectMake(12,8,280,40)];self.nameField.placeholder=@"Folder name";self.nameField.autoresizingMask=UIViewAutoresizingFlexibleWidth;TGThemeField(self.nameField);UIView *v=[[UIView alloc]initWithFrame:CGRectMake(0,0,320,56)];[v addSubview:self.nameField];self.tableView.tableHeaderView=v;self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Save" style:UIBarButtonItemStyleDone target:self action:@selector(save)];}}
- (void)tg26SavedPress:(UILongPressGestureRecognizer *)g{if(g.state!=UIGestureRecognizerStateBegan||self.busy||self.tableView.editing)return;NSIndexPath *p=[self.tableView indexPathForRowAtPoint:[g locationInView:self.tableView]];if(!p||p.row>=self.rows.count)return;__weak TGOController *weak=self;TG26SavedSource(self,self.rows[p.row],self.slot,^{[weak reload];});}
- (void)tg27Order {
 if(self.busy||!SlotOK(self.slot)||!self.rows.count||(self.mode==2&&!self.tg89PinnedComplete))return;
 if(!self.tableView.editing){self.orderDirty=NO;[self.tableView setEditing:YES animated:YES];self.navigationItem.rightBarButtonItem.title=@"Done";return;}
 [self.tableView setEditing:NO animated:YES];self.navigationItem.rightBarButtonItem.title=@"Reorder";if(!self.orderDirty)return;
 if(self.mode==2){
    NSMutableArray *order=[NSMutableArray new];for(NSDictionary *row in self.rows){if(![row[@"pinned"] boolValue])continue;NSDictionary *peer=TG26Peer(row);if(!peer){[self reload];return;}[order addObject:@{@"_":@"inputDialogPeer",@"peer":peer}];}
    if(order.count<2){[self reload];return;}self.busy=YES;self.navigationItem.rightBarButtonItem.enabled=NO;__weak TGOController *w=self;
    TG26RPC(@"messages.reorderPinnedSavedDialogs",@{@"order":order},self.slot,YES,^(id v,NSString *error){TGOController *c=w;if(!c)return;c.busy=NO;c.orderDirty=NO;if(!SlotOK(c.slot))return;[c reload];if(error&&c.view.window)TGCMShowError(c,error);});return;
 }
 NSMutableArray *order=[NSMutableArray new];NSUInteger i=0;for(NSDictionary *f in self.filters){if([f[@"_"] isEqual:@"dialogFilterDefault"]){[order addObject:@0];continue;}if(([f[@"_"] isEqual:@"dialogFilter"]||[f[@"_"] isEqual:@"dialogFilterChatlist"])&&i<self.rows.count)[order addObject:self.rows[i++][@"id"]];else if(f[@"id"])[order addObject:f[@"id"]];}
 if(i!=self.rows.count){[self reload];return;}self.busy=YES;self.navigationItem.rightBarButtonItem.enabled=NO;__weak TGOController *weak=self;TG26RPC(@"messages.updateDialogFiltersOrder",@{@"order":order},self.slot,YES,^(id result,NSString *error){(void)result;TGOController *c=weak;if(!c)return;c.busy=NO;c.navigationItem.rightBarButtonItem.enabled=YES;c.orderDirty=NO;if(!SlotOK(c.slot))return;if(!error)TG27NotifyFolders(c.slot);[c reload];if(error&&c.view.window)TGCMShowError(c,error);});
}
- (BOOL)tableView:(UITableView *)t canMoveRowAtIndexPath:(NSIndexPath *)p{(void)t;return p.section==0&&!self.busy&&(self.mode==0||(self.mode==2&&self.tg89PinnedComplete&&p.row<self.rows.count&&[self.rows[p.row][@"pinned"] boolValue]));}
- (UITableViewCellEditingStyle)tableView:(UITableView *)t editingStyleForRowAtIndexPath:(NSIndexPath *)p{(void)t;(void)p;return UITableViewCellEditingStyleNone;}
- (BOOL)tableView:(UITableView *)t shouldIndentWhileEditingRowAtIndexPath:(NSIndexPath *)p{(void)t;(void)p;return NO;}
- (NSIndexPath *)tableView:(UITableView *)t targetIndexPathForMoveFromRowAtIndexPath:(NSIndexPath *)source toProposedIndexPath:(NSIndexPath *)dest{(void)t;return dest.section==0&&(self.mode!=2||(dest.row<self.rows.count&&[self.rows[dest.row][@"pinned"] boolValue]))?dest:source;}
- (void)tableView:(UITableView *)t moveRowAtIndexPath:(NSIndexPath *)source toIndexPath:(NSIndexPath *)dest{(void)t;if((self.mode!=0&&self.mode!=2)||source.section||dest.section||source.row>=self.rows.count||dest.row>=self.rows.count||(self.mode==2&&(!self.tg89PinnedComplete||![self.rows[source.row][@"pinned"] boolValue]||![self.rows[dest.row][@"pinned"] boolValue])))return;NSMutableArray *a=[self.rows mutableCopy];id f=a[source.row];[a removeObjectAtIndex:source.row];[a insertObject:f atIndex:dest.row];self.rows=a;self.orderDirty=YES;}
- (void)close{[self dismissViewControllerAnimated:TGThemeMotion() completion:self.closed];}
- (void)showStatus:(NSString *)s{self.status=s;if(!s.length){self.tableView.tableFooterView=[UIView new];[self.tableView reloadData];return;}UILabel *l=[[UILabel alloc]initWithFrame:CGRectMake(0,0,320,58)];l.autoresizingMask=UIViewAutoresizingFlexibleWidth;l.numberOfLines=0;l.textAlignment=NSTextAlignmentCenter;l.font=[UIFont systemFontOfSize:13];l.textColor=TGThemeColor(@"secondary");l.text=s;self.tableView.tableFooterView=l;[self.tableView reloadData];}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];if(!SlotOK(self.slot)){self.rows=nil;[self showStatus:@"Account changed. Close this screen."];return;}if(self.mode==0&&self.isViewLoaded&&!self.busy&&!self.tableView.editing)[self reload];}
- (void)reload{if(self.busy||!SlotOK(self.slot))return;self.busy=YES;NSUInteger gen=++self.generation;self.rows=nil;if(self.mode==2){self.tg89PinnedComplete=NO;self.navigationItem.rightBarButtonItem.enabled=NO;}[self showStatus:@"Loading…"];uint8_t b[256];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=NO;NSString *type=nil;
    if(self.mode==1){self.index=[NSMutableDictionary new];self.cursors=[NSMutableSet new];[self page:0 cursor:nil count:0 generation:gen];return;}
    if(self.mode==0){ok=TGOFetchFolders(&w);type=@"messages.DialogFilters";}else if(self.mode==2){ok=TGOSavedDialogs(&w);type=@"messages.SavedDialogs";}else if(self.mode==3){ok=TGOSavedHistoryHead(&w)&&TGWriteInputPeer(&w,self.savedPeer)&&TGOSavedHistoryTail(&w,0);type=@"messages.Messages";}
    if(!ok){self.busy=NO;[self showStatus:@"Unsupported peer or request"];return;}
    __weak TGOController *weakSelf=self;RPC([NSData dataWithBytes:b length:w.offset],type,self.slot,^(id result,NSString *error){TGOController *c=weakSelf;if(!c||gen!=c.generation)return;c.busy=NO;if(error||![result isKindOfClass:[NSDictionary class]]){[c showStatus:error?:@"Invalid server response"];return;}if(c.mode==0){if(![result[@"_"] isEqual:@"messages.dialogFilters"]||![result[@"filters"] isKindOfClass:[NSArray class]]){[c showStatus:@"Invalid folder response"];return;}c.filters=result[@"filters"];NSMutableArray *a=[NSMutableArray new];for(NSDictionary *f in c.filters)if([f[@"_"] isEqual:@"dialogFilter"]||[f[@"_"] isEqual:@"dialogFilterChatlist"])[a addObject:f];c.rows=a;[c showStatus:nil];}else if(c.mode==2){if(![result[@"_"] isEqual:@"messages.savedDialogs"]&&![result[@"_"] isEqual:@"messages.savedDialogsSlice"]){[c showStatus:@"Invalid saved dialog response"];return;}NSMutableDictionary *peers=[NSMutableDictionary new];for(NSString *list in @[@"users",@"chats"])for(NSDictionary *p in TGFolderArray(result[list])){NSString *t=p[@"_"];NSString *prefix=[t isEqual:@"user"]?@"user":([t isEqual:@"channel"]?@"channel":([t isEqual:@"chat"]?@"chat":nil));if(prefix&&p[@"id"])peers[[NSString stringWithFormat:@"%@:%@",prefix,p[@"id"]]]=p;}NSMutableArray *a=[NSMutableArray new];BOOL missingPinned=NO,sawUnpinned=NO,outOfOrder=NO;NSUInteger pinnedCount=0;for(NSDictionary *d in TGFolderArray(result[@"dialogs"])){BOOL pinned=[d[@"pinned"] boolValue];if(pinned){if(sawUnpinned)outOfOrder=YES;pinnedCount++;}else sawUnpinned=YES;NSString *key=TGAdvancedPeerKey(d[@"peer"]);NSDictionary *p=key?peers[key]:nil;if(!p||[p[@"min"] boolValue]){if(pinned)missingPinned=YES;continue;}NSString *name=p[@"title"]?:[[NSString stringWithFormat:@"%@ %@",p[@"first_name"]?:@"",p[@"last_name"]?:@""] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];if([p[@"self"] boolValue])name=@"My Notes";if(!name.length)name=key;[a addObject:@{@"peerKey":key,@"peer":p,@"name":name,@"pinned":d[@"pinned"]?:@NO}];}c.rows=a;BOOL all=[result[@"_"] isEqual:@"messages.savedDialogs"]||sawUnpinned;c.tg89PinnedComplete=all&&!missingPinned&&!outOfOrder&&pinnedCount>=2;c.navigationItem.rightBarButtonItem.enabled=c.tg89PinnedComplete;[c showStatus:c.tg89PinnedComplete?@"Reorder pinned chats or hold a chat to pin/unpin.":@"Hold a saved chat to pin or unpin."];}else{if(![result[@"messages"] isKindOfClass:[NSArray class]]){[c showStatus:@"Invalid saved history response"];return;}NSMutableArray *a=[NSMutableArray new];for(NSDictionary *m in TGFolderArray(result[@"messages"]))if([m[@"_"] isEqual:@"message"]){NSString *text=[m[@"message"] isKindOfClass:[NSString class]]?m[@"message"]:@"";[a addObject:@{@"text":text.length?text:@"Media attachment",@"id":m[@"id"]?:@0}];}c.rows=a;[c showStatus:@"Latest 50 saved messages · tap to open in Saved Messages"];} });
}
- (void)page:(NSInteger)folder cursor:(NSDictionary *)cursor count:(NSUInteger)count generation:(NSUInteger)gen{if(!SlotOK(self.slot)||gen!=self.generation){self.busy=NO;[self showStatus:@"Account changed"];return;}__weak TGOController *weakSelf=self;[TGDialogsService fetchPageAfter:cursor folder:folder completion:^(NSArray *rows,NSDictionary *next,BOOL more,NSUInteger total,NSString *error){(void)total;TGOController *c=weakSelf;if(!c||c.generation!=gen)return;if(!SlotOK(c.slot)){c.busy=NO;c.rows=nil;[c showStatus:@"Account changed"];return;}if(!error){for(NSDictionary *r in rows)if(r[@"peerKey"]){NSMutableDictionary *copy=[r mutableCopy];copy[@"tgFolderArchive"]=@(folder==1);c.index[r[@"peerKey"]]=copy;}}if(!error&&more&&count<19&&next){NSString *sig=[NSString stringWithFormat:@"%ld:%@:%@:%@",(long)folder,next[@"peerKey"],next[@"date"],next[@"topMessage"]];if(![c.cursors containsObject:sig]){[c.cursors addObject:sig];[c page:folder cursor:next count:count+1 generation:gen];return;}}if(!error&&!more&&folder==0){[c page:1 cursor:nil count:0 generation:gen];return;}NSDictionary *selfPeer=nil;for(NSDictionary *r in c.index.allValues)if([r[@"peer"][@"self"] boolValue]){selfPeer=r[@"peer"];break;}NSMutableArray *matched=[NSMutableArray new];for(NSDictionary *r in c.index.allValues)if(Match(c.filter,r,selfPeer))[matched addObject:r];[matched sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){BOOL pa=Contains(c.filter[@"pinned_peers"],a[@"peerKey"],selfPeer),pb=Contains(c.filter[@"pinned_peers"],b[@"peerKey"],selfPeer);if(pa!=pb)return pa?NSOrderedAscending:NSOrderedDescending;return [b[@"date"] compare:a[@"date"]];}];c.rows=matched;c.busy=NO;c.index=nil;[c showStatus:(error||more)?@"Partial results · return and reopen to refresh":@"Folder · server dialogs snapshot"]; }];}
- (void)save{
 if(self.busy||!SlotOK(self.slot))return;NSString *name=[self.nameField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
 if(!TG28FolderMayCreate(name.length,self.flags,self.tg28Included.count)){[self showStatus:@"Enter a folder name (1–12 characters) and select categories or chats."];return;}
 [self.view endEditing:YES];self.busy=YES;self.navigationItem.rightBarButtonItem.enabled=NO;self.nameField.enabled=NO;
 uint32_t flags=self.flags;NSArray *included=[self.tg28Included copy];NSString *slot=self.slot;__weak TGOController *weak=self;
 TG26RPC(@"messages.getDialogFilters",@{},slot,NO,^(NSDictionary *result,NSString *error){
    TGOController *c=weak;if(!c)return;
    if(error||!SlotOK(slot)||c.navigationController.topViewController!=c||![result[@"filters"] isKindOfClass:[NSArray class]]){c.busy=NO;c.navigationItem.rightBarButtonItem.enabled=c.nameField.enabled=YES;[c showStatus:error?:@"Unable to verify folder IDs"];return;}
    NSMutableSet *used=[NSMutableSet new];for(NSDictionary *f in result[@"filters"])if(f[@"id"])[used addObject:f[@"id"]];uint32_t fid=2;while(fid<=255&&[used containsObject:@(fid)])fid++;
    if(fid>255){c.busy=NO;c.navigationItem.rightBarButtonItem.enabled=c.nameField.enabled=YES;[c showStatus:@"No available folder ID"];return;}
    NSMutableDictionary *f=[@{@"_":@"dialogFilter",@"id":@(fid),@"title":@{@"_":@"textWithEntities",@"text":name,@"entities":@[]},@"pinned_peers":@[],@"include_peers":included?:@[],@"exclude_peers":@[]} mutableCopy];
    NSArray *keys=@[@"contacts",@"non_contacts",@"groups",@"broadcasts",@"bots"];for(NSUInteger i=0;i<keys.count;i++)if(flags&(1u<<i))f[keys[i]]=@YES;
    TG26RPC(@"messages.updateDialogFilter",@{@"id":@(fid),@"filter":f},slot,YES,^(id accepted,NSString *err){
        if(!err&&[accepted boolValue])TG27NotifyFolders(slot);TGOController *owner=weak;if(!owner)return;owner.busy=NO;owner.navigationItem.rightBarButtonItem.enabled=owner.nameField.enabled=YES;
        if(!err&&[accepted boolValue]){if(owner.navigationController.topViewController==owner)[owner.navigationController popViewControllerAnimated:TGThemeMotion()];}else [owner showStatus:err?:@"Server rejected folder"];
    });
 });
}
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)p{if(self.mode==0)return p.section==0?64:50;if(self.mode!=3)return 54;NSString *text=self.rows[p.row][@"text"];CGFloat width=MAX(100,CGRectGetWidth(t.bounds)-48);CGRect rect=[text boundingRectWithSize:CGSizeMake(width,CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin attributes:@{NSFontAttributeName:[UIFont systemFontOfSize:TGThemeFontSize()]} context:nil];return MAX(54,ceil(rect.size.height)+28);}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t{(void)t;return self.mode==0?2:1;}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s{(void)t;return self.mode==0&&s==0&&self.rows.count?@"Your folders":nil;}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{(void)t;return self.mode==4?6:self.mode==0?(s==0?self.rows.count:2):self.rows.count;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{
 UITableViewCell *cell=[t dequeueReusableCellWithIdentifier:@"Org"];if(!cell)cell=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"Org"];TGThemeCell(cell);cell.accessoryType=UITableViewCellAccessoryNone;cell.selectionStyle=UITableViewCellSelectionStyleDefault;cell.textLabel.numberOfLines=1;cell.detailTextLabel.text=nil;cell.imageView.image=nil;NSUInteger i=p.row;
 if(self.mode==4){if(i==5){cell.textLabel.text=@"Choose individual chats";cell.detailTextLabel.text=[NSString stringWithFormat:@"%lu selected",(unsigned long)self.tg28Included.count];cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}else{cell.textLabel.text=@[@"Contacts",@"Non-contacts",@"Groups",@"Channels",@"Bots"][i];cell.accessoryType=(self.flags&(1u<<i))?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;}}
 else if(self.mode==0){if(p.section==1){cell.textLabel.text=i==0?@"Create Folder":@"Suggested folders";cell.textLabel.textColor=TGThemeColor(@"accent");cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}else{NSDictionary *f=self.rows[i];BOOL shared=[f[@"_"] isEqual:@"dialogFilterChatlist"];cell.imageView.image=TG27FolderIcon(shared);cell.textLabel.text=Title(f);NSMutableArray *parts=[NSMutableArray new];for(NSArray *pair in @[@[@"contacts",@"Contacts"],@[@"non_contacts",@"Non-contacts"],@[@"groups",@"Groups"],@[@"broadcasts",@"Channels"],@[@"bots",@"Bots"]])if([f[pair[0]] boolValue])[parts addObject:pair[1]];NSUInteger count=[f[@"include_peers"] count];if(count)[parts addObject:[NSString stringWithFormat:@"%lu chats",(unsigned long)count]];cell.detailTextLabel.text=shared?@"Shared folder":(parts.count?[parts componentsJoinedByString:@", "]:@"Custom folder");cell.detailTextLabel.font=[UIFont systemFontOfSize:13];cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}}
 else if(self.mode==3){cell.textLabel.numberOfLines=0;cell.textLabel.text=self.rows[i][@"text"];cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}
 else{cell.textLabel.text=self.rows[i][@"name"];if(self.mode==2&&[self.rows[i][@"pinned"] boolValue])cell.detailTextLabel.text=@"Pinned";cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}return cell;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{
 [t deselectRowAtIndexPath:p animated:NO];if(!SlotOK(self.slot)||self.busy||t.editing)return;NSUInteger i=p.row;
 if(self.mode==0){if(p.section==1){if(i==0)TG27OpenNewFolder(self);else{__weak TGOController *w=self;NSString *slot=self.slot;TG88SuggestedFolders(self,slot,^{TG27NotifyFolders(slot);[w reload];});}return;}if(i>=self.rows.count)return;__weak TGOController *weak=self;NSString *slot=self.slot;TG26Folder(self,self.rows[i],self.filters,slot,^{TG27NotifyFolders(slot);[weak reload];});return;}
 if(self.mode==4){if(i==5){__weak TGOController *weak=self;TG28ChooseFolderPeers(self,self.slot,self.tg28Included,^(NSArray *chosen){TGOController *c=weak;if(!c)return;c.tg28Included=chosen;[c.tableView reloadData];});return;}if(i>5)return;self.flags^=1u<<i;[t reloadRowsAtIndexPaths:@[p] withRowAnimation:UITableViewRowAnimationNone];return;}
 if(self.mode==3){if(i>=self.rows.count)return;uint32_t mid=[self.rows[i][@"id"] unsignedIntValue];if(!mid)return;__weak TGOController *weak=self;NSString *slot=self.slot;TGCacheRead(@"dialogs:known",^(NSArray *rows){TGOController *c=weak;if(!c||!SlotOK(slot)||c.navigationController.topViewController!=c)return;for(NSDictionary *r in rows)if([r[@"peer"][@"self"] boolValue]){TGConversationController *chat=[[TGConversationController alloc]initWithDialog:r];[chat tgOpenSearchMessageID:mid];[c.navigationController pushViewController:chat animated:TGThemeMotion()];return;}[c showStatus:@"Open Saved Messages once to load your self chat."];});return;}if(self.mode==1){if(i>=self.rows.count)return;UIViewController *chat=TGForumIsDialog(self.rows[i])?TGForumOpen(self.rows[i]):[[TGConversationController alloc]initWithDialog:self.rows[i]];[self.navigationController pushViewController:chat animated:TGThemeMotion()];return;}
 if(self.mode==2&&i<self.rows.count){TGOController *next=[[TGOController alloc]initWithStyle:UITableViewStyleGrouped];next.slot=self.slot;next.mode=3;next.savedPeer=self.rows[i];[self.navigationController pushViewController:next animated:TGThemeMotion()];}
}
@end
void TGOpenOrganizationWithSelection(UIViewController *owner,void (^selection)(NSDictionary *),void (^closed)(void)){const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;if(!SlotOK(slot)||owner.presentedViewController)return;[owner.view endEditing:YES];TGOController *c=[[TGOController alloc]initWithStyle:UITableViewStyleGrouped];c.slot=slot;c.selection=selection;c.closed=closed;UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:c];nav.modalPresentationStyle=UIModalPresentationFormSheet;TGThemeApplyChrome(nav);[owner presentViewController:nav animated:TGThemeMotion() completion:nil];}

void TGOpenOrganization(UIViewController *owner){TGOpenOrganizationWithSelection(owner,nil,nil);}

static void TG27PushOrganization(UIViewController *owner,NSInteger mode){const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;if(!SlotOK(slot)||!owner.view.window||owner.presentedViewController||owner.navigationController.topViewController!=owner)return;TGOController *c=[[TGOController alloc]initWithStyle:UITableViewStyleGrouped];c.slot=slot;c.mode=mode;[owner.view endEditing:YES];[owner.navigationController pushViewController:c animated:TGThemeMotion()];}
void TG27OpenFolderManager(UIViewController *owner){TG27PushOrganization(owner,0);}
void TG27OpenNewFolder(UIViewController *owner){TG27PushOrganization(owner,4);}
void TG27OpenSavedSources(UIViewController *owner){TG27PushOrganization(owner,2);}
void TG27OpenFolderDetail(UIViewController *owner,NSDictionary *folder){NSString *slot=TGCMCurrentSlot();if(!SlotOK(slot)||!owner.view.window||owner.navigationController.topViewController!=owner||owner.presentedViewController)return;NSNumber *fid=folder[@"id"];if(!fid)return;__weak UIViewController *weak=owner;TG26RPC(@"messages.getDialogFilters",@{},slot,NO,^(NSDictionary *r,NSString *error){UIViewController *c=weak;if(!SlotOK(slot)||!c.view.window||c.navigationController.topViewController!=c||c.presentedViewController)return;if(error){TGCMShowError(c,error);return;}NSArray *filters=r[@"filters"];for(NSDictionary *f in filters)if([f[@"id"] isEqual:fid]){TG26Folder(c,f,filters,slot,^{TG27NotifyFolders(slot);});return;}TGCMShowError(c,@"Folder is no longer available");});}
