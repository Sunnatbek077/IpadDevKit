#import "TGContextMenu.h"
#import "TGContextMenuLayout.h"
#import "TGAppearance.h"
#import <QuartzCore/QuartzCore.h>

static UIImage *TGCMIcon(NSString *key) {
    static NSMutableDictionary *cache;static dispatch_once_t once;dispatch_once(&once,^{cache=[NSMutableDictionary new];});
    key=key?:@"info";UIImage *cached=cache[key];if(cached)return cached;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(24,24),NO,0);
    CGContextRef c=UIGraphicsGetCurrentContext();
    if(c){CGContextSetStrokeColorWithColor(c,[UIColor blackColor].CGColor);CGContextSetLineWidth(c,1.65);CGContextSetLineCap(c,kCGLineCapRound);CGContextSetLineJoin(c,kCGLineJoinRound);
#define M(x,y) CGContextMoveToPoint(c,x,y)
#define L(x,y) CGContextAddLineToPoint(c,x,y)
#define R(x,y,w,h) CGContextAddRect(c,CGRectMake(x,y,w,h))
        if([key isEqual:@"profile"]){CGContextAddEllipseInRect(c,CGRectMake(8,3,8,8));M(4,21);L(4,18);CGContextAddQuadCurveToPoint(c,12,9,20,18);L(20,21);}
        else if([key isEqual:@"commands"]){R(2,4,20,16);M(5,8);L(9,12);L(5,16);M(12,16);L(18,16);}
        else if([key isEqual:@"keyboard"]){R(2,5,20,14);for(int i=5;i<=19;i+=4){M(i,9);L(i+1,9);M(i,12);L(i+1,12);}M(7,16);L(17,16);}
        else if([key isEqual:@"schedule"]){R(3,5,18,16);M(3,10);L(21,10);M(7,2);L(7,7);M(17,2);L(17,7);M(12,13);L(12,18);M(9,15.5);L(15,15.5);}
        else if([key isEqual:@"scheduled"]){CGContextAddEllipseInRect(c,CGRectMake(3,3,18,18));M(12,6);L(12,12);L(16,14);}
        else if([key isEqual:@"poll"]){M(3,3);L(3,21);L(21,21);R(6,12,3,6);R(11,8,3,10);R(16,4,3,14);}
        else if([key isEqual:@"wallpaper"]){R(3,3,18,18);CGContextAddEllipseInRect(c,CGRectMake(6,6,4,4));M(4,19);L(11,12);L(15,16);L(18,13);L(21,16);}
        else if([key isEqual:@"refresh"]){CGContextAddArc(c,12,12,8,.4,5.6,0);M(20,3);L(20,9);L(14,9);}
        else if([key isEqual:@"mute"]){M(4,17);L(7,13);L(7,9);CGContextAddQuadCurveToPoint(c,12,1,17,9);L(17,13);L(20,17);L(4,17);M(10,20);CGContextAddQuadCurveToPoint(c,12,23,14,20);}
        else if([key isEqual:@"archive"]||[key isEqual:@"unarchive"]){R(3,3,18,5);R(5,8,14,13);M(9,12);L(15,12);if([key isEqual:@"unarchive"]){M(12,19);L(12,13);M(9,16);L(12,13);L(15,16);}}
        else if([key isEqual:@"pin"]||[key isEqual:@"unpin"]){M(8,3);L(17,3);L(16,6);L(16,11);L(19,14);L(5,14);L(9,11);L(9,6);L(8,3);M(12,14);L(12,22);if([key isEqual:@"unpin"]){M(3,3);L(21,21);}}
        else if([key isEqual:@"read"]||[key isEqual:@"unread"]){M(2,12);L(7,17);L(15,8);M(11,16);L(13,18);L(22,8);if([key isEqual:@"unread"])CGContextAddEllipseInRect(c,CGRectMake(16,2,5,5));}
        else if([key isEqual:@"unmute"]){M(4,16);L(7,13);L(7,9);CGContextAddQuadCurveToPoint(c,12,1,17,9);L(17,13);L(20,16);L(4,16);M(10,20);CGContextAddQuadCurveToPoint(c,12,23,14,20);M(2,3);L(22,22);}
        else if([key isEqual:@"trash"]||[key isEqual:@"clear"]){M(3,6);L(21,6);M(9,6);L(9,3);L(15,3);L(15,6);M(5,6);L(6,21);L(18,21);L(19,6);M(10,10);L(10,17);M(14,10);L(14,17);}
        else if([key isEqual:@"contact"]||[key isEqual:@"members"]){CGContextAddEllipseInRect(c,CGRectMake(8,3,8,8));M(4,20);L(4,18);CGContextAddQuadCurveToPoint(c,12,9,20,18);L(20,20);if([key isEqual:@"members"]){M(2,15);L(2,9);M(22,15);L(22,9);}}
        else if([key isEqual:@"edit-contact"]){M(4,16);L(4,21);L(9,20);L(21,8);L(16,3);L(4,16);M(13,6);L(18,11);}
        else if([key isEqual:@"block"]){CGContextAddEllipseInRect(c,CGRectMake(3,3,18,18));M(6,6);L(18,18);}
        else if([key isEqual:@"leave"]){M(12,3);L(4,3);L(4,21);L(12,21);M(10,12);L(21,12);M(16,7);L(21,12);L(16,17);}
        else if([key isEqual:@"copy"]){R(7,7,13,14);M(4,17);L(4,3);L(17,3);}
        else if([key isEqual:@"check"]){M(4,12);L(10,18);L(20,6);}
        else if([key isEqual:@"cancel"]){M(5,5);L(19,19);M(19,5);L(5,19);}
        else if([key isEqual:@"manage"]){R(4,5,16,14);M(7,10);L(17,10);M(7,14);L(17,14);}
        else {CGContextAddEllipseInRect(c,CGRectMake(3,3,18,18));M(12,7);L(12,13);M(12,17);L(12.1,17);}
        CGContextStrokePath(c);
#undef M
#undef L
#undef R
    }
    UIImage *image=[UIGraphicsGetImageFromCurrentImageContext() imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];UIGraphicsEndImageContext();if(image&&cache.count<64)cache[key]=image;return image;
}
@interface TGCMButton : UIButton
@property(nonatomic,strong) UIImageView *glyph;
@property(nonatomic,strong) UILabel *captionLabel;
@property(nonatomic,strong) UIActivityIndicatorView *spinner;
@end
@implementation TGCMButton
- (void)setHighlighted:(BOOL)highlighted { [super setHighlighted:highlighted]; self.backgroundColor=highlighted?TGThemeColor(@"pressed"):[UIColor clearColor]; }
- (void)layoutSubviews { [super layoutSubviews]; CGFloat h=self.bounds.size.height,w=self.bounds.size.width;self.captionLabel.frame=CGRectMake(16,0,MAX(0,w-62),h);self.glyph.frame=CGRectMake(MAX(0,w-36),(h-22)/2,22,22);self.spinner.center=CGPointMake(MAX(0,w-25),h/2); }
@end
@interface TGContextMenu ()
@property(nonatomic,weak) UIView *anchor;
@property(nonatomic,strong) UIView *shade,*panel;
@property(nonatomic,strong) UIScrollView *list;
@property(nonatomic,copy) NSArray *rows;
@property(nonatomic,copy) void (^selection)(NSString *);
@property(nonatomic,strong) NSMutableArray *buttons,*lines;
@property(nonatomic) BOOL closed;
@property(nonatomic) CGFloat keyboardBottom;
@property(nonatomic) BOOL management;
@property(nonatomic) CGRect fixedAnchor;
@property(nonatomic,strong) UILabel *menuTitle,*menuMessage;

