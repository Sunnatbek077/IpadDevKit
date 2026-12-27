#import "TGAppearance.h"
#import "TGPrivacyCache.h"
#import "TGSecurityPeer.h"
#import "TGBlockedController.h"
#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#import "TGSchemaDecoder.h"
#include "auth_store.h"
#include "tl.h"
#include <unistd.h>
static NSString *TGBlockedSlot(void){const char *p=tg_auth_store_slot();return p?[NSString stringWithUTF8String:p]:nil;}
static BOOL TGBlockedMatches(NSString *s){return s&&[s isEqual:TGBlockedSlot()]&&!tg_auth_store_disabled();}
static bool TGBlockedDecode(const uint8_t *data,size_t size,void *ctx){
 id obj=[[TGSchemaDecoder new] decodeData:[NSData dataWithBytes:data length:size] type:@"contacts.Blocked"];
 if(![obj isKindOfClass:[NSDictionary class]]||!([obj[@"_"] isEqual:@"contacts.blocked"]||[obj[@"_"] isEqual:@"contacts.blockedSlice"])||![obj[@"blocked"] isKindOfClass:[NSArray class]])return false;
 [(__bridge NSMutableDictionary *)ctx addEntriesFromDictionary:obj];return true;
}
static bool TGBlockedBool(const uint8_t *data,size_t size,void *ctx){(void)ctx;TLReader r;bool b=false;tl_reader_init(&r,data,size);return tl_read_bool(&r,&b)&&b&&!tl_reader_remaining(&r);}
@interface TGBlockedController ()
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) NSMutableArray *rows;
@property(nonatomic,copy) NSString *status;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL more;
@property(nonatomic) NSUInteger offset;
@end
@implementation TGBlockedController
- (void)tgApplyAppearance{TGThemeApplyChrome(self);TGThemeTable(self.tableView);[self.tableView reloadData];}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];[self tgApplyAppearance];}
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)viewDidLoad{[super viewDidLoad];self.title=@"Blocked Users";self.navigationItem.leftItemsSupplementBackButton=YES;self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(tgBlockPrompt)];self.slot=TGBlockedSlot();self.rows=[NSMutableArray array];self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(reloadBlocked)];NSDictionary *entry=TGPrivacyCacheRead(@"blocked");NSDictionary *data=entry[@"data"];if(data){[self.rows addObjectsFromArray:data[@"rows"]];self.offset=[data[@"offset"] unsignedIntegerValue];self.more=[data[@"more"] boolValue];self.status=@"Cached blocklist. Tap Refresh to update.";}if(!TGPrivacyCacheFresh(entry))[self reloadBlocked];}
- (void)tgBlockPrompt{
 if(self.busy||!TGBlockedMatches(self.slot))return;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Block user" message:@"Enter the exact Telegram username. The account will be resolved before confirmation." preferredStyle:UIAlertControllerStyleAlert];
 [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"@username";f.autocapitalizationType=UITextAutocapitalizationTypeNone;f.autocorrectionType=UITextAutocorrectionTypeNo;}];
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 [a addAction:[UIAlertAction actionWithTitle:@"Find" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *name=TGSecurityUsername(a.textFields.firstObject.text);if(name)[self tgFindBlock:name];else{self.status=@"Invalid username.";[self.tableView reloadData];}}]];
 [self presentViewController:a animated:YES completion:nil];
}
- (void)tgFindBlock:(NSString *)name{
 if(self.busy||!TGBlockedMatches(self.slot))return;self.busy=YES;NSString *slot=self.slot;self.status=@"Resolving username…";[self.tableView reloadData];
 dispatch_async(TGNetworkQueue(), ^{@autoreleasepool{
 TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t clock=0;NSMutableDictionary *user=[NSMutableDictionary dictionary];BOOL ok=NO;
 if(TGBlockedMatches(slot)&&tg_auth_store_load(&auth,&clock)==TG_STORE_OK){fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd>=0&&TGSharedStart(fd)&&TGSharedInit(&client,fd,&auth,clock))ok=TGSecurityResolve(&client,name,user);}
 if(client.usable&&TGBlockedMatches(slot))tg_rpc_persist(&client);TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
 dispatch_async(dispatch_get_main_queue(), ^{self.busy=NO;if(!TGBlockedMatches(slot))return;if(!ok){self.status=@"User not found or unavailable.";[self.tableView reloadData];return;}if(self.navigationController.topViewController!=self||!self.view.window)return;
 NSString *label=[NSString stringWithFormat:@"%@ %@ (@%@)",user[@"first_name"]?:@"",user[@"last_name"]?:@"",name];
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Block this user?" message:label preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Block" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){[self requestBlocked:@{@"id":user[@"id"],@"hash":user[@"access_hash"],@"block":@YES}];}]];[self presentViewController:a animated:YES completion:nil];
 });}});
}
- (void)reloadBlocked{if(self.busy)return;self.offset=0;[self requestBlocked:nil];}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{return self.rows.count+(self.more?1:0);}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s{return self.status;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"TGBlocked"];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"TGBlocked"];TGThemeCell(c);NSDictionary *r=p.row<(NSInteger)self.rows.count?self.rows[p.row]:nil;c.textLabel.text=r?r[@"name"]:@"Load more";c.detailTextLabel.text=r?(r[@"hash"]?@"Tap to unblock":@"Read-only peer"):@"";c.accessoryType=r&&r[@"hash"]?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;return c;}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{[t deselectRowAtIndexPath:p animated:YES];if(self.busy||!TGBlockedMatches(self.slot))return;if(p.row==(NSInteger)self.rows.count){[self requestBlocked:nil];return;}NSDictionary *r=self.rows[p.row];if(!r[@"hash"])return;if(!TGPrivacyCacheFresh(TGPrivacyCacheRead(@"blocked"))){[self reloadBlocked];return;}UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Unblock user?" message:r[@"name"] preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Unblock" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){[self requestBlocked:r];}]];[self presentViewController:a animated:YES completion:nil];}
- (void)requestBlocked:(NSDictionary *)target{
 if(self.busy||!TGBlockedMatches(self.slot))return;self.busy=YES;self.status=@"Contacting server…";[self.tableView reloadData];NSString *slot=self.slot;NSUInteger offset=target?0:self.offset;
 dispatch_async(TGNetworkQueue(), ^{@autoreleasepool{
 TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t clock=0;NSString *err=nil;NSMutableDictionary *result=[NSMutableDictionary dictionary];NSMutableArray *rows=[NSMutableArray array];uint8_t req[32];TLWriter w;BOOL changed=NO;
 if(!TGBlockedMatches(slot)||tg_auth_store_load(&auth,&clock)!=TG_STORE_OK){err=@"Account unavailable.";goto cleanup;}
 fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,clock)){err=@"Connection unavailable.";goto cleanup;}
 if(target){if(!TGBlockedMatches(slot)){err=@"Account changed.";goto cleanup;}tl_writer_init(&w,req,sizeof(req));tl_write_u32(&w,[target[@"block"] boolValue]?0x2e2e8734u:0xb550d328u);tl_write_u32(&w,0);tl_write_u32(&w,0xdde8a54cu);tl_write_u64(&w,[target[@"id"] unsignedLongLongValue]);tl_write_u64(&w,[target[@"hash"] unsignedLongLongValue]);if(w.error||!tg_rpc_call(&client,req,w.offset,TGBlockedBool,NULL)){err=@"Blocklist change not confirmed. Refresh to check.";goto cleanup;}changed=YES;}
 tl_writer_init(&w,req,sizeof(req));tl_write_u32(&w,0x9a868f80u);tl_write_u32(&w,0);tl_write_u32(&w,(uint32_t)offset);tl_write_u32(&w,30);if(w.error||!TGBlockedMatches(slot)||!tg_rpc_call(&client,req,w.offset,TGBlockedDecode,(__bridge void *)result)){err=changed?@"Blocklist changed; refresh list manually.":@"Cannot load blocked users.";goto cleanup;}
 for(NSDictionary *b in result[@"blocked"]){NSDictionary *peer=b[@"peer_id"];NSNumber *ident=peer[@"user_id"];NSMutableDictionary *row=[NSMutableDictionary dictionary];row[@"name"]=[NSString stringWithFormat:@"Peer %@",ident?:peer[@"channel_id"]?:peer[@"chat_id"]?:@"unknown"];if(ident){for(NSDictionary *u in result[@"users"]){if(![u[@"id"] isEqual:ident])continue;NSString *name=[NSString stringWithFormat:@"%@ %@",u[@"first_name"]?:@"",u[@"last_name"]?:@""];name=[name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];if(name.length)row[@"name"]=name;if([u[@"_"] isEqual:@"user"]&&![u[@"min"] boolValue]&&[u[@"access_hash"] isKindOfClass:[NSNumber class]]){row[@"id"]=ident;row[@"hash"]=u[@"access_hash"];}break;}}[rows addObject:row];}
 cleanup:
 if(client.usable&&TGBlockedMatches(slot))tg_rpc_persist(&client);TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
 dispatch_async(dispatch_get_main_queue(), ^{self.busy=NO;if(!TGBlockedMatches(slot)){[self.rows removeAllObjects];self.more=NO;self.status=@"Account changed.";}else if(err){if(target){[self.rows removeAllObjects];self.offset=0;self.more=NO;TGPrivacyCacheWrite(@"blocked",nil);}else if(offset==0)self.offset=self.rows.count;self.status=err;}else{if(target||offset==0)[self.rows removeAllObjects];[self.rows addObjectsFromArray:rows];self.offset=offset+rows.count;self.more=[result[@"_"] isEqual:@"contacts.blockedSlice"]&&rows.count>0&&self.offset<[result[@"count"] unsignedIntegerValue];self.status=self.rows.count?@"Main blocklist. Tap a user to unblock.":@"No blocked users.";TGPrivacyCacheWrite(@"blocked",@{@"rows":[self.rows copy],@"offset":@(self.offset),@"more":@(self.more)});}[self.tableView reloadData];});
 }});
}
@end
