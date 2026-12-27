#import "TGAppearance.h"
#import "TGLoginController.h"
#import "TGNetworkQueue.h"
#import "TGSchemaDecoder.h"
#include "TGDCHandshake.h"
#include "TGLoginSRP.h"
#include "TG105LoginLayout.h"
#include "auth_store.h"
#include "rpc.h"
#include "tl.h"
#include "tcp.h"
#include "api_generated.h"
#include "login_private_generated.h"
#include <openssl/crypto.h>
#include <unistd.h>
#include <string.h>
#include <math.h>
#import <CoreImage/CoreImage.h>
#import <QuartzCore/QuartzCore.h>
#include <sys/select.h>
#include "encrypted.h"

// The login transport is private to this controller and TGNetworkQueue.
// Never call tg_rpc_persist until authorization has been confirmed.
@interface TGLoginResult : NSObject
@property(nonatomic,strong) NSDictionary *object;
@property(nonatomic,copy) NSString *error;
@end
@implementation TGLoginResult
@end
static bool DecodeLogin(const uint8_t *bytes,size_t size,void *context){
 TGLoginResult *result=(__bridge TGLoginResult *)context;
 TGSchemaDecoder *decoder=[TGSchemaDecoder new];
 id object=[decoder decodeData:[NSData dataWithBytes:bytes length:size] type:@"Object"];
 if(![object isKindOfClass:[NSDictionary class]]){result.error=decoder.error?:@"Unsupported authorization response";return false;}
 result.object=object;return true;
}
static TGLoginResult *CallLogin(TGRPCClient *client,TLWriter *w){
 TGLoginResult *result=[TGLoginResult new];
 if(w->error||!tg_rpc_call(client,w->data,w->offset,DecodeLogin,(__bridge void *)result)){
  result.object=nil;
  if(client->last_error[0])result.error=[NSString stringWithUTF8String:client->last_error];
  if(!result.error)result.error=@"Connection failed. Try again.";
 }
 return result;
}
static bool TG103LoginBool(const uint8_t *data,size_t size,void *context){
 (void)context;TLReader r;bool ok=false;tl_reader_init(&r,data,size);return tl_read_bool(&r,&ok)&&ok&&!tl_reader_remaining(&r);
}
static BOOL IsKind(NSDictionary *d,NSString *name){return [d[@"_"] isEqual:name];}
static BOOL PhoneOK(NSString *s){
 if(s.length<3||s.length>16||![s hasPrefix:@"+"]||[s characterAtIndex:1]=='0')return NO;
 for(NSUInteger i=1;i<s.length;i++){unichar c=[s characterAtIndex:i];if(c<'0'||c>'9')return NO;}return YES;
}
static BOOL CodeOK(NSString *s){
 if(!s.length||s.length>32)return NO;
 for(NSUInteger i=0;i<s.length;i++){unichar c=[s characterAtIndex:i];if(c<'0'||c>'9')return NO;}return YES;
}
@interface TGLoginCountryPicker : UITableViewController <UISearchBarDelegate>
@property(nonatomic,copy) void (^chosen)(NSString *);
@property(nonatomic,strong) NSArray *countries;
@property(nonatomic,strong) NSArray *filtered;
@end
@implementation TGLoginCountryPicker
- (void)tgApplyAppearance{TGThemeApplyChrome(self);TGThemeTable(self.tableView);TGThemeSearch((UISearchBar *)self.tableView.tableHeaderView);[self.tableView reloadData];}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];[self tgApplyAppearance];}
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)viewDidLoad {
 [super viewDidLoad];self.title=@"Country code";
 NSArray *entries=@[@"UZ:998",@"KZ:7",@"KG:996",@"TJ:992",@"TM:993",@"AF:93",@"RU:7",@"US:1",@"CA:1",@"GB:44",@"DE:49",@"FR:33",@"IT:39",@"ES:34",@"TR:90",@"AZ:994",@"GE:995",@"AM:374",@"UA:380",@"BY:375",@"AE:971",@"SA:966",@"IN:91",@"PK:92",@"CN:86",@"JP:81",@"KR:82",@"AU:61",@"NZ:64",@"BR:55",@"MX:52",@"ID:62",@"MY:60",@"SG:65",@"TH:66",@"VN:84",@"EG:20",@"ZA:27",@"PL:48",@"NL:31",@"SE:46",@"CH:41",@"AT:43",@"IR:98",@"IQ:964",@"IL:972"];
 NSMutableArray *rows=[NSMutableArray array];NSLocale *locale=[NSLocale currentLocale];
 for(NSString *entry in entries){NSArray *parts=[entry componentsSeparatedByString:@":"];NSString *name=[locale displayNameForKey:NSLocaleCountryCode value:parts[0]]?:parts[0];[rows addObject:@{ @"name":name,@"code":[@"+" stringByAppendingString:parts[1]],@"iso":parts[0]}];}
 self.countries=[rows sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];}];self.filtered=self.countries;
 UISearchBar *search=[[UISearchBar alloc] initWithFrame:CGRectMake(0,0,self.view.bounds.size.width,44)];search.placeholder=@"Country or code";search.delegate=self;self.tableView.tableHeaderView=search;
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{return (NSInteger)self.filtered.count+1;}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
 UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"Country"];if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"Country"];TGThemeCell(cell);
 if(indexPath.row==0){cell.textLabel.text=@"Enter another code manually";cell.detailTextLabel.text=@"";}else{NSDictionary *entry=self.filtered[(NSUInteger)indexPath.row-1];cell.textLabel.text=entry[@"name"];cell.detailTextLabel.text=entry[@"code"];}return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
 [tableView deselectRowAtIndexPath:indexPath animated:YES];NSString *code=indexPath.row==0?@"+":self.filtered[(NSUInteger)indexPath.row-1][@"code"];if(self.chosen)self.chosen(code);[self.navigationController popViewControllerAnimated:YES];
}
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
 if(!searchText.length){self.filtered=self.countries;}else{NSMutableArray *matches=[NSMutableArray array];for(NSDictionary *entry in self.countries){for(NSString *key in @[@"name",@"code",@"iso"]){NSString *v=entry[key];if([v rangeOfString:searchText options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound){[matches addObject:entry];break;}}}self.filtered=matches;}[self.tableView reloadData];
}
@end

@interface TGLoginController () <UITextFieldDelegate> {
 TGAuthKey _auth;
 int64_t _offset;
 TGRPCClient _client;
 int _fd;
 BOOL _hasKey;
 BOOL _serverAuthorized;
 uint32_t _dc;
 unsigned _migrations;
}
@property(nonatomic,copy) NSString *loginSlot;
@property(nonatomic,strong) UIScrollView *formScroll;
@property(nonatomic,strong) UIView *phonePanel;
@property(nonatomic,strong) UIView *qrPanel;
@property(nonatomic,strong) UILabel *qrHeading;
@property(nonatomic,strong) UILabel *qrStatus;
@property(nonatomic,strong) UIButton *qrStart;
@property(nonatomic,assign) BOOL qrActive;
@property(nonatomic,assign) BOOL qrFreshTransport;
@property(nonatomic,assign) NSTimeInterval qrRetryAt;
@property(nonatomic,strong) UITextField *field;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,strong) UILabel *heading;
@property(nonatomic,strong) UIButton *next;
@property(nonatomic,strong) UIButton *restart;
@property(nonatomic,strong) UIButton *country;
@property(nonatomic,strong) UIButton *resend;
@property(nonatomic,strong) UIButton *qrButton;
@property(nonatomic,strong) UIImageView *qrImage;
@property(nonatomic,assign) NSTimeInterval qrExpiry;
@property(nonatomic,assign) BOOL qrCheckInFlight;
@property(nonatomic,assign) BOOL emailCode;
@property(nonatomic,copy) NSString *signupFirst;
@property(nonatomic,assign) BOOL signupConsent;
@property(nonatomic,strong) NSDate *resetEmailAfter;
@property(nonatomic,assign) BOOL resetEmailAvailable;