@end
@implementation TGContextMenu
+ (instancetype)showInView:(UIView *)host anchor:(UIView *)anchor rows:(NSArray *)rows selection:(void (^)(NSString *))selection {
    return [self showInView:host anchor:anchor title:nil message:nil rows:rows selection:selection];
}
+ (instancetype)showInView:(UIView *)host anchor:(UIView *)anchor title:(NSString *)title message:(NSString *)message rows:(NSArray *)rows selection:(void (^)(NSString *))selection {
    if(!host.window||!anchor.window||anchor.window!=host.window||!rows.count)return nil;
    TGContextMenu *menu=[[self alloc]initWithFrame:host.bounds];menu.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;menu.anchor=anchor;menu.management=title!=nil||message!=nil;menu.fixedAnchor=[anchor convertRect:anchor.bounds toView:host];menu.rows=[rows copy];menu.selection=[selection copy];menu.accessibilityViewIsModal=YES;
    menu.shade=[[UIView alloc]initWithFrame:menu.bounds];menu.shade.backgroundColor=[UIColor colorWithWhite:0 alpha:TGThemeIsDark()?.20:.13];[menu addSubview:menu.shade];[menu.shade addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:menu action:@selector(dismiss)]];
    menu.panel=[UIView new];menu.panel.layer.cornerRadius=14;menu.panel.backgroundColor=TGThemeColor(@"surface");if(menu.management){menu.panel.layer.borderWidth=1/[UIScreen mainScreen].scale;menu.panel.layer.borderColor=[TGThemeColor(@"text") colorWithAlphaComponent:.14].CGColor;}menu.panel.layer.shadowColor=[UIColor blackColor].CGColor;menu.panel.layer.shadowOpacity=TGThemeIsDark()?.50:.23;menu.panel.layer.shadowRadius=15;menu.panel.layer.shadowOffset=CGSizeMake(0,5);[menu addSubview:menu.panel];
    menu.list=[UIScrollView new];menu.list.layer.cornerRadius=14;menu.list.clipsToBounds=YES;menu.list.showsVerticalScrollIndicator=YES;menu.list.indicatorStyle=TGThemeIsDark()?UIScrollViewIndicatorStyleWhite:UIScrollViewIndicatorStyleDefault;[menu.panel addSubview:menu.list];
    if(title.length){menu.menuTitle=[UILabel new];menu.menuTitle.text=title;menu.menuTitle.font=[UIFont boldSystemFontOfSize:14*TGThemeInterfaceScale()];menu.menuTitle.textColor=TGThemeColor(@"secondary");menu.menuTitle.lineBreakMode=NSLineBreakByTruncatingTail;[menu.list addSubview:menu.menuTitle];}
    if(message.length){menu.menuMessage=[UILabel new];menu.menuMessage.text=message;menu.menuMessage.font=[UIFont systemFontOfSize:13*TGThemeInterfaceScale()];menu.menuMessage.textColor=TGThemeColor(@"secondary");menu.menuMessage.numberOfLines=0;[menu.list addSubview:menu.menuMessage];}
    menu.buttons=[NSMutableArray new];menu.lines=[NSMutableArray new];
    for(NSUInteger i=0;i<rows.count;i++){NSDictionary *row=rows[i];TGCMButton *button=[[TGCMButton alloc]initWithFrame:CGRectZero];button.tag=(NSInteger)i;button.isAccessibilityElement=YES;button.accessibilityLabel=row[@"title"];button.enabled=![row[@"disabled"] boolValue];button.accessibilityTraits=UIAccessibilityTraitButton|(button.enabled?0:UIAccessibilityTraitNotEnabled);
        UIColor *ink=TGThemeColor([row[@"destructive"] boolValue]?@"danger":@"text");button.captionLabel=[UILabel new];button.captionLabel.text=row[@"title"];button.captionLabel.font=[UIFont systemFontOfSize:16*TGThemeInterfaceScale()];button.captionLabel.textColor=ink;button.captionLabel.adjustsFontSizeToFitWidth=YES;button.captionLabel.minimumScaleFactor=.8;button.captionLabel.userInteractionEnabled=NO;[button addSubview:button.captionLabel];
        button.glyph=[[UIImageView alloc]initWithImage:TGCMIcon(row[@"icon"]?:row[@"key"])];button.glyph.tintColor=ink;button.glyph.contentMode=UIViewContentModeScaleAspectFit;button.glyph.userInteractionEnabled=NO;[button addSubview:button.glyph];[button addTarget:menu action:@selector(pick:) forControlEvents:UIControlEventTouchUpInside];[menu.list addSubview:button];[menu.buttons addObject:button];
        if([row[@"loading"] boolValue]){button.glyph.hidden=YES;button.spinner=[[UIActivityIndicatorView alloc]initWithActivityIndicatorStyle:TGThemeIsDark()?UIActivityIndicatorViewStyleWhite:UIActivityIndicatorViewStyleGray];button.spinner.color=ink;[button addSubview:button.spinner];[button.spinner startAnimating];}
        UIView *line=[UIView new];line.backgroundColor=[TGThemeColor(@"text") colorWithAlphaComponent:.12];line.userInteractionEnabled=NO;[menu.list addSubview:line];[menu.lines addObject:line];
    }
    [[NSNotificationCenter defaultCenter] addObserver:menu selector:@selector(keyboard:) name:UIKeyboardWillChangeFrameNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:menu selector:@selector(background:) name:UIApplicationWillResignActiveNotification object:nil];
    [host addSubview:menu];[menu setNeedsLayout];[menu layoutIfNeeded];
    [host endEditing:YES];
    if(TGThemeMotion()){menu.alpha=0;menu.panel.transform=CGAffineTransformMakeScale(.96,.96);[UIView animateWithDuration:.16 animations:^{menu.alpha=1;menu.panel.transform=CGAffineTransformIdentity;}];}
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,menu.buttons.firstObject);return menu;
}
- (void)keyboard:(NSNotification *)note {if(self.closed||!self.window)return;CGRect screen=[note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];CGRect win=[self.window convertRect:screen fromWindow:nil];CGRect local=[self convertRect:win fromView:self.window];CGRect hit=CGRectIntersection(self.bounds,local);self.keyboardBottom=CGRectIsNull(hit)?0:MAX(0,CGRectGetMaxY(self.bounds)-CGRectGetMinY(hit));[self setNeedsLayout];}
- (void)background:(NSNotification *)note {(void)note;[self dismiss];}
- (void)layoutSubviews { [super layoutSubviews];self.shade.frame=self.bounds;if(self.closed)return;UIView *anchor=self.anchor;if(!self.management&&(!anchor.window||anchor.window!=self.window)){[self dismiss];return;}
    CGRect a=self.management?self.fixedAnchor:[anchor convertRect:anchor.bounds toView:self];
    CGFloat rowH=MAX(44,44*TGThemeInterfaceScale()),pad=6,gap=7;
    CGFloat width=self.management?MIN(310,MAX(270,280*TGThemeInterfaceScale())):MIN(280,MAX(240,252*TGThemeInterfaceScale()));
    width=MIN(width,MAX(0,self.bounds.size.width-20));
    CGFloat titleH=self.menuTitle?MAX(26,24*TGThemeInterfaceScale()):0;
    CGFloat msgH=self.menuMessage?ceil([self.menuMessage sizeThatFits:CGSizeMake(MAX(1,width-32),CGFLOAT_MAX)].height)+8:0;
    CGFloat headerH=titleH+msgH, height=2*pad+headerH;
    for(NSUInteger i=0;i<self.rows.count;i++){height+=rowH;if(i&&![(self.rows[i][@"group"]?:@"") isEqual:(self.rows[i-1][@"group"]?:@"")])height+=gap;}
    TGCMRect ar={a.origin.x,a.origin.y,a.size.width,a.size.height};
    TGCMRect r=self.management?TGCMManagementLayout(self.bounds.size.width,self.bounds.size.height,24,self.keyboardBottom,ar,width,height):TGCMLayout(self.bounds.size.width,self.bounds.size.height,0,self.keyboardBottom,ar,width,height);
    if(r.h<24||r.w<80){[self dismiss];return;}self.panel.bounds=CGRectMake(0,0,r.w,r.h);self.panel.center=CGPointMake(r.x+r.w/2,r.y+r.h/2);self.panel.layer.shadowPath=[UIBezierPath bezierPathWithRoundedRect:self.panel.bounds cornerRadius:14].CGPath;self.list.frame=self.panel.bounds;self.list.contentSize=CGSizeMake(r.w,height);self.list.scrollEnabled=height>r.h+.5;
    CGFloat y=pad;self.menuTitle.frame=CGRectMake(16,y,MAX(0,r.w-32),titleH);y+=titleH;self.menuMessage.frame=CGRectMake(16,y,MAX(0,r.w-32),MAX(0,msgH-8));y+=msgH;
    for(NSUInteger i=0;i<self.rows.count;i++){UIView *line=self.lines[i];BOOL separated=i&&![(self.rows[i][@"group"]?:@"") isEqual:(self.rows[i-1][@"group"]?:@"")];line.hidden=!separated;if(separated){line.frame=CGRectMake(12,y+gap/2,MAX(0,r.w-24),1/[UIScreen mainScreen].scale);y+=gap;}TGCMButton *button=self.buttons[i];button.frame=CGRectMake(0,y,r.w,rowH);y+=rowH;}
}
- (void)pick:(UIButton *)sender {if(self.closed||!sender.enabled||sender.tag<0||(NSUInteger)sender.tag>=self.rows.count)return;NSString *key=self.rows[(NSUInteger)sender.tag][@"key"];void (^action)(NSString *)=[self.selection copy];[self dismiss];if(action&&key)action(key);}
- (BOOL)accessibilityPerformEscape {[self dismiss];return YES;}
- (void)dismiss {if(self.closed)return;self.closed=YES;self.selection=nil;[[NSNotificationCenter defaultCenter] removeObserver:self];[self removeFromSuperview];UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification,self.anchor);}
- (void)dealloc {[[NSNotificationCenter defaultCenter] removeObserver:self];}
@end
