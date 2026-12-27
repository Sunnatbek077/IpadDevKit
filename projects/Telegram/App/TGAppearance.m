#import "TGAppearance.h"
#include <math.h>
#import <CoreImage/CoreImage.h>
#import <ImageIO/ImageIO.h>
#import <QuartzCore/QuartzCore.h>
static NSDictionary *palette;
static NSUInteger themeRevision;
static UIImage *searchBarImage, *searchFieldImage;
NSUInteger TGThemeRevision(void);
static NSInteger mode, accent, background, corners;
static CGFloat fontSize, radius, spacing, density, scale, sidebar;
static BOOL square, fps, motion, opaque;
static NSTimer *nightTimer;
static NSMutableDictionary *wallCache;
static NSString *K(NSString *k){return [@"TGAppearance." stringByAppendingString:k];}
static NSUserDefaults *D(void){return [NSUserDefaults standardUserDefaults];}
static CGFloat N(NSString *key, CGFloat fallback, CGFloat lo, CGFloat hi){id v=[D() objectForKey:K(key)];return [v isKindOfClass:[NSNumber class]]?MAX(lo,MIN(hi,[v doubleValue])):fallback;}
static NSInteger EffectiveMode(void){NSInteger m=N(@"mode",0,0,2);if(![D() boolForKey:K(@"auto")])return m;NSInteger h=[[NSCalendar currentCalendar] components:NSCalendarUnitHour fromDate:[NSDate date]].hour;NSInteger start=N(@"nightStart",22,0,23),end=N(@"nightEnd",7,0,23);return (start>end?(h>=start||h<end):(h>=start&&h<end))?2:0;}

