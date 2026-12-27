#import "TGAppearance.h"
#import "TGPrivacyCache.h"
#import "TGActiveSessionsController.h"
#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#import "TGSchemaDecoder.h"
#include "auth_store.h"
#include "tl.h"
#include <unistd.h>

static NSString *SessionText(id value) { return [value isKindOfClass:[NSString class]] ? value : @""; }
static bool DecodeSessions(const uint8_t *data,size_t size,void *ctx) {
    NSMutableDictionary *result=(__bridge NSMutableDictionary *)ctx;
    TGSchemaDecoder *decoder=[TGSchemaDecoder new];
    id object=[decoder decodeData:[NSData dataWithBytes:data length:size] type:@"account.Authorizations"];
    if(![object isKindOfClass:[NSDictionary class]] || ![object[@"_"] isEqual:@"account.authorizations"] || ![object[@"authorizations"] isKindOfClass:[NSArray class]]) return false;
    NSArray *rows=object[@"authorizations"]; if(rows.count>1000)return false;
    NSUInteger current=0; NSMutableSet *hashes=[NSMutableSet set];
    for(id row in rows){
        if(![row isKindOfClass:[NSDictionary class]] || ![row[@"_"] isEqual:@"authorization"] || ![row[@"hash"] isKindOfClass:[NSNumber class]])return false;
        if([row[@"current"] boolValue])current++;
        else { if(![row[@"hash"] unsignedLongLongValue] || [hashes containsObject:row[@"hash"]])return false; [hashes addObject:row[@"hash"]]; }
    }
    if(current!=1)return false;
    result[@"rows"]=rows; return true;
}
static bool DecodeReset(const uint8_t *data,size_t size,void *ctx){
    (void)ctx; TLReader r; bool ok=false;tl_reader_init(&r,data,size);return tl_read_bool(&r,&ok)&&ok&&tl_reader_remaining(&r)==0;
}
static NSString *SessionSlot(void){const char *slot=tg_auth_store_slot();return slot?[NSString stringWithUTF8String:slot]:nil;}
static NSString *SessionError(TGRPCClient *c){
    NSString *s=c->last_error[0]?[NSString stringWithUTF8String:c->last_error]:nil;
    if([s isEqual:@"FRESH_RESET_AUTHORISATION_FORBIDDEN"])return @"Telegram restricts terminating other sessions for 24 hours after a new login.";
    return s?:@"Session request failed. Refresh and try again.";
}
@interface TGActiveSessionsController ()
@property(nonatomic,strong) NSArray *currentRows;
@property(nonatomic,strong) NSArray *otherRows;
@property(nonatomic,strong) NSString *slot;
@property(nonatomic,strong) NSString *status;
@property(nonatomic,assign) BOOL busy;
@end
@implementation TGActiveSessionsController
- (void)tgApplyAppearance{TGThemeApplyChrome(self);TGThemeTable(self.tableView);[self.tableView reloadData];}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];[self tgApplyAppearance];}
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)viewDidLoad {
    [super viewDidLoad];self.title=@"Active Sessions"; self.slot=SessionSlot();self.currentRows=@[];self.otherRows=@[];
    self.tableView.rowHeight=112;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refreshSessions)];
    NSDictionary *entry=TGPrivacyCacheRead(@"sessions");NSDictionary *data=entry[@"data"];if(data){self.currentRows=data[@"current"];self.otherRows=data[@"other"];self.status=@"Cached sessions. Tap Refresh to update.";}if(!TGPrivacyCacheFresh(entry))[self refreshSessions];
}
- (void)refreshSessions { [self requestReset:nil]; }
- (void)requestReset:(NSNumber *)hash {
    if(self.busy || !self.slot || ![self.slot isEqual:SessionSlot()] || tg_auth_store_disabled())return;
    self.busy=YES;self.navigationItem.rightBarButtonItem.enabled=NO;self.status=hash?@"Terminating session…":@"Loading sessions…";[self.tableView reloadData];
    NSString *slot=self.slot;
    dispatch_async(TGNetworkQueue(), ^{@autoreleasepool {
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t offset=0;NSMutableDictionary *result=[NSMutableDictionary dictionary];NSString *error=nil;BOOL resetDone=NO;
        if(![slot isEqual:SessionSlot()]||tg_auth_store_disabled()||tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){error=@"Account session unavailable.";goto cleanup;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset)){error=@"Connection unavailable.";goto cleanup;}
        if([hash isEqual:@0]){
            uint8_t req[4];TLWriter w;tl_writer_init(&w,req,sizeof(req));tl_write_u32(&w,0x9fab0d1au);
            if(![slot isEqual:SessionSlot()]||tg_auth_store_disabled()){error=@"Account changed.";goto cleanup;}
            if(!tg_rpc_call(&client,req,sizeof(req),DecodeReset,NULL)){error=SessionError(&client);goto cleanup;}resetDone=YES;
        }else if(hash){
            // Re-fetch on the same connection before revoking; never allow current session.
            uint8_t get[4];TLWriter w;tl_writer_init(&w,get,sizeof(get));tl_write_u32(&w,0xe320c158u);
            if(!tg_rpc_call(&client,get,sizeof(get),DecodeSessions,(__bridge void *)result)){error=SessionError(&client);goto cleanup;}
            BOOL found=NO;for(NSDictionary *row in result[@"rows"])if(![row[@"current"] boolValue]&&[row[@"hash"] isEqual:hash])found=YES;
            [result removeAllObjects];if(!found){error=@"Session no longer available. Refresh the list.";goto cleanup;}
            uint8_t req[12];tl_writer_init(&w,req,sizeof(req));tl_write_u32(&w,0xdf77f3bcu);tl_write_u64(&w,[hash unsignedLongLongValue]);
            if(![slot isEqual:SessionSlot()]||tg_auth_store_disabled()){error=@"Account changed.";goto cleanup;}
            if(!tg_rpc_call(&client,req,sizeof(req),DecodeReset,NULL)){error=SessionError(&client);goto cleanup;}resetDone=YES;
        }
        {uint8_t req[4];TLWriter w;tl_writer_init(&w,req,sizeof(req));tl_write_u32(&w,0xe320c158u);
        if(!tg_rpc_call(&client,req,sizeof(req),DecodeSessions,(__bridge void *)result))error=SessionError(&client);}
    cleanup:
        if(client.usable&&[slot isEqual:SessionSlot()]&&!tg_auth_store_disabled())tg_rpc_persist(&client);TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy=NO;self.navigationItem.rightBarButtonItem.enabled=YES;
            if(![slot isEqual:SessionSlot()]||tg_auth_store_disabled()){self.currentRows=@[];self.otherRows=@[];self.status=@"Account changed.";[self.tableView reloadData];return;}
            NSMutableArray *current=[NSMutableArray array],*other=[NSMutableArray array];
            if(!error)for(NSDictionary *row in result[@"rows"]){if([row[@"current"] boolValue])[current addObject:row];else [other addObject:row];}
            if(!error){self.currentRows=current;self.otherRows=other;TGPrivacyCacheWrite(@"sessions",@{@"current":[current copy],@"other":[other copy]});}else if(hash){self.currentRows=@[];self.otherRows=@[];TGPrivacyCacheWrite(@"sessions",nil);}
            self.status=error?(resetDone?@"Session terminated. Refresh failed; tap refresh.":error):(other.count?@"Tap a device to terminate its session.":@"No other active sessions.");
            [self.tableView reloadData];
        });
    }});
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView{return 2;}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{return section?self.otherRows.count+(self.otherRows.count?1:0):self.currentRows.count;}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section{return section?@"Other devices":@"This device";}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section{return section?self.status:nil;}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path{
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"session"];
    if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"session"];TGThemeCell(cell);
    if(path.section&&path.row==(NSInteger)self.otherRows.count){cell.textLabel.text=@"Terminate All Other Sessions";cell.detailTextLabel.text=@"Keep this device signed in";cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;cell.selectionStyle=UITableViewCellSelectionStyleDefault;return cell;}
    NSDictionary *row=(path.section?self.otherRows:self.currentRows)[path.row];
    NSString *device=SessionText(row[@"device_model"]);cell.textLabel.text=device.length?device:@"Unknown device";
    NSDate *date=[NSDate dateWithTimeIntervalSince1970:[row[@"date_active"] doubleValue]];
    NSDateFormatter *fmt=[NSDateFormatter new];fmt.dateStyle=NSDateFormatterMediumStyle;fmt.timeStyle=NSDateFormatterShortStyle;
    cell.detailTextLabel.numberOfLines=4;cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ %@ · %@ %@\n%@ %@ · %@\n%@",SessionText(row[@"app_name"]),SessionText(row[@"app_version"]),SessionText(row[@"platform"]),SessionText(row[@"system_version"]),SessionText(row[@"country"]),SessionText(row[@"region"]),SessionText(row[@"ip"]),path.section?[fmt stringFromDate:date]:@"Current session"];
    cell.accessoryType=path.section?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;cell.selectionStyle=path.section?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path{
    [tableView deselectRowAtIndexPath:path animated:YES];if(!path.section||self.busy||path.row>self.otherRows.count)return;
    if(path.row==(NSInteger)self.otherRows.count){UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Terminate all other sessions?" message:@"All other devices will be logged out. This device stays signed in." preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Terminate All" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){[self requestReset:@0];}]];[self presentViewController:a animated:YES completion:nil];return;}
    NSDictionary *row=self.otherRows[path.row];NSNumber *hash=row[@"hash"];
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Terminate session?" message:[NSString stringWithFormat:@"Log out %@ from this Telegram account?",SessionText(row[@"device_model"])] preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Terminate" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){[self requestReset:hash];}]];
    [self presentViewController:alert animated:YES completion:nil];
}
@end