@property(nonatomic,strong) NSDate *resendAfter;
@property(nonatomic,assign) BOOL canResend;
@property(nonatomic,assign) BOOL codeSupported;
@property(nonatomic,assign) BOOL tg103RecoveryAllowed;
@property(nonatomic,strong) NSTimer *resendTimer;
@property(nonatomic,copy) NSString *phone;
@property(nonatomic,copy) NSString *codeHash;
@property(nonatomic,assign) NSInteger phase;
@property(nonatomic,assign) BOOL busy;
@property(nonatomic,strong) NSDate *retryAfter;
@end
@implementation TGLoginController
- (instancetype)init {self=[super init];if(self){_fd=-1;_client.fd=-1;_dc=2;self.loginSlot=[NSString stringWithUTF8String:tg_auth_store_slot()];}return self;}
- (void)closeTransport {tg_rpc_clear(&_client);if(_fd>=0)close(_fd);_fd=-1;}
- (void)dealloc {[[NSNotificationCenter defaultCenter] removeObserver:self];[self closeTransport];tg_auth_clear(&_auth);}
- (void)viewDidLoad {
 [super viewDidLoad];self.view.backgroundColor=[UIColor whiteColor];self.navigationItem.title=@"Telegram Legacy";
 self.edgesForExtendedLayout=UIRectEdgeNone;self.automaticallyAdjustsScrollViewInsets=NO;
 self.formScroll=[[UIScrollView alloc] initWithFrame:self.view.bounds];self.formScroll.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.formScroll.alwaysBounceVertical=YES;self.formScroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeInteractive;[self.view addSubview:self.formScroll];
 self.phonePanel=[UIView new];self.qrPanel=[UIView new];
 for(UIView *panel in @[self.phonePanel,self.qrPanel]){panel.layer.cornerRadius=14;panel.layer.borderWidth=1;[self.formScroll addSubview:panel];}
 self.qrHeading=[UILabel new];self.qrHeading.font=[UIFont boldSystemFontOfSize:24];self.qrHeading.textAlignment=NSTextAlignmentCenter;self.qrHeading.text=@"Sign in with QR";
 self.qrStatus=[UILabel new];self.qrStatus.font=[UIFont systemFontOfSize:15];self.qrStatus.textAlignment=NSTextAlignmentCenter;self.qrStatus.numberOfLines=0;
 self.qrStart=[UIButton buttonWithType:UIButtonTypeCustom];self.qrStart.titleLabel.font=[UIFont boldSystemFontOfSize:17];[self.qrStart setTitle:@"Show QR code" forState:UIControlStateNormal];[self.qrStart addTarget:self action:@selector(tg103StartQR) forControlEvents:UIControlEventTouchUpInside];
 [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg105Keyboard:) name:UIKeyboardWillChangeFrameNotification object:nil];
 self.heading=[UILabel new];self.heading.font=[UIFont boldSystemFontOfSize:24];self.heading.adjustsFontSizeToFitWidth=YES;self.heading.minimumScaleFactor=.65;self.heading.textAlignment=NSTextAlignmentCenter;
 self.status=[UILabel new];self.status.font=[UIFont systemFontOfSize:15];self.status.textColor=[UIColor darkGrayColor];self.status.numberOfLines=0;self.status.textAlignment=NSTextAlignmentCenter;
 self.field=[UITextField new];self.field.borderStyle=UITextBorderStyleRoundedRect;self.field.font=[UIFont systemFontOfSize:20];self.field.autocorrectionType=UITextAutocorrectionTypeNo;self.field.autocapitalizationType=UITextAutocapitalizationTypeNone;self.field.clearButtonMode=UITextFieldViewModeWhileEditing;self.field.delegate=self;self.field.returnKeyType=UIReturnKeyGo;
 self.next=[UIButton buttonWithType:UIButtonTypeCustom];self.next.titleLabel.font=[UIFont boldSystemFontOfSize:19];self.next.titleLabel.adjustsFontSizeToFitWidth=YES;self.next.titleLabel.minimumScaleFactor=.7;[self.next addTarget:self action:@selector(submit) forControlEvents:UIControlEventTouchUpInside];
 self.restart=[UIButton buttonWithType:UIButtonTypeSystem];[self.restart setTitle:@"Start over" forState:UIControlStateNormal];[self.restart addTarget:self action:@selector(resetLogin) forControlEvents:UIControlEventTouchUpInside];
 self.country=[UIButton buttonWithType:UIButtonTypeSystem];[self.country setTitle:@"Choose country code" forState:UIControlStateNormal];[self.country addTarget:self action:@selector(pickCountry) forControlEvents:UIControlEventTouchUpInside];
 self.qrButton=[UIButton buttonWithType:UIButtonTypeSystem];[self.qrButton setTitle:@"Sign in with QR code" forState:UIControlStateNormal];[self.qrButton addTarget:self action:@selector(tg103AlternateLogin) forControlEvents:UIControlEventTouchUpInside];
 self.qrImage=[UIImageView new];self.qrImage.contentMode=UIViewContentModeScaleAspectFit;self.qrImage.layer.magnificationFilter=kCAFilterNearest;self.qrImage.accessibilityLabel=@"Login QR code";
 self.resend=[UIButton buttonWithType:UIButtonTypeSystem];[self.resend setTitle:@"Resend code" forState:UIControlStateNormal];[self.resend addTarget:self action:@selector(resendCode) forControlEvents:UIControlEventTouchUpInside];
 for(UIView *v in @[self.heading,self.status,self.field,self.next,self.restart,self.country,self.resend,self.qrButton,self.qrImage,self.qrHeading,self.qrStatus,self.qrStart])[self.formScroll addSubview:v];
 [self showPhase:0 message:@"Enter your number with its international country code (e.g. +998)."];
}
- (void)tg105Keyboard:(NSNotification *)note {
 if(!self.view.window)return;
 CGRect keyboard=[self.view convertRect:[note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
 CGRect intersection=CGRectIntersection(self.view.bounds,keyboard);
 CGFloat bottom=CGRectIsNull(intersection)?0:intersection.size.height;
 UIEdgeInsets insets=UIEdgeInsetsMake(0,0,bottom,0);self.formScroll.contentInset=insets;self.formScroll.scrollIndicatorInsets=insets;
 if(self.field.isFirstResponder)[self.formScroll scrollRectToVisible:CGRectInset(self.field.frame,-8,-60) animated:YES];
}
- (void)viewDidLayoutSubviews {
 [super viewDidLayoutSubviews];
 CGFloat width=self.formScroll.bounds.size.width,height=self.formScroll.bounds.size.height;
 BOOL both=self.phase==0;TG105LoginGeometry g=TG105LoginMeasure(width,height,both);
 CGFloat w=g.width,cardH=398,x=g.x,y=g.y,qx=g.qx,qy=g.qy;
 CGFloat inset=20,inner=MAX(1,w-inset*2);
 self.phonePanel.frame=CGRectMake(x,y,w,cardH);self.qrPanel.frame=CGRectMake(qx,qy,w,cardH);
 self.heading.frame=CGRectMake(x+inset,y+22,inner,42);
 self.country.frame=CGRectMake(x+inset,y+78,inner,44);
 self.field.frame=CGRectMake(x+inset,y+(both?134:94),inner,48);
 self.next.frame=CGRectMake(x+inset,y+(both?198:158),inner,50);
 self.status.frame=CGRectMake(x+inset,y+(both?260:220),inner,both?100:78);
 BOOL two=self.phase==1&&self.resetEmailAvailable&&!self.resend.hidden;
 self.resend.frame=CGRectMake(x+inset,y+300,two?(inner-8)/2:inner,44);
 self.qrButton.frame=CGRectMake(two?x+inset+(inner+8)/2:x+inset,y+300,two?(inner-8)/2:inner,44);
 self.restart.frame=CGRectMake(x+inset,y+348,inner,44);
 self.qrHeading.frame=CGRectMake(qx+inset,qy+22,inner,42);
 CGFloat side=MIN(220.0,inner);
 self.qrImage.frame=CGRectMake(qx+(w-side)/2,qy+76,side,side);
 self.qrStatus.frame=self.qrActive?CGRectMake(qx+inset,qy+304,inner,80):CGRectMake(qx+inset,qy+92,inner,108);
 self.qrStart.frame=CGRectMake(qx+inset,qy+218,inner,50);
 self.formScroll.contentSize=CGSizeMake(width,g.contentHeight);
}
- (void)tg105StyleButtons {
 UIColor *accent=TGThemeColor(@"accent");
 for(UIButton *b in @[self.next,self.qrStart]){
  b.layer.cornerRadius=10;b.clipsToBounds=YES;
  b.backgroundColor=b.enabled?accent:TGThemeColor(@"pressed");
  [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];[b setTitleColor:TGThemeColor(@"secondary") forState:UIControlStateDisabled];[b setTitleColor:[UIColor colorWithWhite:1 alpha:.65] forState:UIControlStateHighlighted];
 }
 for(UIButton *b in @[self.country,self.restart,self.resend,self.qrButton]){b.layer.cornerRadius=8;b.layer.borderWidth=1;b.layer.borderColor=TGThemeColor(@"pressed").CGColor;b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.65;}
}
- (void)tgApplyAppearance{
 TGThemeApplyChrome(self);self.view.backgroundColor=TGThemeColor(@"group");
 for(UIView *p in @[self.phonePanel,self.qrPanel]){p.backgroundColor=TGThemeColor(@"surface");p.layer.borderColor=TGThemeColor(@"pressed").CGColor;}
 self.heading.textColor=TGThemeColor(@"text");self.qrHeading.textColor=TGThemeColor(@"text");self.status.textColor=TGThemeColor(@"secondary");self.qrStatus.textColor=TGThemeColor(@"secondary");TGThemeField(self.field);[self tg105StyleButtons];
}
- (void)showPhase:(NSInteger)phase message:(NSString *)message {
 self.phase=phase;self.qrActive=NO;self.qrExpiry=0;self.qrRetryAt=0;
 self.qrPanel.hidden=phase!=0;self.qrHeading.hidden=phase!=0;self.qrStatus.hidden=phase!=0;self.qrStart.hidden=phase!=0;self.qrImage.hidden=YES;self.qrImage.image=nil;self.qrFreshTransport=NO;self.qrStatus.text=@"Open Telegram on another device, go to Settings → Devices, and scan a login code.";
 self.qrButton.hidden=!(phase==1&&self.resetEmailAvailable);[self.view setNeedsLayout];self.country.hidden=(phase!=0);self.resend.hidden=(phase!=1||!self.canResend);if(phase!=1){self.canResend=NO;self.resendAfter=nil;}self.status.text=message;self.field.text=@"";self.field.secureTextEntry=(phase==2||phase==4);self.field.hidden=(phase==3||phase==5);self.next.hidden=(phase==5);self.restart.hidden=(phase==0||phase==3);
 self.heading.text=phase==0?@"Your phone number":phase==1?@"Verification code":phase==2?@"Two-step verification":phase==4?@"Recovery code":phase==5?@"Scan QR code":phase==6?@"Login email":phase==7?@"Confirm email":phase==8?@"First name":phase==9?@"Last name":@"Save session";
 self.field.placeholder=phase==0?@"+998":(phase==1||phase==4||phase==7)?@"Code":phase==6?@"Email address":phase==8?@"First name":phase==9?@"Last name (optional)":@"Password";self.field.keyboardType=phase==0?UIKeyboardTypePhonePad:(phase==1||phase==4||phase==7)?UIKeyboardTypeNumberPad:phase==6?UIKeyboardTypeEmailAddress:UIKeyboardTypeDefault;self.field.autocapitalizationType=(phase==8||phase==9)?UITextAutocapitalizationTypeWords:UITextAutocapitalizationTypeNone;
 TGThemeField(self.field);[self updateResend];[self.next setTitle:phase==0?@"Send code":phase==1?@"Log in":phase==2?@"Verify password":phase==4?@"Recover account":phase==6?@"Send email code":phase==7?@"Verify email":phase==8?@"Next":phase==9?@"Create account":@"Save securely" forState:UIControlStateNormal];
}
- (void)viewWillAppear:(BOOL)animated {
 [super viewWillAppear:animated];[self tgApplyAppearance];[self.resendTimer invalidate];self.resendTimer=[NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(resendTick:) userInfo:nil repeats:YES];[self updateResend];
}
- (void)viewWillDisappear:(BOOL)animated {
 [super viewWillDisappear:animated];[self.resendTimer invalidate];self.resendTimer=nil;
}
- (void)resendTick:(NSTimer *)timer{[self updateResend];if(self.phase==0&&self.qrActive&&!self.busy&&!self.field.isFirstResponder&&self.view.window&&self.navigationController.topViewController==self&&[UIApplication sharedApplication].applicationState==UIApplicationStateActive)[self tg103CheckQR];}
- (void)updateResend {
 if(self.phase==1&&self.resetEmailAvailable){NSTimeInterval waiting=[self.resetEmailAfter timeIntervalSinceNow];self.qrButton.enabled=!self.busy&&waiting<=0;[self.qrButton setTitle:waiting>0?[NSString stringWithFormat:@"Reset email in %.0f s",ceil(waiting)]:@"Reset login email" forState:UIControlStateNormal];}else [self.qrButton setTitle:@"Sign in with QR code" forState:UIControlStateNormal];
 if(self.phase==2){self.resend.hidden=!self.tg103RecoveryAllowed;self.resend.enabled=!self.busy&&self.tg103RecoveryAllowed;[self.resend setTitle:@"Recover via email" forState:UIControlStateNormal];return;}
 NSTimeInterval remaining=MAX([self.resendAfter timeIntervalSinceNow],[self.retryAfter timeIntervalSinceNow]);
 self.resend.hidden=(self.phase!=1||!self.canResend);self.resend.enabled=(!self.busy&&remaining<=0&&self.canResend);
 [self.resend setTitle:remaining>0?[NSString stringWithFormat:@"Resend in %.0f s",ceil(remaining)]:@"Resend code" forState:UIControlStateNormal];
}
- (void)pickCountry {
 if(self.busy||self.phase!=0)return;[self.field resignFirstResponder];TGLoginCountryPicker *picker=[[TGLoginCountryPicker alloc] initWithStyle:UITableViewStylePlain];__weak TGLoginController *weakSelf=self;picker.chosen=^(NSString *code){weakSelf.field.text=code;};[self.navigationController pushViewController:picker animated:YES];
}
- (BOOL)textFieldShouldReturn:(UITextField *)textField{(void)textField;[self submit];return YES;}
- (void)setWorking:(BOOL)working{self.busy=working;self.next.enabled=(!working&&(self.phase!=1||self.codeSupported));self.restart.enabled=!working;self.field.enabled=!working||(self.phase==0&&self.qrCheckInFlight);self.country.enabled=!working;self.qrButton.enabled=!working;self.qrStart.enabled=!working;[self updateResend];[self tg105StyleButtons];}
- (void)resetLogin {
 if(self.busy)return;NSString *phone=[self.phone copy],*hash=[self.codeHash copy];BOOL cancel=(self.phase==1||self.phase==6||self.phase==7||self.phase==8||self.phase==9)&&phone.length&&hash.length;[self setWorking:YES];
 TGNetworkUrgent(^{@autoreleasepool{
  BOOL confirmed=NO;
  if(cancel&&[self ensureTransport]){
   uint8_t bytes[2048]={0};TLWriter w;tl_writer_init(&w,bytes,sizeof(bytes));
   tl_write_u32(&w,0x1f040578u);tl_write_string(&w,phone.UTF8String);tl_write_string(&w,hash.UTF8String);
   if(!w.error)confirmed=tg_rpc_call(&self->_client,bytes,w.offset,TG103LoginBool,NULL);
   OPENSSL_cleanse(bytes,sizeof(bytes));
  }
  [self closeTransport];tg_auth_clear(&self->_auth);self->_hasKey=NO;self->_serverAuthorized=NO;self.accountLabel=nil;self->_dc=2;self->_migrations=0;
  dispatch_async(dispatch_get_main_queue(), ^{self.phone=nil;self.codeHash=nil;self.emailCode=NO;self.signupConsent=NO;self.signupFirst=nil;self.resetEmailAvailable=NO;self.qrExpiry=0;[self showPhase:0 message:cancel&&!confirmed?@"Previous code cancellation was not confirmed. Enter your number.":@"Enter your international phone number."];[self setWorking:NO];});
 }});
}
- (BOOL)ensureTransport {
 if(_fd>=0&&_client.usable)return YES;[self closeTransport];
 _fd=tg_tcp_connect(tg_auth_dc_host(_dc),443,12);if(_fd<0)return NO;
 if(!tg_abridged_start(_fd)){[self closeTransport];return NO;}
 if(!_hasKey){if(!tg_dc_handshake(_fd,(int32_t)_dc,&_auth,&_offset)){[self closeTransport];return NO;}_hasKey=YES;}
 if(!tg_rpc_init(&_client,_fd,&_auth,_offset)){[self closeTransport];return NO;}return YES;
}
- (BOOL)migrate:(TGLoginResult *)result {
 uint32_t next=tg_auth_migration_dc(result.error.UTF8String);
 if(!next||next==_dc||_migrations>=3)return NO;
 ++_migrations;[self closeTransport];tg_auth_clear(&_auth);_hasKey=NO;_dc=next;return YES;
}
- (BOOL)restartOnMigration:(TGLoginResult *)result {
 if(![self migrate:result])return NO;
 dispatch_async(dispatch_get_main_queue(), ^{NSString *phone=self.phone;self.codeHash=nil;[self showPhase:0 message:@"Data center changed. Request a new code."];self.field.text=phone;[self setWorking:NO];});return YES;
}
- (void)tg103AlternateLogin {
 if(self.phase==0){[self tg103StartQR];return;}
 if(self.phase!=1||!self.resetEmailAvailable||self.busy||[self.resetEmailAfter timeIntervalSinceNow]>0||[self.retryAfter timeIntervalSinceNow]>0)return;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Reset login email?" message:@"Request a reset only if you cannot access your configured login email. Telegram may require a waiting period." preferredStyle:UIAlertControllerStyleAlert];
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];__weak TGLoginController *w=self;
 [a addAction:[UIAlertAction actionWithTitle:@"Request reset" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){(void)action;TGLoginController *c=w;
  if(!c||c.phase!=1||c.busy||!c.resetEmailAvailable||[c.resetEmailAfter timeIntervalSinceNow]>0)return;
  NSString *phone=[c.phone copy],*hash=[c.codeHash copy];if(!PhoneOK(phone)||!hash.length)return;
  [c.field resignFirstResponder];[c setWorking:YES];
  TGNetworkUrgent(^{@autoreleasepool{
   if(![c ensureTransport]){[c finishError:@"Connection unavailable."];return;}
   uint8_t request[2048]={0};TLWriter writer;tl_writer_init(&writer,request,sizeof(request));tl_write_u32(&writer,0x7e960193u);tl_write_string(&writer,phone.UTF8String);tl_write_string(&writer,hash.UTF8String);
   TGLoginResult *r=CallLogin(&c->_client,&writer);OPENSSL_cleanse(request,sizeof(request));if(![c restartOnMigration:r])[c acceptSentCode:r phone:phone];
  }});
 }]];[self presentViewController:a animated:TGThemeMotion() completion:nil];
}
- (void)tg103StartQR {
 if(self.busy||self.phase!=0||[self.retryAfter timeIntervalSinceNow]>0)return;
 [self.field resignFirstResponder];self.qrExpiry=0;self.qrRetryAt=0;self.qrCheckInFlight=NO;self.qrFreshTransport=YES;self.qrActive=YES;self.qrStart.hidden=YES;self.qrImage.hidden=NO;self.qrStatus.text=@"Connecting securely…";[self.view setNeedsLayout];[self tg103CheckQR];
}
// Token remains in process memory only; no log, pasteboard, file or external service.
- (void)tg103CheckQR {
 if(self.phase!=0||!self.qrActive||self.busy||self.qrCheckInFlight||[self.retryAfter timeIntervalSinceNow]>0||[NSDate date].timeIntervalSince1970<self.qrRetryAt)return;
 BOOL refresh=([NSDate date].timeIntervalSince1970>=self.qrExpiry);
 if(refresh){self.qrImage.image=nil;self.qrStatus.text=@"Refreshing login code…";}
 self.qrCheckInFlight=YES;[self setWorking:YES];
 BOOL fresh=self.qrFreshTransport;self.qrFreshTransport=NO;
 NSArray *excluded=[self.excludedUserIDs copy]?:@[];
 TGNetworkUrgent(^{@autoreleasepool{
  if(fresh){[self closeTransport];tg_auth_clear(&self->_auth);self->_hasKey=NO;self->_serverAuthorized=NO;self->_dc=2;self->_migrations=0;}
  if(![self ensureTransport]){[self tg103QRError:@"Could not connect. Retrying…"];return;}
  BOOL query=refresh||!self->_client.initialized;
  if(!query&&self->_fd<FD_SETSIZE){
   fd_set fds;FD_ZERO(&fds);FD_SET(self->_fd,&fds);struct timeval timeout={0,0};
   int n=select(self->_fd+1,&fds,NULL,NULL,&timeout);
   if(n>0){int ready=tg_abridged_ready(self->_fd,TG_MAX_RPC_PACKET);
    if(ready<0||(ready>0&&!tg_rpc_receive_idle(&self->_client))){[self closeTransport];query=YES;}
   }else if(n<0){[self closeTransport];query=YES;}
   if(self->_client.update_pending){self->_client.update_pending=false;query=YES;}
  }
  if(!query){dispatch_async(dispatch_get_main_queue(),^{self.qrCheckInFlight=NO;[self setWorking:NO];});return;}
  if(![self ensureTransport]){[self tg103QRError:@"Connection unavailable."];return;}
  uint8_t request[4096]={0};TLWriter w;tl_writer_init(&w,request,sizeof(request));
  tl_write_u32(&w,0xb7e085feu);tl_write_u32(&w,TG_API_ID);tl_write_string(&w,TG_LOGIN_API_HASH);
  tl_write_u32(&w,0x1cb5c415u);tl_write_u32(&w,(uint32_t)MIN(excluded.count,8u));
  for(NSUInteger i=0;i<MIN(excluded.count,8u);i++)tl_write_u64(&w,[excluded[i] unsignedLongLongValue]);
  TGLoginResult *r=CallLogin(&self->_client,&w);OPENSSL_cleanse(request,sizeof(request));
  for(unsigned hop=0;hop<3&&IsKind(r.object,@"auth.loginTokenMigrateTo");hop++){
   uint32_t dc=[r.object[@"dc_id"] unsignedIntValue];NSData *token=r.object[@"token"];
   if(dc<1||dc>5||dc==self->_dc||![token isKindOfClass:[NSData class]]||!token.length||token.length>2048){[self tg103QRError:@"Invalid login redirection."];return;}
   [self closeTransport];tg_auth_clear(&self->_auth);self->_hasKey=NO;self->_dc=dc;
   if(![self ensureTransport]){[self tg103QRError:@"Could not connect to the login data center."];return;}
   tl_writer_init(&w,request,sizeof(request));tl_write_u32(&w,0x95ac5ce4u);tl_write_bytes(&w,token.bytes,token.length);
   r=CallLogin(&self->_client,&w);OPENSSL_cleanse(request,sizeof(request));
  }
  if(IsKind(r.object,@"auth.loginTokenSuccess")&&[r.object[@"authorization"] isKindOfClass:[NSDictionary class]]){
   r.object=r.object[@"authorization"];[self acceptResult:r];return;
  }
  if([r.error isEqual:@"SESSION_PASSWORD_NEEDED"]){[self tg103AskPassword];return;}
  NSData *token=r.object[@"token"];NSTimeInterval expiry=[r.object[@"expires"] doubleValue]-(double)(self->_client.session?self->_client.session->time_offset:self->_offset);
  if(!IsKind(r.object,@"auth.loginToken")||![token isKindOfClass:[NSData class]]||!token.length||token.length>512||expiry<=[NSDate date].timeIntervalSince1970||expiry>[NSDate date].timeIntervalSince1970+300){[self tg103QRError:r.error?:@"Invalid or expired QR token."];return;}
  NSString *encoded=[token base64EncodedStringWithOptions:0];encoded=[[[encoded stringByReplacingOccurrencesOfString:@"+" withString:@"-"] stringByReplacingOccurrencesOfString:@"/" withString:@"_"] stringByReplacingOccurrencesOfString:@"=" withString:@""];
  NSData *uri=[[@"tg://login?token=" stringByAppendingString:encoded] dataUsingEncoding:NSUTF8StringEncoding];
  CIFilter *filter=[CIFilter filterWithName:@"CIQRCodeGenerator"];[filter setValue:uri forKey:@"inputMessage"];[filter setValue:@"M" forKey:@"inputCorrectionLevel"];
  CIImage *qr=filter.outputImage;CIContext *context=[CIContext contextWithOptions:@{kCIContextUseSoftwareRenderer:@YES}];CGImageRef cg=qr?[context createCGImage:qr fromRect:qr.extent]:NULL;
  if(!cg){[self tg103QRError:@"QR rendering is unavailable."];return;}
  // Four-module quiet zone and integer scaling.
  size_t n=CGImageGetWidth(cg);UIImage *image=nil;
  if(n>0&&n<200){size_t side=(n+8)*4;UIGraphicsBeginImageContextWithOptions(CGSizeMake(side,side),YES,1);[[UIColor whiteColor] setFill];UIRectFill(CGRectMake(0,0,side,side));CGContextSetInterpolationQuality(UIGraphicsGetCurrentContext(),kCGInterpolationNone);[[UIImage imageWithCGImage:cg] drawInRect:CGRectMake(16,16,n*4,n*4)];image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();}
  CGImageRelease(cg);
  if(!image){[self tg103QRError:@"QR rendering failed."];return;}
  dispatch_async(dispatch_get_main_queue(),^{self.qrCheckInFlight=NO;if(self.phase!=0||!self.qrActive){[self setWorking:NO];return;}self.qrExpiry=expiry;self.qrImage.image=image;self.qrStatus.text=@"On your other device, open Devices and scan this code.";[self setWorking:NO];});
 }});
}
- (void)tg103QRError:(NSString *)error {
 dispatch_async(dispatch_get_main_queue(),^{self.qrCheckInFlight=NO;if([error hasPrefix:@"FLOOD_WAIT_"]){NSInteger seconds=[[error substringFromIndex:11] integerValue];if(seconds>0)self.retryAfter=[NSDate dateWithTimeIntervalSinceNow:seconds];}self.qrExpiry=0;self.qrRetryAt=[NSDate date].timeIntervalSince1970+5;self.qrImage.image=nil;self.qrStatus.text=error;[self setWorking:NO];});
}
- (void)tg103AskPassword {
 uint8_t request[16]={0};TLWriter w;tl_writer_init(&w,request,sizeof(request));tl_write_u32(&w,0x548a30f5u);
 TGLoginResult *params=CallLogin(&_client,&w);
 if(!IsKind(params.object,@"account.password")){[self finishError:params.error?:@"Password parameters unavailable."];return;}
 NSString *hint=params.object[@"hint"];
 NSString *message=[hint isKindOfClass:[NSString class]]&&hint.length?[NSString stringWithFormat:@"Enter your two-step verification password. Hint: %@",hint]:@"Enter your Telegram two-step verification password.";
 dispatch_async(dispatch_get_main_queue(),^{self.qrCheckInFlight=NO;self.tg103RecoveryAllowed=[params.object[@"has_recovery"] boolValue]&&![params.object[@"has_secure_values"] boolValue];[self showPhase:2 message:message];[self setWorking:NO];});
}
- (void)finishError:(NSString *)error {
 dispatch_async(dispatch_get_main_queue(), ^{
  NSString *e=error?:@"Authentication failed";
  if([e hasPrefix:@"FLOOD_WAIT_"]){NSInteger seconds=[[e substringFromIndex:11] integerValue];if(seconds>0)self.retryAfter=[NSDate dateWithTimeIntervalSinceNow:seconds];}

  self.qrCheckInFlight=NO;if(self.phase==0&&self.qrActive){self.qrStatus.text=e;self.qrRetryAt=[NSDate date].timeIntervalSince1970+5;self.qrExpiry=0;self.qrImage.image=nil;}else self.status.text=e;[self setWorking:NO];
 });
}
- (void)commitAuthorization {
 // A previously existing or unreadable Keychain record is never overwritten.
 if(!_serverAuthorized){[self finishError:@"Authorization not confirmed"];return;}
 if(_client.session&&_client.usable){_auth=_client.session->auth;_offset=_client.session->time_offset;}
 if(!tg_auth_store_save_login(self.loginSlot.UTF8String,&_auth,_offset,_dc)){dispatch_async(dispatch_get_main_queue(), ^{[self showPhase:3 message:@"Signed in, but Keychain save failed or a session already exists. Retry without requesting another code."];[self setWorking:NO];});return;}
 [self closeTransport];tg_auth_clear(&_auth);_hasKey=NO;
 dispatch_async(dispatch_get_main_queue(), ^{[self setWorking:NO];if(self.authorized)self.authorized();});
}
- (void)acceptResult:(TGLoginResult *)r {
 if(IsKind(r.object,@"auth.authorization")&&[r.object[@"user"] isKindOfClass:[NSDictionary class]]){
  NSDictionary *user=r.object[@"user"];NSString *first=[user[@"first_name"] isKindOfClass:[NSString class]]?user[@"first_name"]:@"";
  NSString *last=[user[@"last_name"] isKindOfClass:[NSString class]]?user[@"last_name"]:@"";
  NSString *name=[[NSString stringWithFormat:@"%@ %@",first,last] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
  NSString *username=[user[@"username"] isKindOfClass:[NSString class]]?user[@"username"]:nil;
  if(username.length)name=[NSString stringWithFormat:@"%@ (@%@)",name,username];
  NSDictionary *photo=[user[@"photo"] isKindOfClass:[NSDictionary class]]?user[@"photo"]:@{};
  NSNumber *photoID=[photo[@"photo_id"] isKindOfClass:[NSNumber class]]?photo[@"photo_id"]:@0;
  NSNumber *photoDC=[photo[@"dc_id"] isKindOfClass:[NSNumber class]]?photo[@"dc_id"]:@0;
  if([user[@"id"] isKindOfClass:[NSNumber class]]&&[user[@"id"] longLongValue]>0)self.authorizedProfile=@{@"id":user[@"id"],@"firstName":first,@"lastName":last,@"username":username?:@"",@"premium":@([user[@"premium"] boolValue]),@"verified":@([user[@"verified"] boolValue]),@"hasPhoto":@(photoID.longLongValue!=0&&photoDC.intValue>0),@"photoID":photoID,@"photoDC":photoDC};
  self.accountLabel=name.length?name:nil;self.authorizedUserID=[user[@"id"] isKindOfClass:[NSNumber class]]?user[@"id"]:nil;_serverAuthorized=YES;[self commitAuthorization];return;
 }
 if(IsKind(r.object,@"auth.authorizationSignUpRequired")){
  NSDictionary *terms=r.object[@"terms_of_service"];if(terms&&(![terms isKindOfClass:[NSDictionary class]]||!IsKind(terms,@"help.termsOfService")||![terms[@"text"] isKindOfClass:[NSString class]]||[terms[@"text"] length]>100000)){[self finishError:@"Registration terms could not be displayed safely."];return;}
  dispatch_async(dispatch_get_main_queue(), ^{
   if(!PhoneOK(self.phone)||!self.codeHash.length){[self finishError:@"Request a phone verification code first."];return;}
   self.signupConsent=NO;self.signupFirst=nil;[self showPhase:8 message:@"Review the registration terms before proceeding."];[self setWorking:YES];
   UIViewController *termsView=[UIViewController new];termsView.title=@"Create account";termsView.view.backgroundColor=TGThemeColor(@"surface");
   UITextView *body=[[UITextView alloc]initWithFrame:CGRectInset(termsView.view.bounds,16,16)];body.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;body.editable=NO;body.font=[UIFont systemFontOfSize:17];body.backgroundColor=TGThemeColor(@"surface");body.textColor=TGThemeColor(@"text");
   NSInteger age=[terms[@"min_age_confirm"] integerValue];NSString *provided=terms[@"text"]?:@"This phone number is not registered. Continuing will create a Telegram account.";
   body.text=age>0?[provided stringByAppendingFormat:@"\n\nBy accepting, you confirm you are at least %ld years old.",(long)age]:provided;
   [termsView.view addSubview:body];termsView.navigationItem.hidesBackButton=YES;
   termsView.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Decline" style:UIBarButtonItemStylePlain target:self action:@selector(tg103DeclineSignup)];
   termsView.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Accept" style:UIBarButtonItemStyleDone target:self action:@selector(tg103AcceptSignup)];
   [self.navigationController pushViewController:termsView animated:TGThemeMotion()];
  });return;
 }
 [self finishError:r.error?:@"Unsupported authorization response"];
}
- (void)tg103AcceptSignup {
 if(self.phase!=8||self.navigationController.topViewController==self)return;
 self.signupConsent=YES;[self.navigationController popViewControllerAnimated:NO];[self showPhase:8 message:@"Enter your first name."];[self setWorking:NO];
}
- (void)tg103DeclineSignup {
 if(self.phase!=8||self.navigationController.topViewController==self)return;
 [self.navigationController popViewControllerAnimated:NO];[self setWorking:NO];[self resetLogin];
}
- (void)acceptSentCode:(TGLoginResult *)r phone:(NSString *)phone {
 if(IsKind(r.object,@"auth.sentCodeSuccess")){r.object=r.object[@"authorization"];[self acceptResult:r];return;}
 NSString *hash=r.object[@"phone_code_hash"];if(!IsKind(r.object,@"auth.sentCode")||![hash isKindOfClass:[NSString class]]||!hash.length){[self finishError:r.error?:@"Unsupported code delivery response"];return;}
 NSDictionary *type=r.object[@"type"];NSString *delivery=[type isKindOfClass:[NSDictionary class]]?type[@"_"]:nil;
 BOOL app=[delivery isEqual:@"auth.sentCodeTypeApp"],sms=[delivery isEqual:@"auth.sentCodeTypeSms"],call=[delivery isEqual:@"auth.sentCodeTypeCall"];
 BOOL email=[delivery isEqual:@"auth.sentCodeTypeEmailCode"],setup=[delivery isEqual:@"auth.sentCodeTypeSetUpEmailRequired"];
 BOOL supported=app||sms||call||email||[delivery isEqual:@"auth.sentCodeTypeMissedCall"];
 BOOL canResend=[r.object[@"next_type"] isKindOfClass:[NSDictionary class]];
 NSNumber *timeout=r.object[@"timeout"];NSTimeInterval seconds=[timeout isKindOfClass:[NSNumber class]]?MAX(0,timeout.doubleValue):60;
 NSString *message=email?[NSString stringWithFormat:@"Enter the code sent to %@.",type[@"email_pattern"]?:@"your login email"]:app?@"Enter the code sent to your Telegram app.":sms?@"Enter the SMS verification code.":call?@"Enter the code from the verification call.":supported?@"Enter the final digits of the missed call.":@"This delivery method is unsupported. Use Resend when available, or Start over.";
 dispatch_async(dispatch_get_main_queue(), ^{self.phone=phone;self.codeHash=hash;self.emailCode=email;self.resetEmailAvailable=email&&type[@"reset_available_period"]!=nil&&type[@"reset_pending_date"]==nil;self.resetEmailAfter=[NSDate dateWithTimeIntervalSinceNow:MAX(0,[type[@"reset_available_period"] doubleValue])];self.canResend=canResend;self.codeSupported=supported;self.resendAfter=[NSDate dateWithTimeIntervalSinceNow:seconds];[self showPhase:setup?6:1 message:setup?@"Enter an email address to receive sign-in codes.":message];[self setWorking:NO];});
}
- (void)tg103RequestRecovery {
 if(self.phase!=2||self.busy||!self.tg103RecoveryAllowed||[self.retryAfter timeIntervalSinceNow]>0)return;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Recover two-step password?" message:@"Telegram will send a recovery code to your configured email. Recovering removes the old two-step password; set a new one afterward." preferredStyle:UIAlertControllerStyleAlert];
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 __weak TGLoginController *weak=self;
 [a addAction:[UIAlertAction actionWithTitle:@"Send code" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){(void)x;TGLoginController *c=weak;if(!c||c.busy||c.phase!=2)return;[c setWorking:YES];
  TGNetworkUrgent(^{@autoreleasepool{
   if(![c ensureTransport]){[c finishError:@"Connection unavailable."];return;}
   uint8_t request[16]={0};TLWriter w;tl_writer_init(&w,request,sizeof(request));tl_write_u32(&w,0x548a30f5u);
   TGLoginResult *state=CallLogin(&c->_client,&w);
   if(!IsKind(state.object,@"account.password")||![state.object[@"has_recovery"] boolValue]||[state.object[@"has_secure_values"] boolValue]){[c finishError:@"Recovery unavailable safely."];return;}
   tl_writer_init(&w,request,sizeof(request));tl_write_u32(&w,0xd897bc66u);
   TGLoginResult *result=CallLogin(&c->_client,&w);NSString *email=result.object[@"email_pattern"];
   if(!IsKind(result.object,@"auth.passwordRecovery")||![email isKindOfClass:[NSString class]]){[c finishError:result.error?:@"Recovery email unavailable."];return;}
   dispatch_async(dispatch_get_main_queue(),^{[c showPhase:4 message:[NSString stringWithFormat:@"Enter the recovery code sent to %@.",email]];[c setWorking:NO];});
  }});
 }]];[self presentViewController:a animated:TGThemeMotion() completion:nil];
}
- (void)resendCode {
 if(self.phase==2){[self tg103RequestRecovery];return;}
 if(self.phase!=1||self.busy||!self.canResend||[self.resendAfter timeIntervalSinceNow]>0||[self.retryAfter timeIntervalSinceNow]>0)return;
 NSString *phone=[self.phone copy],*hash=[self.codeHash copy];if(!phone.length||!hash.length)return;
 [self.field resignFirstResponder];[self setWorking:YES];self.status.text=@"Requesting another code…";
 TGNetworkUrgent(^{@autoreleasepool{
  if(![self ensureTransport]){[self finishError:@"Could not connect to Telegram data center."];return;}
  uint8_t request[2048]={0};TLWriter w;tl_writer_init(&w,request,sizeof(request));tl_write_u32(&w,0xcae47523u);tl_write_u32(&w,0);tl_write_string(&w,phone.UTF8String);tl_write_string(&w,hash.UTF8String);
  TGLoginResult *r=CallLogin(&self->_client,&w);OPENSSL_cleanse(request,sizeof(request));if(![self restartOnMigration:r])[self acceptSentCode:r phone:phone];
 }});
}
- (void)submit {
 if(self.busy||self.phase==5||(self.phase==1&&!self.codeSupported))return;
 if(self.retryAfter&&[self.retryAfter timeIntervalSinceNow]>0){self.status.text=[NSString stringWithFormat:@"Please retry in %.0f seconds",ceil([self.retryAfter timeIntervalSinceNow])];return;}
 NSInteger phase=self.phase;BOOL emailCode=self.emailCode;NSString *value=[self.field.text copy]?:@"";NSString *phone=[self.phone copy];NSString *hash=[self.codeHash copy];
 if((phase==0&&!PhoneOK(value))||(phase==1&&!CodeOK(value))||(phase==2&&!value.length)||((phase==4||phase==7)&&!CodeOK(value))||(phase==6&&(value.length>254||[value rangeOfString:@"@"].location==NSNotFound))){self.status.text=@"Please enter a valid value.";return;}
 if(phase==8||phase==9){value=[value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];if(!self.signupConsent||value.length>64||(phase==8&&!value.length)){self.status.text=@"Enter a valid name.";return;}if(phase==8){self.signupFirst=value;[self showPhase:9 message:@"Enter your last name, or leave this blank."];return;}}
 NSString *first=[self.signupFirst copy];BOOL signupConsent=self.signupConsent;
 BOOL leaveQR=phase==0&&self.qrActive;
 if(leaveQR){self.qrActive=NO;self.qrExpiry=0;self.qrImage.image=nil;self.qrImage.hidden=YES;self.qrStart.hidden=NO;self.qrStatus.text=@"Use QR instead if you have another signed-in device.";[self.view setNeedsLayout];}
 [self.field resignFirstResponder];if(phase==2||phase==4||phase==7)self.field.text=@"";[self setWorking:YES];self.status.text=@"Connecting securely…";
 TGNetworkUrgent(^{@autoreleasepool{
  if(leaveQR){[self closeTransport];tg_auth_clear(&self->_auth);self->_hasKey=NO;self->_serverAuthorized=NO;self->_dc=2;self->_migrations=0;}
  if(phase==3){[self commitAuthorization];return;}
  if(![self ensureTransport]){[self finishError:@"Could not connect to Telegram data center. Try again."];return;}
  uint8_t request[2048]={0};TLWriter w;tl_writer_init(&w,request,sizeof(request));
  if(phase==0){
   if(TG_API_ID!=TG_LOGIN_API_ID){[self finishError:@"API configuration mismatch"];return;}
   tl_write_u32(&w,0xa677244fu);tl_write_string(&w,value.UTF8String);tl_write_u32(&w,TG_API_ID);tl_write_string(&w,TG_LOGIN_API_HASH);tl_write_u32(&w,0xad253d78u);tl_write_u32(&w,0);
   TGLoginResult *r=CallLogin(&self->_client,&w);
   while([self migrate:r]){if(![self ensureTransport]){OPENSSL_cleanse(request,sizeof(request));[self finishError:@"Could not connect to migrated data center"];return;}r=CallLogin(&self->_client,&w);}
   OPENSSL_cleanse(request,sizeof(request));[self acceptSentCode:r phone:value];return;
  }
  if(phase==9){
   if(!signupConsent||!PhoneOK(phone)||!hash.length||!first.length){[self finishError:@"Registration details are incomplete."];return;}
   tl_write_u32(&w,0xaac7b717u);tl_write_u32(&w,0);tl_write_string(&w,phone.UTF8String);tl_write_string(&w,hash.UTF8String);tl_write_string(&w,first.UTF8String);tl_write_string(&w,value.UTF8String);
   TGLoginResult *r=CallLogin(&self->_client,&w);OPENSSL_cleanse(request,sizeof(request));if(![self restartOnMigration:r])[self acceptResult:r];return;
  }
  if(phase==6||phase==7){
   if(!PhoneOK(phone)||!hash.length){[self finishError:@"Request a new login code."];return;}
   tl_write_u32(&w,phase==6?0x98e037bbu:0x032da4cfu);
   tl_write_u32(&w,0x4345be73u);tl_write_string(&w,phone.UTF8String);tl_write_string(&w,hash.UTF8String);
   if(phase==7)tl_write_u32(&w,0x922e55a9u);tl_write_string(&w,value.UTF8String);
   TGLoginResult *r=CallLogin(&self->_client,&w);OPENSSL_cleanse(request,sizeof(request));if([self restartOnMigration:r])return;
   if(phase==6&&IsKind(r.object,@"account.sentEmailCode")){NSString *email=r.object[@"email_pattern"];
    dispatch_async(dispatch_get_main_queue(),^{[self showPhase:7 message:[NSString stringWithFormat:@"Enter the code sent to %@.",email?:@"your email"]];[self setWorking:NO];});return;}
   if(phase==7&&IsKind(r.object,@"account.emailVerifiedLogin")&&[r.object[@"sent_code"] isKindOfClass:[NSDictionary class]]){r.object=r.object[@"sent_code"];[self acceptSentCode:r phone:phone];return;}
   [self finishError:r.error?:@"Email verification was not confirmed."];return;
  }
  if(phase==4){
   tl_write_u32(&w,0x0d36bf79u);tl_write_string(&w,value.UTF8String);
   BOOL valid=(!w.error&&tg_rpc_call(&self->_client,request,w.offset,TG103LoginBool,NULL));
   OPENSSL_cleanse(request,sizeof(request));if(!valid){[self finishError:@"Recovery code not verified."];return;}
   tl_writer_init(&w,request,sizeof(request));tl_write_u32(&w,0x37096c70u);tl_write_u32(&w,0);tl_write_string(&w,value.UTF8String);
   TGLoginResult *r=CallLogin(&self->_client,&w);OPENSSL_cleanse(request,sizeof(request));if(![self restartOnMigration:r])[self acceptResult:r];return;
  }
  if(phase==1){
   if(!phone.length||!hash.length){[self finishError:@"Start over to request a new code."];return;}
   tl_write_u32(&w,0x8d52a951u);tl_write_u32(&w,emailCode?2:1);tl_write_string(&w,phone.UTF8String);tl_write_string(&w,hash.UTF8String);if(emailCode)tl_write_u32(&w,0x922e55a9u);tl_write_string(&w,value.UTF8String);
   TGLoginResult *r=CallLogin(&self->_client,&w);OPENSSL_cleanse(request,sizeof(request));
   if([self restartOnMigration:r])return;
   if([r.error isEqual:@"SESSION_PASSWORD_NEEDED"]){
    tl_writer_init(&w,request,sizeof(request));tl_write_u32(&w,0x548a30f5u);TGLoginResult *params=CallLogin(&self->_client,&w);if([self restartOnMigration:params])return;NSString *hint=params.object[@"hint"];
    NSString *message=[hint isKindOfClass:[NSString class]]&&hint.length?[NSString stringWithFormat:@"Enter your two-step verification password. Hint: %@",hint]:@"Enter your Telegram two-step verification password.";
    dispatch_async(dispatch_get_main_queue(), ^{self.tg103RecoveryAllowed=[params.object[@"has_recovery"] boolValue]&&![params.object[@"has_secure_values"] boolValue];[self showPhase:2 message:message];[self setWorking:NO];});return;}
   [self acceptResult:r];return;
  }
  tl_write_u32(&w,0x548a30f5u);TGLoginResult *params=CallLogin(&self->_client,&w);if([self restartOnMigration:params])return;NSDictionary *d=params.object,*algo=d[@"current_algo"];
  if(!IsKind(d,@"account.password")||!IsKind(algo,@"passwordKdfAlgoSHA256SHA256PBKDF2HMACSHA512iter100000SHA256ModPow")){[self finishError:params.error?:@"Unsupported password algorithm"];return;}
  NSData *salt1=algo[@"salt1"],*salt2=algo[@"salt2"],*p=algo[@"p"],*B=d[@"srp_B"];NSNumber *g=algo[@"g"],*sid=d[@"srp_id"];
  if(![salt1 isKindOfClass:[NSData class]]||![salt2 isKindOfClass:[NSData class]]||![p isKindOfClass:[NSData class]]||![B isKindOfClass:[NSData class]]||![g isKindOfClass:[NSNumber class]]||![sid isKindOfClass:[NSNumber class]]){[self finishError:@"Incomplete SRP parameters"];return;}
  NSMutableData *pw=[[value dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];uint8_t A[256]={0},M[32]={0};
  BOOL ok=TGLoginSRP(pw.bytes,pw.length,salt1.bytes,salt1.length,salt2.bytes,salt2.length,g.unsignedIntValue,p.bytes,p.length,B.bytes,B.length,A,M);if(pw.length)OPENSSL_cleanse(pw.mutableBytes,pw.length);
  if(!ok){[self finishError:@"SRP parameter validation failed"];return;}
  tl_writer_init(&w,request,sizeof(request));tl_write_u32(&w,0xd18b4d16u);tl_write_u32(&w,0xd27ff082u);tl_write_u64(&w,sid.unsignedLongLongValue);tl_write_bytes(&w,A,sizeof(A));tl_write_bytes(&w,M,sizeof(M));
  TGLoginResult *r=CallLogin(&self->_client,&w);OPENSSL_cleanse(request,sizeof(request));OPENSSL_cleanse(A,sizeof(A));OPENSSL_cleanse(M,sizeof(M));if(![self restartOnMigration:r])[self acceptResult:r];
 }});
}
@end