static UIColor *RGB(unsigned n){return [UIColor colorWithRed:((n>>16)&255)/255.0 green:((n>>8)&255)/255.0 blue:(n&255)/255.0 alpha:1];}
static void Load(void){
 ++themeRevision; searchBarImage=nil; searchFieldImage=nil;
 NSUserDefaults *d=[NSUserDefaults standardUserDefaults];
 mode=EffectiveMode(); accent=MAX(0,MIN(6,[d integerForKey:@"TGAppearance.accent"])); background=MAX(0,MIN(3,[d integerForKey:@"TGAppearance.background"])); corners=MAX(0,MIN(2,[d integerForKey:@"TGAppearance.corners"]));
 fontSize=[d objectForKey:@"TGAppearance.font"]?MAX(12,MIN(24,[d doubleForKey:@"TGAppearance.font"])):16;
 radius=N(@"radius",corners==1?5:corners==2?20:13,0,24); spacing=N(@"spacing",0,-3,12);density=N(@"density",76,68,94);scale=N(@"scale",1,.9,1.2);sidebar=N(@"sidebar",390,300,450);square=[d boolForKey:K(@"square")];fps=(N(@"fps",1,0,1)!=0.0);motion=! [d boolForKey:K(@"reduceMotion")];opaque=[d boolForKey:K(@"opaque")];
 unsigned accents[]={0x2991d9,0x26864c,0x9060d0,0xcf4358,0xb66b13,0x16858b,0x687582};
 unsigned lightBackground[]={0xe6edf2,0xe0e9dc,0xe9e0ed,0xf0e4d7}; unsigned darkBackground[]={mode==2?0x090909:0x17212b,0x18271e,0x271e30,0x30251c};
 palette=@{@"surface":RGB(mode==2?0x151515:mode?0x242f3d:0xffffff),@"group":RGB(mode==2?0x090909:mode?0x17212b:0xf2f2f2),@"text":RGB(mode?0xf3f4f5:0x000000),@"secondary":RGB(mode?0xb6c1cc:0x777777),@"accent":RGB(mode&&accent==0?0x65b8ff:accents[accent]),@"chat":RGB(mode?darkBackground[background]:lightBackground[background]),@"incoming":RGB(mode==2?0x222222:mode?0x253443:0xffffff),@"outgoing":RGB(mode==2?0x193e59:mode?0x31536e:0xd9f2cc),@"pressed":RGB(mode?0x394653:0xe6e6e6),@"selection":RGB(mode==2?0x24445a:mode?0x34536d:0x2991d9),@"media":RGB(mode==2?0x222222:mode?0x344250:0xd9d9d9),@"disabled":RGB(mode?0x84909b:0x888888),@"danger":RGB(mode?0xff777c:0xd52c36)};
 NSMutableDictionary *custom=[palette mutableCopy]; NSDictionary *over=[d dictionaryForKey:K(mode?@"customDark":@"customLight")];for(NSString *role in palette){id value=over[role];if([value isKindOfClass:[NSNumber class]]&&[value unsignedLongLongValue]<=0xffffff)custom[role]=RGB([value unsignedIntValue]);}NSInteger out=N(@"outgoing",0,0,7);if(out)custom[@"outgoing"]=RGB(accents[out-1]);palette=[custom copy];
}
static void Ensure(void){if(!palette)Load();}
NSUInteger TGThemeRevision(void){Ensure();return themeRevision;}
UIColor *TGThemeColor(NSString *role){Ensure();return palette[role];}
CGFloat TGThemeFontSize(void){Ensure();return fontSize;}
CGFloat TGThemeRadius(void){Ensure();return radius;}
CGFloat TGThemeSpacing(void){Ensure();return spacing;}
CGFloat TGThemeDensity(void){Ensure();return density;}
CGFloat TGThemeInterfaceScale(void){Ensure();return scale;}
BOOL TGThemeSquareAvatar(void){Ensure();return square;}
BOOL TGThemeFPS(void){Ensure();return fps;}
BOOL TGThemeMotion(void){Ensure();return motion;}
@interface UIViewController (TGAppearanceRefresh)
- (void)tgApplyAppearance;
@end
BOOL TGThemeIsDark(void){Ensure();return mode!=0;}
static void ThemeBar(UINavigationBar *b){if(!b)return; if(opaque)b.translucent=NO;else b.translucent=YES;b.barStyle=TGThemeIsDark()?UIBarStyleBlack:UIBarStyleDefault;b.barTintColor=TGThemeColor(@"surface");b.tintColor=TGThemeColor(@"accent");b.titleTextAttributes=@{NSForegroundColorAttributeName:TGThemeColor(@"text"),NSFontAttributeName:[UIFont boldSystemFontOfSize:17*scale]};}
void TGThemeApplyChrome(UIViewController *c){if(!c)return;ThemeBar(c.navigationController.navigationBar);if([c isKindOfClass:[UINavigationController class]])ThemeBar(((UINavigationController *)c).navigationBar);if(c.isViewLoaded)c.view.tintColor=TGThemeColor(@"accent");}
void TGThemeField(UITextField *f){if(!f)return;f.textColor=TGThemeColor(@"text");f.backgroundColor=TGThemeColor(@"surface");f.tintColor=TGThemeColor(@"accent");UIKeyboardAppearance k=TGThemeIsDark()?UIKeyboardAppearanceDark:UIKeyboardAppearanceDefault;if(f.keyboardAppearance!=k){f.keyboardAppearance=k;if(f.isFirstResponder)[f reloadInputViews];}if(f.placeholder.length)f.attributedPlaceholder=[[NSAttributedString alloc]initWithString:f.placeholder attributes:@{NSForegroundColorAttributeName:TGThemeColor(@"secondary")}];}
// Explicit images for both light and dark prevent stale UIKit search backgrounds.
static UIImage *SearchImage(UIColor *color, BOOL rounded){
 UIGraphicsBeginImageContextWithOptions(CGSizeMake(24,24),NO,0);
 [color setFill];
 if(rounded)[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,0,24,24) cornerRadius:6] fill];
 else UIRectFill(CGRectMake(0,0,24,24));
 UIImage *image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();
 return [image resizableImageWithCapInsets:UIEdgeInsetsMake(8,8,8,8)];
}
static void SearchFields(UIView *v){
 if([v isKindOfClass:[UITextField class]]){
  UITextField *f=(UITextField *)v;TGThemeField(f);
  f.backgroundColor=[UIColor clearColor];
  f.borderStyle=UITextBorderStyleNone;
  f.background=searchFieldImage;
  f.disabledBackground=f.background;
  return;
 }
 for(UIView *child in v.subviews)SearchFields(child);
}
void TGThemeSearch(UISearchBar *s){
 if(![s isKindOfClass:[UISearchBar class]])return;
 s.barStyle=TGThemeIsDark()?UIBarStyleBlack:UIBarStyleDefault;
 s.translucent=NO;s.barTintColor=TGThemeColor(@"group");
 s.backgroundColor=TGThemeColor(@"group");s.tintColor=TGThemeColor(@"accent");
 s.keyboardAppearance=TGThemeIsDark()?UIKeyboardAppearanceDark:UIKeyboardAppearanceDefault;
 if(!searchBarImage)searchBarImage=SearchImage(TGThemeColor(@"group"),NO);
 if(!searchFieldImage)searchFieldImage=SearchImage(TGThemeColor(@"surface"),YES);
 UIImage *bar=searchBarImage, *field=searchFieldImage;
 [s setBackgroundImage:bar];
 [s setBackgroundImage:bar forBarPosition:UIBarPositionAny barMetrics:UIBarMetricsDefault];
 [s setBackgroundImage:bar forBarPosition:UIBarPositionAny barMetrics:UIBarMetricsCompact];
 [s setSearchFieldBackgroundImage:field forState:UIControlStateNormal];
 [s setSearchFieldBackgroundImage:field forState:UIControlStateHighlighted];
 [s setSearchFieldBackgroundImage:field forState:UIControlStateDisabled];
 [s layoutIfNeeded];SearchFields(s);
}
void TGThemeHeader(UIView *v){if([v isKindOfClass:[UITableViewHeaderFooterView class]]){UITableViewHeaderFooterView *h=(UITableViewHeaderFooterView *)v;h.textLabel.textColor=TGThemeColor(@"secondary");h.detailTextLabel.textColor=TGThemeColor(@"secondary");}}
void TGThemeTable(UITableView *t){if(!t)return;t.backgroundColor=TGThemeColor(t.style==UITableViewStyleGrouped?@"group":@"surface");t.separatorColor=TGThemeColor(@"pressed");t.indicatorStyle=TGThemeIsDark()?UIScrollViewIndicatorStyleWhite:UIScrollViewIndicatorStyleDefault;for(NSInteger i=0;i<t.numberOfSections;i++){TGThemeHeader([t headerViewForSection:i]);TGThemeHeader([t footerViewForSection:i]);}}
void TGThemeCell(UITableViewCell *c){if(!c)return;c.backgroundColor=TGThemeColor(@"surface");c.textLabel.font=[UIFont systemFontOfSize:17*scale];c.detailTextLabel.font=[UIFont systemFontOfSize:15*scale];c.textLabel.textColor=TGThemeColor(@"text");c.detailTextLabel.textColor=TGThemeColor(@"secondary");c.tintColor=TGThemeColor(@"accent");if(!c.selectedBackgroundView)c.selectedBackgroundView=[UIView new];c.selectedBackgroundView.backgroundColor=TGThemeColor(@"pressed");c.textLabel.highlightedTextColor=TGThemeColor(@"text");c.detailTextLabel.highlightedTextColor=TGThemeColor(@"secondary");}
static void ApplyController(UIViewController *c,NSMutableSet *seen){if(!c||[seen containsObject:c])return;[seen addObject:c];
 TGThemeApplyChrome(c);
 if([c isKindOfClass:[UITabBarController class]]){UITabBar *b=((UITabBarController *)c).tabBar;if(opaque)b.translucent=NO;else b.translucent=YES;b.barStyle=mode?UIBarStyleBlack:UIBarStyleDefault;b.barTintColor=TGThemeColor(@"surface");b.tintColor=TGThemeColor(@"accent");for(UIViewController *child in ((UITabBarController *)c).viewControllers)ApplyController(child,seen);}
 if([c isKindOfClass:[UISplitViewController class]]){UISplitViewController *sp=(id)c;sp.maximumPrimaryColumnWidth=sidebar;sp.minimumPrimaryColumnWidth=MIN(300,sidebar);sp.preferredPrimaryColumnWidthFraction=sidebar/MAX(768,CGRectGetWidth([UIScreen mainScreen].bounds));for(UIViewController *child in sp.viewControllers)ApplyController(child,seen);}
 if([c isKindOfClass:[UINavigationController class]])for(UIViewController *child in ((UINavigationController *)c).viewControllers)ApplyController(child,seen);
 if(c.isViewLoaded&&[c respondsToSelector:@selector(tgApplyAppearance)])[c tgApplyAppearance];
 for(UIViewController *child in c.childViewControllers)ApplyController(child,seen);
 ApplyController(c.presentedViewController,seen);
}
@interface TGAppearanceClock : NSObject
+ (void)tick:(NSTimer *)timer;
@end
@implementation TGAppearanceClock
+ (void)tick:(NSTimer *)timer{if(mode!=EffectiveMode()){[wallCache removeAllObjects];Load();TGThemeApply();}}
@end
void TGThemeApply(void){Ensure();if(!nightTimer)nightTimer=[NSTimer scheduledTimerWithTimeInterval:30 target:[TGAppearanceClock class] selector:@selector(tick:) userInfo:nil repeats:YES];UIApplication *a=[UIApplication sharedApplication];[a setStatusBarStyle:mode?UIStatusBarStyleLightContent:UIStatusBarStyleDefault animated:NO];NSMutableSet *seen=[NSMutableSet set];for(UIWindow *w in a.windows){if(!w.rootViewController)continue;w.tintColor=TGThemeColor(@"accent");ApplyController(w.rootViewController,seen);}}
// Wallpaper settings are local to the installation. Images are bounded before decoding.
static NSString *WallSlot(void){return mode?@"wallDark":@"wallLight";}
static NSString *PhotoPath(NSString *slot){NSString *dir=[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES) firstObject];return [dir stringByAppendingPathComponent:[slot stringByAppendingString:@".jpg"]];}
static UIImage *WallImage(NSString *slot,NSInteger kind){
 if(kind==0)return nil;
 if(!wallCache)wallCache=[NSMutableDictionary dictionary];NSString *key=[NSString stringWithFormat:@"%@:%ld:%ld",slot,(long)kind,(long)mode];UIImage *cached=wallCache[key];if(cached)return cached;
 UIImage *photo=nil;if(kind==3){photo=[UIImage imageWithContentsOfFile:PhotoPath(slot)];if(!photo)return nil;}
 CGSize size=CGSizeMake(768,768); if(photo){CGFloat factor=MIN(1,768/MAX(photo.size.width,photo.size.height));size=CGSizeMake(MAX(1,photo.size.width*factor),MAX(1,photo.size.height*factor));}
 UIGraphicsBeginImageContextWithOptions(size,YES,1);CGContextRef ctx=UIGraphicsGetCurrentContext();[TGThemeColor(@"chat") setFill];UIRectFill((CGRect){CGPointZero,size});
 if(kind==1){CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();NSArray *colors=@[(__bridge id)TGThemeColor(@"chat").CGColor,(__bridge id)TGThemeColor(@"outgoing").CGColor];CGGradientRef g=CGGradientCreateWithColors(cs,(__bridge CFArrayRef)colors,NULL);CGContextDrawLinearGradient(ctx,g,CGPointZero,CGPointMake(size.width,size.height),0);CGGradientRelease(g);CGColorSpaceRelease(cs);}
 if(kind==2){[[TGThemeColor(@"secondary") colorWithAlphaComponent:.16] setStroke];for(int y=12;y<768;y+=40)for(int x=12;x<768;x+=40){UIBezierPath *b=[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x+(y%80?8:0),y,14,14) cornerRadius:4];[b stroke];}}
 if(photo)[photo drawInRect:(CGRect){CGPointZero,size}];CGFloat brightness=N(@"brightness",1,.2,1);[[UIColor colorWithWhite:0 alpha:1-brightness] setFill];UIRectFill((CGRect){CGPointZero,size});UIImage *result=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();
 // CPU blur, precomputed once per setting change, never per frame.
 CGFloat blur=N(@"blur",0,0,12);if(blur>0){CIImage *input=[[CIImage alloc]initWithCGImage:result.CGImage];CIFilter *filter=[CIFilter filterWithName:@"CIGaussianBlur"];[filter setValue:input forKey:kCIInputImageKey];[filter setValue:@(blur) forKey:kCIInputRadiusKey];CIContext *ci=[CIContext contextWithOptions:@{kCIContextUseSoftwareRenderer:@YES}];CGImageRef cg=[ci createCGImage:filter.outputImage fromRect:input.extent];if(cg){result=[UIImage imageWithCGImage:cg];CGImageRelease(cg);}}
 if(result){if(wallCache.count>=6)[wallCache removeAllObjects];wallCache[key]=result;}return result;
}
static NSInteger WallKind(NSString *slot){return N(slot,0,0,3);}
void TGThemeWallpaper(UITableView *table,NSString *peer){if(!table)return;NSString *slot=WallSlot();NSInteger kind=WallKind(slot);NSDictionary *peers=[D() dictionaryForKey:K(@"peerWalls")];NSNumber *v=peer?peers[peer]:nil;if(v){kind=v.integerValue; if(kind==3)kind=0;}UIImage *image=WallImage(slot,kind);if(image){UIImageView *iv=[table.backgroundView isKindOfClass:[UIImageView class]]?(UIImageView *)table.backgroundView:nil;if(!iv){iv=[[UIImageView alloc]initWithImage:image];iv.contentMode=UIViewContentModeScaleAspectFill;iv.clipsToBounds=YES;table.backgroundView=iv;}else if(iv.image!=image)iv.image=image;}else table.backgroundView=nil;}
void TGThemeConversationCanvas(UIView *view, UITableView *table, NSString *peer){
 UIColor *color=TGThemeColor(@"chat"); view.backgroundColor=color; table.backgroundColor=color;
 table.indicatorStyle=TGThemeIsDark()?UIScrollViewIndicatorStyleWhite:UIScrollViewIndicatorStyleDefault;
 TGThemeWallpaper(table,peer);
}
static void Changed(void){[wallCache removeAllObjects];Load();TGThemeApply();}
// App-owned picker: no reliance on UIAlertController's private view hierarchy.
@interface TGThemeChoiceController : UITableViewController
@property(nonatomic,copy) NSArray *names;
@property(nonatomic,copy) NSArray *swatches;
@property(nonatomic) NSInteger selectedIndex;
@property(nonatomic,copy) void (^choice)(NSInteger);
@end
@implementation TGThemeChoiceController
- (void)viewDidLoad {
 [super viewDidLoad];
 self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancelChoice)];
 self.tableView.rowHeight=48;
 [self tgApplyAppearance];
}
- (void)tgApplyAppearance { TGThemeApplyChrome(self); self.view.backgroundColor=TGThemeColor(@"surface"); TGThemeTable(self.tableView); [self.tableView reloadData]; }
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return self.names.count; }
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
 UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
 TGThemeCell(cell); cell.textLabel.text=self.names[path.row];
 if(path.row<self.swatches.count) {
  id color=self.swatches[path.row];
  if([color isKindOfClass:[UIColor class]]) {
   UIView *dot=[[UIView alloc] initWithFrame:CGRectMake(0,0,28,28)]; dot.backgroundColor=color; dot.layer.cornerRadius=14;
   dot.layer.borderWidth=1; dot.layer.borderColor=TGThemeColor(@"secondary").CGColor;
   UIGraphicsBeginImageContextWithOptions(dot.bounds.size,NO,0); [dot.layer renderInContext:UIGraphicsGetCurrentContext()]; cell.imageView.image=UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext();
  }
 }
 if(path.row==self.selectedIndex)cell.accessoryType=UITableViewCellAccessoryCheckmark;
 return cell;
}
- (void)cancelChoice { self.choice=nil; [self dismissViewControllerAnimated:TGThemeMotion() completion:nil]; }
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
 void (^callback)(NSInteger)=[self.choice copy]; if(!callback)return; self.choice=nil; self.tableView.userInteractionEnabled=NO;
 NSInteger index=path.row; [self dismissViewControllerAnimated:TGThemeMotion() completion:^{callback(index);}];
}
@end
static void ThemeChoose(UIViewController *owner,NSString *title,NSArray *names,NSArray *swatches,NSInteger selected,void (^callback)(NSInteger)) {
 if(!owner||owner.presentedViewController)return;
 TGThemeChoiceController *picker=[[TGThemeChoiceController alloc] initWithStyle:UITableViewStylePlain];
 picker.title=title; picker.names=names; picker.swatches=swatches; picker.selectedIndex=selected; picker.choice=callback;
 UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:picker];
 nav.modalPresentationStyle=UIModalPresentationFormSheet; nav.preferredContentSize=CGSizeMake(360,MIN(600,44+48*names.count));
 TGThemeApplyChrome(nav); [owner presentViewController:nav animated:TGThemeMotion() completion:nil];
}
void TGThemeChooseChatWallpaper(UIViewController *owner,NSString *peer){
 if(!peer.length)return;
 NSNumber *current=[D() dictionaryForKey:K(@"peerWalls")][peer];
 ThemeChoose(owner,@"Chat Wallpaper",@[@"Solid",@"Gradient",@"Pattern",@"Use Global"],nil,current?current.integerValue:3,^(NSInteger i){
 NSMutableDictionary *dict=[[D() dictionaryForKey:K(@"peerWalls")] mutableCopy]?:[NSMutableDictionary dictionary];if(i==3)[dict removeObjectForKey:peer];else dict[peer]=@(i);[D() setObject:dict forKey:K(@"peerWalls")];Changed();});
}

