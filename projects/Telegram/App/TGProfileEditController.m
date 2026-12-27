#import "TGAppearance.h"
#import "TGProfileEditController.h"
#import "TGManagement53126.h"
#import "TG81Form.h"
#import "TGPhotoService.h"
#import "TGPhotoViewer.h"
#import <QuartzCore/QuartzCore.h>
#import "TGSchemaDecoder.h"
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#include "auth_store.h"
#include "TGProfileWire.h"
#include "TG92UsernamePolicy.h"
#include <unistd.h>
#include <stdio.h>
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>
#include "TGProfilePhotoWire.h"

static NSString *ProfileString(id v){return [v isKindOfClass:[NSString class]]?v:@"";}
static NSString *ProfileSlot(void){const char *s=tg_auth_store_slot();return s?[NSString stringWithUTF8String:s]:nil;}
static BOOL ProfileAccountMatches(NSString *slot){return slot && [slot isEqualToString:ProfileSlot()] && !tg_auth_store_disabled();}
static NSDictionary *ProfileDecode(const uint8_t *p,size_t n,NSString *type){
    TGSchemaDecoder *d=[TGSchemaDecoder new];id o=[d decodeData:[NSData dataWithBytes:p length:n] type:type];return [o isKindOfClass:[NSDictionary class]]?o:nil;
}
static bool ProfileDecodeFull(const uint8_t *p,size_t n,void *ctx){
    NSMutableDictionary *out=(__bridge NSMutableDictionary *)ctx;
    NSDictionary *o=ProfileDecode(p,n,@"users.UserFull");
    if(![o[@"_"] isEqual:@"users.userFull"]||![o[@"full_user"] isKindOfClass:[NSDictionary class]]||![o[@"users"] isKindOfClass:[NSArray class]])return false;
    NSDictionary *full=o[@"full_user"]; NSNumber *uid=out[@"expectedID"];
    if(![full[@"id"] isEqual:uid])return false;
    for(id u in o[@"users"]){
        if(![u isKindOfClass:[NSDictionary class]]||![u[@"_"] isEqual:@"user"]||![u[@"id"] isEqual:uid]||![u[@"self"] boolValue])continue;
        out[@"photoID"] = [u[@"photo"] isKindOfClass:[NSDictionary class]] ? (u[@"photo"][@"photo_id"] ?: @0) : @0;
        out[@"values"]=@[ProfileString(u[@"first_name"]),ProfileString(u[@"last_name"]),ProfileString(full[@"about"]),ProfileString(u[@"username"])];return true;
    }
    return false;
}
static bool ProfileDecodeSaved(const uint8_t *p,size_t n,void *ctx){
    NSDictionary *o=ProfileDecode(p,n,@"User");NSNumber *uid=(__bridge NSNumber *)ctx;
    return [o[@"_"] isEqual:@"user"] && [o[@"id"] isEqual:uid] && [o[@"self"] boolValue];
}
static NSString *ProfileRPCError(TGRPCClient *c){return c->last_error[0]?([NSString stringWithUTF8String:c->last_error]?:@"RPC error"):@"Request or response decoding failed. Refresh before retrying.";}
static bool PhotoBool(const uint8_t *p,size_t n,void *ctx){TLReader r;bool b=false;tl_reader_init(&r,p,n);return tl_read_bool(&r,&b)&&b&&!tl_reader_remaining(&r);}
static bool PhotoUploaded(const uint8_t *p,size_t n,void *ctx){
    NSDictionary *o=ProfileDecode(p,n,@"photos.Photo"); NSNumber *uid=(__bridge NSNumber *)ctx;
    if(![o[@"_"] isEqual:@"photos.photo"]||![o[@"photo"] isKindOfClass:[NSDictionary class]]||![o[@"photo"][@"id"] unsignedLongLongValue]||![o[@"users"] isKindOfClass:[NSArray class]])return false;
    for(id u in o[@"users"])if([u isKindOfClass:[NSDictionary class]]&&[u[@"id"] isEqual:uid]&&[u[@"self"] boolValue])return true;
    return false;
}
static bool PhotoList(const uint8_t *p,size_t n,void *ctx){
    NSDictionary *o=ProfileDecode(p,n,@"photos.Photos");NSMutableDictionary *result=(__bridge NSMutableDictionary *)ctx;
    if(!([o[@"_"] isEqual:@"photos.photos"]||[o[@"_"] isEqual:@"photos.photosSlice"])||![o[@"photos"] isKindOfClass:[NSArray class]])return false;
    for(id photo in o[@"photos"])if([photo isKindOfClass:[NSDictionary class]]&&[photo[@"_"] isEqual:@"photo"]&&[photo[@"id"] isEqual:result[@"photoID"]]){result[@"target"]=photo;break;}
    result[@"received"]=@([o[@"photos"] count]);result[@"more"]=@([o[@"_"] isEqual:@"photos.photosSlice"]&&[o[@"photos"] count]>0);
    return true;
}
static bool GalleryList(const uint8_t *p,size_t n,void *ctx){
    NSDictionary *o=ProfileDecode(p,n,@"photos.Photos");
    if(!([o[@"_"] isEqual:@"photos.photos"]||[o[@"_"] isEqual:@"photos.photosSlice"])||![o[@"photos"] isKindOfClass:[NSArray class]])return false;
    NSMutableDictionary *out=(__bridge NSMutableDictionary *)ctx;
    NSArray *raw=o[@"photos"]; NSMutableArray *items=[NSMutableArray array];
    for(id item in raw){if(![item isKindOfClass:[NSDictionary class]])continue;NSDictionary *meta=TGPhotoMetadata(@{@"_":@"messageMediaPhoto",@"photo":item});if(meta)[items addObject:meta];}
    out[@"items"]=items;out[@"received"]=@(raw.count);out[@"more"]=@([o[@"_"] isEqual:@"photos.photosSlice"]&&raw.count>0);return true;
}
static bool PhotoDeleted(const uint8_t *p,size_t n,void *ctx){TLReader r;uint32_t count;uint64_t id64;tl_reader_init(&r,p,n);return tl_read_vector(&r,&count)&&count==1&&tl_read_u64(&r,&id64)&&id64==[(__bridge NSNumber *)ctx unsignedLongLongValue]&&!tl_reader_remaining(&r);}
// Dedicated username form. Checks only the latest edit; one check at a time.
@interface TG92UsernameEditor:UIViewController<UITextFieldDelegate>
@property(nonatomic,copy) NSString *slot,*original,*checked,*message;
@property(nonatomic,strong) NSNumber *uid;
@property(nonatomic,copy) void (^saved)(NSString *);
@property(nonatomic,strong) UITextField *field;
@property(nonatomic,strong) UILabel *status,*heading,*hint,*prefix;
@property(nonatomic,strong) UIButton *link,*remove;
@property(nonatomic,strong) UIView *surface;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) BOOL checking,saving,available,problem,activated;
@end
@implementation TG92UsernameEditor
- (UILabel *)label:(CGFloat)size {UILabel *l=[UILabel new];l.font=[UIFont systemFontOfSize:size];l.numberOfLines=0;[self.scroll addSubview:l];return l;}
- (void)viewDidLoad{
 [super viewDidLoad];self.title=@"Username";self.edgesForExtendedLayout=UIRectEdgeNone;self.automaticallyAdjustsScrollViewInsets=NO;
 self.scroll=[[UIScrollView alloc]initWithFrame:self.view.bounds];self.scroll.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeInteractive;[self.view addSubview:self.scroll];
 self.heading=[self label:13];self.heading.text=@"PUBLIC USERNAME";
 self.surface=[UIView new];self.surface.layer.cornerRadius=10;[self.scroll addSubview:self.surface];
 self.prefix=[UILabel new];self.prefix.text=@"@";self.prefix.font=[UIFont systemFontOfSize:20];[self.surface addSubview:self.prefix];
 self.field=[UITextField new];self.field.font=[UIFont systemFontOfSize:19];self.field.text=self.original?:@"";self.field.placeholder=@"username";self.field.autocorrectionType=UITextAutocorrectionTypeNo;self.field.autocapitalizationType=UITextAutocapitalizationTypeNone;self.field.spellCheckingType=UITextSpellCheckingTypeNo;self.field.keyboardType=UIKeyboardTypeASCIICapable;self.field.clearButtonMode=UITextFieldViewModeWhileEditing;self.field.returnKeyType=UIReturnKeyDone;self.field.delegate=self;[self.field addTarget:self action:@selector(changed) forControlEvents:UIControlEventEditingChanged];[self.surface addSubview:self.field];
 self.status=[self label:14];self.hint=[self label:14];self.hint.text=@"Use 5–32 letters, numbers or underscores. Other people can find you by your public username.";
 self.link=[UIButton buttonWithType:UIButtonTypeSystem];self.link.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;self.link.titleLabel.lineBreakMode=NSLineBreakByTruncatingMiddle;[self.link addTarget:self action:@selector(copyLink) forControlEvents:UIControlEventTouchUpInside];[self.scroll addSubview:self.link];
 self.remove=[UIButton buttonWithType:UIButtonTypeSystem];self.remove.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;[self.remove setTitle:@"Remove username" forState:UIControlStateNormal];[self.remove addTarget:self action:@selector(removeName) forControlEvents:UIControlEventTouchUpInside];[self.scroll addSubview:self.remove];
 self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Save" style:UIBarButtonItemStyleDone target:self action:@selector(commit)];
 [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboard:) name:UIKeyboardWillChangeFrameNotification object:nil];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboard:) name:UIKeyboardWillHideNotification object:nil];
 [self tgApplyAppearance];[self changed];
}
- (void)dealloc{[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)keyboard:(NSNotification *)note{CGRect screen=[note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];CGRect overlap=CGRectIntersection(self.view.bounds,[self.view convertRect:screen fromView:nil]);CGFloat h=[note.name isEqual:UIKeyboardWillHideNotification]||CGRectIsNull(overlap)?0:CGRectGetHeight(overlap);self.scroll.contentInset=UIEdgeInsetsMake(0,0,h,0);self.scroll.scrollIndicatorInsets=self.scroll.contentInset;}
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];if(!self.activated){self.activated=YES;[self.field becomeFirstResponder];}}
- (void)viewWillDisappear:(BOOL)animated{[super viewWillDisappear:animated];[self.field resignFirstResponder];}
- (void)tgApplyAppearance{TGThemeApplyChrome(self);self.view.backgroundColor=TGThemeColor(@"group");self.scroll.backgroundColor=self.view.backgroundColor;self.surface.backgroundColor=TGThemeColor(@"surface");TGThemeField(self.field);self.field.backgroundColor=[UIColor clearColor];self.prefix.textColor=TGThemeColor(@"secondary");self.heading.textColor=TGThemeColor(@"secondary");self.hint.textColor=TGThemeColor(@"secondary");[self.remove setTitleColor:TGThemeColor(@"danger") forState:UIControlStateNormal];[self render];}
- (BOOL)current{ return ProfileAccountMatches(self.slot)&&self.navigationController.topViewController==self; }
- (NSString *)candidate{return self.field.text?:@"";}
- (BOOL)validName:(NSString *)v{return TG92UsernameSyntax(v.UTF8String,[v lengthOfBytesUsingEncoding:NSUTF8StringEncoding]);}
- (void)render{
 NSString *v=[self candidate];BOOL differs=![v isEqual:self.original?:@""];
 self.status.text=self.message?:@"";self.status.textColor=self.problem?TGThemeColor(@"danger"):(self.available? [UIColor colorWithRed:0.13 green:0.64 blue:0.34 alpha:1]:TGThemeColor(@"secondary"));
 self.navigationItem.rightBarButtonItem.enabled=TG92UsernameCanSave(differs,!v.length,self.original.length>0,self.available,[self.checked isEqual:v],self.saving);self.field.enabled=!self.saving;self.remove.hidden=!self.original.length;self.remove.enabled=!self.saving;
 self.link.hidden=!v.length;self.link.enabled=!self.saving&&([v isEqual:self.original]||(self.available&&[self.checked isEqual:v]));[self.link setTitle:[@"https://t.me/" stringByAppendingString:v] forState:UIControlStateNormal];[self.view setNeedsLayout];
}
- (void)changed{
 self.generation++;self.available=NO;self.checked=nil;self.problem=NO;NSString *v=[self candidate];if([v hasPrefix:@"@"])v=[v substringFromIndex:1];else if([v hasPrefix:@"https://t.me/"])v=[v substringFromIndex:13];else if([v hasPrefix:@"t.me/"])v=[v substringFromIndex:5];if(![v isEqual:self.field.text])self.field.text=v;
 if([v isEqual:self.original?:@""])self.message=v.length?@"Current username":@"No public username";
 else if(!v.length)self.message=@"Saving an empty username removes the current public address.";
 else if(![self validName:v]){self.message=@"Enter a valid username (5–32 characters).";self.problem=YES;}
 else{self.message=@"Checking availability…";NSUInteger gen=self.generation;__weak TG92UsernameEditor *w=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,450*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TG92UsernameEditor *c=w;if(c&&c.generation==gen)[c check];});}
 [self render];
}
- (NSString *)readable:(NSString *)error{if([error rangeOfString:@"USERNAME_OCCUPIED"].location!=NSNotFound)return @"This username is already taken.";if([error rangeOfString:@"USERNAME_INVALID"].location!=NSNotFound)return @"This username is invalid.";if([error rangeOfString:@"USERNAME_PURCHASE_AVAILABLE"].location!=NSNotFound)return @"This username is available for purchase, not free registration.";if([error rangeOfString:@"FLOOD_WAIT"].location!=NSNotFound)return @"Too many requests. Wait before trying again.";return error?:@"Could not confirm availability.";}
- (void)check{
 NSString *v=[self candidate];if(![self current]||self.checking||self.saving||![self validName:v]||[v isEqual:self.original])return;
 self.checking=YES;NSUInteger gen=self.generation;__weak TG92UsernameEditor *w=self;
 TG26RPC(@"account.checkUsername",@{@"username":v},self.slot,NO,^(id result,NSString *error){TG92UsernameEditor *c=w;if(!c)return;c.checking=NO;if(![c current])return;if(gen!=c.generation){[c check];return;}c.available=!error&&[result isKindOfClass:[NSNumber class]]&&[result boolValue];c.checked=v;c.problem=!c.available;c.message=c.available?@"Username is available.":(error?[c readable:error]:@"This username is unavailable.");[c render];});
}
- (void)copyLink{if(!self.link.enabled)return;[UIPasteboard generalPasteboard].string=[@"https://t.me/" stringByAppendingString:[self candidate]];self.message=@"Public link copied.";[self render];}
- (void)removeName{if(!self.saving){self.field.text=@"";[self changed];[self.field becomeFirstResponder];}}
- (BOOL)textFieldShouldReturn:(UITextField *)field{(void)field;if(self.navigationItem.rightBarButtonItem.enabled)[self commit];else if(!self.checking&&[self validName:[self candidate]])[self check];return NO;}
- (void)commit{
 if(![self current]||self.saving||!self.navigationItem.rightBarButtonItem.enabled)return;NSString *v=[[self candidate] copy];self.generation++;self.saving=YES;self.problem=NO;self.message=@"Saving username…";[self render];[self.field resignFirstResponder];
 __weak TG92UsernameEditor *w=self;NSString *slot=self.slot;NSNumber *uid=self.uid;void (^saved)(NSString *)=[self.saved copy];
 TG26RPC(@"account.updateUsername",@{@"username":v},slot,YES,^(id result,NSString *error){if(!ProfileAccountMatches(slot))return;NSDictionary *user=[result isKindOfClass:[NSDictionary class]]?result:nil;BOOL confirmed=!error&&[user[@"_"] isEqual:@"user"]&&[user[@"id"] isEqual:uid]&&[user[@"self"] boolValue]&&[ProfileString(user[@"username"]) caseInsensitiveCompare:v]==NSOrderedSame;TG92UsernameEditor *c=w;if(confirmed){if(saved)saved(ProfileString(user[@"username"]));if(c&&[c current])[c.navigationController popViewControllerAnimated:TGThemeMotion()];return;}if(!c||![c current])return;c.saving=NO;c.available=NO;c.checked=nil;c.problem=YES;c.message=error?[c readable:error]:@"Save not confirmed. Refresh your profile before retrying.";[c render];});
}
- (void)viewDidLayoutSubviews{
 [super viewDidLayoutSubviews];CGFloat width=MIN(500,MAX(0,self.scroll.bounds.size.width-40)),x=(self.scroll.bounds.size.width-width)/2,y=24;
 self.heading.frame=CGRectMake(x+4,y,width-8,20);y+=26;self.surface.frame=CGRectMake(x,y,width,54);self.prefix.frame=CGRectMake(14,0,25,54);self.field.frame=CGRectMake(43,0,MAX(0,width-55),54);y+=64;
 CGFloat h=MAX(20,[self.status sizeThatFits:CGSizeMake(width-8,CGFLOAT_MAX)].height);self.status.frame=CGRectMake(x+4,y,width-8,h);y+=h+14;
 h=[self.hint sizeThatFits:CGSizeMake(width-8,CGFLOAT_MAX)].height;self.hint.frame=CGRectMake(x+4,y,width-8,h);y+=h+6;
 self.link.frame=CGRectMake(x+4,y,width-8,44);if(!self.link.hidden)y+=44;self.remove.frame=CGRectMake(x+4,y,width-8,44);if(!self.remove.hidden)y+=44;self.scroll.contentSize=CGSizeMake(self.scroll.bounds.size.width,y+20);
}
@end

