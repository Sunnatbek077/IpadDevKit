#import "TGManagement53126.h"
#import "TGAppearance.h"
#import "TGPrivacyCache.h"
#import "TGSecurityPeer.h"
#import "TGPrivacyController.h"
#import "TGActiveSessionsController.h"
#import "TGBlockedController.h"
#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#import "TGSchemaDecoder.h"
#include "TGPrivacyWire.h"
#include "auth_store.h"
#include <unistd.h>

static bool TGSecurityTTLDecode(const uint8_t *data,size_t size,void *ctx){
    id d=[[TGSchemaDecoder new] decodeData:[NSData dataWithBytes:data length:size] type:@"AccountDaysTTL"];
    if(![d isKindOfClass:[NSDictionary class]]||![d[@"_"] isEqual:@"accountDaysTTL"]||![d[@"days"] isKindOfClass:[NSNumber class]]||[d[@"days"] intValue]<=0)return false;
    [(__bridge NSMutableDictionary *)ctx setObject:d[@"days"] forKey:@"days"];return true;
}
static bool TGSecurityPasswordDecode(const uint8_t *data,size_t size,void *ctx){
    id d=[[TGSchemaDecoder new] decodeData:[NSData dataWithBytes:data length:size] type:@"account.Password"];
    if(![d isKindOfClass:[NSDictionary class]]||![d[@"_"] isEqual:@"account.password"])return false;
    [(__bridge NSMutableDictionary *)ctx setObject:@([d[@"has_password"] boolValue]) forKey:@"enabled"];return true;
}
static bool TGSecurityBool(const uint8_t *data,size_t size,void *ctx){(void)ctx;TLReader r;bool yes=false;tl_reader_init(&r,data,size);return tl_read_bool(&r,&yes)&&yes&&!tl_reader_remaining(&r);}
static NSArray *TGPrivacyTitles(void){return @[@"Phone Number",@"Last Seen & Online",@"Profile Photos",@"Forwarded Messages",@"Calls",@"Groups & Channels",@"Find by Phone Number"];}
static NSArray *TGPrivacyChoices(void){return @[@"Everybody",@"My Contacts",@"Nobody"];}
static NSString *TGPrivacySlot(void){const char *p=tg_auth_store_slot();return p?[NSString stringWithUTF8String:p]:nil;}
static BOOL TGPrivacyAccountMatches(NSString *slot){return slot&&[slot isEqual:TGPrivacySlot()]&&!tg_auth_store_disabled();}
static bool TGPrivacyDecode(const uint8_t *data,size_t size,void *ctx){
    TGSchemaDecoder *decoder=[TGSchemaDecoder new];
    id obj=[decoder decodeData:[NSData dataWithBytes:data length:size] type:@"account.PrivacyRules"];
    if(![obj isKindOfClass:[NSDictionary class]]||![obj[@"_"] isEqual:@"account.privacyRules"]||![obj[@"rules"] isKindOfClass:[NSArray class]])return false;
    NSArray *rules=obj[@"rules"];if(rules.count>1000)return false;
    for(id rule in rules)if(![rule isKindOfClass:[NSDictionary class]]||![rule[@"_"] isKindOfClass:[NSString class]])return false;
    [(__bridge NSMutableDictionary *)ctx addEntriesFromDictionary:obj];return true;
}
static NSArray *TGPrivacyBaseNames(void){return @[@"privacyValueAllowAll",@"privacyValueAllowContacts",@"privacyValueDisallowAll"];}
static NSDictionary *TGPrivacyExceptionIDs(void){return @{@"privacyValueAllowUsers":@(0x131cc67fu),@"privacyValueDisallowUsers":@(0x90110467u),@"privacyValueAllowChatParticipants":@(0x840649cfu),@"privacyValueDisallowChatParticipants":@(0xe94f0f86u),@"privacyValueAllowCloseFriends":@(0x2f453e49u),@"privacyValueAllowPremium":@(0x77cdc9f1u),@"privacyValueAllowBots":@(0x5a4fcce5u),@"privacyValueDisallowBots":@(0xc4e57915u)};}
static NSInteger TGPrivacySimpleRule(NSArray *rules){
    if(!rules.count)return -1;
    NSInteger base=-1;
    for(NSUInteger i=0;i<rules.count;i++){
        NSString *name=rules[i][@"_"];NSUInteger n=[TGPrivacyBaseNames() indexOfObject:name];
        if(n!=NSNotFound){if(base>=0){if(base==1&&n==2&&i==rules.count-1)continue;return -1;}base=(NSInteger)n;}
        else if(base>=0||!TGPrivacyExceptionIDs()[name])return -1;
    }return base;
}
static NSArray *TGPrivacyExceptions(NSArray *rules){NSMutableArray *a=[NSMutableArray array];for(NSDictionary *r in rules)if(TGPrivacyExceptionIDs()[r[@"_"]])[a addObject:r];return a;}
static NSString *TGPrivacySummary(NSArray *rules){NSInteger n=TGPrivacySimpleRule(rules);if(n<0)return @"Custom rules / exceptions";return TGPrivacyExceptions(rules).count?[TGPrivacyChoices()[n] stringByAppendingString:@" + exceptions"]:TGPrivacyChoices()[n];}
static size_t TGPrivacyEncodePreserving(uint8_t *buf,size_t cap,unsigned key,int base,NSDictionary *result){
    NSArray *rules=result[@"rules"];if(key>=7||base<0||base>2||TGPrivacySimpleRule(rules)<0)return 0;
    NSArray *exceptions=TGPrivacyExceptions(rules);TLWriter w;tl_writer_init(&w,buf,cap);
    if(!tl_write_u32(&w,0xc9f81ce8u)||!tl_write_u32(&w,TGPrivacyKeys[key])||!tl_write_vector(&w,(uint32_t)exceptions.count+1))return 0;
    for(NSDictionary *r in exceptions){NSString *name=r[@"_"];if(!tl_write_u32(&w,[TGPrivacyExceptionIDs()[name] unsignedIntValue]))return 0;
        BOOL user=[name hasSuffix:@"Users"],chat=[name hasSuffix:@"ChatParticipants"];if(!user&&!chat)continue;
        NSArray *ids=r[user?@"users":@"chats"];if(![ids isKindOfClass:[NSArray class]]||ids.count>1000||!tl_write_vector(&w,(uint32_t)ids.count))return 0;
        for(NSNumber *ident in ids){if(![ident isKindOfClass:[NSNumber class]]||![ident unsignedLongLongValue])return 0;
            if(user){NSDictionary *found=nil;for(NSDictionary *u in result[@"users"])if([u[@"id"] isEqual:ident]&&[u[@"_"] isEqual:@"user"]&&![u[@"min"] boolValue]&&[u[@"access_hash"] isKindOfClass:[NSNumber class]]){found=u;break;}
                if(!found||!tl_write_u32(&w,0xf21158c6u)||!tl_write_u64(&w,[ident unsignedLongLongValue])||!tl_write_u64(&w,[found[@"access_hash"] unsignedLongLongValue]))return 0;
            }else if(!tl_write_u64(&w,[ident unsignedLongLongValue]))return 0;
        }
    }return tl_write_u32(&w,TGPrivacyRules[base])?w.offset:0;
}
static NSDictionary *TGPrivacyEditedResult(NSDictionary *result,NSDictionary *user,NSString *kind,NSNumber *removeID){
 NSMutableArray *rules=[NSMutableArray array];NSNumber *ident=removeID?:user[@"id"];if(!ident)return nil;
 BOOL removed=NO;for(NSDictionary *r in result[@"rules"]){NSString *name=r[@"_"];if([name isEqual:@"privacyValueAllowUsers"]||[name isEqual:@"privacyValueDisallowUsers"]){NSMutableArray *ids=[r[@"users"] mutableCopy];if(!ids)return nil;if([ids containsObject:ident]&&(!removeID||[name isEqual:kind])){[ids removeObject:ident];removed=YES;}if(ids.count)[rules addObject:@{@"_":name,@"users":ids}];}else [rules addObject:r];}
 if(removeID&&!removed)return nil;
 if(!removeID){NSUInteger i=0;BOOL found=NO;for(NSDictionary *r in rules){if([r[@"_"] isEqual:kind]){NSMutableArray *ids=[r[@"users"] mutableCopy];[ids addObject:ident];rules[i]=@{@"_":kind,@"users":ids};found=YES;break;}i++;}if(!found)[rules insertObject:@{@"_":kind,@"users":@[ident]} atIndex:0];}
 NSMutableDictionary *out=[result mutableCopy];out[@"rules"]=rules;if(user){NSMutableArray *users=[result[@"users"] mutableCopy]?:[NSMutableArray array];[users addObject:user];out[@"users"]=users;}return out;
}
static NSString *TGPrivacyDescribe(NSArray *rules){NSMutableArray *a=[NSMutableArray array];for(NSDictionary *r in rules){NSString *name=r[@"_"];NSArray *ids=r[@"users"]?:r[@"chats"];[a addObject:ids?[NSString stringWithFormat:@"%@: %lu",name,(unsigned long)ids.count]:name];}return [a componentsJoinedByString:@"\n"];}
@interface TGPrivacyController ()
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) NSNumber *ttl;
@property(nonatomic,strong) NSNumber *passwordEnabled;
@property(nonatomic) BOOL tg36RefreshPassword;
@property(nonatomic,strong) NSMutableDictionary *values;
@property(nonatomic,strong) NSMutableDictionary *loadedRules;
@property(nonatomic,assign) BOOL didInitialLoad;
@property(nonatomic,copy) NSString *status;
@property(nonatomic,assign) BOOL busy;
@end
@implementation TGPrivacyController
- (void)tgApplyAppearance{TGThemeApplyChrome(self);TGThemeTable(self.tableView);[self.tableView reloadData];}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];[self tgApplyAppearance];}
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)viewDidLoad{[super viewDidLoad];self.title=@"Privacy and Security";self.slot=TGPrivacySlot();self.values=[NSMutableDictionary dictionary];self.loadedRules=[NSMutableDictionary dictionary];NSDictionary *entry=TGPrivacyCacheRead(@"rules");NSDictionary *saved=entry[@"data"];if(saved){[self.loadedRules addEntriesFromDictionary:saved];for(NSNumber *k in saved)self.values[k]=TGPrivacySummary(saved[k]);}NSDictionary *security=TGPrivacyCacheRead(@"security")[@"data"];self.ttl=security[@"days"];self.passwordEnabled=security[@"enabled"];self.status=saved?@"Cached rules. Tap Refresh to update.":@"Loading server rules…";self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refreshRules)];}
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];if(self.tg36RefreshPassword){self.tg36RefreshPassword=NO;NSString *slot=self.slot;__weak TGPrivacyController *weak=self;TG26RPC(@"account.getPassword",@{},slot,NO,^(NSDictionary *r,NSString *e){TGPrivacyController *c=weak;if(!c||e||!TGPrivacyAccountMatches(slot))return;c.passwordEnabled=@([r[@"has_password"] boolValue]);TGPrivacyCacheWrite(@"security",nil);[c.tableView reloadData];});}if(!self.didInitialLoad){self.didInitialLoad=YES;if(!TGPrivacyCacheFresh(TGPrivacyCacheRead(@"rules"))||self.loadedRules.count!=TGPrivacyTitles().count||!TGPrivacyCacheFresh(TGPrivacyCacheRead(@"security")))[self refreshRules];}}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView{return 2;}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{return section?5:TGPrivacyTitles().count;}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section{return section?@"Security":@"Privacy";}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section{return section?@"Recognized exceptions are preserved. Unsupported rules remain read-only.":self.status;}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path{
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"TGPrivacyCell"];
    if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"TGPrivacyCell"];TGThemeCell(cell);
    cell.textLabel.text=path.section?(@[@"Active Sessions",@"Blocked Users",@"Delete Account If Away",@"Two-Step Verification",@"Link a device"][path.row]):TGPrivacyTitles()[path.row];cell.detailTextLabel.text=path.section?(path.row==2?(self.ttl?[NSString stringWithFormat:@"%@ days",self.ttl]:@"Unavailable"):path.row==3?(self.passwordEnabled?([self.passwordEnabled boolValue]?@"On":@"Off"):@"Unavailable"):@""):(self.values[@(path.row)]?:@"Loading…");cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path{
    [tableView deselectRowAtIndexPath:path animated:YES];if(self.busy||!TGPrivacyAccountMatches(self.slot))return;
    if(path.section&&path.row==2){[self tgShowTTL];return;}
    if(path.section&&path.row==3){self.tg36RefreshPassword=YES;TG36OpenSecurity(self,self.slot);return;}
    if(path.section&&path.row==4){TG36AcceptLogin(self,self.slot);return;}
    if(path.section&&path.row==1){[self.navigationController pushViewController:[[TGBlockedController alloc] initWithStyle:UITableViewStyleGrouped] animated:YES];return;}
    if(path.section){[self.navigationController pushViewController:[[TGActiveSessionsController alloc] initWithStyle:UITableViewStyleGrouped] animated:YES];return;}
    NSArray *rules=self.loadedRules[@(path.row)];if(rules){[self showRules:rules key:path.row];return;}
    [self requestKey:path.row rule:-1 expected:nil show:YES];
}
- (void)refreshRules{
    if(self.busy||!TGPrivacyAccountMatches(self.slot))return;
    self.busy=YES;self.navigationItem.rightBarButtonItem.enabled=NO;
    self.status=@"Loading all server rules…";[self.tableView reloadData];
    NSString *slot=[self.slot copy];
    dispatch_async(TGNetworkQueue(), ^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t offset=0;
        NSMutableDictionary *results=[NSMutableDictionary dictionary];NSMutableDictionary *security=[NSMutableDictionary dictionary];
        NSString *failure=nil;uint8_t req[32];
        if(!TGPrivacyAccountMatches(slot)||tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){failure=@"Account unavailable.";goto finished;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset)){failure=@"Connection unavailable.";goto finished;}
        for(NSInteger key=0;key<(NSInteger)TGPrivacyTitles().count;key++){
            if(!TGPrivacyAccountMatches(slot)){failure=@"Account changed.";break;}
            @autoreleasepool{
                NSMutableDictionary *result=[NSMutableDictionary dictionary];
                size_t n=TGPrivacyEncode(req,sizeof(req),(unsigned)key,-1);
                if(n&&tg_rpc_call(&client,req,n,TGPrivacyDecode,(__bridge void *)result)){
                    NSArray *rules=[result[@"rules"] copy];results[@(key)]=rules;
                    dispatch_async(dispatch_get_main_queue(), ^{
                        if(!TGPrivacyAccountMatches(slot))return;
                        self.loadedRules[@(key)]=rules;self.values[@(key)]=TGPrivacySummary(rules);
                        [self.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:key inSection:0]] withRowAnimation:UITableViewRowAnimationNone];
                    });
                }else{failure=@"Some server rules could not be loaded.";if(!client.usable)break;}
            }
        }
        if(client.usable&&TGPrivacyAccountMatches(slot)){TLWriter w;tl_writer_init(&w,req,sizeof(req));tl_write_u32(&w,0x08fc711du);tg_rpc_call(&client,req,w.offset,TGSecurityTTLDecode,(__bridge void *)security);}
        if(client.usable&&TGPrivacyAccountMatches(slot)){TLWriter w;tl_writer_init(&w,req,sizeof(req));tl_write_u32(&w,0x548a30f5u);tg_rpc_call(&client,req,w.offset,TGSecurityPasswordDecode,(__bridge void *)security);}
    finished:
        if(client.usable&&TGPrivacyAccountMatches(slot))tg_rpc_persist(&client);
        TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy=NO;self.navigationItem.rightBarButtonItem.enabled=YES;
            if(!TGPrivacyAccountMatches(slot)){[self.loadedRules removeAllObjects];[self.values removeAllObjects];self.status=@"Account changed.";[self.tableView reloadData];return;}
            for(NSInteger key=0;key<(NSInteger)TGPrivacyTitles().count;key++){
                NSArray *rules=results[@(key)];if(rules){self.loadedRules[@(key)]=rules;self.values[@(key)]=TGPrivacySummary(rules);}else if(!self.loadedRules[@(key)])self.values[@(key)]=@"Unavailable — retry";
            }
            if(!failure)TGPrivacyCacheWrite(@"rules",self.loadedRules);
            if(security[@"days"])self.ttl=security[@"days"];if(security[@"enabled"])self.passwordEnabled=security[@"enabled"];if(security.count==2)TGPrivacyCacheWrite(@"security",security);
            self.status=failure?[NSString stringWithFormat:@"%@ Updated %lu of 7. Cached values may be older. Tap Refresh to retry.",failure,(unsigned long)results.count]:@"All server rules loaded.";
            [self.tableView reloadData];
        });
    }});
}
- (void)showRules:(NSArray *)rules key:(NSInteger)key{
    if(!TGPrivacyAccountMatches(self.slot)||self.navigationController.topViewController!=self||!self.view.window||self.presentedViewController)return;
    NSInteger current=TGPrivacySimpleRule(rules);
    UIAlertController *a=[UIAlertController alertControllerWithTitle:TGPrivacyTitles()[key] message:current<0?[NSString stringWithFormat:@"Unsupported rules (read-only):\n%@",TGPrivacyDescribe(rules)]:[NSString stringWithFormat:@"Current: %@. Existing exceptions are preserved. Changes affect all devices.\n%@",TGPrivacyChoices()[current],TGPrivacyDescribe(TGPrivacyExceptions(rules))] preferredStyle:UIAlertControllerStyleAlert];
    if(current>=0){[a addAction:[UIAlertAction actionWithTitle:@"Edit user exceptions" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self tgExceptionMenu:rules key:key];}]];for(NSInteger i=0;i<3;i++){
        if(i==current||(i==2&&(key==5||key==6)))continue;
        [a addAction:[UIAlertAction actionWithTitle:TGPrivacyChoices()[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){[self requestKey:key rule:i expected:rules show:NO];}]];
    }}
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)tgExceptionMenu:(NSArray *)rules key:(NSInteger)key{
 if(self.busy||!TGPrivacyAccountMatches(self.slot))return;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"User exceptions" message:@"Add a user by exact username or remove an existing user by ID. Group and special rules are preserved." preferredStyle:UIAlertControllerStyleAlert];
 for(NSString *kind in @[@"privacyValueAllowUsers",@"privacyValueDisallowUsers"]){NSString *label=[kind isEqual:@"privacyValueAllowUsers"]?@"Always Allow":@"Never Allow";
 [a addAction:[UIAlertAction actionWithTitle:[@"Add to " stringByAppendingString:label] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self tgExceptionPrompt:rules key:key kind:kind];}]];
 for(NSDictionary *r in rules)if([r[@"_"] isEqual:kind])for(NSNumber *ident in r[@"users"]){[a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Remove %@: %@",label,ident] style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){[self tgConfirmException:rules key:key kind:kind user:nil remove:ident];}]];}
 }
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)tgExceptionPrompt:(NSArray *)rules key:(NSInteger)key kind:(NSString *)kind{
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Add user exception" message:@"Enter exact Telegram username." preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"@username";f.autocapitalizationType=UITextAutocapitalizationTypeNone;f.autocorrectionType=UITextAutocorrectionTypeNo;}];
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Find" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *name=TGSecurityUsername(a.textFields.firstObject.text);if(name)[self tgResolveException:rules key:key kind:kind name:name];else{self.status=@"Invalid username.";[self.tableView reloadData];}}]];[self presentViewController:a animated:YES completion:nil];
}
- (void)tgResolveException:(NSArray *)rules key:(NSInteger)key kind:(NSString *)kind name:(NSString *)name{
 if(self.busy||!TGPrivacyAccountMatches(self.slot))return;self.busy=YES;NSString *slot=self.slot;self.status=@"Resolving username…";[self.tableView reloadData];
 dispatch_async(TGNetworkQueue(), ^{@autoreleasepool{TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t clock=0;NSMutableDictionary *user=[NSMutableDictionary dictionary];BOOL ok=NO;
 if(TGPrivacyAccountMatches(slot)&&tg_auth_store_load(&auth,&clock)==TG_STORE_OK){fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd>=0&&TGSharedStart(fd)&&TGSharedInit(&client,fd,&auth,clock))ok=TGSecurityResolve(&client,name,user);}
 if(client.usable&&TGPrivacyAccountMatches(slot))tg_rpc_persist(&client);TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
 dispatch_async(dispatch_get_main_queue(), ^{self.busy=NO;if(!TGPrivacyAccountMatches(slot))return;if(!ok){self.status=@"User not found or unavailable.";[self.tableView reloadData];return;}if(self.navigationController.topViewController==self&&self.view.window)[self tgConfirmException:rules key:key kind:kind user:user remove:nil];});}});
}
- (void)tgConfirmException:(NSArray *)rules key:(NSInteger)key kind:(NSString *)kind user:(NSDictionary *)user remove:(NSNumber *)ident{
 if(self.busy||!TGPrivacyAccountMatches(self.slot))return;
 NSString *who=ident?[ident stringValue]:[NSString stringWithFormat:@"%@ %@ (ID %@)",user[@"first_name"]?:@"",user[@"last_name"]?:@"",user[@"id"]];
 NSString *label=[kind isEqual:@"privacyValueAllowUsers"]?@"Always Allow":@"Never Allow";
 UIAlertController *a=[UIAlertController alertControllerWithTitle:ident?@"Remove exception?":@"Add exception?" message:[NSString stringWithFormat:@"%@: %@ — %@. Changes affect all devices.",TGPrivacyTitles()[key],label,who] preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Confirm" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){[self tgRequestKey:key rule:TGPrivacySimpleRule(rules) expected:rules show:NO user:user kind:kind remove:ident];}]];[self presentViewController:a animated:YES completion:nil];
}
- (void)requestKey:(NSInteger)key rule:(NSInteger)rule expected:(NSArray *)expected show:(BOOL)show{[self tgRequestKey:key rule:rule expected:expected show:show user:nil kind:nil remove:nil];}
- (void)tgRequestKey:(NSInteger)key rule:(NSInteger)rule expected:(NSArray *)expected show:(BOOL)show user:(NSDictionary *)user kind:(NSString *)kind remove:(NSNumber *)ident{
    if(self.busy||!TGPrivacyAccountMatches(self.slot))return;
    self.busy=YES;self.navigationItem.rightBarButtonItem.enabled=NO;self.status=rule<0?@"Loading server rules…":@"Checking and saving rules…";[self.tableView reloadData];NSString *slot=self.slot;
    dispatch_async(TGNetworkQueue(), ^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t offset=0;NSString *error=nil;NSMutableDictionary *result=[NSMutableDictionary dictionary];uint8_t req[32768];size_t n=0;BOOL writeAttempted=NO;NSArray *wantedExceptions=nil;NSDictionary *edited=nil;
        if(!TGPrivacyAccountMatches(slot)||tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){error=@"Account unavailable.";goto cleanup;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset)){error=@"Connection unavailable.";goto cleanup;}
        n=TGPrivacyEncode(req,sizeof(req),(unsigned)key,-1);
        if(!n||!tg_rpc_call(&client,req,n,TGPrivacyDecode,(__bridge void *)result)){error=@"Cannot read server privacy rules.";goto cleanup;}
        if(rule>=0){
            if(!TGPrivacyAccountMatches(slot)||TGPrivacySimpleRule(result[@"rules"])<0||![result[@"rules"] isEqual:expected]){error=@"Rules changed or contain exceptions. Reload before editing.";goto cleanup;}
            edited=kind?TGPrivacyEditedResult(result,user,kind,ident):result;if(!edited){error=@"Exception changed. Refresh before editing.";goto cleanup;}wantedExceptions=TGPrivacyExceptions(edited[@"rules"]);n=TGPrivacyEncodePreserving(req,sizeof(req),(unsigned)key,(int)rule,edited);if(!n){error=@"Cannot safely preserve all exceptions. No changes sent.";goto cleanup;}
            [result removeAllObjects];writeAttempted=YES;
            if(!tg_rpc_call(&client,req,n,TGPrivacyDecode,(__bridge void *)result)){error=@"Save not confirmed. Reload to check the server state.";goto cleanup;}
            if(TGPrivacySimpleRule(result[@"rules"])!=rule||![TGPrivacyExceptions(result[@"rules"]) isEqual:wantedExceptions]){error=@"Server returned different rules. Reload to verify.";goto cleanup;}
        }
    cleanup:
        if(client.usable&&TGPrivacyAccountMatches(slot))tg_rpc_persist(&client);TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy=NO;self.navigationItem.rightBarButtonItem.enabled=YES;
            if(!TGPrivacyAccountMatches(slot)){[self.loadedRules removeAllObjects];[self.values removeAllObjects];self.status=@"Account changed.";[self.tableView reloadData];return;}
            if(error){if(rule>=0){[self.loadedRules removeObjectForKey:@(key)];self.values[@(key)]=@"Unavailable — retry";TGPrivacyCacheWrite(@"rules",nil);}else if(!self.loadedRules[@(key)])self.values[@(key)]=@"Unavailable — retry";self.status=error;}
            else{self.loadedRules[@(key)]=[result[@"rules"] copy];self.values[@(key)]=TGPrivacySummary(result[@"rules"]);self.status=writeAttempted?@"Server confirmed updated privacy rules.":@"Server rules loaded.";TGPrivacyCacheWrite(@"rules",self.loadedRules);}
            [self.tableView reloadData];if(!error&&show)[self showRules:result[@"rules"] key:key];
        });
    }});
}
- (void)tgShowTTL{
    if(!self.ttl)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Delete account if away" message:@"Telegram permanently deletes the account and its cloud data after the selected period of inactivity. Changes affect all devices." preferredStyle:UIAlertControllerStyleAlert];
    for(NSNumber *days in @[@30,@90,@180,@365,@548,@730]){if([days isEqual:self.ttl])continue;[a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@ days",days] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){UIAlertController *c=[UIAlertController alertControllerWithTitle:@"Confirm inactivity period" message:[NSString stringWithFormat:@"Set account deletion after %@ days of inactivity?",days] preferredStyle:UIAlertControllerStyleAlert];[c addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[c addAction:[UIAlertAction actionWithTitle:@"Confirm" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *y){[self tgSetTTL:days];}]];[self presentViewController:c animated:YES completion:nil];}]];}
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)tgSetTTL:(NSNumber *)days{
    if(self.busy||!TGPrivacyAccountMatches(self.slot))return;self.busy=YES;self.status=@"Checking inactivity period…";[self.tableView reloadData];NSString *slot=self.slot;NSNumber *expected=self.ttl;
    dispatch_async(TGNetworkQueue(), ^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t clock=0;uint8_t req[16];TLWriter w;NSMutableDictionary *r=[NSMutableDictionary dictionary];NSString *error=nil;
        if(!TGPrivacyAccountMatches(slot)||tg_auth_store_load(&auth,&clock)!=TG_STORE_OK){error=@"Account unavailable.";goto done;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,clock)){error=@"Connection unavailable.";goto done;}
        tl_writer_init(&w,req,sizeof(req));tl_write_u32(&w,0x08fc711du);if(!tg_rpc_call(&client,req,w.offset,TGSecurityTTLDecode,(__bridge void *)r)||![r[@"days"] isEqual:expected]||!TGPrivacyAccountMatches(slot)){error=@"Period changed. Refresh before editing.";goto done;}
        tl_writer_init(&w,req,sizeof(req));tl_write_u32(&w,0x2442485eu);tl_write_u32(&w,0xb8d0afdfu);tl_write_u32(&w,[days unsignedIntValue]);if(!tg_rpc_call(&client,req,w.offset,TGSecurityBool,NULL)){error=@"Save not confirmed. Refresh to verify.";goto done;}
        [r removeAllObjects];tl_writer_init(&w,req,sizeof(req));tl_write_u32(&w,0x08fc711du);if(!tg_rpc_call(&client,req,w.offset,TGSecurityTTLDecode,(__bridge void *)r)||![r[@"days"] isEqual:days])error=@"Refresh to verify saved period.";
    done:
        if(client.usable&&TGPrivacyAccountMatches(slot))tg_rpc_persist(&client);TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(), ^{self.busy=NO;if(!TGPrivacyAccountMatches(slot))return;TGPrivacyCacheWrite(@"security",nil);self.ttl=error?nil:r[@"days"];self.status=error?:@"Server confirmed inactivity period.";if(!error&&self.passwordEnabled)TGPrivacyCacheWrite(@"security",@{@"days":self.ttl,@"enabled":self.passwordEnabled});[self.tableView reloadData];});
    }});
}
@end