@interface TGAppearanceController () <UIImagePickerControllerDelegate,UINavigationControllerDelegate,UIDocumentPickerDelegate>
@property(nonatomic,copy) NSString *photoSlot;
@end
static NSArray *Rows(void){return @[
 @[@"Classic",@"Dark",@"Night"],@[@"Blue",@"Green",@"Purple",@"Red",@"Orange",@"Teal",@"Graphite"],@[@"Message Text Size",@"Bubble Radius",@"Message Spacing",@"Outgoing Color"],@[@"Solid",@"Gradient",@"Pattern",@"Choose Photo",@"Brightness",@"Blur"],@[@"Chat List Density",@"Rounded Square Avatars",@"Interface Text Size",@"Sidebar Width"],@[@"Auto Night Mode",@"Night Starts",@"Night Ends",@"Reduce Motion",@"Reduce Transparency",@"FPS Counter"],@[@"Edit Theme Colors",@"Export Theme JSON",@"Import Theme JSON"],@[@"Live Preview"],@[@"Reset Appearance"]];}
@implementation TGAppearanceController
- (void)viewDidLoad{[super viewDidLoad];self.title=@"Appearance";[self tgApplyAppearance];}
- (void)tgApplyAppearance{TGThemeApplyChrome(self);TGThemeTable(self.tableView);[self.tableView reloadData];}
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t{return Rows().count;}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{return [Rows()[s] count];}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s{return @[@"Color Theme",@"Accent",@"Messages",@"Wallpaper (current theme)",@"Interface",@"Adaptive Appearance",@"Theme Studio",@"Preview",@""][s];}
- (NSString *)sliderKey:(NSIndexPath *)p{NSInteger s=p.section,r=p.row;if(s==2&&r<3)return @[@"font",@"radius",@"spacing"][r];if(s==3&&r>=4)return @[@"brightness",@"blur"][r-4];if(s==4&&r!=1)return r==0?@"density":r==2?@"scale":@"sidebar";if(s==5&&(r==1||r==2))return r==1?@"nightStart":@"nightEnd";return nil;}
- (NSString *)toggleKey:(NSIndexPath *)p{if(p.section==4&&p.row==1)return @"square";if(p.section==5){if(p.row==0)return @"auto";if(p.row>=3)return @[@"reduceMotion",@"opaque",@"fps"][p.row-3];}return nil;}
- (NSArray *)range:(NSString *)key{return @{@"font":@[@12,@24,@16],@"radius":@[@0,@24,@13],@"spacing":@[@-3,@12,@0],@"brightness":@[@.2,@1,@1],@"blur":@[@0,@12,@0],@"density":@[@68,@94,@76],@"scale":@[@.9,@1.2,@1],@"sidebar":@[@300,@450,@390],@"nightStart":@[@0,@23,@22],@"nightEnd":@[@0,@23,@7]}[key];}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{UITableViewCell *c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];TGThemeCell(c);c.textLabel.text=Rows()[p.section][p.row];NSString *key=[self sliderKey:p],*toggle=[self toggleKey:p];if(key){NSArray *a=[self range:key];UISlider *sl=[[UISlider alloc]initWithFrame:CGRectMake(0,0,145,32)];sl.minimumValue=[a[0] floatValue];sl.maximumValue=[a[1] floatValue];sl.value=N(key,[a[2] floatValue],sl.minimumValue,sl.maximumValue);sl.continuous=NO;sl.accessibilityIdentifier=key;[sl addTarget:self action:@selector(slider:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sl;c.textLabel.text=[NSString stringWithFormat:@"%@ (%.2g)",c.textLabel.text,sl.value];c.selectionStyle=UITableViewCellSelectionStyleNone;}else if(toggle){UISwitch *sw=[UISwitch new];sw.on=(N(toggle,[toggle isEqual:@"fps"],0,1)!=0.0);sw.accessibilityIdentifier=toggle;[sw addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}else if((p.section==0&&p.row==mode)||(p.section==1&&p.row==accent)||(p.section==3&&p.row==WallKind(WallSlot())))c.accessoryType=UITableViewCellAccessoryCheckmark;
 if(p.section==7){c.textLabel.text=nil;c.backgroundColor=TGThemeColor(@"chat");UIImage *im=WallImage(WallSlot(),WallKind(WallSlot()));if(im){UIImageView *iv=[[UIImageView alloc]initWithImage:im];iv.contentMode=UIViewContentModeScaleAspectFill;iv.clipsToBounds=YES;c.backgroundView=iv;}for(int i=0;i<2;i++){UILabel *l=[[UILabel alloc]initWithFrame:CGRectMake(12+i*30,8+i*48,240,40)];l.text=i?@" Telegram Legacy":@" Hello!";l.font=[UIFont systemFontOfSize:fontSize];l.textColor=TGThemeColor(@"text");l.backgroundColor=TGThemeColor(i?@"outgoing":@"incoming");l.layer.cornerRadius=radius;l.clipsToBounds=YES;[c.contentView addSubview:l];}c.selectionStyle=UITableViewCellSelectionStyleNone;}if(p.section==8)c.textLabel.textColor=TGThemeColor(@"danger");return c;}
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)p{return p.section==7?108:48;}
- (void)slider:(UISlider *)s{NSString *key=s.accessibilityIdentifier;CGFloat v=s.value;if(![@[@"scale",@"brightness"] containsObject:key])v=round(v);[D() setDouble:v forKey:K(key)];Changed();}
- (void)toggle:(UISwitch *)s{[D() setBool:s.on forKey:K(s.accessibilityIdentifier)];Changed();}
- (void)choosePhoto{self.photoSlot=WallSlot();if(![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary])return;UIImagePickerController *p=[UIImagePickerController new];p.sourceType=UIImagePickerControllerSourceTypePhotoLibrary;p.delegate=self;p.modalPresentationStyle=UIModalPresentationFormSheet;[self presentViewController:p animated:TGThemeMotion() completion:nil];}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)p{[p dismissViewControllerAnimated:TGThemeMotion() completion:nil];}
- (void)imagePickerController:(UIImagePickerController *)p didFinishPickingMediaWithInfo:(NSDictionary *)info{UIImage *im=info[UIImagePickerControllerOriginalImage];if(im){CGFloat factor=MIN(1,1024/MAX(im.size.width,im.size.height));CGSize sz=CGSizeMake(MAX(1,im.size.width*factor),MAX(1,im.size.height*factor));UIGraphicsBeginImageContextWithOptions(sz,YES,1);[im drawInRect:(CGRect){CGPointZero,sz}];NSData *data=UIImageJPEGRepresentation(UIGraphicsGetImageFromCurrentImageContext(),.85);UIGraphicsEndImageContext();if([data writeToFile:PhotoPath(self.photoSlot) atomically:YES]){[D() setInteger:3 forKey:K(self.photoSlot)];Changed();}}[p dismissViewControllerAnimated:TGThemeMotion() completion:nil];}
- (void)editColors{NSArray *roles=@[@"surface",@"group",@"text",@"secondary",@"accent",@"chat",@"incoming",@"outgoing",@"pressed",@"selection",@"media",@"disabled",@"danger"];NSMutableArray *colors=[NSMutableArray array];for(NSString *role in roles)[colors addObject:TGThemeColor(role)];__weak TGAppearanceController *weakSelf=self;ThemeChoose(self,@"Theme Colors",roles,colors,-1,^(NSInteger i){[weakSelf editRole:roles[i]];});}