@interface TGProfileEditController () <UIImagePickerControllerDelegate,UINavigationControllerDelegate>
@property(nonatomic,strong) NSNumber *uid;
@property(nonatomic,strong) NSString *slot;
@property(nonatomic,copy) void (^onChange)(void);
@property(nonatomic,strong) NSArray *values;
@property(nonatomic,strong) NSString *status;
@property(nonatomic,assign) BOOL busy;
@property(nonatomic,strong) NSNumber *photoID;
@property(nonatomic,strong) UIImage *tg105SeedAvatar;
@property(nonatomic,assign) BOOL tg105Partial;
@property(nonatomic,strong) NSArray *gallery;
@property(nonatomic,strong) UIImageView *galleryImage;
@property(nonatomic,strong) NSString *displayedPhotoKey;
@property(nonatomic,strong) NSString *pendingPhotoKey;
@property(nonatomic,strong) UILabel *galleryLabel;
@property(nonatomic,strong) UIButton *previousPhoto;
@property(nonatomic,strong) UIButton *nextPhoto;
@property(nonatomic,strong) UIButton *retryPhoto;
@property(nonatomic,assign) NSUInteger galleryIndex;
@property(nonatomic,assign) NSUInteger galleryOffset;
@property(nonatomic,assign) BOOL galleryMore;
@property(nonatomic,assign) BOOL galleryLoading;
@property(nonatomic,assign) NSUInteger galleryGeneration;
@property(nonatomic,strong) NSString *galleryError;
@property(nonatomic,weak) TGPhotoViewer *galleryViewer;
@property(nonatomic,copy) TGGalleryReply galleryReply;
- (void)mutatePhoto:(NSData *)jpeg target:(NSNumber *)deleteID makeMain:(BOOL)makeMain;
@end
@implementation TGProfileEditController
- (void)tgApplyAppearance{TGThemeApplyChrome(self);TGThemeTable(self.tableView);self.galleryImage.backgroundColor=TGThemeColor(@"media");self.galleryLabel.textColor=TGThemeColor(@"secondary");[self.tableView reloadData];}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];[self tgApplyAppearance];}
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (instancetype)initWithUserID:(NSNumber *)uid onChange:(void (^)(void))onChange {
    if((self=[super initWithStyle:UITableViewStyleGrouped])){self.uid=uid;self.slot=ProfileSlot();self.onChange=onChange;}return self;
}
- (void)tg105SeedProfile:(NSDictionary *)profile avatar:(UIImage *)avatar {
    if(!ProfileAccountMatches(self.slot)||![profile[@"id"] isEqual:self.uid]||self.values.count)return;
    self.values=@[ProfileString(profile[@"firstName"]),ProfileString(profile[@"lastName"]),@"Loading…",ProfileString(profile[@"username"])];
    self.photoID=profile[@"photoID"];self.tg105SeedAvatar=avatar;self.tg105Partial=YES;
}
- (void)viewDidLoad {
    [super viewDidLoad];self.title=@"My Profile";self.tableView.rowHeight=64;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];[self buildGallery];[self refresh];
}
- (void)buildGallery {
    UIView *header=[[UIView alloc] initWithFrame:CGRectMake(0,0,self.tableView.bounds.size.width,228)];
    self.galleryImage=[[UIImageView alloc] initWithFrame:CGRectZero];self.galleryImage.contentMode=UIViewContentModeScaleAspectFill;self.galleryImage.clipsToBounds=YES;self.galleryImage.backgroundColor=TGThemeColor(@"media");self.galleryImage.userInteractionEnabled=YES;self.galleryImage.layer.cornerRadius=76;[header addSubview:self.galleryImage];
    self.galleryLabel=[UILabel new];self.galleryLabel.textAlignment=NSTextAlignmentCenter;self.galleryLabel.font=[UIFont systemFontOfSize:13];self.galleryLabel.textColor=TGThemeColor(@"secondary");self.galleryLabel.numberOfLines=2;[header addSubview:self.galleryLabel];
    self.previousPhoto=[UIButton buttonWithType:UIButtonTypeSystem];[self.previousPhoto setTitle:@"‹" forState:UIControlStateNormal];[self.previousPhoto addTarget:self action:@selector(previousGalleryPhoto) forControlEvents:UIControlEventTouchUpInside];[header addSubview:self.previousPhoto];
    self.nextPhoto=[UIButton buttonWithType:UIButtonTypeSystem];[self.nextPhoto setTitle:@"›" forState:UIControlStateNormal];[self.nextPhoto addTarget:self action:@selector(nextGalleryPhoto) forControlEvents:UIControlEventTouchUpInside];[header addSubview:self.nextPhoto];
    self.retryPhoto=[UIButton buttonWithType:UIButtonTypeSystem];[self.retryPhoto setTitle:@"Retry" forState:UIControlStateNormal];[self.retryPhoto addTarget:self action:@selector(retryGallery) forControlEvents:UIControlEventTouchUpInside];[header addSubview:self.retryPhoto];
    UISwipeGestureRecognizer *left=[[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(nextGalleryPhoto)];left.direction=UISwipeGestureRecognizerDirectionLeft;[self.galleryImage addGestureRecognizer:left];
    UISwipeGestureRecognizer *right=[[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(previousGalleryPhoto)];right.direction=UISwipeGestureRecognizerDirectionRight;[self.galleryImage addGestureRecognizer:right];
    [self.galleryImage addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(openGalleryPhoto)]];
    self.tableView.tableHeaderView=header;[self showGalleryPhoto];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];CGFloat w=self.tableView.bounds.size.width;UIView *h=self.tableView.tableHeaderView;
    if(h.frame.size.width!=w){h.frame=CGRectMake(0,0,w,228);self.tableView.tableHeaderView=h;}
    self.galleryImage.frame=CGRectMake((w-152)/2,12,152,152);self.previousPhoto.frame=CGRectMake(MAX(0,w/2-132),64,44,44);self.nextPhoto.frame=CGRectMake(w/2+88,64,44,44);self.galleryLabel.frame=CGRectMake(12,166,w-24,32);self.retryPhoto.frame=CGRectMake((w-100)/2,194,100,32);
}
- (NSString *)galleryCounter {return [NSString stringWithFormat:@"%lu / %lu%@",(unsigned long)self.galleryIndex+1,(unsigned long)self.gallery.count,self.galleryMore?@"+":@""];}
- (void)viewDidAppear:(BOOL)animated { [super viewDidAppear:animated]; if(!self.presentedViewController){self.galleryViewer=nil;[self showGalleryPhoto];} }
- (void)showGalleryPhoto {
    if(self.galleryReply&&!self.galleryLoading){
        TGGalleryReply reply=self.galleryReply;self.galleryReply=nil;
        if(!ProfileAccountMatches(self.slot))reply(nil,nil,@"Account changed.");
        else if(self.galleryError)reply(nil,nil,self.galleryError);
        else if(self.galleryIndex<self.gallery.count)reply(self.gallery[self.galleryIndex],[self galleryCounter],nil);
        else reply(nil,nil,@"No more photos");
    }
    if(self.galleryViewer&&self.presentedViewController==self.galleryViewer)return;
    
    self.previousPhoto.enabled=self.galleryIndex>0&&!self.galleryLoading&&!self.busy;self.nextPhoto.enabled=!self.galleryLoading&&!self.busy&&(self.galleryIndex+1<self.gallery.count||self.galleryMore);self.retryPhoto.hidden=YES;
    if(!ProfileAccountMatches(self.slot)){++self.galleryGeneration;self.displayedPhotoKey=nil;self.pendingPhotoKey=nil;self.galleryImage.image=nil;self.galleryLabel.text=@"Account changed.";return;}
    if(self.galleryIndex>=self.gallery.count){++self.galleryGeneration;self.displayedPhotoKey=nil;self.pendingPhotoKey=nil;self.galleryImage.image=(self.galleryLoading||self.busy||self.tg105Partial)?self.tg105SeedAvatar:nil;self.galleryLabel.text=(self.galleryLoading||self.busy)?@"Loading profile photos…":self.tg105Partial?@"Profile photos not refreshed":(self.galleryError?:(self.galleryMore?@"No displayable photos on this page. Tap ›.":@"No profile photos"));self.retryPhoto.hidden=self.galleryLoading||self.busy||!self.galleryError;return;}
    NSDictionary *photo=self.gallery[self.galleryIndex];NSString *caption=[NSString stringWithFormat:@"%lu / %lu%@%@",(unsigned long)self.galleryIndex+1,(unsigned long)self.gallery.count,self.galleryMore?@"+":@"",[photo[@"id"] isEqual:self.photoID]?@" · Current photo":@""];self.galleryLabel.text=caption;
    if(self.galleryError){self.galleryLabel.text=self.galleryError;self.retryPhoto.hidden=NO;}
    NSString *key=TGPhotoKey(photo,NO);
    if(key&&[key isEqual:self.displayedPhotoKey]&&self.galleryImage.image)return;
    if(key&&[key isEqual:self.pendingPhotoKey])return;
    NSUInteger generation=++self.galleryGeneration;self.pendingPhotoKey=key;self.displayedPhotoKey=nil;self.galleryImage.image=nil;
    __weak TGProfileEditController *weakSelf=self;
    BOOL started=TGPhotoFetch(photo,NO,^(UIImage *image,NSString *error){TGProfileEditController *c=weakSelf;if(!c||c.galleryGeneration!=generation||!ProfileAccountMatches(c.slot))return;c.pendingPhotoKey=nil;c.displayedPhotoKey=image?key:nil;c.galleryImage.image=image;if(!image){c.galleryLabel.text=error?:@"Photo unavailable";c.retryPhoto.hidden=NO;}});
    if(!started){self.pendingPhotoKey=nil;self.galleryLabel.text=@"Photo download busy. Retry.";self.retryPhoto.hidden=NO;}
}
- (void)previousGalleryPhoto {if(!self.busy&&!self.galleryLoading&&self.galleryIndex){self.galleryIndex--;[self showGalleryPhoto];}}
- (void)nextGalleryPhoto {if(self.galleryLoading||self.busy)return;if(self.galleryIndex+1<self.gallery.count){self.galleryIndex++;[self showGalleryPhoto];}else if(self.galleryMore)[self loadGallery:NO];}
- (void)retryGallery {if(self.galleryLoading||self.busy)return;if(self.galleryError)[self loadGallery:self.galleryOffset==0];else [self showGalleryPhoto];}
- (void)openGalleryPhoto {
    if(self.presentedViewController||self.galleryViewer||self.busy||self.galleryLoading||!ProfileAccountMatches(self.slot)||self.galleryIndex>=self.gallery.count)return;
    TGPhotoViewer *viewer=[[TGPhotoViewer alloc] initWithPhoto:self.gallery[self.galleryIndex]];
    self.galleryViewer=viewer;
    __weak TGProfileEditController *weakSelf=self;
    [viewer configureGalleryNeighbors:^NSDictionary *(NSInteger direction){
        TGProfileEditController *c=weakSelf;
        if(!c||!ProfileAccountMatches(c.slot)||c.busy||c.galleryLoading)return nil;
        NSInteger index=(NSInteger)c.galleryIndex+direction;
        return index>=0&&(NSUInteger)index<c.gallery.count?c.gallery[(NSUInteger)index]:nil;
    }];
    [viewer setGalleryNavigation:^(NSInteger direction,TGGalleryReply reply){
        TGProfileEditController *c=weakSelf;
        if(!c||!ProfileAccountMatches(c.slot)||c.busy||c.galleryLoading){reply(nil,nil,@"Gallery unavailable. Try again.");return;}
        if(direction<0&&c.galleryIndex>0)c.galleryIndex--;
        else if(direction>0&&c.galleryIndex+1<c.gallery.count)c.galleryIndex++;
        else if(direction>0&&c.galleryMore){c.galleryReply=reply;[c loadGallery:NO];return;}
        else {reply(nil,nil,nil);return;}
        reply(c.gallery[c.galleryIndex],[c galleryCounter],nil);
    } caption:[self galleryCounter]];
    [viewer setGalleryManagement:^(NSInteger action, NSDictionary *photo){
        TGProfileEditController *c=weakSelf;if(!c||c.busy||c.galleryLoading||!ProfileAccountMatches(c.slot))return;
        NSNumber *target=photo[@"id"];
        if(action==0){[c pickPhoto:UIImagePickerControllerSourceTypePhotoLibrary];return;}
        if(action==1){[c pickPhoto:UIImagePickerControllerSourceTypeCamera];return;}
        if(!target.unsignedLongLongValue)return;
        if(action==2&&[target isEqual:c.photoID])return;
        UIAlertController *confirm=[UIAlertController alertControllerWithTitle:action==3?@"Delete selected photo?":@"Set as main photo?" message:@"This changes your Telegram profile on all devices." preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:action==3?@"Delete":@"Set" style:action==3?UIAlertActionStyleDestructive:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[c mutatePhoto:nil target:target makeMain:action==2];}]];
        [c presentViewController:confirm animated:YES completion:nil];
    }];
    [self presentViewController:viewer animated:YES completion:nil];
}
- (void)loadGallery:(BOOL)reset {
    if(self.galleryLoading||self.busy||!ProfileAccountMatches(self.slot))return;
    if(reset){self.gallery=@[];self.galleryIndex=0;self.galleryOffset=0;self.galleryMore=NO;}
    self.galleryLoading=YES;self.galleryError=nil;[self.tableView reloadData];[self showGalleryPhoto];NSString *slot=self.slot;NSUInteger offset=self.galleryOffset;
    dispatch_async(TGNetworkQueue(), ^{@autoreleasepool {
        TGAuthKey auth={0};TGRPCClient client={0};int64_t clock=0;int fd=-1;NSString *error=nil;NSMutableDictionary *out=[NSMutableDictionary new];uint8_t req[64];TLWriter w;
        if(!ProfileAccountMatches(slot)||tg_auth_store_load(&auth,&clock)!=TG_STORE_OK){error=@"Account unavailable";goto done;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,clock)){error=@"Connection unavailable";goto done;}
        tl_writer_init(&w,req,sizeof(req));if(!TGPhotoWritePage(&w,(uint32_t)offset,5)||!tg_rpc_call(&client,req,w.offset,GalleryList,(__bridge void *)out))error=ProfileRPCError(&client);
    done:
        if(client.usable&&ProfileAccountMatches(slot))tg_rpc_persist(&client);TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(), ^{self.galleryLoading=NO;[self.tableView reloadData];if(!ProfileAccountMatches(slot)){self.gallery=@[];[self showGalleryPhoto];return;}if(error){self.galleryError=error;[self showGalleryPhoto];return;}
            NSMutableArray *items=[NSMutableArray arrayWithArray:self.gallery?:@[]];NSUInteger before=items.count;for(NSDictionary *photo in out[@"items"]){BOOL exists=NO;for(NSDictionary *existing in items)if([existing[@"id"] isEqual:photo[@"id"]]){exists=YES;break;}if(!exists)[items addObject:photo];}
            if(reset&&self.photoID){NSUInteger i=[items indexOfObjectPassingTest:^BOOL(NSDictionary *photo,NSUInteger idx,BOOL *stop){return [photo[@"id"] isEqual:self.photoID];}];if(i!=NSNotFound&&i>0){id photo=items[i];[items removeObjectAtIndex:i];[items insertObject:photo atIndex:0];}}
            self.gallery=items;self.galleryOffset=offset+[out[@"received"] unsignedIntegerValue];self.galleryMore=[out[@"more"] boolValue]&&self.galleryOffset<INT32_MAX;if(!reset&&items.count>before)self.galleryIndex=before;else if(!reset&&self.galleryReply){TGGalleryReply reply=self.galleryReply;self.galleryReply=nil;reply(nil,nil,self.galleryMore?@"No new photos on this page. Swipe again.":@"End of gallery");}[self showGalleryPhoto];
        });
    }});
}
- (void)refresh {if(!self.galleryLoading)[self requestField:-1 value:nil];}
- (void)requestField:(NSInteger)field value:(NSString *)value {
    if(self.busy||self.galleryLoading||!ProfileAccountMatches(self.slot)||!self.uid.unsignedLongLongValue)return;
    self.busy=YES;self.navigationItem.rightBarButtonItem.enabled=NO;self.status=field<0?@"Loading profile…":@"Saving…";[self.tableView reloadData];
    NSString *slot=self.slot;NSNumber *uid=self.uid;NSData *bytes=[value dataUsingEncoding:NSUTF8StringEncoding];
    TGNetworkUrgent(^{@autoreleasepool {
        TGAuthKey auth={0};TGRPCClient client={0};int64_t offset=0;int fd=-1;BOOL sent=NO,confirmed=NO;NSString *error=nil;
        NSMutableDictionary *result=[NSMutableDictionary dictionaryWithObject:uid forKey:@"expectedID"];
        uint8_t req[4120];TLWriter w;
        if(!ProfileAccountMatches(slot)||tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){error=@"Account session unavailable.";goto cleanup;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);
        if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset)){error=@"Connection unavailable.";goto cleanup;}
        tg_auth_clear(&auth);
        tl_writer_init(&w,req,sizeof(req));
        if(!TGProfileWriteGet(&w)||!tg_rpc_call(&client,req,w.offset,ProfileDecodeFull,(__bridge void *)result)){error=ProfileRPCError(&client);goto cleanup;}
        if(field>=0){
            if(!ProfileAccountMatches(slot)){error=@"Account changed.";goto cleanup;}
            tl_writer_init(&w,req,sizeof(req));
            if(!bytes||!TGProfileWriteField(&w,(unsigned)field,bytes.bytes,bytes.length)){error=@"Invalid field data.";goto cleanup;}
            sent=YES;
            if(!tg_rpc_call(&client,req,w.offset,ProfileDecodeSaved,(__bridge void *)uid)){error=ProfileRPCError(&client);[result removeObjectForKey:@"values"];goto cleanup;}
            confirmed=YES;[result removeObjectForKey:@"values"];
            tl_writer_init(&w,req,sizeof(req));
            if(!TGProfileWriteGet(&w)||!tg_rpc_call(&client,req,w.offset,ProfileDecodeFull,(__bridge void *)result))error=ProfileRPCError(&client);
        }
    cleanup:
        if(client.usable && ProfileAccountMatches(slot))tg_rpc_persist(&client);TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy=NO;self.navigationItem.rightBarButtonItem.enabled=YES;
            if(!ProfileAccountMatches(slot)){self.values=nil;self.gallery=@[];[self showGalleryPhoto];self.status=@"Account changed.";[self.tableView reloadData];return;}
            if(result[@"values"]){self.values=result[@"values"];if(![self.photoID isEqual:result[@"photoID"]])self.tg105SeedAvatar=nil;self.photoID=result[@"photoID"];self.tg105Partial=NO;}
            else if(sent){self.values=nil;self.photoID=nil;self.tg105SeedAvatar=nil;self.tg105Partial=YES;}
            self.status=error?(confirmed?[@"Saved; refresh failed. " stringByAppendingString:error]:(sent?[@"Save result: " stringByAppendingString:error]:error)):(field<0?@"Tap a field to edit.":@"Saved to Telegram.");
            [self.tableView reloadData];if(sent&&self.onChange)self.onChange();if(self.values&&!self.tg105Partial)[self loadGallery:YES];else {self.gallery=@[];self.galleryIndex=0;self.galleryMore=NO;[self showGalleryPhoto];}
        });
    }});
}
- (void)pickPhoto:(UIImagePickerControllerSourceType)type {
    if(![UIImagePickerController isSourceTypeAvailable:type]){self.status=@"Photo source unavailable.";[self.tableView reloadData];return;}
    UIImagePickerController *p=[UIImagePickerController new];p.sourceType=type;p.delegate=self;p.allowsEditing=YES;p.modalPresentationStyle=type==UIImagePickerControllerSourceTypeCamera?UIModalPresentationFullScreen:UIModalPresentationPopover;
    if(p.popoverPresentationController){p.popoverPresentationController.sourceView=self.tableView;p.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(self.tableView.bounds),CGRectGetMidY(self.tableView.bounds),1,1);p.popoverPresentationController.permittedArrowDirections=0;}
    [self presentViewController:p animated:YES completion:nil];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {[picker dismissViewControllerAnimated:YES completion:nil];}
- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info {
    UIImage *image=info[UIImagePickerControllerEditedImage]?:info[UIImagePickerControllerOriginalImage];
    [picker dismissViewControllerAnimated:YES completion:^{
        if(!image||image.size.width<=0||image.size.height<=0||self.busy||!ProfileAccountMatches(self.slot))return;
        CGFloat side=MIN(640,MIN(image.size.width,image.size.height));CGFloat scale=MAX(side/image.size.width,side/image.size.height);
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(side,side),YES,1);[[UIColor whiteColor] setFill];UIRectFill(CGRectMake(0,0,side,side));[image drawInRect:CGRectMake((side-image.size.width*scale)/2,(side-image.size.height*scale)/2,image.size.width*scale,image.size.height*scale)];UIImage *square=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();
        NSData *jpeg=square?UIImageJPEGRepresentation(square,0.82):nil;
        if(!jpeg.length||jpeg.length>512*1024){self.status=@"Image preparation failed or image too large.";[self.tableView reloadData];return;}[self changePhoto:jpeg deleteID:nil];
    }];
}
- (void)changePhoto:(NSData *)jpeg deleteID:(NSNumber *)deleteID { [self mutatePhoto:jpeg target:deleteID makeMain:NO]; }
- (void)mutatePhoto:(NSData *)jpeg target:(NSNumber *)deleteID makeMain:(BOOL)makeMain {
    if(self.busy||self.galleryLoading||!ProfileAccountMatches(self.slot)||!self.uid.unsignedLongLongValue||(!jpeg.length&&!deleteID.unsignedLongLongValue))return;
    self.busy=YES;self.navigationItem.rightBarButtonItem.enabled=NO;self.status=jpeg?@"Uploading photo…":(makeMain?@"Setting main photo…":@"Deleting photo…");[self.tableView reloadData];
    NSString *slot=self.slot;NSNumber *uid=self.uid;
    dispatch_async(TGNetworkQueue(), ^{@autoreleasepool {
        TGAuthKey auth={0};TGRPCClient client={0};int64_t offset=0;int fd=-1;BOOL sent=NO,confirmed=NO;NSString *error=nil;
        NSMutableDictionary *result=[NSMutableDictionary dictionaryWithObject:uid forKey:@"expectedID"];
        NSMutableData *request=[NSMutableData dataWithLength:TG_PHOTO_PART+128];TLWriter w;uint64_t fileID=0;
        if(!ProfileAccountMatches(slot)||tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){error=@"Account session unavailable.";goto finish;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset)){error=@"Connection unavailable.";goto finish;}tg_auth_clear(&auth);
        tl_writer_init(&w,request.mutableBytes,request.length);if(!TGProfileWriteGet(&w)||!tg_rpc_call(&client,request.bytes,w.offset,ProfileDecodeFull,(__bridge void *)result)){error=ProfileRPCError(&client);goto finish;}
        if(jpeg){
            if(SecRandomCopyBytes(kSecRandomDefault,sizeof(fileID),(uint8_t *)&fileID)!=0||!fileID){error=@"Random file ID failed.";goto finish;}
            unsigned char md[CC_MD5_DIGEST_LENGTH];char hex[33];CC_MD5(jpeg.bytes,(CC_LONG)jpeg.length,md);for(unsigned i=0;i<16;i++)snprintf(hex+2*i,3,"%02x",md[i]);
            uint32_t parts=(uint32_t)((jpeg.length+TG_PHOTO_PART-1)/TG_PHOTO_PART);
            for(uint32_t i=0;i<parts;i++){
                if(!ProfileAccountMatches(slot)){error=@"Account changed.";goto finish;}
                NSUInteger start=(NSUInteger)i*TG_PHOTO_PART,len=MIN((NSUInteger)TG_PHOTO_PART,jpeg.length-start);tl_writer_init(&w,request.mutableBytes,request.length);
                if(!TGPhotoWritePart(&w,fileID,i,(const uint8_t *)jpeg.bytes+start,len)||!tg_rpc_call(&client,request.bytes,w.offset,PhotoBool,NULL)){error=ProfileRPCError(&client);goto finish;}
                dispatch_async(dispatch_get_main_queue(), ^{if(ProfileAccountMatches(slot)&&self.busy){self.status=[NSString stringWithFormat:@"Uploading photo… %u%%",(unsigned)((i+1)*100/parts)];[self.tableView reloadData];}});
            }
            if(!ProfileAccountMatches(slot)){error=@"Account changed.";goto finish;}
            tl_writer_init(&w,request.mutableBytes,request.length);if(!TGPhotoWriteUpload(&w,fileID,parts,hex)){error=@"Invalid upload request.";goto finish;}sent=YES;
            if(!tg_rpc_call(&client,request.bytes,w.offset,PhotoUploaded,(__bridge void *)uid)){error=ProfileRPCError(&client);goto finish;}confirmed=YES;
        }else{
            result[@"photoID"]=deleteID;
            for(uint32_t page=0;page<200;){
                if(!ProfileAccountMatches(slot)){error=@"Account changed.";goto finish;}
                tl_writer_init(&w,request.mutableBytes,request.length);
                if(!TGPhotoWritePage(&w,page,5)||!tg_rpc_call(&client,request.bytes,w.offset,PhotoList,(__bridge void *)result)){error=ProfileRPCError(&client);goto finish;}
                if(result[@"target"]||![result[@"more"] boolValue])break;
                uint32_t got=[result[@"received"] unsignedIntValue];if(!got||got>5)break;page+=got;
            }
            NSDictionary *target=result[@"target"];NSData *ref=target[@"file_reference"];if(!target||![ref isKindOfClass:[NSData class]]||!target[@"access_hash"]){error=@"Could not verify selected photo reference. Refresh and retry.";goto finish;}
            if(!ProfileAccountMatches(slot)){error=@"Account changed.";goto finish;}
            tl_writer_init(&w,request.mutableBytes,request.length);if(!(makeMain?TGPhotoWriteMain(&w,deleteID.unsignedLongLongValue,[target[@"access_hash"] unsignedLongLongValue],ref.bytes,ref.length):TGPhotoWriteDelete(&w,deleteID.unsignedLongLongValue,[target[@"access_hash"] unsignedLongLongValue],ref.bytes,ref.length))){error=@"Invalid photo management request.";goto finish;}sent=YES;
            if(!(makeMain?tg_rpc_call(&client,request.bytes,w.offset,PhotoUploaded,(__bridge void *)uid):tg_rpc_call(&client,request.bytes,w.offset,PhotoDeleted,(__bridge void *)deleteID))){error=ProfileRPCError(&client);goto finish;}confirmed=YES;
        }
        [result removeObjectForKey:@"values"];[result removeObjectForKey:@"photoID"];
        tl_writer_init(&w,request.mutableBytes,request.length);if(!TGProfileWriteGet(&w)||!tg_rpc_call(&client,request.bytes,w.offset,ProfileDecodeFull,(__bridge void *)result))error=ProfileRPCError(&client);
    finish:
        if(client.usable&&ProfileAccountMatches(slot))tg_rpc_persist(&client);TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(), ^{self.busy=NO;self.navigationItem.rightBarButtonItem.enabled=YES;if(!ProfileAccountMatches(slot)){self.values=nil;self.photoID=nil;self.gallery=@[];[self showGalleryPhoto];self.status=@"Account changed.";}else{self.values=result[@"values"];self.photoID=error&&!jpeg?nil:result[@"photoID"];self.status=error?(confirmed?[@"Photo changed; refresh failed: " stringByAppendingString:error]:(sent?[@"Result uncertain; refresh before retry: " stringByAppendingString:error]:error)):(jpeg?@"Profile photo uploaded.":(makeMain?@"Main photo updated.":@"Photo deleted."));if(sent&&self.onChange)self.onChange();if(self.values)[self loadGallery:YES];else {self.gallery=@[];self.galleryIndex=0;self.galleryMore=NO;[self showGalleryPhoto];}}[self.tableView reloadData];});
    }});
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t{return 2;}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{return s?3:4;}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s{return s?@"Profile photo":@"Personal information";}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s{return s?@"Deleting the current photo may reveal an older profile photo.":self.status;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"profileField"];if(!c)c=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"profileField"];TGThemeCell(c);
    BOOL enabled=!self.busy&&!self.galleryLoading&&self.values.count==4&&(!p.section||(p.row==0&&[UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary])||(p.row==1&&[UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera])||(p.row==2&&self.photoID.unsignedLongLongValue)); c.textLabel.text=p.section?@[@"Choose Profile Photo",@"Take Photo",@"Delete Current Photo"][p.row]:@[@"First name",@"Last name",@"Bio",@"Username"][p.row];
    NSString *v=(!p.section&&self.values.count==4)?self.values[p.row]:nil;
    c.detailTextLabel.text=p.section?(enabled?nil:@"Unavailable"):(v.length?v:(self.values?@"Not set":@"—"));c.detailTextLabel.numberOfLines=2;
    c.textLabel.textColor=enabled?TGThemeColor(@"text"):TGThemeColor(@"secondary");c.accessoryType=enabled?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;c.selectionStyle=enabled?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];if(self.busy||self.galleryLoading||self.tg105Partial||self.values.count!=4||!ProfileAccountMatches(self.slot))return;
    if(p.section){if(p.row==2){if(!self.photoID.unsignedLongLongValue)return;NSNumber *target=self.photoID;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Delete current photo?" message:@"This removes the current photo from Telegram. An older photo may become visible." preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Delete" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){[self changePhoto:nil deleteID:target];}]];[self presentViewController:a animated:YES completion:nil];}else [self pickPhoto:p.row==0?UIImagePickerControllerSourceTypePhotoLibrary:UIImagePickerControllerSourceTypeCamera];return;}
    if(p.row==3){
        TG92UsernameEditor *editor=[TG92UsernameEditor new];editor.slot=self.slot;editor.uid=self.uid;editor.original=self.values[3];__weak TGProfileEditController *w=self;
        editor.saved=^(NSString *username){TGProfileEditController *owner=w;if(!owner||!ProfileAccountMatches(owner.slot)||owner.values.count!=4)return;NSMutableArray *values=[owner.values mutableCopy];values[3]=username?:@"";owner.values=values;owner.status=@"Username saved.";[owner.tableView reloadData];if(owner.onChange)owner.onChange();};
        [self.navigationController pushViewController:editor animated:TGThemeMotion()];return;
    }
    NSInteger f=p.row;NSString *old=self.values[f];NSString *title=@[@"First name",@"Last name",@"Bio"][f];
    TG81Form *editor=[TG81Form new];editor.kind=f==2?TG81EditDescription:TG82GenericInput;editor.customTitle=title;editor.inputLabel=[title uppercaseString];editor.inputPlaceholder=title;editor.inputMaxLength=64;editor.inputRequiresValue=f==0;editor.initialValue=old;editor.slot=self.slot;__weak TGProfileEditController *w=self;
    editor.submit=^(TG81Form *form,NSString *name,NSString *about,BOOL group){(void)group;TGProfileEditController *owner=w;NSString *value=f==2?about:name;if(!owner||!ProfileAccountMatches(owner.slot))return;if([old isEqual:value]){[form.navigationController popViewControllerAnimated:TGThemeMotion()];return;}[form.navigationController popViewControllerAnimated:NO];dispatch_async(dispatch_get_main_queue(),^{if(ProfileAccountMatches(owner.slot))[owner requestField:f value:value];});};
    [self.navigationController pushViewController:editor animated:TGThemeMotion()];
}
@end