- (void)editRole:(NSString *)role{UIAlertController *a=[UIAlertController alertControllerWithTitle:role message:@"Enter six hexadecimal RGB digits" preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"3390EC";f.autocorrectionType=UITextAutocorrectionTypeNo;}];[a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *s=[a.textFields.firstObject text];unsigned value=0;NSScanner *scanner=[NSScanner scannerWithString:s];if(s.length!=6||![scanner scanHexInt:&value]||!scanner.isAtEnd)return;NSString *key=K(mode?@"customDark":@"customLight");NSMutableDictionary *m=[[D() dictionaryForKey:key] mutableCopy]?:[NSMutableDictionary dictionary];m[role]=@(value);[D() setObject:m forKey:key];Changed();}]];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:TGThemeMotion() completion:nil];}
- (void)exportTheme{NSDictionary *obj=@{@"version":@1,@"light":[D() dictionaryForKey:K(@"customLight")]?:@{},@"dark":[D() dictionaryForKey:K(@"customDark")]?:@{}};NSData *data=[NSJSONSerialization dataWithJSONObject:obj options:NSJSONWritingPrettyPrinted error:nil];NSURL *url=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"TelegramLegacyTheme.json"]];if(![data writeToURL:url atomically:YES])return;UIActivityViewController *a=[[UIActivityViewController alloc]initWithActivityItems:@[url] applicationActivities:nil];a.popoverPresentationController.sourceView=self.view;a.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(self.view.bounds),CGRectGetMidY(self.view.bounds),1,1);[self presentViewController:a animated:TGThemeMotion() completion:nil];}
- (void)importTheme{UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc]initWithDocumentTypes:@[@"public.json",@"public.text"] inMode:UIDocumentPickerModeImport];p.delegate=self;p.modalPresentationStyle=UIModalPresentationFormSheet;[self presentViewController:p animated:TGThemeMotion() completion:nil];}
- (void)documentPicker:(UIDocumentPickerViewController *)p didPickDocumentAtURL:(NSURL *)url{NSNumber *size=nil;[url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];if(!size||size.unsignedLongLongValue>65536)return;NSData *data=[NSData dataWithContentsOfURL:url];if(!data||data.length>65536)return;id obj=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];if(![obj isKindOfClass:[NSDictionary class]]||![obj[@"version"] isEqual:@1])return;for(NSString *key in @[@"light",@"dark"]){id m=obj[key];if(![m isKindOfClass:[NSDictionary class]])return;for(id role in m){id v=m[role];if(!palette[role]||![v isKindOfClass:[NSNumber class]]||[v doubleValue]<0||[v doubleValue]>0xffffff||floor([v doubleValue])!=[v doubleValue])return;}}[D() setObject:obj[@"light"] forKey:K(@"customLight")];[D() setObject:obj[@"dark"] forKey:K(@"customDark")];Changed();}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{[t deselectRowAtIndexPath:p animated:TGThemeMotion()];NSInteger s=p.section,r=p.row;if([self sliderKey:p]||[self toggleKey:p])return;if(s==0){[D() setInteger:r forKey:K(@"mode")];[D() setBool:NO forKey:K(@"auto")];}else if(s==1)[D() setInteger:r forKey:K(@"accent")];else if(s==2&&r==3){NSArray *names=@[@"Default",@"Blue",@"Green",@"Purple",@"Red",@"Orange",@"Teal",@"Graphite"];NSArray *colors=@[[NSNull null],RGB(0x2991d9),RGB(0x26864c),RGB(0x9060d0),RGB(0xcf4358),RGB(0xb66b13),RGB(0x16858b),RGB(0x687582)];ThemeChoose(self,@"Outgoing Color",names,colors,N(@"outgoing",0,0,7),^(NSInteger i){[D() setInteger:i forKey:K(@"outgoing")];Changed();});return;}else if(s==3){if(r==3){[self choosePhoto];return;}[D() setInteger:r forKey:K(WallSlot())];}else if(s==6){if(r==0)[self editColors];if(r==1)[self exportTheme];if(r==2)[self importTheme];return;}else if(s==8){for(NSString *key in [D() dictionaryRepresentation])if([key hasPrefix:@"TGAppearance."])[D() removeObjectForKey:key];}else return;Changed();}
@end
