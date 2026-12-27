#import "TGAnimatedSticker53145.h"
#import "TGHistoryService.h"
#import "TGPoll53127.h"
#import "TGServiceMessage.h"
#import "TGAvatarRenderer.h"
#import "TGChatAvatarService.h"
#import "TGAppearance.h"
#import "TGStorageController.h"
#import "TGAudio.h"
#import "TGVideo.h"
#import "TGPickerGIF53141.h"
#include "TG61RenderPolicy.h"
#include "TG87EmojiLayout.h"
#include "TG68ReactionGeometry.h"
#include "TG69ReactionPolicy.h"
#include "TG70ReactionSync.h"
#include "TG72ReactionIntent.h"
#include "TG74ReactionCommit.h"
#import "TG75ReactionIdentity.h"
#include "auth_store.h"
#import "TGReadState.h"
#import <AVFoundation/AVFoundation.h>
#import "TGDocument.h"
#import "TGPhotoService.h"
#import "TGMessageCell.h"
#import "TGPerf5316.h"
#include "TGBubbleCache53111.h"

#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#include <math.h>
#include "TGAlbumLayout.h"
#include "TGRenderCache.h"

// Render once at device scale; the template is tinted by the existing theme.
static UIImage *TGReplyArrowImage(void) {
    static UIImage *image;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(24,24), NO, 0);
        CGContextRef ctx=UIGraphicsGetCurrentContext();
        CGContextSetStrokeColorWithColor(ctx,[UIColor blackColor].CGColor);
        CGContextSetLineWidth(ctx,2.2);
        CGContextSetLineCap(ctx,kCGLineCapRound);
        CGContextSetLineJoin(ctx,kCGLineJoinRound);
        CGContextMoveToPoint(ctx,10,5);
        CGContextAddLineToPoint(ctx,4,11);
        CGContextAddLineToPoint(ctx,10,17);
        CGContextMoveToPoint(ctx,4,11);
        CGContextAddLineToPoint(ctx,14,11);
        CGContextAddQuadCurveToPoint(ctx,21,11,21,20);
        CGContextStrokePath(ctx);
        image=[UIGraphicsGetImageFromCurrentImageContext() imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
        UIGraphicsEndImageContext();
    });
    return image;
}

static UIColor *TGMessageBackground(void){return [UIColor clearColor];}
static NSDictionary *TGTextAttributes(void){static NSDictionary *attrs;static CGFloat last;CGFloat size=TGThemeFontSize();if(!attrs||last!=size){last=size;attrs=@{NSFontAttributeName:[UIFont systemFontOfSize:size]};}return attrs;}
static CGFloat TGMaximumBubbleWidth(CGFloat width)
{
    return MAX(80, MIN(460, width * .78));
}

static BOOL TGDisplayOutgoing(NSDictionary *m){return [m[@"outgoing"] boolValue]||[m[@"tgSavedPresentation"] boolValue];}
static BOOL TGHasReceipt(NSDictionary *m){return TGDisplayOutgoing(m) && ([m[@"id"] unsignedIntValue]||[m[@"tgUploadConfirmedID"] unsignedIntValue]) && ![m[@"noReceipt"] boolValue] && ![m[@"state"] isEqual:@"failed"] && ![m[@"state"] isEqual:@"sending"];}
@interface TGReceiptMark : UIView
@property(nonatomic,assign) BOOL doubleMark;
@end
@implementation TGReceiptMark
- (void)drawRect:(CGRect)rect {
    (void)rect;CGContextRef c=UIGraphicsGetCurrentContext();if(!c)return;
    CGContextSetStrokeColorWithColor(c,[UIColor colorWithRed:.26 green:.59 blue:.24 alpha:1].CGColor);
    CGContextSetLineWidth(c,1.5);CGContextSetLineCap(c,kCGLineCapRound);CGContextSetLineJoin(c,kCGLineJoinRound);
    if(self.doubleMark){CGContextMoveToPoint(c,1.5,7.5);CGContextAddLineToPoint(c,4.5,10.5);CGContextAddLineToPoint(c,11,4);CGContextMoveToPoint(c,8,9);CGContextAddLineToPoint(c,9.5,10.5);CGContextAddLineToPoint(c,16,4);}
    else {CGContextMoveToPoint(c,6.5,7.5);CGContextAddLineToPoint(c,9.5,10.5);CGContextAddLineToPoint(c,16,4);}
    CGContextStrokePath(c);
}
@end
@interface TG98MetaLabel : UILabel
@property(nonatomic) BOOL showsViews;
@end
@implementation TG98MetaLabel
- (void)drawTextInRect:(CGRect)rect {
    [super drawTextInRect:rect];
    if(!self.showsViews||!self.text.length)return;
    CGFloat tw=[self.text sizeWithAttributes:@{NSFontAttributeName:self.font}].width;
    CGFloat x=CGRectGetMaxX(rect)-tw+1,y=CGRectGetMidY(rect);
    CGContextRef c=UIGraphicsGetCurrentContext();if(!c)return;CGContextSaveGState(c);[self.textColor setStroke];[self.textColor setFill];
    UIBezierPath *eye=[UIBezierPath bezierPath];[eye moveToPoint:CGPointMake(x,y)];[eye addQuadCurveToPoint:CGPointMake(x+11,y) controlPoint:CGPointMake(x+5.5,y-8)];[eye addQuadCurveToPoint:CGPointMake(x,y) controlPoint:CGPointMake(x+5.5,y+8)];eye.lineWidth=1;[eye stroke];[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x+4,y-1.5,3,3)] fill];CGContextRestoreGState(c);
}
@end
static NSString *TGMessageMeta(
    NSDictionary *message
)
{
    NSString *time =
        message[@"time"] ?: @"";

    NSString *upload=message[@"tgUploadStatus"];if(upload.length)return upload;
    NSString *state =
        message[@"state"];

    if ([state isEqualToString:@"sending"])
        return @"Sending...";

    if ([state isEqualToString:@"failed"])
        return [message[@"tgSendRejected"] boolValue]?@"Not sent":@"Not confirmed";



    if([message[@"tg98Views"] isKindOfClass:[NSNumber class]]&&[message[@"tg98Views"] longLongValue]>=0){NSUInteger n=[message[@"tg98Views"] unsignedIntegerValue];NSString *v=n>=1000000?[NSString stringWithFormat:@"%.1fM",n/1000000.0]:n>=1000?[NSString stringWithFormat:@"%.1fK",n/1000.0]:[NSString stringWithFormat:@"%lu",(unsigned long)n];return [NSString stringWithFormat:@"     %@  %@",v,time];}
    return time;
}

static BOOL TGCellRound(NSDictionary *m){return [m[@"tgUploadRound"] boolValue]||[m[@"document"][@"tgRoundVideo"] boolValue];}
static BOOL TGUploadVisual(NSDictionary *m){return m[@"tgUploadToken"] && ([m[@"tgUploadRound"] boolValue]||[m[@"tgUploadThumb"] isKindOfClass:[UIImage class]]);}
static NSDictionary *TGCellPhoto(NSDictionary *m){return TGStickerPhoto(m[@"document"])?:m[@"photo"];}
static BOOL TGCellSticker(NSDictionary *m){return TGStickerPhoto(m[@"document"])!=nil||TG45AnimatedSticker(m[@"document"]);}
static CGSize TGMediaDimensions(NSDictionary *m){
    if(TGCellRound(m))return CGSizeMake(384,384);
    if(TGUploadVisual(m))return CGSizeMake([m[@"tgUploadW"] doubleValue],[m[@"tgUploadH"] doubleValue]);
    NSDictionary *d=m[@"document"];if([d[@"tgRoundVideo"] boolValue])return CGSizeMake(384,384);if(TGVideoIsVideo(d)||TG45AnimatedSticker(d))return CGSizeMake([d[@"w"] doubleValue],[d[@"h"] doubleValue]);
    NSDictionary *best=nil;double area=0;for(NSDictionary *s in TGCellPhoto(m)[@"sizes"]){double w=[s[@"w"] doubleValue],h=[s[@"h"] doubleValue];if(w>0&&h>0&&w*h>area){area=w*h;best=s;}}
    return CGSizeMake([best[@"w"] doubleValue],[best[@"h"] doubleValue]);
}
static CGFloat TGAlbumGeometry(NSArray *rows,CGFloat width,TGAlbumRect *rects){double ratios[10];if(rows.count<2||rows.count>10)return 0;for(NSUInteger i=0;i<rows.count;i++){CGSize d=TGMediaDimensions(rows[i]);ratios[i]=d.height>0?d.width/d.height:1;}return TGAlbumLayout(ratios,rows.count,width,rects);}
static CGFloat TGAlbumUsedWidth(TGAlbumRect *r,NSUInteger count){if(count<2)return 0;double left=r[0].x,right=r[0].x+r[0].w;for(NSUInteger i=1;i<count;i++){left=fmin(left,r[i].x);right=fmax(right,r[i].x+r[i].w);}return (CGFloat)(right-left);}
static BOOL TGVisualMedia(NSDictionary *m){return TGUploadVisual(m)||TGPhotoKey(TGCellPhoto(m),NO)!=nil||TGVideoIsVideo(m[@"document"])||TG45AnimatedSticker(m[@"document"]);}
static CGSize TGMediaFit(NSDictionary *m,CGFloat maxWidth){CGSize d=TGMediaDimensions(m);if(!isfinite(d.width)||!isfinite(d.height)||d.width<=0||d.height<=0)d=CGSizeMake(4,3);if(TGCellSticker(m)||[m[@"tgUploadRound"] boolValue]||[m[@"document"][@"tgRoundVideo"] boolValue])maxWidth=MIN(maxWidth,[m[@"tgRoundExpanded"] boolValue]&&[m[@"document"][@"tgRoundVideo"] boolValue]?264:220);CGFloat scale=MIN(maxWidth/d.width,(TGCellSticker(m)?190:300)/d.height);return CGSizeMake(MAX(1,floor(d.width*scale)),MAX(1,floor(d.height*scale)));}
static CGFloat TGInlinePhotoHeight(NSDictionary *m,CGFloat width){return (TGPhotoKey(TGCellPhoto(m),NO)||TGUploadVisual(m)||TG45AnimatedSticker(m[@"document"]))?TGMediaFit(m,width).height:0;}
static NSDictionary *TG92Preview(NSDictionary *m){NSDictionary *p=m[@"tgWebPreview"];return [p isKindOfClass:[NSDictionary class]]&&[p[@"url"] length]?p:nil;}
static CGFloat TG92PreviewHeight(NSDictionary *m){return TG92Preview(m)?100:0;}
static CGFloat TG26MetadataHeight(NSDictionary *m){return ([m[@"forwarded"] boolValue]?21:0)+([m[@"replyID"] unsignedIntValue]?44:0);}
static NSString *TG25Text(NSDictionary *m){NSDictionary *d=m[@"document"];NSString *text=m[@"text"]?:@"";if(TG45AnimatedSticker(d))return @"";if((d.count&&[text isEqual:@"[Document / Media]"])||(TGPhotoKey(TGCellPhoto(m),NO)&&[text isEqual:@"[Photo]"]))return @"";return text;}
static BOOL TG43CompactGIF(NSDictionary *m){return TGVideoIsGIF(m[@"document"])&&!TG25Text(m).length&&!TG26MetadataHeight(m)&&![m[@"tgReactions"] count]&&!TG92Preview(m)&&![m[@"tgAlbumRows"] count]&&!m[@"tgUploadToken"];}
// UTF-16 ranges are validated before applying any server entity.
static NSRange TG97Range(NSDictionary *e,NSString *text){if(![e isKindOfClass:[NSDictionary class]]||![e[@"offset"] isKindOfClass:[NSNumber class]]||![e[@"length"] isKindOfClass:[NSNumber class]])return NSMakeRange(NSNotFound,0);long long o=[e[@"offset"] longLongValue],n=[e[@"length"] longLongValue];if(o<0||n<=0||(unsigned long long)o>text.length||(unsigned long long)n>text.length-(NSUInteger)o)return NSMakeRange(NSNotFound,0);NSRange r=NSMakeRange((NSUInteger)o,(NSUInteger)n);if(r.location&&CFStringIsSurrogateLowCharacter([text characterAtIndex:r.location]))return NSMakeRange(NSNotFound,0);if(NSMaxRange(r)<text.length&&CFStringIsSurrogateLowCharacter([text characterAtIndex:NSMaxRange(r)]))return NSMakeRange(NSNotFound,0);return r;}
static void TG97Style(NSMutableAttributedString *a,NSArray *entities,BOOL mask){
    if(![entities isKindOfClass:[NSArray class]])return;
    NSUInteger count=0;for(NSDictionary *e in entities){if(++count>256)break;NSRange r=TG97Range(e,a.string);if(r.location==NSNotFound)continue;NSString *k=e[@"_"];
        BOOL bold=[k isEqual:@"messageEntityBold"],italic=[k isEqual:@"messageEntityItalic"],mono=[k isEqual:@"messageEntityCode"]||[k isEqual:@"messageEntityPre"];
        if(bold||italic||mono){NSMutableArray *runs=[NSMutableArray array];[a enumerateAttribute:NSFontAttributeName inRange:r options:0 usingBlock:^(UIFont *f,NSRange part,BOOL *stop){[runs addObject:@[@(part.location),@(part.length),f?:[UIFont systemFontOfSize:TGThemeFontSize()]]];}];for(NSArray *run in runs){UIFont *f=run[2];UIFont *base=mono?([UIFont fontWithName:@"Menlo-Regular" size:f.pointSize]?:f):f;UIFontDescriptorSymbolicTraits traits=f.fontDescriptor.symbolicTraits|(bold?UIFontDescriptorTraitBold:0)|(italic?UIFontDescriptorTraitItalic:0);UIFontDescriptor *desc=[base.fontDescriptor fontDescriptorWithSymbolicTraits:traits];UIFont *next=desc?[UIFont fontWithDescriptor:desc size:f.pointSize]:base;[a addAttribute:NSFontAttributeName value:next?:base range:NSMakeRange([run[0] unsignedIntegerValue],[run[1] unsignedIntegerValue])];}}
        else if([k isEqual:@"messageEntityUnderline"])[a addAttribute:NSUnderlineStyleAttributeName value:@(NSUnderlineStyleSingle) range:r];
        else if([k isEqual:@"messageEntityStrike"])[a addAttribute:NSStrikethroughStyleAttributeName value:@(NSUnderlineStyleSingle) range:r];
        else if([k isEqual:@"messageEntityTextUrl"]){[a addAttribute:NSForegroundColorAttributeName value:TGThemeColor(@"accent") range:r];[a addAttribute:NSUnderlineStyleAttributeName value:@(NSUnderlineStyleSingle) range:r];}
        if([k isEqual:@"messageEntityBlockquote"]||[k isEqual:@"messageEntityPre"]){
            NSRange p=[a.string paragraphRangeForRange:r];NSMutableParagraphStyle *ps=[NSMutableParagraphStyle new];ps.lineBreakMode=NSLineBreakByWordWrapping;ps.firstLineHeadIndent=12;ps.headIndent=12;ps.tailIndent=-18;ps.paragraphSpacingBefore=5;ps.paragraphSpacing=5;[a addAttribute:NSParagraphStyleAttributeName value:ps range:p];if([k isEqual:@"messageEntityPre"]){NSRange first=[a.string paragraphRangeForRange:NSMakeRange(r.location,0)];NSMutableParagraphStyle *header=[ps mutableCopy];header.paragraphSpacingBefore=30;[a addAttribute:NSParagraphStyleAttributeName value:header range:first];}
        }
    }
    if(mask){count=0;for(NSDictionary *e in entities){if(++count>256)break;NSRange r=TG97Range(e,a.string);if(r.location!=NSNotFound&&[e[@"_"] isEqual:@"messageEntitySpoiler"]){[a addAttribute:NSForegroundColorAttributeName value:[UIColor clearColor] range:r];[a addAttribute:NSBackgroundColorAttributeName value:TGThemeColor(@"secondary") range:r];[a removeAttribute:NSUnderlineStyleAttributeName range:r];[a removeAttribute:NSStrikethroughStyleAttributeName range:r];}}}
}
static NSLayoutManager *TG98Layout(NSAttributedString *a,CGFloat width,NSTextStorage **storageOut,NSTextContainer **containerOut){
    NSTextStorage *storage=[[NSTextStorage alloc]initWithAttributedString:a];NSLayoutManager *layout=[NSLayoutManager new];NSTextContainer *tc=[[NSTextContainer alloc]initWithSize:CGSizeMake(MAX(1,width),CGFLOAT_MAX)];tc.lineFragmentPadding=0;tc.lineBreakMode=NSLineBreakByWordWrapping;[storage addLayoutManager:layout];[layout addTextContainer:tc];[layout ensureLayoutForTextContainer:tc];*storageOut=storage;*containerOut=tc;return layout;
}
static CGRect TG97MeasureUncached(NSString *text,NSDictionary *message,CGFloat width){NSMutableAttributedString *a=[[NSMutableAttributedString alloc]initWithString:text attributes:TGTextAttributes()];NSMutableParagraphStyle *ps=[NSMutableParagraphStyle new];ps.lineBreakMode=NSLineBreakByWordWrapping;[a addAttribute:NSParagraphStyleAttributeName value:ps range:NSMakeRange(0,a.length)];TG97Style(a,message[@"tg97Entities"],NO);if(![message[@"tg97Entities"] count])return [a boundingRectWithSize:CGSizeMake(width,CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin|NSStringDrawingUsesFontLeading context:nil];NSTextStorage *storage;NSTextContainer *tc;NSLayoutManager *lm=TG98Layout(a,width,&storage,&tc);CGRect used=[lm usedRectForTextContainer:tc];for(NSDictionary *e in message[@"tg97Entities"]){if([e[@"_"] isEqual:@"messageEntityBlockquote"]||[e[@"_"] isEqual:@"messageEntityPre"]){used.size.width=width;break;}}return used;}


// Main-thread-only UIKit geometry cache. No rendered pixels or media are retained.
static NSCache *TGRenderTextMetrics;
static NSUInteger TGRenderTextHits, TGRenderTextMisses, TGRenderBubbleHits, TGRenderBubbleMisses, TGRenderCellLayouts;
static CGRect TG97Measure(NSString *text, NSDictionary *message, CGFloat width) {
    BOOL eligible=TGRenderMetricEligible(text.length,[message[@"tg97Entities"] count]!=0,width);
    if (!eligible || ![NSThread isMainThread]) return TG97MeasureUncached(text,message,width);
    if (!TGRenderTextMetrics) {
        TGRenderTextMetrics=[NSCache new];
        TGRenderTextMetrics.countLimit=384;
        TGRenderTextMetrics.totalCostLimit=512*1024;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidReceiveMemoryWarningNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note){ (void)note; [TGRenderTextMetrics removeAllObjects]; }];
    }
    NSArray *key=@[[text copy],@(width),@(TGThemeRevision()),@(TGThemeFontSize())];
    NSValue *value=[TGRenderTextMetrics objectForKey:key];
    if(value){TGRenderTextHits++;return value.CGRectValue;}
    TGRenderTextMisses++;
    CGRect rect=TG97MeasureUncached(text,message,width);
    [TGRenderTextMetrics setObject:[NSValue valueWithCGRect:rect] forKey:key cost:256+text.length*2];
    return rect;
}
NSDictionary *TGRenderCounters(void) {
    return @{@"textHit":@(TGRenderTextHits),@"textMiss":@(TGRenderTextMisses),@"bubbleHit":@(TGRenderBubbleHits),@"bubbleMiss":@(TGRenderBubbleMisses),@"cellLayout":@(TGRenderCellLayouts)};
}

static BOOL TGPlainPhoto(NSDictionary *m) {return [m[@"photo"] count] && ![m[@"document"] count] && !m[@"tgUploadToken"] && ![m[@"tgAlbumRows"] count];}
static BOOL TGGroupAvatar(NSDictionary *m) {return [m[@"tgGroupPresentation"] boolValue]&&!TGDisplayOutgoing(m)&&[m[@"sender"] length]&&!TGIsServiceRow(m);}
static CGFloat TGGroupGap(NSDictionary *m,BOOL before){return [m[before?@"tgGroupPrev":@"tgGroupNext"] boolValue]?2:5+TGThemeSpacing()/2;}
static UIColor *TGGroupNameColor(NSString *key){uint32_t h=2166136261u;for(NSUInteger i=0;i<key.length;i++)h=(h^[key characterAtIndex:i])*16777619u;return [UIColor colorWithHue:(h%360)/360.0 saturation:TGThemeIsDark()?.55:.79 brightness:TGThemeIsDark()?.95:.62 alpha:1];}
static CGFloat TGDateHeight(NSDictionary *m) {return [m[@"tgDateSeparator"] length]?32:0;}
static NSString *TGEventLabel(NSDictionary *m) {return [m[@"tgService"] boolValue]?(m[@"text"]?:@"Chat event"):@"Chat event";}
static CGSize TGPillSize(NSString *text, CGFloat width) {CGRect r=[text boundingRectWithSize:CGSizeMake(MAX(1,width-56),CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin attributes:@{NSFontAttributeName:[UIFont systemFontOfSize:13]} context:nil];return CGSizeMake(MIN(MAX(1,width-24),ceil(r.size.width)+20),MAX(24,ceil(r.size.height)+10));}
static UIImage *TGForwardGlyph(void) {static UIImage *image;static dispatch_once_t once;dispatch_once(&once,^{UIGraphicsBeginImageContextWithOptions(CGSizeMake(24,24),NO,0);[[UIColor whiteColor] setFill];UIBezierPath *p=[UIBezierPath bezierPath];[p moveToPoint:CGPointMake(13,3)];[p addLineToPoint:CGPointMake(23,12)];[p addLineToPoint:CGPointMake(13,21)];[p addLineToPoint:CGPointMake(13,15)];[p addQuadCurveToPoint:CGPointMake(1,20) controlPoint:CGPointMake(5,14)];[p addQuadCurveToPoint:CGPointMake(13,8) controlPoint:CGPointMake(2,7)];[p closePath];[p fill];image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();});return image;}
// The same geometry is used for row height and visible capsules. Reserve avatar
// space before asynchronous avatar delivery so a cache hit cannot change row height.
static BOOL TG51CustomReaction(NSDictionary *r){return TG75IsCustom(TG75RowReaction(r));}
@interface TG76ReactionButton : UIButton
@property(nonatomic,strong) id tg76Identity;
@property(nonatomic) uint32_t tg76MessageID;
@end
@implementation TG76ReactionButton
@end
static BOOL TG64StandardReaction(NSDictionary *r){return [r[@"kind"] isEqual:@"reactionEmoji"]&&[r[@"emoji"] length]>0;}
static BOOL TG64GraphicReaction(NSDictionary *r){return TG51CustomReaction(r)||TG64StandardReaction(r);}
@class TG51ReactionIcon;
static void TG69PreviewAttach(TG51ReactionIcon *view);
static void TG69PreviewDetach(TG51ReactionIcon *view);
static void TG70ClearEffectForIcon(TG51ReactionIcon *view);
@interface TG51ReactionIcon : UIImageView
@property(nonatomic,strong) NSNumber *documentID;
@property(nonatomic,copy) NSString *standardEmoji;
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) NSDictionary *document;
@property(nonatomic) BOOL loading;
@property(nonatomic) CFTimeInterval retryAt;
@property(nonatomic) NSUInteger generation;
@property(nonatomic,copy) NSString *frameKey;
@property(nonatomic) NSUInteger tg55FrameStage;
@property(nonatomic,strong) UIImage *tg68Image;
@property(nonatomic,strong) CALayer *tg68Artwork;
@property(nonatomic) TG68Bounds tg68OpticalBounds;
@property(nonatomic) BOOL tg68GeometryReady;
@property(nonatomic) BOOL tg68Replay;
@property(nonatomic) CFTimeInterval tg69TapDeadline;
@property(nonatomic) CFTimeInterval tg70CenterReadyAt;
@property(nonatomic) BOOL tg69Preview,tg71RestorePoster,tg72SelectionDeferred,tg72Selected;
@property(nonatomic) NSUInteger tg71AlphaAttempts;
@end
@implementation TG51ReactionIcon
- (UIImage *)image{return self.tg68Image;}
- (void)setImage:(UIImage *)image{
    if(self.tg68Image==image)return;
    self.tg68Image=image;
    if(!self.tg68Artwork||!image)[self viewWithTag:691].hidden=image!=nil;
    if(!image){self.tg68GeometryReady=NO;self.tg71AlphaAttempts=0;self.tg68Artwork.contents=nil;return;}
    CGImageRef cg=image.CGImage;if(!cg)return;
    if(!self.tg68Artwork){self.tg68Artwork=[CALayer layer];self.tg68Artwork.contentsGravity=kCAGravityResize;self.tg68Artwork.minificationFilter=kCAFilterLinear;self.tg68Artwork.magnificationFilter=kCAFilterLinear;self.tg68Artwork.actions=@{@"contents":[NSNull null],@"position":[NSNull null],@"bounds":[NSNull null]};[self.layer addSublayer:self.tg68Artwork];[self viewWithTag:691].hidden=YES;}
    BOOL layout=!self.tg68GeometryReady&&self.tg71AlphaAttempts<3;
    if(layout){self.tg71AlphaAttempts++;
        uint8_t rgba[64*64*4]={0};CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx=cs?CGBitmapContextCreate(rgba,64,64,8,64*4,cs,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big):NULL;
        if(cs)CGColorSpaceRelease(cs);
        TG68Bounds b={0,0,1,1};
        if(ctx){CGContextDrawImage(ctx,CGRectMake(0,0,64,64),cg);self.tg68GeometryReady=TG68AlphaBounds(rgba,64,64,64*4,&b)&&(MAX(b.w,b.h)>=.25);CGContextRelease(ctx);}
        self.tg68OpticalBounds=b;
    }
    self.tg68Artwork.contents=(__bridge id)cg;
    if(layout)[self tg68LayoutArtwork];
}
- (void)tg68LayoutArtwork{
    CGImageRef cg=self.tg68Image.CGImage;if(!cg||!self.tg68Artwork)return;
    double side=MIN(self.bounds.size.width,self.bounds.size.height);if(side<=0)return;
    TG68Bounds b=TG68ArtworkFrame(self.tg68OpticalBounds,CGImageGetWidth(cg),CGImageGetHeight(cg),side);
    CGRect frame=CGRectMake(b.x,b.y,b.w,b.h);if(!CGRectEqualToRect(self.tg68Artwork.frame,frame))self.tg68Artwork.frame=frame;
}
- (void)layoutSubviews{[super layoutSubviews];[self tg68LayoutArtwork];}
- (void)didMoveToWindow{[super didMoveToWindow];if(self.tg69Preview){if(self.window)TG69PreviewAttach(self);else TG69PreviewDetach(self);}}
@end
// Selection color is a part of the same visual transaction, not a server-ack animation.
static void TG72PaintSelection(TG51ReactionIcon *iv,BOOL chosen){
    UIButton *b=(UIButton *)iv.superview;if(![b isKindOfClass:[UIButton class]])return;
    UIColor *accent=TGThemeColor(@"accent");
    b.backgroundColor=chosen?[accent colorWithAlphaComponent:TGThemeIsDark()?.30:.22]:[TGThemeColor(@"text") colorWithAlphaComponent:TGThemeIsDark()?.16:.09];
    b.layer.borderWidth=chosen?1:0;
    [b setTitleColor:chosen?accent:TGThemeColor(@"text") forState:UIControlStateNormal];
}
static void TG72RevealSelection(TG51ReactionIcon *iv){
    if(!iv.tg72SelectionDeferred)return;iv.tg72SelectionDeferred=NO;TG72PaintSelection(iv,iv.tg72Selected);
}
static void TG51ResetReactionIcon(TG51ReactionIcon *iv,id identity,NSString *slot){
    NSNumber *docID=[identity isKindOfClass:[NSNumber class]]?identity:nil;NSString *standard=[identity isKindOfClass:[NSString class]]?identity:nil;
    if(identity&&[((id)iv.documentID?:iv.standardEmoji) isEqual:identity]&&[iv.slot isEqual:slot])return;
    iv.tg72SelectionDeferred=NO;TG70ClearEffectForIcon(iv);iv.generation++;iv.tg68Replay=NO;iv.tg71RestorePoster=NO;iv.alpha=1;iv.tg69TapDeadline=0;iv.tg70CenterReadyAt=0;iv.documentID=docID;iv.standardEmoji=standard;iv.slot=slot;iv.document=nil;iv.loading=NO;iv.retryAt=0;iv.frameKey=nil;iv.tg55FrameStage=0;TG56StopPlayback(iv);[iv stopAnimating];iv.animationImages=nil;iv.image=nil;
}
@interface TGMessageCell (TG69Schedule)
+ (void)tg55ScheduleGIFTick;
@end
// Exactly one current interaction, scoped to the actual conversation table.
static __weak TG51ReactionIcon *TG69TappedIcon;
static __weak UITableView *TG69TapTable;
static uint32_t TG69TapMessageID;
static id TG69TapEmoji;
static NSString *TG69TapSlot;
static CFTimeInterval TG69PendingUntil;
static __weak TG51ReactionIcon *TG70EffectOwner;
// Only one user-requested preparation. No capsule or controller is retained.
@interface TG74ReactionPreparation : NSObject
@property(nonatomic,weak) UITableView *table;
@property(nonatomic,copy) id emoji;
@property(nonatomic,copy) NSString *slot,*centerKey,*effectKey;
@property(nonatomic) uint32_t mid;
@property(nonatomic) CFTimeInterval deadline,centerReadyAt;
@property(nonatomic) BOOL catalogRequested,photoRequested,tickQueued,referenceRetried;
@property(nonatomic,strong) NSDictionary *document,*center,*effect;
@property(nonatomic,strong) UIImage *poster;
@property(nonatomic,copy) void (^commit)(void);
@end
@implementation TG74ReactionPreparation
@end
static TG74ReactionPreparation *TG74Preparing,*TG74CommitReady;
BOOL TG74ReactionPreparing(UITableView *table){return table&&TG74Preparing.table==table;}
static void TG74AbortPreparation(void){
    TG74Preparing.commit=nil;TG74Preparing=nil;TG73GIFSetTapWanted(nil);
}

@interface TG71EffectView : UIImageView
@property(nonatomic,strong) UIImage *tg71Image;
@end
@implementation TG71EffectView
- (UIImage *)image{return self.tg71Image;}
- (void)setImage:(UIImage *)image{if(self.tg71Image==image)return;self.tg71Image=image;self.layer.contents=(__bridge id)image.CGImage;}
@end
static UIImageView *TG70EffectView;
static NSString *TG70EffectKey;
static void TG70ClearEffect(void){
    TG56StopPlayback(TG70EffectView);[TG70EffectView removeFromSuperview];TG70EffectView=nil;TG70EffectOwner=nil;TG70EffectKey=nil;
}
static void TG70ClearEffectForIcon(TG51ReactionIcon *view){
    if(TG70EffectOwner==view)TG70ClearEffect();
    TG72RevealSelection(view);view.alpha=1;[view.superview.layer removeAnimationForKey:@"tg70.selection"];
}
static void TG70PlaceEffect(TG51ReactionIcon *iv){
    UIWindow *window=iv.window;if(!window||TG70EffectView.superview!=window)return;
    CGRect rect=[iv convertRect:iv.bounds toView:window];CGFloat side=96;
    CGRect frame=CGRectMake(CGRectGetMidX(rect)-side*.5,CGRectGetMidY(rect)-side*.5,side,side);if(!CGRectEqualToRect(TG70EffectView.frame,frame))TG70EffectView.frame=frame;
}
static BOOL TG70FramesReady(NSDictionary *a){
    NSUInteger count=[a[@"frames"] count],total=[a[@"tg56Total"] unsignedIntegerValue];
    return count>=2&&(!total||([a[@"tg55Stage"] intValue]>=3&&count>=total));
}
static void TG70SelectionPulse(TG51ReactionIcon *iv,CFTimeInterval epoch){
    TG72RevealSelection(iv);CALayer *layer=iv.superview.layer;if(!layer)return;
    CAKeyframeAnimation *pulse=[CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
    pulse.values=@[@1.0,@.90,@1.08,@1.0];pulse.keyTimes=@[@0,@.16,@.48,@1];pulse.duration=.32;
    pulse.beginTime=[layer convertTime:epoch fromLayer:nil];pulse.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [layer addAnimation:pulse forKey:@"tg70.selection"];
}
static void TG70StartSynchronized(TG51ReactionIcon *iv,NSString *centerKey,NSDictionary *center,NSString *effectKey,NSDictionary *effect){
    // Install all visuals on this main-thread turn from the very same clock.
    CFTimeInterval epoch=CACurrentMediaTime();
    TG70ClearEffect();
    TG72RevealSelection(iv);iv.alpha=1;iv.tg71RestorePoster=YES;
    if(TG70FramesReady(center))TG101PresentCenterReactionAt(iv,centerKey,center,epoch);
    if(TG70FramesReady(effect)&&effectKey.length&&iv.window){
        TG70EffectView=[TG71EffectView new];TG70EffectView.layer.actions=@{@"contents":[NSNull null],@"position":[NSNull null],@"bounds":[NSNull null]};TG70EffectView.layer.contentsGravity=kCAGravityResizeAspect;TG70EffectView.userInteractionEnabled=NO;TG70EffectView.isAccessibilityElement=NO;TG70EffectView.contentMode=UIViewContentModeScaleAspectFit;
        TG70EffectOwner=iv;TG70EffectKey=[effectKey copy];[iv.window addSubview:TG70EffectView];TG70PlaceEffect(iv);
        TG70PresentReactionAt(TG70EffectView,effectKey,effect,epoch);
    }
    TG70SelectionPulse(iv,epoch);
}

static void TG69CancelTap(void){
    TG73GIFSetTapWanted(nil);
    TG51ReactionIcon *old=TG69TappedIcon;old.tg68Replay=NO;TG56StopPlayback(old);TG70ClearEffectForIcon(old);TG70ClearEffect();
    TG69TappedIcon=nil;TG69TapTable=nil;TG69TapMessageID=0;TG69TapEmoji=nil;TG69TapSlot=nil;TG69PendingUntil=0;
}
void TG69RequestReactionTap(UITableView *table,uint32_t mid,id emoji){
    TG69CancelTap();if(!table||!mid||!TG75HasReaction(emoji)||!TGThemeMotion()||UIAccessibilityIsReduceMotionEnabled())return;
    const char *raw=tg_auth_store_slot();if(!raw)return;
    TG69TapSlot=[NSString stringWithUTF8String:raw];TG69TapTable=table;TG69TapMessageID=mid;TG69TapEmoji=[emoji copy];TG69PendingUntil=CACurrentMediaTime()+3;[TGMessageCell tg55ScheduleGIFTick];
}
static void TG69TapIcon(TG51ReactionIcon *iv){
    if(TG69TappedIcon!=iv){TG51ReactionIcon *old=TG69TappedIcon;old.tg68Replay=NO;TG56StopPlayback(old);TG70ClearEffectForIcon(old);TG70ClearEffect();}
    TG69TappedIcon=iv;iv.tg68Replay=YES;iv.alpha=1;iv.tg71RestorePoster=YES;iv.tg70CenterReadyAt=0;TG71GIFSetWarmWanted(nil);iv.tg69TapDeadline=CACurrentMediaTime()+8;TG56StopPlayback(iv);
}
BOOL TG71ReactionPlaying(UITableView *table){
    if(!table)return NO;TG51ReactionIcon *iv=TG69TappedIcon;if(!iv.window||(!TG56PlaybackActive(iv)&&TG70EffectOwner!=iv))return NO;for(UIView *v=iv;v;v=v.superview)if(v==table)return YES;return NO;
}
BOOL TG72ReactionVisualBusy(UITableView *table){return table&&(TG74ReactionPreparing(table)||TG71ReactionPlaying(table)||(TG69TapTable==table&&TG69PendingUntil>CACurrentMediaTime()));}
void TG72CancelReactionVisual(UITableView *table){
    if(TG74ReactionPreparing(table))TG74AbortPreparation();
    if(TG72ReactionVisualBusy(table)||TG69TapTable==table)TG69CancelTap();
}
static void TG69ConsumeTap(TG51ReactionIcon *iv){
    TG72RevealSelection(iv);iv.tg68Replay=NO;iv.alpha=1;TG69TapTable=nil;TG69TapMessageID=0;TG69TapEmoji=nil;TG69TapSlot=nil;TG69PendingUntil=0;
}
// Static preview surface used by both the context strip and reaction choice list.
// It shares the same poster, raw media and WebP caches as message capsules.
static NSHashTable *TG69PreviewViews;
static NSTimer *TG69PreviewTimer;
static BOOL TG69PreviewTickQueued;
static UIImage *TG71CachedPoster(NSDictionary *doc,NSString *slot){
    if(TG45AnimatedSticker(doc)){NSDictionary *full=TG41GIFCached(TG68ReactionAnimationKey(doc,slot)),*a=TG41GIFCached(TG64ReactionPosterKey(doc,slot));return full[@"poster"]?:[full[@"frames"] firstObject]?:a[@"poster"]?:[a[@"frames"] firstObject];}
    if(TG51StaticSticker(doc)){NSMutableDictionary *photo=[TGStickerPhoto(doc) mutableCopy];if(photo){photo[@"tgPickerPreview"]=@YES;photo[@"tg64Reaction"]=@YES;return TGPhotoCached(photo,NO);}}
    return nil;
}
// Commit the count, selection, geometry, and ready animation within one CA transaction.
static void TG74FinishPreparation(TG74ReactionPreparation *p,BOOL animate){
    if(TG74Preparing!=p)return;
    void (^commit)(void)=p.commit;p.commit=nil;TG74Preparing=nil;
    if(!commit){TG73GIFSetTapWanted(nil);return;}
    [CATransaction begin];[CATransaction setDisableActions:YES];
    if(animate){
        TG69RequestReactionTap(p.table,p.mid,p.emoji);
        TG74CommitReady=p;
    }else TG69CancelTap();
    commit();
    TG74CommitReady=nil;
    // If the target is gone (scroll/reuse/navigation), do not replay later.
    if(TG69TapTable==p.table&&TG69TapMessageID==p.mid)TG69CancelTap();
    [CATransaction commit];
}
static void TG74TryPrepare(TG74ReactionPreparation *p);
static void TG74QueuePrepare(TG74ReactionPreparation *p){
    if(TG74Preparing!=p||p.tickQueued)return;p.tickQueued=YES;
    // Bounded single retry chain for busy decoder / raw-key contention; frame-ready
    // notifications also wake this immediately, rather than waiting for this period.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.08*NSEC_PER_SEC)),dispatch_get_main_queue(),^{p.tickQueued=NO;if(TG74Preparing==p)TG74TryPrepare(p);});
}
static void TG74TryPrepare(TG74ReactionPreparation *p){
    if(!p||TG74Preparing!=p)return;
    if(!p.slot.length||!tg_auth_store_matches(p.slot.UTF8String)||tg_auth_store_disabled()){TG74AbortPreparation();return;}
    CFTimeInterval now=CACurrentMediaTime();
    BOOL visible=p.table.window!=nil&&[[UIApplication sharedApplication] applicationState]==UIApplicationStateActive;
    BOOL motion=TGThemeMotion()&&!UIAccessibilityIsReduceMotionEnabled();
    if(TG74Decide(now,p.deadline,visible,motion,0,0,0,0,0,0)==TG74CommitStill){TG74FinishPreparation(p,NO);return;}
    BOOL custom=TG75IsCustom(p.emoji);
    if(!p.document&&!custom)p.document=TG71CachedStandardReaction(p.emoji,p.slot);
    if(!p.document){
        if(!p.catalogRequested){p.catalogRequested=YES;
            void (^resolved)(NSDictionary *)=^(NSDictionary *doc){
                if(TG74Preparing!=p)return;p.document=doc;
                if(doc)TG74TryPrepare(p);else TG74FinishPreparation(p,NO);
            };
            if(custom)TG51ResolveCustomEmoji(p.emoji,p.slot,resolved);else TG64ResolveStandardReaction(p.emoji,p.slot,resolved);
        }
        TG74QueuePrepare(p);return;
    }
    if(TG51StaticSticker(p.document)){
        p.poster=TG71CachedPoster(p.document,p.slot);
        if(p.poster){TG74FinishPreparation(p,YES);return;}
        if(!p.photoRequested){
            NSMutableDictionary *photo=[TGStickerPhoto(p.document) mutableCopy];if(!photo){TG74FinishPreparation(p,NO);return;}
            photo[@"tgPickerPreview"]=@YES;photo[@"tg64Reaction"]=@YES;p.photoRequested=YES;
            BOOL accepted=TGPhotoFetch(photo,NO,^(UIImage *im,NSString *error){
                (void)error;if(TG74Preparing!=p)return;
                p.poster=im;TG74FinishPreparation(p,im!=nil);
            });
            if(!accepted)p.photoRequested=NO;
        }
        TG74QueuePrepare(p);return;
    }
    if(!TG45AnimatedSticker(p.document)){TG74FinishPreparation(p,NO);return;}
    p.centerKey=TG68ReactionAnimationKey(p.document,p.slot);
    if(!p.centerKey.length){TG74FinishPreparation(p,NO);return;}
    NSDictionary *effectDoc=custom?nil:TG70ReactionAround(p.emoji,p.slot);
    p.effectKey=effectDoc?TG71EffectKey(effectDoc,p.slot):nil;
    if([p.effectKey isEqual:p.centerKey])p.effectKey=nil;
    p.center=TG41GIFCached(p.centerKey);p.effect=p.effectKey?TG41GIFCached(p.effectKey):nil;
    BOOL ready=TG70FramesReady(p.center),effectReady=TG70FramesReady(p.effect);
    if(ready&&!p.centerReadyAt)p.centerReadyAt=now;
    BOOL effectFailed=p.effectKey&&TG42GIFFailure(p.effectKey)!=nil&&!TG64ReactionPosterCanRequest(p.effectKey);
    BOOL terminal=p.center&&[p.center[@"frames"] count]<2&&(![p.centerKey hasSuffix:@".tgs"]||[p.center[@"tg55Stage"] intValue]>=3);
    TG74CommitDecision decision=TG74Decide(now,p.deadline,visible,motion,ready,p.effectKey!=nil,effectReady,effectFailed,p.centerReadyAt?now-p.centerReadyAt:0,terminal);
    if(decision==TG74CommitMotion){
        if(!effectReady){p.effect=nil;p.effectKey=nil;}
        TG74FinishPreparation(p,YES);return;
    }
    // A terminal still is committed as a still, not a delayed animation.
    if(decision==TG74CommitStill){p.poster=p.center[@"poster"]?:[p.center[@"frames"] firstObject];TG74FinishPreparation(p,p.poster!=nil);return;}
    if(!p.referenceRetried&&!ready&&[TG42GIFFailure(p.centerKey) isEqual:@"reference"]){
        p.referenceRetried=YES;TG42GIFRetryReference(p.centerKey);if(p.effectKey)TG42GIFRetryReference(p.effectKey);
        if(custom)TG51InvalidateCustomEmoji(p.emoji,p.slot);else TG64InvalidateStandardReaction(p.slot);p.document=nil;p.catalogRequested=NO;p.centerReadyAt=0;TG74QueuePrepare(p);return;
    }
    NSMutableSet *wanted=[NSMutableSet setWithObject:p.centerKey];if(p.effectKey)[wanted addObject:p.effectKey];TG73GIFSetTapWanted(wanted);
    if(!ready&&TG64ReactionPosterCanRequest(p.centerKey))TG68ReactionAnimationRequest(p.document,p.slot);
    if(p.effectKey&&!effectReady&&!effectFailed&&TG64ReactionPosterCanRequest(p.effectKey))TG71EffectRequest(effectDoc,p.slot);
    TG74QueuePrepare(p);
}
void TG74PrepareReactionTap(UITableView *table,uint32_t mid,id emoji,void (^commit)(void)){
    if(!commit)return;
    if(TG74Preparing)TG74FinishPreparation(TG74Preparing,NO);
    TG69CancelTap();
    const char *raw=tg_auth_store_slot();
    if(!table.window||!mid||!TG75HasReaction(emoji)||!raw||!TGThemeMotion()||UIAccessibilityIsReduceMotionEnabled()){commit();return;}
    TG74ReactionPreparation *p=[TG74ReactionPreparation new];p.table=table;p.mid=mid;p.emoji=emoji;p.slot=[NSString stringWithUTF8String:raw];p.commit=commit;p.deadline=CACurrentMediaTime()+3;TG74Preparing=p;
    TG71GIFSetWarmWanted(nil);
    static dispatch_once_t once;dispatch_once(&once,^{
        [[NSNotificationCenter defaultCenter] addObserverForName:TG55AnimationReadyNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n){(void)n;if(TG74Preparing)TG74TryPrepare(TG74Preparing);}];
    });
    TG74TryPrepare(p);
}
static BOOL TG69PreviewVisible(TG51ReactionIcon *v){
    UIWindow *window=v.window;if(!window||CGRectIsEmpty(v.bounds))return NO;
    CGRect r=[v convertRect:v.bounds toView:window];
    for(UIView *p=v;p;p=p.superview){if(p.hidden||p.alpha<.01)return NO;if(p.clipsToBounds||p==window)r=CGRectIntersection(r,[p convertRect:p.bounds toView:window]);if(CGRectIsNull(r)||CGRectIsEmpty(r))return NO;}
    return YES;
}
@interface TG69PreviewDriver : NSObject
+ (void)tick:(NSTimer *)timer;
+ (void)wake;
@end
@implementation TG69PreviewDriver
+ (void)wake{
    if(TG69PreviewTickQueued)return;TG69PreviewTickQueued=YES;
    dispatch_async(dispatch_get_main_queue(),^{TG69PreviewTickQueued=NO;[self tick:nil];});
}
+ (void)tick:(NSTimer *)timer{
    (void)timer;
    NSMutableSet *keys=[NSMutableSet new];NSMutableDictionary *jobs=[NSMutableDictionary new];
    NSUInteger budget=8,posterBudget=4;
    const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;
    BOOL active=slot.length&&!tg_auth_store_disabled()&&[UIApplication sharedApplication].applicationState==UIApplicationStateActive;
    for(TG51ReactionIcon *iv in TG69PreviewViews.allObjects){
        if(!active||iv.image||iv.loading||![iv.slot isEqual:slot]||!TG69PreviewVisible(iv))continue;
        if(!iv.document){
            if(!budget||CACurrentMediaTime()<iv.retryAt)continue;
            --budget;iv.loading=YES;NSUInteger generation=iv.generation;__weak TG51ReactionIcon *weak=iv;
            void (^resolved)(NSDictionary *)=^(NSDictionary *doc){TG51ReactionIcon *v=weak;if(!v||v.generation!=generation||![v.slot isEqual:slot]||!tg_auth_store_matches(slot.UTF8String))return;v.loading=NO;v.document=doc;v.retryAt=doc?0:CACurrentMediaTime()+3;if(doc)[TG69PreviewDriver wake];};
            if(iv.documentID)TG51ResolveCustomEmoji(iv.documentID,slot,resolved);else TG64ResolveStandardReaction(iv.standardEmoji,slot,resolved);continue;
        }
        NSDictionary *doc=iv.document;
        if(TG45AnimatedSticker(doc)){
            NSString *key=TG64ReactionPosterKey(doc,slot),*fullKey=TG68ReactionAnimationKey(doc,slot);if(!key)continue;
            NSDictionary *full=TG41GIFCached(fullKey),*a=TG41GIFCached(key);
            UIImage *poster=full[@"poster"]?:[full[@"frames"] firstObject]?:a[@"poster"]?:[a[@"frames"] firstObject];
            if(poster){iv.image=poster;continue;}
            if([TG42GIFFailure(key) isEqual:@"reference"]&&CACurrentMediaTime()>=iv.retryAt){if(iv.documentID)TG51InvalidateCustomEmoji(iv.documentID,slot);else TG64InvalidateStandardReaction(slot);TG42GIFRetryReference(key);iv.document=nil;iv.retryAt=CACurrentMediaTime()+3;continue;}
            [keys addObject:key];if(posterBudget&&TG64ReactionPosterCanRequest(key)&&!jobs[key]){--posterBudget;jobs[key]=doc;}
        }else if(TG51StaticSticker(doc)){
            NSMutableDictionary *photo=[TGStickerPhoto(doc) mutableCopy];if(!photo)continue;
            photo[@"tgPickerPreview"]=@YES;photo[@"tg64Reaction"]=@YES;
            UIImage *cached=TGPhotoCached(photo,NO);if(cached){iv.image=cached;continue;}
            if(!budget||CACurrentMediaTime()<iv.retryAt)continue;
            --budget;iv.loading=YES;NSUInteger generation=iv.generation;__weak TG51ReactionIcon *weak=iv;
            BOOL accepted=TGPhotoFetch(photo,NO,^(UIImage *im,NSString *error){TG51ReactionIcon *v=weak;if(!v||v.generation!=generation||![v.slot isEqual:slot]||!tg_auth_store_matches(slot.UTF8String))return;v.loading=NO;v.image=im;v.retryAt=CACurrentMediaTime()+3;if(error.length&&[error rangeOfString:@"FILE_REFERENCE_"].location!=NSNotFound){if(v.documentID)TG51InvalidateCustomEmoji(v.documentID,slot);else TG64InvalidateStandardReaction(slot);v.document=nil;}});
            if(!accepted){iv.loading=NO;iv.retryAt=CACurrentMediaTime()+.5;}
        }
    }
    TG69GIFSetMenuWanted(keys);
    for(NSDictionary *doc in jobs.allValues)TG64ReactionPosterRequest(doc,slot);
    if(!TG69PreviewViews.count){[TG69PreviewTimer invalidate];TG69PreviewTimer=nil;TG69GIFSetMenuWanted(nil);}
}
@end
static void TG69PreviewAttach(TG51ReactionIcon *view){
    if(!TG69PreviewViews)TG69PreviewViews=[NSHashTable weakObjectsHashTable];
    [TG69PreviewViews addObject:view];
    static dispatch_once_t once;dispatch_once(&once,^{[[NSNotificationCenter defaultCenter] addObserverForName:TG55AnimationReadyNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n){(void)n;if(TG69PreviewViews.count)[TG69PreviewDriver wake];}];});
    if(!TG69PreviewTimer){TG69PreviewTimer=[NSTimer timerWithTimeInterval:.25 target:[TG69PreviewDriver class] selector:@selector(tick:) userInfo:nil repeats:YES];[[NSRunLoop mainRunLoop] addTimer:TG69PreviewTimer forMode:NSRunLoopCommonModes];}
    [TG69PreviewDriver wake];
}
static void TG69PreviewDetach(TG51ReactionIcon *view){
    [TG69PreviewViews removeObject:view];view.generation++;view.loading=NO;
    if(!TG69PreviewViews.count){[TG69PreviewTimer invalidate];TG69PreviewTimer=nil;TG69GIFSetMenuWanted(nil);}else [TG69PreviewDriver wake];
}
UIImageView *TG69NewReactionPreview(id emoji){
    TG51ReactionIcon *v=[[TG51ReactionIcon alloc]initWithFrame:CGRectMake(0,0,32,32)];
    v.clipsToBounds=YES;v.userInteractionEnabled=NO;v.isAccessibilityElement=NO;
    const char *raw=tg_auth_store_slot();TG51ResetReactionIcon(v,emoji,raw?[NSString stringWithUTF8String:raw]:nil);v.tg69Preview=YES;
    UILabel *placeholder=[[UILabel alloc]initWithFrame:v.bounds];placeholder.tag=691;placeholder.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;placeholder.text=@"…";placeholder.textAlignment=NSTextAlignmentCenter;placeholder.font=[UIFont systemFontOfSize:15];placeholder.textColor=TGThemeColor(@"secondary");placeholder.isAccessibilityElement=NO;[v addSubview:placeholder];
    if([emoji isKindOfClass:[NSString class]])v.document=TG71CachedStandardReaction(emoji,v.slot);if(v.document)v.image=TG71CachedPoster(v.document,v.slot);
    return v;
}
// Bounded idle warmup: quick menu posters first, then one common reaction pair.
static NSUInteger TG71WarmGeneration;
void TG71WarmReactionMenu(UITableView *table,NSArray *symbols){
    if(!table||!symbols.count)return;
    NSUInteger generation=++TG71WarmGeneration;TG71GIFSetWarmWanted(nil);
    NSArray *quick=[symbols subarrayWithRange:NSMakeRange(0,MIN((NSUInteger)7,symbols.count))];
    __weak UITableView *weak=table;
    const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;
    CFTimeInterval deadline=CACurrentMediaTime()+20;
    __block NSUInteger index=0;
    __block void (^advance)(void);
    advance=^{
        UITableView *t=weak;
        if(generation!=TG71WarmGeneration){advance=nil;return;}
        if(!t.window||!slot.length||!tg_auth_store_matches(slot.UTF8String)||CACurrentMediaTime()>deadline||[UIApplication sharedApplication].applicationState!=UIApplicationStateActive||index>=quick.count+2){TG71GIFSetWarmWanted(nil);advance=nil;return;}
        if(t.dragging||t.decelerating||TG69PreviewViews.count||TG69TappedIcon.tg68Replay||TG56PlaybackActive(TG69TappedIcon)||TG70EffectView){TG71GIFSetWarmWanted(nil);}
        else if(TG42GIFHasWork()){/* Keep an admitted warm request alive. */}
        else {
            NSString *emoji=quick[index<quick.count?index:0];
            NSDictionary *doc=TG71CachedStandardReaction(emoji,slot);
            BOOL center=index==quick.count,effect=index==quick.count+1;
            if(effect)doc=TG70ReactionAround(emoji,slot);
            NSString *key=effect?TG71EffectKey(doc,slot):center?TG68ReactionAnimationKey(doc,slot):TG64ReactionPosterKey(doc,slot);
            if(!doc){if(effect){index++;TG71GIFSetWarmWanted(nil);} /* Otherwise catalog may still be loading. */}
            else if(!key||(center||effect?TG70FramesReady(TG41GIFCached(key)):TG71CachedPoster(doc,slot)!=nil)){index++;TG71GIFSetWarmWanted(nil);}
            else if(TG42GIFFailure(key)){index++;TG71GIFSetWarmWanted(nil);}
            else{TG71GIFSetWarmWanted([NSSet setWithObject:key]);if(center)TG68ReactionAnimationRequest(doc,slot);else if(effect)TG71EffectRequest(doc,slot);else TG64ReactionPosterRequest(doc,slot);}
        }
        if(advance)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.30*NSEC_PER_SEC)),dispatch_get_main_queue(),advance);
    };
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.65*NSEC_PER_SEC)),dispatch_get_main_queue(),advance);
}
static BOOL TG51HasCustomReactions(NSDictionary *row){for(NSDictionary *r in row[@"tgReactions"])if(TG64GraphicReaction(r))return YES;return NO;}
static const CGFloat TG67ReactionIconSide=24.0;
static const CGFloat TG67ReactionHeight=30.0;
static const CGFloat TG67ReactionGap=4.0;
static CGFloat TGReactionWidth(NSDictionary *message, NSDictionary *r, CGFloat available) {
    NSString *emoji=r[@"emoji"]?:@"?";BOOL chosen=[r[@"chosen"] boolValue];
    BOOL reserve=[message[@"tgReactionPrivate"] boolValue]&&![message[@"tgReactionMin"] boolValue]&&!chosen&&[r[@"count"] integerValue]==1&&[r[@"kind"] isEqual:@"reactionEmoji"];
    BOOL custom=TG64GraphicReaction(r);NSString *title=custom?[NSString stringWithFormat:@"%@",r[@"count"]?:@0]:[NSString stringWithFormat:@"%@ %@",emoji,r[@"count"]?:@0];
    static NSCache *cache;static UIFont *regular,*bold;static dispatch_once_t once;
    dispatch_once(&once,^{cache=[NSCache new];cache.countLimit=512;regular=[UIFont systemFontOfSize:13];bold=[UIFont boldSystemFontOfSize:13];});
    NSString *key=[NSString stringWithFormat:@"%d:%d:%d:%@",chosen,reserve,custom,title];NSNumber *hit=[cache objectForKey:key];
    CGFloat w;if(hit)w=hit.doubleValue;else{
        UIFont *font=chosen?bold:regular;NSDictionary *attrs=@{NSFontAttributeName:font};
        w=ceil([title sizeWithAttributes:attrs].width)+14+(custom?TG67ReactionIconSide+3:0);
        if(reserve)w+=23;
        [cache setObject:@(w) forKey:key];
    }
    return MIN(MAX(1,available),MAX(41,w));
}
static CGRect TGReactionNext(CGFloat available, CGFloat w, CGFloat *x, CGFloat *y) {
    if(*x>0&&*x+w>available){*x=0;*y+=TG67ReactionHeight+TG67ReactionGap;}
    CGRect r=CGRectMake(*x,*y,w,TG67ReactionHeight);*x+=w+TG67ReactionGap;return r;
}
static CGFloat TGReactionHeight(NSDictionary *message, CGFloat available) {
    NSArray *rows=message[@"tgReactions"];if(!rows.count)return 0;
    available=MAX(1,available);CGFloat x=0,y=1;
    for(NSDictionary *r in rows)TGReactionNext(available,TGReactionWidth(message,r,available),&x,&y);
    return y+TG67ReactionHeight+1;
}
static CGSize TGBubbleSizeUncached(
    NSDictionary *message,
    CGFloat width
)
{
    CGFloat maximum =
        TGMaximumBubbleWidth(MAX(80,width-(TGGroupAvatar(message)?40:0)));

    CGFloat textLimit =
        maximum - 24;

    NSString *text =
        TG25Text(message);

    BOOL poll=[message[@"tgPoll"][@"answers"] count]>0;
    CGRect rect = poll?CGRectZero:TG97Measure(text,message,textLimit);

    NSString *sender =
        (TGDisplayOutgoing(message)||[message[@"tgGroupPrev"] boolValue])
        ? @""
        : (message[@"sender"] ?: @"");

    CGFloat senderHeight =
        sender.length ? 18 : 0;

    CGFloat metaWidth =
        [TGMessageMeta(message)
            sizeWithAttributes:@{
                NSFontAttributeName:
                    [UIFont systemFontOfSize:11]
            }].width;

    if(TGHasReceipt(message))metaWidth+=21;
    CGFloat senderWidth =
        [sender sizeWithAttributes:@{
            NSFontAttributeName:
                [UIFont boldSystemFontOfSize:12]
        }].width;

    CGFloat bubbleWidth =
        MIN(maximum,
            MAX(104,
                MAX(
                    ceil(rect.size.width),
                    MAX(metaWidth, senderWidth)
                ) + 24));

    if(TG46EmojiCandidate(message))bubbleWidth=MIN(maximum,MAX(bubbleWidth,120));
    if(TG92Preview(message))bubbleWidth=MIN(maximum,MAX(bubbleWidth,300));
    CGFloat metadataHeight=TG26MetadataHeight(message);
    if(metadataHeight>0)bubbleWidth=MIN(maximum,MAX(bubbleWidth,230));
    BOOL compactGIF=TG43CompactGIF(message)&&senderHeight==0;BOOL album=[message[@"tgAlbumRows"] count]>1;BOOL visual=TGVisualMedia(message), pending=message[@"tgUploadToken"]!=nil;
    CGFloat albumHeight=0;if(album){TGAlbumRect rects[10];albumHeight=TGAlbumGeometry(message[@"tgAlbumRows"],MIN(maximum,384)-24,rects);bubbleWidth=MIN(maximum,MAX(104,ceil(TGAlbumUsedWidth(rects,[message[@"tgAlbumRows"] count]))+24));}else if(visual)bubbleWidth=MIN(maximum,MAX(104,TGMediaFit(message,maximum-(compactGIF?8:24)).width+(compactGIF?8:24)));
    else if(pending||[message[@"document"] count])bubbleWidth=MIN(maximum,MAX(bubbleWidth,270));
    if(!visual&&!pending&&TGAudioIsAudio(message[@"document"])&&![message[@"document"][@"tgVoice"] boolValue]){
        NSString *title=message[@"document"][@"tgAudioTitle"]?:message[@"document"][@"name"];
        if([title isKindOfClass:[NSString class]])bubbleWidth=MIN(maximum,MAX(bubbleWidth,ceil([title sizeWithAttributes:@{NSFontAttributeName:[UIFont boldSystemFontOfSize:13]}].width)+70));
    }
    if(TGPlainPhoto(message))bubbleWidth=MIN(maximum,MAX(bubbleWidth,MIN(maximum,340)));
    if(!visual&&[message[@"tgReactions"] count])bubbleWidth=MIN(maximum,MAX(bubbleWidth,[message[@"tg95Discussion"] boolValue]?140:210));
    if(poll)bubbleWidth=MIN(maximum,MAX(bubbleWidth,330));
    if(!poll&&bubbleWidth-24!=textLimit)rect=TG97Measure(text,message,bubbleWidth-24);
    BOOL hasText=text.length>0;
    CGFloat bubbleHeight=(poll?TG27PollHeight(message[@"tgPoll"],bubbleWidth-24):(hasText?MAX(TG46EmojiCandidate(message)?88:20,ceil(rect.size.height)):0))+senderHeight+34+metadataHeight;
    if(album)bubbleHeight+=albumHeight+8;else if(visual)bubbleHeight+=TGMediaFit(message,bubbleWidth-(compactGIF?8:TGPlainPhoto(message)?0:24)).height+8;
    else if(pending)bubbleHeight+=62;
    else if([message[@"document"] count]){bubbleHeight+=50;if(!hasText&&[message[@"document"][@"tgVoice"] boolValue])bubbleHeight-=5;}
    else if(!hasText)bubbleHeight+=20;
    bubbleHeight+=TGReactionHeight(message,bubbleWidth-24)+TG92PreviewHeight(message);
    if(TGCellRound(message))bubbleHeight-=6;if(compactGIF)bubbleHeight-=34;
    return CGSizeMake(
        bubbleWidth,
        bubbleHeight
    );
}

// Cache only the inputs that affect the audited plain-bubble geometry. No disk storage.
static CGSize TGBubbleSize(NSDictionary *m,CGFloat width) {
    // Conservative regression isolation: Saved Messages uses exact pre-cache sizing.
    if([m[@"tgSavedPresentation"] boolValue])return TGBubbleSizeUncached(m,width);
    NSString *text=TG25Text(m),*sender=(TGDisplayOutgoing(m)||[m[@"tgGroupPrev"] boolValue])?@"":(m[@"sender"]?:@"");
    NSString *meta=TGMessageMeta(m);
    BOOL dynamic=TG46EmojiCandidate(m)||[m[@"tgPoll"] count]||TGIsServiceRow(m)||[m[@"tgAlbumCollapsed"] boolValue]||[m[@"photo"] count]||[m[@"document"] count]||[m[@"tgAlbumRows"] count]||m[@"tgUploadToken"]||TGCellRound(m)||[m[@"tgReactions"] count]||[m[@"tg97Entities"] count]||TG92Preview(m)||TG26MetadataHeight(m)>0;
    if(![NSThread isMainThread]||!TG111BubbleEligible(width,text.length,sender.length,meta.length,dynamic))return TGBubbleSizeUncached(m,width);
    static NSCache *cache;static NSUInteger hits,misses;
    if(!cache){cache=[NSCache new];cache.countLimit=512;cache.totalCostLimit=512*1024;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidReceiveMemoryWarningNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note){(void)note;[cache removeAllObjects];}];}
    NSArray *key=@[[text copy],[sender copy],[meta copy],@(width),@(TGThemeRevision()),@(TGThemeFontSize()),@(TGGroupAvatar(m)),@(TGHasReceipt(m))];
    NSValue *value=[cache objectForKey:key];CGSize size;
    if(value){hits++;size=value.CGSizeValue;}else{misses++;size=TGBubbleSizeUncached(m,width);[cache setObject:[NSValue valueWithCGSize:size] forKey:key cost:256+2*(text.length+sender.length+meta.length)];}
    if((hits+misses)%64==0&&TGPerfEnabled()){TGPerfMetric(@"bubble_cache_hits_total",hits);TGPerfMetric(@"bubble_cache_misses_total",misses);}
    return size;
}


@class TGRoundTimelineView;
@interface TGRoundTimelineGesture : UIGestureRecognizer
@property(nonatomic,weak) UITouch *activeTouch;
@end
@interface TGRoundTimelineView : UIView
@property(nonatomic,strong) CAShapeLayer *track,*progress,*handle;
@property(nonatomic,strong) UILabel *clock;
@property(nonatomic) double fraction,duration;
@property(nonatomic) BOOL scrubbing;
@property(nonatomic,strong) NSMutableArray *lockedScrolls;
@property(nonatomic) double startFraction,lastAngle;
@property(nonatomic,strong) TGRoundTimelineGesture *scrubGesture;
- (BOOL)startScrub:(UITouch *)touch;
- (void)moveScrub:(UITouch *)touch;
- (void)finishScrub:(BOOL)commit;
@property(nonatomic,copy) void (^seek)(double);
@property(nonatomic,copy) BOOL (^canSeek)(void);
@end
@implementation TGRoundTimelineGesture
- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
    if(self.activeTouch)return;
    TGRoundTimelineView *timeline=(TGRoundTimelineView *)self.view;
    UITouch *touch=[touches anyObject];
    if(![timeline startScrub:touch]){self.state=UIGestureRecognizerStateFailed;return;}
    self.activeTouch=touch;self.state=UIGestureRecognizerStateBegan;
}
- (void)touchesMoved:(NSSet *)touches withEvent:(UIEvent *)event {
    if(!self.activeTouch||![touches containsObject:self.activeTouch])return;
    [(TGRoundTimelineView *)self.view moveScrub:self.activeTouch];self.state=UIGestureRecognizerStateChanged;
}
- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event {
    if(!self.activeTouch||![touches containsObject:self.activeTouch])return;
    TGRoundTimelineView *timeline=(TGRoundTimelineView *)self.view;
    [timeline moveScrub:self.activeTouch];[timeline finishScrub:YES];self.activeTouch=nil;self.state=UIGestureRecognizerStateEnded;
}
- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event {
    if(!self.activeTouch||![touches containsObject:self.activeTouch])return;
    [(TGRoundTimelineView *)self.view finishScrub:NO];self.activeTouch=nil;self.state=UIGestureRecognizerStateCancelled;
}
- (void)reset {[(TGRoundTimelineView *)self.view finishScrub:NO];self.activeTouch=nil;[super reset];}
@end
@implementation TGRoundTimelineView
- (instancetype)initWithFrame:(CGRect)frame {if((self=[super initWithFrame:frame])){
    self.backgroundColor=[UIColor clearColor];self.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    self.track=[CAShapeLayer layer];self.progress=[CAShapeLayer layer];self.handle=[CAShapeLayer layer];
    for(CAShapeLayer *l in @[self.track,self.progress]){l.fillColor=[UIColor clearColor].CGColor;l.lineWidth=2.5;l.lineCap=kCALineCapRound;[self.layer addSublayer:l];}
    self.track.strokeColor=[UIColor colorWithWhite:0 alpha:.35].CGColor;self.progress.strokeColor=[UIColor whiteColor].CGColor;self.handle.fillColor=[UIColor whiteColor].CGColor;[self.layer addSublayer:self.handle];
    self.clock=[UILabel new];self.clock.font=[UIFont systemFontOfSize:11];self.clock.textColor=[UIColor whiteColor];self.clock.textAlignment=NSTextAlignmentCenter;self.clock.backgroundColor=[UIColor colorWithWhite:0 alpha:.65];self.clock.layer.cornerRadius=9;self.clock.clipsToBounds=YES;[self addSubview:self.clock];self.accessibilityLabel=@"Video timeline";self.clock.userInteractionEnabled=NO;
    self.scrubGesture=[[TGRoundTimelineGesture alloc]initWithTarget:nil action:NULL];self.scrubGesture.cancelsTouchesInView=YES;self.scrubGesture.delaysTouchesBegan=NO;[self addGestureRecognizer:self.scrubGesture];
}return self;}
- (CGFloat)radius {return MAX(1,MIN(self.bounds.size.width,self.bounds.size.height)/2-5);}
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)event {(void)event;return !self.hidden&&self.duration>0&&self.canSeek&&self.canSeek()&&fabs(hypot(p.x-CGRectGetMidX(self.bounds),p.y-CGRectGetMidY(self.bounds))-[self radius])<=13;}
- (void)layoutSubviews {[super layoutSubviews];CGPoint c=CGPointMake(CGRectGetMidX(self.bounds),CGRectGetMidY(self.bounds));CGFloat r=[self radius];[CATransaction begin];[CATransaction setDisableActions:YES];self.track.frame=self.bounds;self.progress.frame=self.bounds;self.handle.frame=self.bounds;CGPathRef path=[UIBezierPath bezierPathWithArcCenter:c radius:r startAngle:-M_PI_2 endAngle:3*M_PI_2 clockwise:YES].CGPath;self.track.path=path;self.progress.path=path;[CATransaction commit];self.clock.frame=CGRectMake(c.x-48,self.bounds.size.height-34,96,18);[self render];}
- (void)render {double f=MAX(0,MIN(1,self.fraction));CGFloat a=f*2*M_PI-M_PI_2,r=[self radius];CGPoint c=CGPointMake(CGRectGetMidX(self.bounds)+r*cos(a),CGRectGetMidY(self.bounds)+r*sin(a));[CATransaction begin];[CATransaction setDisableActions:YES];self.progress.strokeEnd=f;self.handle.path=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(c.x-4,c.y-4,8,8)].CGPath;[CATransaction commit];int t=(int)floor(f*self.duration),d=(int)ceil(self.duration);NSString *text=[NSString stringWithFormat:@"%d:%02d / %d:%02d",t/60,t%60,d/60,d%60];if(![self.clock.text isEqual:text])self.clock.text=text;}
- (void)updateTime:(double)t duration:(double)d {if(!isfinite(d)||d<=0)return;self.duration=d;if(!self.scrubbing){self.fraction=MAX(0,MIN(1,t/d));[self render];}}
- (double)angleForTouch:(UITouch *)touch {
    CGPoint p=[touch locationInView:self];double x=p.x-CGRectGetMidX(self.bounds),y=p.y-CGRectGetMidY(self.bounds);
    if(hypot(x,y)<[self radius]*.25)return NAN;
    double angle=atan2(y,x)+M_PI_2;return angle<0?angle+2*M_PI:angle;
}
- (BOOL)startScrub:(UITouch *)touch {
    if(self.scrubbing||!self.canSeek||!self.canSeek()||![self pointInside:[touch locationInView:self] withEvent:nil])return NO;
    double angle=[self angleForTouch:touch];if(!isfinite(angle))return NO;
    self.startFraction=self.fraction;self.lastAngle=angle;self.scrubbing=YES;
    double f=angle/(2*M_PI);
    // Preserve the completed endpoint when grabbing the handle at twelve o'clock.
    if(self.fraction>.98&&f<.02)f=1;
    self.fraction=f;[self render];
    self.lockedScrolls=[NSMutableArray array];
    for(UIView *v=self.superview;v;v=v.superview){if([v isKindOfClass:[UIScrollView class]]){UIScrollView *scroll=(UIScrollView *)v;if(scroll.scrollEnabled){[self.lockedScrolls addObject:scroll];scroll.scrollEnabled=NO;}}}
    return YES;
}
- (void)moveScrub:(UITouch *)touch {
    if(!self.scrubbing)return;double angle=[self angleForTouch:touch];if(!isfinite(angle))return;
    double delta=angle-self.lastAngle;if(delta>M_PI)delta-=2*M_PI;else if(delta< -M_PI)delta+=2*M_PI;
    self.lastAngle=angle;if(fabs(delta)<1e-9)return;
    double f=self.fraction+delta/(2*M_PI);
    if(f>1)f-=1;else if(f<0)f+=1;
    self.fraction=f;[self render];
}
- (void)finishScrub:(BOOL)commit {
    if(!self.scrubbing)return;self.scrubbing=NO;
    NSArray *scrolls=self.lockedScrolls;self.lockedScrolls=nil;for(UIScrollView *scroll in scrolls)scroll.scrollEnabled=YES;
    if(commit&&self.seek)self.seek(self.fraction*self.duration);else{self.fraction=self.startFraction;[self render];}
}
- (void)willMoveToSuperview:(UIView *)newSuperview {if(newSuperview!=self.superview)[self finishScrub:NO];[super willMoveToSuperview:newSuperview];}
- (void)willMoveToWindow:(UIWindow *)newWindow {if(!newWindow)[self finishScrub:NO];[super willMoveToWindow:newWindow];}
@end


// Cached lexical mention ranges. TextKit is created only for a deliberate tap.
@interface TGMentionLabel : UILabel
@property(nonatomic,copy) void (^openMention)(NSString *);
@property(nonatomic,copy) NSArray *mentionMatches;
@property(nonatomic,copy) NSArray *tg97Entities;
@property(nonatomic,strong) NSMutableSet *tg99Revealed;
@property(nonatomic,copy) NSString *tg99Identity;
- (NSArray *)tg99HiddenRanges;
- (NSDictionary *)tg99SpecialAt:(CGPoint)p;
@property(nonatomic) BOOL tg97HasSpoiler;
@property(nonatomic) BOOL tg115HasTextAction;
- (NSString *)mentionAt:(CGPoint)point;
- (void)tg115ActivateAt:(CGPoint)point;
@property(nonatomic,copy) NSString *mentionText;
@property(nonatomic,copy) NSArray *mentionHitRegions;
@property(nonatomic) CGRect mentionHitBounds;
@property(nonatomic) CGRect mentionHitTextRect;
@property(nonatomic) NSTextAlignment mentionHitAlignment;
@property(nonatomic) NSLineBreakMode mentionHitBreakMode;
@property(nonatomic) NSInteger mentionHitLines;
- (NSMutableAttributedString *)mentionStyle:(NSString *)text;
- (BOOL)tgMarkExactHashtag:(NSString *)query inText:(NSMutableAttributedString *)marked color:(UIColor *)color;
@end
@implementation TGMentionLabel
- (instancetype)initWithFrame:(CGRect)frame {
    if((self=[super initWithFrame:frame])) {
        // Rendering only. A shared table recognizer dispatches completed taps.
        self.userInteractionEnabled=NO;
    }return self;
}
- (NSMutableAttributedString *)mentionStyle:(NSString *)text {
    text=text?:@"";
    if(![self.mentionText isEqualToString:text]) {
        static NSRegularExpression *regex;static NSCache *cache;static dispatch_once_t once;
        dispatch_once(&once,^{regex=[NSRegularExpression regularExpressionWithPattern:@"(?<![\\p{L}\\p{N}_@./])@([A-Za-z0-9_]{1,32})(?![\\p{L}\\p{N}_])|((?<![\\p{L}\\p{N}_@])(?:(?:https?://|www\\.|t\\.me/|mailto:)[^\\s<>\"\\u201c\\u201d]+(?<![.,!?;:)\\]}])))|((?<![\\p{L}\\p{M}\\p{N}_#@/])#(?:[\\p{L}\\p{M}\\p{N}_]+))" options:NSRegularExpressionCaseInsensitive error:nil];cache=[NSCache new];cache.countLimit=256;cache.totalCostLimit=256*1024;});
        NSArray *matches=[cache objectForKey:text];if(!matches){matches=[regex matchesInString:text options:0 range:NSMakeRange(0,text.length)];[cache setObject:matches forKey:[text copy] cost:text.length*2+matches.count*64];}
        self.mentionText=text;self.mentionMatches=matches;
    }
    self.tg115HasTextAction=self.mentionMatches.count>0;
    NSUInteger actionCount=0;
    for(NSDictionary *e in self.tg97Entities){
        if(++actionCount>256)break;
        if(TG97Range(e,text).location==NSNotFound)continue;
        NSString *kind=e[@"_"];
        if([kind isEqual:@"messageEntityTextUrl"]||[kind isEqual:@"messageEntitySpoiler"]||[kind isEqual:@"messageEntityPre"]){self.tg115HasTextAction=YES;break;}
    }
    NSMutableParagraphStyle *ps=[NSMutableParagraphStyle new];ps.lineBreakMode=NSLineBreakByWordWrapping;ps.alignment=self.textAlignment;NSMutableAttributedString *a=[[NSMutableAttributedString alloc]initWithString:text attributes:@{NSFontAttributeName:self.font,NSForegroundColorAttributeName:self.textColor,NSParagraphStyleAttributeName:ps}];
    for(NSTextCheckingResult *r in self.mentionMatches)[a addAttribute:NSForegroundColorAttributeName value:TGThemeColor(@"accent") range:r.range];
    self.tg97HasSpoiler=NO;for(NSDictionary *e in self.tg97Entities){if(TG97Range(e,text).location!=NSNotFound&&[e[@"_"] isEqual:@"messageEntitySpoiler"]){self.tg97HasSpoiler=YES;break;}}
    TG97Style(a,self.tg97Entities,NO);NSArray *hidden=[self tg99HiddenRanges];NSMutableString *accessible=[text mutableCopy];for(NSValue *v in hidden){NSRange r=v.rangeValue;[a addAttribute:NSForegroundColorAttributeName value:[UIColor clearColor] range:r];[a removeAttribute:NSUnderlineStyleAttributeName range:r];[a removeAttribute:NSStrikethroughStyleAttributeName range:r];[a removeAttribute:NSBackgroundColorAttributeName range:r];[accessible replaceCharactersInRange:r withString:[@"" stringByPaddingToLength:r.length withString:@"•" startingAtIndex:0]];}self.accessibilityLabel=hidden.count?accessible:text;self.userInteractionEnabled=NO;return a;
}
- (NSArray *)tg99HiddenRanges {NSMutableArray *ranges=[NSMutableArray array];NSUInteger count=0;for(NSDictionary *e in self.tg97Entities){if(++count>256)break;if(![e[@"_"] isEqual:@"messageEntitySpoiler"])continue;NSRange r=TG97Range(e,self.mentionText);if(r.location==NSNotFound)continue;NSValue *v=[NSValue valueWithRange:r];if(![self.tg99Revealed containsObject:v])[ranges addObject:v];}return ranges;}
- (BOOL)tg99RangeHidden:(NSRange)r {for(NSValue *v in [self tg99HiddenRanges])if(NSIntersectionRange(v.rangeValue,r).length)return YES;return NO;}
- (CGRect)tg99CodeHeader:(NSRange)r layout:(NSLayoutManager *)lm container:(NSTextContainer *)tc {NSRange g=[lm glyphRangeForCharacterRange:NSMakeRange(r.location,1) actualCharacterRange:NULL];if(!g.length)return CGRectNull;CGRect line=[lm lineFragmentUsedRectForGlyphAtIndex:g.location effectiveRange:NULL];return CGRectIntersection(self.bounds,CGRectMake(4,MAX(0,CGRectGetMinY(line)-25),MAX(0,self.bounds.size.width-8),22));}
- (NSDictionary *)tg99SpecialAt:(CGPoint)p {if(!self.tg97Entities.count||!self.attributedText.length||!CGRectContainsPoint(self.bounds,p))return nil;NSTextStorage *storage;NSTextContainer *tc;NSLayoutManager *lm=TG98Layout(self.attributedText,self.bounds.size.width,&storage,&tc);for(NSValue *v in [self tg99HiddenRanges]){NSRange glyphs=[lm glyphRangeForCharacterRange:v.rangeValue actualCharacterRange:NULL];__block BOOL hit=NO;[lm enumerateLineFragmentsForGlyphRange:glyphs usingBlock:^(CGRect line,CGRect used,NSTextContainer *container,NSRange lineRange,BOOL *stop){NSRange part=NSIntersectionRange(glyphs,lineRange);if(part.length&&CGRectContainsPoint([lm boundingRectForGlyphRange:part inTextContainer:container],p)){hit=YES;*stop=YES;}}];if(hit)return @{@"spoiler":v};}NSUInteger count=0;for(NSDictionary *e in self.tg97Entities){if(++count>256)break;if(![e[@"_"] isEqual:@"messageEntityPre"])continue;NSRange r=TG97Range(e,self.mentionText);if(r.location==NSNotFound||[self tg99RangeHidden:r])continue;CGRect header=[self tg99CodeHeader:r layout:lm container:tc];CGRect copy=CGRectMake(MAX(header.origin.x,CGRectGetMaxX(header)-86),header.origin.y,MIN(86,header.size.width),header.size.height);if(!CGRectIsNull(header)&&CGRectContainsPoint(copy,p))return @{@"code":[NSValue valueWithRange:r]};}return nil;}
- (BOOL)tgMarkExactHashtag:(NSString *)query inText:(NSMutableAttributedString *)marked color:(UIColor *)color {
    if(![query hasPrefix:@"#"]||query.length<2)return NO;
    static NSRegularExpression *tagOnly;static dispatch_once_t once;dispatch_once(&once,^{tagOnly=[NSRegularExpression regularExpressionWithPattern:@"^#[\\p{L}\\p{M}\\p{N}_]+$" options:0 error:nil];});
    NSRange full=NSMakeRange(0,query.length);NSTextCheckingResult *valid=[tagOnly firstMatchInString:query options:0 range:full];if(!valid||!NSEqualRanges(valid.range,full))return NO;
    for(NSTextCheckingResult *match in self.mentionMatches){NSRange tag=[match rangeAtIndex:3];if(tag.location==NSNotFound||NSMaxRange(tag)>marked.length)continue;
        if([[marked.string substringWithRange:tag] caseInsensitiveCompare:query]==NSOrderedSame)[marked addAttribute:NSBackgroundColorAttributeName value:color range:tag];
    }
    return YES;
}
// Keep geometry lazy: scrolling/reuse never constructs a TextKit stack.
- (void)drawTextInRect:(CGRect)rect {
    if(!self.tg97Entities.count||!self.attributedText.length){[super drawTextInRect:rect];return;}
    NSTextStorage *storage;NSTextContainer *tc;NSLayoutManager *lm=TG98Layout(self.attributedText,self.bounds.size.width,&storage,&tc);NSRange visible=[lm glyphRangeForTextContainer:tc];
    CGContextRef ctx=UIGraphicsGetCurrentContext();CGContextSaveGState(ctx);CGContextClipToRect(ctx,self.bounds);
    NSUInteger count=0;for(NSDictionary *e in self.tg97Entities){if(++count>256)break;BOOL quote=[e[@"_"] isEqual:@"messageEntityBlockquote"],pre=[e[@"_"] isEqual:@"messageEntityPre"];if(!quote&&!pre)continue;NSRange r=TG97Range(e,self.attributedText.string);if(r.location==NSNotFound)continue;NSRange glyphs=NSIntersectionRange(visible,[lm glyphRangeForCharacterRange:r actualCharacterRange:NULL]);if(!glyphs.length)continue;CGRect raw=[lm boundingRectForGlyphRange:glyphs inTextContainer:tc];CGRect block=CGRectIntersection(self.bounds,CGRectMake(0,MAX(0,CGRectGetMinY(raw)-3),self.bounds.size.width,raw.size.height+6));if(CGRectIsEmpty(block)||CGRectIsNull(block))continue;UIColor *accent=TGThemeColor(@"accent");[[accent colorWithAlphaComponent:.12] setFill];[[UIBezierPath bezierPathWithRoundedRect:block cornerRadius:5] fill];[accent setFill];[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,block.origin.y,3,block.size.height) cornerRadius:1.5] fill];if(quote){CGFloat x=CGRectGetMaxX(block)-13,y=CGRectGetMinY(block)+5;for(int i=0;i<2;i++){UIBezierPath *q=[UIBezierPath bezierPath];[q moveToPoint:CGPointMake(x+i*5,y)];[q addLineToPoint:CGPointMake(x+i*5+3,y)];[q addLineToPoint:CGPointMake(x+i*5+3,y+4)];[q addLineToPoint:CGPointMake(x+i*5,y+7)];[q closePath];[q fill];}}}
    [lm drawBackgroundForGlyphRange:visible atPoint:CGPointZero];[lm drawGlyphsForGlyphRange:visible atPoint:CGPointZero];
    NSUInteger headers=0;for(NSDictionary *e in self.tg97Entities){if(++headers>256)break;if(![e[@"_"] isEqual:@"messageEntityPre"])continue;NSRange r=TG97Range(e,self.attributedText.string);if(r.location==NSNotFound)continue;CGRect h=[self tg99CodeHeader:r layout:lm container:tc];if(CGRectIsNull(h)||CGRectIsEmpty(h))continue;UIColor *accent=TGThemeColor(@"accent");[[accent colorWithAlphaComponent:.13] setFill];[[UIBezierPath bezierPathWithRoundedRect:h cornerRadius:4] fill];NSString *lang=[e[@"language"] isKindOfClass:[NSString class]]&&[e[@"language"] length]?e[@"language"]:@"Code";NSMutableParagraphStyle *style=[NSMutableParagraphStyle new];style.lineBreakMode=NSLineBreakByTruncatingTail;NSDictionary *attrs=@{NSFontAttributeName:[UIFont systemFontOfSize:11],NSForegroundColorAttributeName:accent,NSParagraphStyleAttributeName:style};[lang drawInRect:CGRectMake(h.origin.x+5,h.origin.y+4,MAX(0,h.size.width-91),16) withAttributes:attrs];if(![self tg99RangeHidden:r]){CGFloat x=CGRectGetMaxX(h)-80,y=h.origin.y+6;[accent setStroke];UIBezierPath *icon=[UIBezierPath bezierPathWithRect:CGRectMake(x+3,y,7,8)];[icon appendPath:[UIBezierPath bezierPathWithRect:CGRectMake(x,y+3,7,8)]];icon.lineWidth=1;[icon stroke];[@"Copy Code" drawInRect:CGRectMake(x+14,h.origin.y+4,66,16) withAttributes:attrs];}}
    for(NSValue *v in [self tg99HiddenRanges]){NSRange glyphs=NSIntersectionRange(visible,[lm glyphRangeForCharacterRange:v.rangeValue actualCharacterRange:NULL]);if(!glyphs.length)continue;[lm enumerateLineFragmentsForGlyphRange:glyphs usingBlock:^(CGRect line,CGRect used,NSTextContainer *container,NSRange lineRange,BOOL *stop){NSRange part=NSIntersectionRange(glyphs,lineRange);if(!part.length)return;CGRect r=CGRectIntersection(self.bounds,[lm boundingRectForGlyphRange:part inTextContainer:container]);if(CGRectIsEmpty(r)||CGRectIsNull(r))return;[[TGThemeColor(@"secondary") colorWithAlphaComponent:.23] setFill];[[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:3] fill];[[TGThemeColor(@"secondary") colorWithAlphaComponent:.82] setFill];CGContextSaveGState(ctx);CGContextClipToRect(ctx,r);for(CGFloat y=r.origin.y+3;y<CGRectGetMaxY(r);y+=4)for(CGFloat x=r.origin.x+2+(((int)y)%3);x<CGRectGetMaxX(r);x+=5)CGContextFillEllipseInRect(ctx,CGRectMake(x,y,1.6,1.6));CGContextRestoreGState(ctx);}];}CGContextRestoreGState(ctx);
}
- (void)setAttributedText:(NSAttributedString *)text {
    [super setAttributedText:text];self.mentionHitRegions=nil;
}
- (NSArray *)resolvedMentionHitRegions {
    if((!self.mentionMatches.count&&!self.tg97Entities.count)||!self.attributedText.length||CGRectIsEmpty(self.bounds))return @[];
    CGRect rect=self.tg97Entities.count?self.bounds:[self textRectForBounds:self.bounds limitedToNumberOfLines:self.numberOfLines];
    if(CGRectIsEmpty(rect))return @[];
    if(self.mentionHitRegions&&CGRectEqualToRect(self.mentionHitBounds,self.bounds)&&CGRectEqualToRect(self.mentionHitTextRect,rect)&&self.mentionHitAlignment==self.textAlignment&&self.mentionHitBreakMode==self.lineBreakMode&&self.mentionHitLines==self.numberOfLines)return self.mentionHitRegions;
    NSMutableAttributedString *a=[self.attributedText mutableCopy];
    NSMutableParagraphStyle *style=[NSMutableParagraphStyle new];style.alignment=self.textAlignment;style.lineBreakMode=self.lineBreakMode;
    if(!self.tg97Entities.count)[a addAttribute:NSParagraphStyleAttributeName value:style range:NSMakeRange(0,a.length)];
    NSTextStorage *storage=[[NSTextStorage alloc]initWithAttributedString:a];
    NSLayoutManager *layout=[NSLayoutManager new];
    NSTextContainer *container=[[NSTextContainer alloc]initWithSize:self.tg97Entities.count?CGSizeMake(rect.size.width,CGFLOAT_MAX):rect.size];
    container.lineFragmentPadding=0;container.lineBreakMode=self.lineBreakMode;container.maximumNumberOfLines=self.numberOfLines;
    [layout addTextContainer:container];[storage addLayoutManager:layout];[layout ensureLayoutForTextContainer:container];
    NSRange visible=[layout glyphRangeForTextContainer:container];
    NSMutableArray *regions=[NSMutableArray array];
    NSMutableArray *targets=[NSMutableArray array];for(NSDictionary *e in self.tg97Entities){NSRange range=TG97Range(e,a.string);if(range.location==NSNotFound)continue;NSString *url=e[@"url"];if(range.location!=NSNotFound&&[e[@"_"] isEqual:@"messageEntityTextUrl"]&&[url isKindOfClass:[NSString class]]&&url.length)[targets addObject:@{@"range":[NSValue valueWithRange:range],@"name":[@"url:" stringByAppendingString:url]}];}
    for(NSTextCheckingResult *r in self.mentionMatches){
        if(NSMaxRange(r.range)>a.length)continue;BOOL overlap=NO;for(NSDictionary *target in targets)if(NSIntersectionRange([target[@"range"] rangeValue],r.range).length){overlap=YES;break;}if(overlap)continue;
        NSRange name=[r rangeAtIndex:1];if(name.location==NSNotFound)name=[r rangeAtIndex:2];if(name.location==NSNotFound)name=[r rangeAtIndex:3];
        if(name.location==NSNotFound||NSMaxRange(name)>self.mentionText.length)continue;
        NSString *username=[self.mentionText substringWithRange:name];if([r rangeAtIndex:2].location!=NSNotFound)username=[@"url:" stringByAppendingString:username];
        [targets addObject:@{@"range":[NSValue valueWithRange:r.range],@"name":username}];
    }
    for(NSDictionary *target in targets){if([self tg99RangeHidden:[target[@"range"] rangeValue]])continue;NSString *username=target[@"name"];NSRange glyphs=NSIntersectionRange(visible,[layout glyphRangeForCharacterRange:[target[@"range"] rangeValue] actualCharacterRange:NULL]);
        if(!glyphs.length)continue;
        [layout enumerateLineFragmentsForGlyphRange:glyphs usingBlock:^(CGRect lineRect,CGRect usedRect,NSTextContainer *tc,NSRange lineRange,BOOL *stop){
            NSRange part=NSIntersectionRange(glyphs,lineRange);if(!part.length)return;
            CGRect raw=[layout boundingRectForGlyphRange:part inTextContainer:tc];
            raw=CGRectIntersection(raw,CGRectMake(0,0,rect.size.width,rect.size.height));
            if(CGRectIsNull(raw)||CGRectIsEmpty(raw))return;
            raw=CGRectOffset(raw,rect.origin.x,rect.origin.y);
            CGRect hit=CGRectInset(raw,-8.0,-MAX(0.0,(44.0-CGRectGetHeight(raw))*0.5));
            [regions addObject:@{ @"raw":[NSValue valueWithCGRect:raw], @"hit":[NSValue valueWithCGRect:hit], @"name":username }];
        }];
    }
    self.mentionHitBounds=self.bounds;self.mentionHitTextRect=rect;self.mentionHitAlignment=self.textAlignment;self.mentionHitBreakMode=self.lineBreakMode;self.mentionHitLines=self.numberOfLines;
    self.mentionHitRegions=regions;return self.mentionHitRegions;
}
- (NSString *)mentionAt:(CGPoint)point {
    if(!self.openMention||self.hidden||!self.tg115HasTextAction||[self tg99SpecialAt:point])return nil;
    NSString *best=nil;CGFloat distance=CGFLOAT_MAX;CGFloat centerDistance=CGFLOAT_MAX;
    for(NSDictionary *region in [self resolvedMentionHitRegions]){
        if(!CGRectContainsPoint([region[@"hit"] CGRectValue],point))continue;
        CGRect raw=[region[@"raw"] CGRectValue];
        CGFloat dx=MAX(0.0,MAX(CGRectGetMinX(raw)-point.x,point.x-CGRectGetMaxX(raw)));
        CGFloat dy=MAX(0.0,MAX(CGRectGetMinY(raw)-point.y,point.y-CGRectGetMaxY(raw)));
        CGFloat d=dx*dx+dy*dy;
        CGFloat cx=point.x-CGRectGetMidX(raw),cy=point.y-CGRectGetMidY(raw),c=cx*cx+cy*cy;
        if(d<distance||(d==distance&&c<centerDistance)){distance=d;centerDistance=c;best=region[@"name"];}
    }
    return best;
}
- (void)tg115ActivateAt:(CGPoint)p {if(!self.tg115HasTextAction||self.hidden)return;NSDictionary *special=[self tg99SpecialAt:p];if(special[@"spoiler"]){if(!self.tg99Revealed)self.tg99Revealed=[NSMutableSet new];[self.tg99Revealed addObject:special[@"spoiler"]];self.attributedText=[self mentionStyle:self.mentionText];[self setNeedsDisplay];return;}if(special[@"code"]){NSRange r=[special[@"code"] rangeValue];[UIPasteboard generalPasteboard].string=[self.mentionText substringWithRange:r];UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,@"Code copied");return;}NSString *name=[self mentionAt:p];if(name&&self.openMention)self.openMention(name);}
@end

@interface TGMessageCell ()
@property(nonatomic,strong) TGPoll53127 *tgPollView;
@property(nonatomic) BOOL tgRenderGeometryValid;
@property(nonatomic) CGFloat tgRenderGeometryWidth;
@property(nonatomic) NSUInteger tgRenderGeometryRevision;
@property(nonatomic) CGSize tgRenderGeometrySize;
@property(nonatomic) BOOL tgBotGridBusy;
@property(nonatomic,strong) UIView *tgBotGrid;
@property(nonatomic,strong) NSArray *tgBotButtons;
- (void)tgBotConfigure;
- (void)tgBotLayoutAt:(CGFloat)y x:(CGFloat)x width:(CGFloat)width;
@property(nonatomic,strong) UIButton *tg93CommentsButton;
- (void)tg93ConfigureComments;
- (void)tg93CommentsTap;

@property(nonatomic,strong) UIControl *tg92PreviewView;
@property(nonatomic,strong) UILabel *tg92Site,*tg92Title,*tg92Description;
@property(nonatomic,strong) UIView *tg92Accent;
@property(nonatomic,strong) UIImageView *tg92Thumb;
@property(nonatomic,copy) NSString *tg92Pending;
- (void)tg92ConfigurePreview;
- (void)tg92PreviewTap;

@property(nonatomic) CGRect tgTailGeometry;
@property(nonatomic) BOOL tgTailOutgoing;
- (void)tgLoadPhotoForced:(BOOL)forced;
@property(nonatomic,strong) UIView *tgReactionStrip;
@property(nonatomic,strong) NSMutableArray *tgReactionCapsules;

@property(nonatomic,strong) NSMutableArray *tgAlbumTiles;
@property(nonatomic,strong) NSMutableSet *tgAlbumPending;
@property(nonatomic) NSUInteger tgAlbumGeneration;
@property(nonatomic,strong) UIView *tgAlbumView;
@property(nonatomic,strong) UIButton *tgUploadButton;
@property(nonatomic,strong) CAShapeLayer *tgUploadRing,*tgUploadTrack,*tgUploadCross;
@property(nonatomic,strong) UILabel *tgUploadName,*tgUploadDetail;
@property(nonatomic) NSInteger tgUploadGlyphState;

@property(nonatomic,strong) AVPlayer *roundPlayer;
@property(nonatomic,strong) AVPlayerLayer *roundLayer;
@property(nonatomic,strong) CAShapeLayer *roundRing;
@property(nonatomic,strong) TGRoundTimelineView *roundTimeline;
@property(nonatomic) NSTimeInterval roundGeometryDuration;
@property(nonatomic,strong) UIImage *roundPlayIcon;
@property(nonatomic,strong) UIView *roundMetaCapsule;
@property(nonatomic,copy) NSNumber *roundMessageID;
- (void)tgRoundControls;
- (void)tgRoundUpdateProgress;
@property(nonatomic,strong) UIButton *tgDocButton;
@property(nonatomic,strong) UIView *tgVoiceDot;
@property(nonatomic,strong) TGAudioWave *tgAudioWave;
@property(nonatomic,strong) UIButton *tgAudioRate;
@property(nonatomic,strong) UIProgressView *tgDocProgress;
@property(nonatomic,strong) UILabel *tgDocName;
@property(nonatomic,strong) UILabel *tgDocDetail;
@property(nonatomic,strong) UIImageView *tgVideoImage;
@property(nonatomic,copy) NSString *tg43GIFKey;
@property(nonatomic) NSUInteger tg55FrameStage;
@property(nonatomic,strong) UIImageView *tg46EmojiImage;
- (NSUInteger)tg61ChatPixels;
@property(nonatomic,strong) NSDictionary *tg46EmojiDoc;
@property(nonatomic,copy) NSString *tg46EmojiIdentity;
@property(nonatomic) CFTimeInterval tg52EmojiRetry;
@property(nonatomic) BOOL tg52EmojiPhotoLoading;
@property(nonatomic) BOOL tg52StickerRefreshAttempted;
- (void)tg52RefreshStickerReference;
- (void)tg46PrepareEmoji;
@property(nonatomic) BOOL tg43ManualGIF;
@property(nonatomic,strong) AVPlayer *tg43Player;
@property(nonatomic,strong) AVPlayerLayer *tg43Layer;
@property(nonatomic,strong) id tg43EndObserver;
- (void)tg43StopGIF;
- (void)tg90ClearEmojiFrame;
- (void)tg51ReactionTick:(NSString *)slot active:(BOOL)active wanted:(NSMutableSet *)keys jobs:(NSMutableArray *)jobs budget:(NSUInteger *)budget loops:(NSUInteger *)loops;
+ (void)tg43GIFTick:(NSTimer *)timer;
+ (void)tg55ScheduleGIFTick;
@property(nonatomic,strong) UIImage *tgStreamDefaultImage;
@property(nonatomic,copy) NSString *tgVideoIdentity;
@property(nonatomic,strong) UIButton *tgStreamButton;
@property(nonatomic,strong) UILabel *tgVideoInfo;
@property(nonatomic,copy) NSString *tgVideoPending;
@property(nonatomic,strong) UILabel *tgForwardHeader;
@property(nonatomic,strong) UIButton *tgForwardOriginLink;
@property(nonatomic,strong) UILabel *tgReplyHeader;
@property(nonatomic,strong) UILabel *tgReplyPreview;
@property(nonatomic,strong) UIView *tgReplyBar;
@property(nonatomic,strong) UIView *tg90EmojiHeaderBackground;
@property(nonatomic,strong) UIButton *tgReplyLink;
@property(nonatomic,strong) UIView *tgReplyJumpTint;
@property(nonatomic,copy) NSString *tgDocIconState;
@property(nonatomic,strong) UIButton *tgPhotoButton;
@property(nonatomic,strong) UIImageView *tgPhotoImage;
@property(nonatomic,copy) NSString *tgPhotoIdentity;
@property(nonatomic,assign) BOOL tgPhotoLoading;

@property(nonatomic, strong) UIView *bubble;
@property(nonatomic,strong) UILabel *tgDatePill,*tgEventPill;
@property(nonatomic,strong) UIImageView *tgSenderAvatar;
@property(nonatomic,strong) UIButton *tgForwardButton;
@property(nonatomic,strong) CAShapeLayer *tgBubbleTail;
@property(nonatomic,strong) UIImageView *tgSwipeArrow;
@property(nonatomic) CGFloat tgSwipeOffset;
@property(nonatomic, strong) UILabel *messageLabel;
@property(nonatomic, strong) UILabel *senderLabel;
@property(nonatomic, strong) UILabel *metaLabel;
@property(nonatomic,strong) TGReceiptMark *tgReceiptMark;

@property(nonatomic, strong)
    NSDictionary *message;

@end

static __weak TGMessageCell *TGActiveRoundCell;
// Main-queue-owned playback session. The table cell owns only the visual attachment.
NSString *const TGRoundPlaybackChanged=@"TGRoundPlaybackChanged";
static AVPlayer *TGRoundPlayer;
static AVPlayerLayer *TGRoundLayer;
static NSDictionary *TGRoundDocument;
static id TGRoundTimeObserver,TGRoundEndObserver,TGRoundFailureObserver,TGRoundInterruptionObserver;
static BOOL TGRoundPaused,TGRoundCompleted,TGRoundSeeking,TGRoundReceiptSent,TGRoundNotifyPending,TGRoundStarting;
static void TGRoundNotify(void){
    if(TGRoundNotifyPending)return;TGRoundNotifyPending=YES;
    dispatch_async(dispatch_get_main_queue(),^{TGRoundNotifyPending=NO;[[NSNotificationCenter defaultCenter] postNotificationName:TGRoundPlaybackChanged object:nil];});
}
static double TGRoundSeconds(CMTime time){double t=CMTimeGetSeconds(time);return isfinite(t)&&t>=0?t:0;}
static BOOL TGRoundSameDocument(NSDictionary *doc){
    return TGRoundDocument&&doc[@"id"]&&[TGRoundDocument[@"id"] isEqual:doc[@"id"]]&&
    [TGRoundDocument[@"tgOriginMessage"] isEqual:doc[@"tgOriginMessage"]]&&
    [TGRoundDocument[@"tgOriginDialog"][@"peerKey"] isEqual:doc[@"tgOriginDialog"][@"peerKey"]]&&
    [TGRoundDocument[@"tgVoiceReceiptSlot"] isEqual:doc[@"tgVoiceReceiptSlot"]];
}
// Animate the geometry of the existing hardware-backed layer, not a snapshot.
static void TGRoundAnimateLayer(CALayer *layer,NSString *key,id oldValue,id newValue,NSTimeInterval duration){
    if(!layer||!oldValue||!newValue)return;
    if([key isEqual:@"path"]?CFEqual((__bridge CFTypeRef)oldValue,(__bridge CFTypeRef)newValue):[oldValue isEqual:newValue])return;
    [layer removeAnimationForKey:[@"tgRound." stringByAppendingString:key]];
    if(duration<=0)return;
    CABasicAnimation *a=[CABasicAnimation animationWithKeyPath:key];a.fromValue=oldValue;a.toValue=newValue;a.duration=duration;a.timingFunction=[CAMediaTimingFunction functionWithName:(duration>.23?kCAMediaTimingFunctionEaseOut:kCAMediaTimingFunctionEaseInEaseOut)];
    [layer addAnimation:a forKey:[@"tgRound." stringByAppendingString:key]];
}
@implementation TGMessageCell
@synthesize message=_message;
- (void)setMessage:(NSDictionary *)message {
    _message=message;
    self.tgRenderGeometryValid=NO;
}
- (CGSize)tgRenderBubbleSizeForWidth:(CGFloat)width {
    // Live uploads and round video can change geometry independently of text.
    BOOL stable=!self.message[@"tgUploadToken"] && !TGCellRound(self.message);
    NSUInteger rev=TGThemeRevision();
    if(stable && TGRenderGeometryHit(self.tgRenderGeometryValid,self.tgRenderGeometryWidth,width,self.tgRenderGeometryRevision,rev)) {
        TGRenderBubbleHits++;return self.tgRenderGeometrySize;
    }
    TGRenderBubbleMisses++;
    CGSize result=TGBubbleSize(self.message,width);
    self.tgRenderGeometryWidth=width;self.tgRenderGeometryRevision=rev;
    self.tgRenderGeometrySize=result;self.tgRenderGeometryValid=stable;
    return result;
}

- (instancetype)initWithStyle:
    (UITableViewCellStyle)style
    reuseIdentifier:(NSString *)identifier
{
    self = [super initWithStyle:style
                reuseIdentifier:identifier];

    if (!self)
        return nil;

    self.backgroundColor =
        TGMessageBackground();

    self.contentView.backgroundColor =
        TGMessageBackground();

    self.opaque = NO;
    self.contentView.opaque = NO;

    self.selectionStyle =
        UITableViewCellSelectionStyleNone;

    self.bubble = [[UIView alloc] init];

    self.bubble.layer.cornerRadius = 13;

    // No masks, shadows or rasterization.
    self.bubble.clipsToBounds = NO;

    self.messageLabel =
        [[TGMentionLabel alloc] initWithFrame:CGRectZero];
    __weak TGMessageCell *mentionCell=self;
    ((TGMentionLabel *)self.messageLabel).openMention=^(NSString *name){TGMessageCell *c=mentionCell;if(c.tgOpenMention)c.tgOpenMention(name);};

    self.messageLabel.font =
        [UIFont systemFontOfSize:16];

    self.messageLabel.numberOfLines = 0;

    self.messageLabel.lineBreakMode =
        NSLineBreakByWordWrapping;

    self.messageLabel.textColor =
        [UIColor blackColor];

    self.senderLabel =
        [[UILabel alloc] init];

    self.senderLabel.font =
        [UIFont boldSystemFontOfSize:12];

    self.senderLabel.textColor =
        [UIColor colorWithRed:.12
                        green:.48
                         blue:.74 alpha:1];

    self.metaLabel =
        [[TG98MetaLabel alloc] init];

    self.metaLabel.font =
        [UIFont systemFontOfSize:11];

    self.metaLabel.textColor =
        TGThemeColor(@"secondary");

    self.metaLabel.textAlignment =
        NSTextAlignmentRight;

    self.tgPhotoButton=[UIButton buttonWithType:UIButtonTypeCustom];
    self.tgPhotoButton.backgroundColor=TGThemeColor(@"media");
    [self.tgPhotoButton setTitle:@"Photo - tap to open" forState:UIControlStateNormal];
    [self.tgPhotoButton setTitleColor:TGThemeColor(@"secondary") forState:UIControlStateNormal];
    self.tgPhotoButton.titleLabel.font=[UIFont systemFontOfSize:13];
    self.tgPhotoButton.accessibilityLabel=@"Open photo";
    self.tgPhotoImage=[[UIImageView alloc] initWithFrame:CGRectZero];
    self.tgPhotoImage.contentMode=UIViewContentModeScaleAspectFit;
    self.tgPhotoImage.userInteractionEnabled=NO;
    [self.tgPhotoButton addSubview:self.tgPhotoImage];
    [self.tgPhotoButton addTarget:self action:@selector(tgTapPhoto) forControlEvents:UIControlEventTouchUpInside];
    [self.bubble addSubview:self.tgPhotoButton];
    self.tgDocButton=[UIButton buttonWithType:UIButtonTypeSystem];self.tgDocButton.titleLabel.numberOfLines=2;self.tgDocButton.titleLabel.font=[UIFont systemFontOfSize:13];self.tgDocButton.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;[self.tgDocButton addTarget:self action:@selector(tgTapDocument) forControlEvents:UIControlEventTouchUpInside];[self.bubble addSubview:self.tgDocButton];
    self.tgDocProgress=[[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];[self.bubble addSubview:self.tgDocProgress];
    self.tgDocName=[UILabel new];self.tgDocName.font=[UIFont boldSystemFontOfSize:13];self.tgDocName.lineBreakMode=NSLineBreakByTruncatingTail;self.tgDocName.textColor=TGThemeColor(@"text");[self.bubble addSubview:self.tgDocName];
    self.tgDocDetail=[UILabel new];self.tgDocDetail.font=[UIFont systemFontOfSize:11];self.tgDocDetail.textColor=TGThemeColor(@"secondary");[self.bubble addSubview:self.tgDocDetail];
    self.tgVideoImage=[UIImageView new];self.tgVideoImage.contentMode=UIViewContentModeScaleAspectFit;self.tgVideoImage.backgroundColor=[UIColor colorWithWhite:.16 alpha:1];self.tgVideoImage.clipsToBounds=YES;self.tgVideoImage.hidden=YES;[self.bubble insertSubview:self.tgVideoImage belowSubview:self.tgDocButton];
    self.tgStreamButton=[UIButton buttonWithType:UIButtonTypeCustom];self.tgStreamButton.hidden=YES;self.tgStreamButton.accessibilityLabel=@"Play video";[self.tgStreamButton addTarget:self action:@selector(tgTapStream) forControlEvents:UIControlEventTouchUpInside];[self.bubble insertSubview:self.tgStreamButton belowSubview:self.tgDocButton];
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(48,48),NO,0);CGContextRef play=UIGraphicsGetCurrentContext();if(play){CGContextSetFillColorWithColor(play,[UIColor colorWithWhite:0 alpha:.55].CGColor);CGContextFillEllipseInRect(play,CGRectMake(0,0,48,48));CGContextSetFillColorWithColor(play,[UIColor whiteColor].CGColor);CGContextMoveToPoint(play,19,13);CGContextAddLineToPoint(play,34,24);CGContextAddLineToPoint(play,19,35);CGContextClosePath(play);CGContextFillPath(play);}self.tgStreamDefaultImage=UIGraphicsGetImageFromCurrentImageContext();[self.tgStreamButton setImage:self.tgStreamDefaultImage forState:UIControlStateNormal];UIGraphicsEndImageContext();self.tgVideoInfo=[UILabel new];self.tgVideoInfo.font=[UIFont boldSystemFontOfSize:11];self.tgVideoInfo.textColor=[UIColor whiteColor];self.tgVideoInfo.backgroundColor=[UIColor colorWithWhite:0 alpha:.65];self.tgVideoInfo.textAlignment=NSTextAlignmentCenter;self.tgVideoInfo.hidden=YES;[self.bubble addSubview:self.tgVideoInfo];
    self.tgAudioWave=[TGAudioWave new];self.tgAudioWave.backgroundColor=[UIColor clearColor];self.tgAudioWave.hidden=YES;[self.tgAudioWave addTarget:self action:@selector(tgSeekAudio) forControlEvents:UIControlEventValueChanged];[self.bubble addSubview:self.tgAudioWave];self.tgAudioRate=[UIButton buttonWithType:UIButtonTypeSystem];self.tgAudioRate.titleLabel.font=[UIFont boldSystemFontOfSize:11];self.tgAudioRate.hidden=YES;[self.tgAudioRate addTarget:self action:@selector(tgChangeAudioRate) forControlEvents:UIControlEventTouchUpInside];[self.bubble addSubview:self.tgAudioRate];
    self.tgVoiceDot=[[UIView alloc]initWithFrame:CGRectMake(0,0,7,7)];self.tgVoiceDot.layer.cornerRadius=3.5;self.tgVoiceDot.hidden=YES;self.tgVoiceDot.userInteractionEnabled=NO;self.tgVoiceDot.isAccessibilityElement=YES;self.tgVoiceDot.accessibilityLabel=@"Voice message not listened to";[self.bubble addSubview:self.tgVoiceDot];
    self.tgDocName.userInteractionEnabled=NO;self.tgDocDetail.userInteractionEnabled=NO;
    self.tgForwardHeader=[UILabel new];self.tgForwardHeader.font=[UIFont systemFontOfSize:12];self.tgForwardHeader.lineBreakMode=NSLineBreakByTruncatingTail;
    self.tgReplyHeader=[UILabel new];self.tgReplyHeader.font=[UIFont boldSystemFontOfSize:12];self.tgReplyHeader.lineBreakMode=NSLineBreakByTruncatingTail;
    self.tgReplyPreview=[UILabel new];self.tgReplyPreview.font=[UIFont systemFontOfSize:12];self.tgReplyPreview.lineBreakMode=NSLineBreakByTruncatingTail;
    self.tgReplyBar=[UIView new];
    for(UIView *v in @[self.tgForwardHeader,self.tgReplyHeader,self.tgReplyPreview,self.tgReplyBar]){v.userInteractionEnabled=NO;[self.bubble addSubview:v];}
    self.tgForwardOriginLink=[UIButton buttonWithType:UIButtonTypeCustom];self.tgForwardOriginLink.hidden=YES;self.tgForwardOriginLink.accessibilityLabel=@"Open forwarded source";[self.tgForwardOriginLink addTarget:self action:@selector(tgTapForwardOrigin) forControlEvents:UIControlEventTouchUpInside];[self.bubble addSubview:self.tgForwardOriginLink];
    self.tgReplyLink=[UIButton buttonWithType:UIButtonTypeCustom];
    self.tgReplyLink.hidden=YES;self.tgReplyLink.accessibilityLabel=@"Go to original message";
    [self.tgReplyLink addTarget:self action:@selector(tgTapReplyLink) forControlEvents:UIControlEventTouchUpInside];
    [self.bubble addSubview:self.tgReplyLink];
    [self.bubble addSubview:self.senderLabel];
    [self.bubble addSubview:self.messageLabel];
    self.roundMetaCapsule=[UIView new];self.roundMetaCapsule.userInteractionEnabled=NO;self.roundMetaCapsule.backgroundColor=TGThemeColor(@"surface");self.roundMetaCapsule.layer.cornerRadius=9;self.roundMetaCapsule.hidden=YES;[self.bubble addSubview:self.roundMetaCapsule];
    [self.bubble addSubview:self.metaLabel];
    self.tgReactionStrip=[UIView new];self.tgReactionStrip.hidden=YES;[self.bubble addSubview:self.tgReactionStrip];
    self.tgReceiptMark=[[TGReceiptMark alloc] initWithFrame:CGRectZero];self.tgReceiptMark.backgroundColor=[UIColor clearColor];self.tgReceiptMark.opaque=NO;self.tgReceiptMark.userInteractionEnabled=NO;[self.bubble addSubview:self.tgReceiptMark];

    self.tgSwipeArrow=[[UIImageView alloc]initWithImage:TGReplyArrowImage()];
    self.tgSwipeArrow.contentMode=UIViewContentModeCenter;
    self.tgSwipeArrow.userInteractionEnabled=NO;self.tgSwipeArrow.hidden=YES;self.tgSwipeArrow.layer.cornerRadius=16;self.tgSwipeArrow.clipsToBounds=YES;
    [self.contentView addSubview:self.tgSwipeArrow];
    [self.contentView addSubview:self.bubble];
    self.tgBubbleTail=[CAShapeLayer layer];[self.contentView.layer insertSublayer:self.tgBubbleTail below:self.bubble.layer];
    self.tgSenderAvatar=[UIImageView new];self.tgSenderAvatar.layer.cornerRadius=16;self.tgSenderAvatar.clipsToBounds=YES;[self.contentView addSubview:self.tgSenderAvatar];self.tgSenderAvatar.userInteractionEnabled=YES;[self.tgSenderAvatar addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(tgSenderTap)]];self.senderLabel.userInteractionEnabled=YES;[self.senderLabel addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(tgSenderTap)]];
    self.tgDatePill=[UILabel new];self.tgEventPill=[UILabel new];
    for(UILabel *label in @[self.tgDatePill,self.tgEventPill]){label.font=[UIFont systemFontOfSize:13];label.textColor=[UIColor whiteColor];label.textAlignment=NSTextAlignmentCenter;label.numberOfLines=0;label.layer.cornerRadius=12;label.clipsToBounds=YES;label.hidden=YES;[self.contentView addSubview:label];}
    self.tgForwardButton=[UIButton buttonWithType:UIButtonTypeCustom];self.tgForwardButton.layer.cornerRadius=17;self.tgForwardButton.accessibilityLabel=@"Forward message";[self.tgForwardButton setImage:TGForwardGlyph() forState:UIControlStateNormal];[self.tgForwardButton addTarget:self action:@selector(tgTapQuickForward) forControlEvents:UIControlEventTouchUpInside];[self.contentView addSubview:self.tgForwardButton];

    self.tgUploadButton=[UIButton buttonWithType:UIButtonTypeCustom];self.tgUploadButton.layer.cornerRadius=22;self.tgUploadButton.hidden=YES;[self.tgUploadButton addTarget:self action:@selector(tgTapUpload) forControlEvents:UIControlEventTouchUpInside];[self.bubble addSubview:self.tgUploadButton];
    self.tgUploadTrack=[CAShapeLayer layer];self.tgUploadRing=[CAShapeLayer layer];self.tgUploadCross=[CAShapeLayer layer];
    for(CAShapeLayer *l in @[self.tgUploadTrack,self.tgUploadRing,self.tgUploadCross]){l.frame=CGRectMake(0,0,44,44);l.fillColor=[UIColor clearColor].CGColor;l.strokeColor=[UIColor whiteColor].CGColor;l.lineWidth=2;l.lineCap=kCALineCapRound;[self.tgUploadButton.layer addSublayer:l];}
    self.tgUploadTrack.opacity=.3;UIBezierPath *ring=[UIBezierPath bezierPathWithArcCenter:CGPointMake(22,22) radius:18 startAngle:-M_PI_2 endAngle:3*M_PI_2 clockwise:YES];self.tgUploadTrack.path=ring.CGPath;self.tgUploadRing.path=ring.CGPath;
    UIBezierPath *cross=[UIBezierPath bezierPath];[cross moveToPoint:CGPointMake(17,17)];[cross addLineToPoint:CGPointMake(27,27)];[cross moveToPoint:CGPointMake(27,17)];[cross addLineToPoint:CGPointMake(17,27)];self.tgUploadCross.path=cross.CGPath;
    self.tgUploadName=[UILabel new];self.tgUploadName.font=[UIFont boldSystemFontOfSize:13];self.tgUploadName.lineBreakMode=NSLineBreakByTruncatingMiddle;[self.bubble addSubview:self.tgUploadName];
    self.tgUploadDetail=[UILabel new];self.tgUploadDetail.font=[UIFont systemFontOfSize:11];[self.bubble addSubview:self.tgUploadDetail];
    return self;
}

static NSArray *TGNativeBotRows(NSDictionary *message){
    NSDictionary *markup=message[@"tgBotMarkup"];
    if(![message[@"tgBotNative"] boolValue]||![markup[@"inline"] boolValue]||[message[@"tgAlbumCollapsed"] boolValue]||TGIsServiceRow(message))return @[];
    NSArray *rows=markup[@"rows"];return [rows isKindOfClass:[NSArray class]]?rows:@[];
}
static CGFloat TGNativeBotHeight(NSDictionary *message){return 44.0*TGNativeBotRows(message).count;}
+ (CGFloat)heightForMessage:
    (NSDictionary *)message
    width:(CGFloat)width
{
    if([message[@"tgAlbumCollapsed"] boolValue])return .01;
    if(TGIsServiceRow(message))return TGDateHeight(message)+TGPillSize(TGEventLabel(message),width).height+10;
    return TGDateHeight(message)+ceil(TGBubbleSize(message, width).height) + TGGroupGap(message,YES)+TGGroupGap(message,NO)+([message[@"tg93Comments"] boolValue]?44:0)+TGNativeBotHeight(message);
}

static UIImage *TGAlbumPlayIcon(void){static UIImage *image;static dispatch_once_t once;dispatch_once(&once,^{UIGraphicsBeginImageContextWithOptions(CGSizeMake(32,32),NO,0);[[UIColor colorWithWhite:0 alpha:.6] setFill];[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0,0,32,32)] fill];[[UIColor whiteColor] setFill];UIBezierPath *p=[UIBezierPath bezierPath];[p moveToPoint:CGPointMake(12,8)];[p addLineToPoint:CGPointMake(24,16)];[p addLineToPoint:CGPointMake(12,24)];[p closePath];[p fill];image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();});return image;}
- (void)tgConfigureAlbum {
    self.tgAlbumGeneration++;[self.tgAlbumPending removeAllObjects];NSArray *rows=self.message[@"tgAlbumRows"];self.tgAlbumView.hidden=rows.count<2;
    for(UIButton *b in self.tgAlbumTiles){b.hidden=YES;[(UIImageView *)[b viewWithTag:1] setImage:nil];}
    if(rows.count<2)return;
    if(!self.tgAlbumView){self.tgAlbumView=[UIView new];self.tgAlbumView.clipsToBounds=YES;self.tgAlbumView.layer.cornerRadius=7;[self.bubble addSubview:self.tgAlbumView];self.tgAlbumTiles=[NSMutableArray new];self.tgAlbumPending=[NSMutableSet new];}
    self.tgAlbumView.hidden=NO;
    for(NSUInteger i=0;i<rows.count;i++){
        UIButton *tile=i<self.tgAlbumTiles.count?self.tgAlbumTiles[i]:nil;
        if(!tile){tile=[UIButton buttonWithType:UIButtonTypeCustom];tile.clipsToBounds=YES;tile.tag=100+(NSInteger)i;[tile addTarget:self action:@selector(tgTapAlbum:) forControlEvents:UIControlEventTouchUpInside];UIImageView *iv=[UIImageView new];iv.tag=1;iv.contentMode=UIViewContentModeScaleAspectFill;iv.userInteractionEnabled=NO;[tile addSubview:iv];UILabel *badge=[UILabel new];badge.tag=2;badge.font=[UIFont boldSystemFontOfSize:10];badge.textColor=[UIColor whiteColor];badge.textAlignment=NSTextAlignmentCenter;badge.backgroundColor=[UIColor colorWithWhite:0 alpha:.62];badge.layer.cornerRadius=4;badge.clipsToBounds=YES;badge.userInteractionEnabled=NO;[tile addSubview:badge];UIImageView *play=[[UIImageView alloc]initWithImage:TGAlbumPlayIcon()];play.tag=3;play.userInteractionEnabled=NO;[tile addSubview:play];[self.tgAlbumView addSubview:tile];[self.tgAlbumTiles addObject:tile];}
        NSDictionary *row=rows[i],*doc=row[@"document"];BOOL video=TGVideoIsVideo(doc);NSDictionary *photo=video?TGVideoThumb(doc):row[@"photo"];tile.hidden=NO;tile.backgroundColor=TGThemeColor(@"media");tile.accessibilityLabel=video?@"Open album video":@"Open album photo";((UIImageView *)[tile viewWithTag:1]).image=TGPhotoCached(photo,NO);UILabel *badge=(UILabel *)[tile viewWithTag:2];badge.hidden=!video;badge.text=video?TGVideoDuration(doc):nil;[tile viewWithTag:3].hidden=!video;
    }
}
- (void)tgLoadAlbum {
    NSArray *rows=self.message[@"tgAlbumRows"];NSUInteger generation=self.tgAlbumGeneration;
    for(NSUInteger i=0;i<rows.count&&i<self.tgAlbumTiles.count;i++){NSDictionary *row=rows[i],*doc=row[@"document"];BOOL video=TGVideoIsVideo(doc);if(!TGStorageAutoPreviewEnabled(video))continue;NSDictionary *photo=video?TGVideoThumb(doc):row[@"photo"];NSString *key=TGPhotoKey(photo,NO);UIImageView *iv=(UIImageView *)[self.tgAlbumTiles[i] viewWithTag:1];if(!key||iv.image||[self.tgAlbumPending containsObject:@(i)])continue;[self.tgAlbumPending addObject:@(i)];__weak TGMessageCell *weakSelf=self;BOOL started=TGPhotoFetch(photo,NO,^(UIImage *image,NSString *error){(void)error;TGMessageCell *c=weakSelf;if(!c||c.tgAlbumGeneration!=generation)return;[c.tgAlbumPending removeObject:@(i)];if(image&&i<c.tgAlbumTiles.count)((UIImageView *)[c.tgAlbumTiles[i] viewWithTag:1]).image=image;});if(!started)[self.tgAlbumPending removeObject:@(i)];}
}
- (void)tgTapAlbum:(UIButton *)sender {
    NSUInteger i=(NSUInteger)(sender.tag-100);NSArray *rows=self.message[@"tgAlbumRows"];
    if(i>=rows.count||!self.tgOpenPhoto)return;
    self.tgOpenPhoto(@{@"tgViewerAlbumRows":[rows copy],@"tgViewerAlbumIndex":@(i)});
}
- (NSDictionary *)tgAlbumMessageAtPoint:(CGPoint)point {NSArray *rows=self.message[@"tgAlbumRows"];if(rows.count<2)return nil;CGPoint p=[self convertPoint:point toView:self.tgAlbumView];for(NSUInteger i=0;i<rows.count&&i<self.tgAlbumTiles.count;i++)if(CGRectContainsPoint([self.tgAlbumTiles[i] frame],p))return rows[i];return rows.firstObject;}
- (void)configureMessage:
    (NSDictionary *)message
{
    [self tgReplyReset:NO];
    self.bubble.hidden=NO;
    [self tgSetReplyJumpHighlighted:NO];self.tgReplyLink.hidden=YES;
    if(self.roundPlayer&&(![self.roundMessageID isEqual:message[@"id"]]||![self.message[@"document"][@"id"] isEqual:message[@"document"][@"id"]]||![message[@"tgRoundActive"] boolValue]))[self tgDetachRound];
    if(![self.message[@"document"][@"id"] isEqual:message[@"document"][@"id"]]||[self.message[@"document"][@"tgRoundVideo"] boolValue]!=[message[@"document"][@"tgRoundVideo"] boolValue])self.tgDocIconState=nil;
    if(![(self.message[@"peerKey"]?:@"") isEqual:(message[@"peerKey"]?:@"")]||![self.message[@"id"] isEqual:message[@"id"]]||![(self.message[@"document"][@"id"]?:@0) isEqual:(message[@"document"][@"id"]?:@0)]||![(self.message[@"text"]?:@"") isEqual:(message[@"text"]?:@"")]||![(self.message[@"tg97Entities"]?:@[]) isEqual:(message[@"tg97Entities"]?:@[])]){[self tg43StopGIF];[self tg90ClearEmojiFrame];self.tg43ManualGIF=NO;self.tg46EmojiDoc=nil;self.tg46EmojiIdentity=nil;self.tg52EmojiRetry=0;self.tg52EmojiPhotoLoading=NO;self.tg52StickerRefreshAttempted=NO;}
    self.message = message;
    if([message[@"tgPoll"][@"answers"] count]){if(!self.tgPollView){self.tgPollView=[[TGPoll53127 alloc]initWithFrame:CGRectZero];[self.bubble addSubview:self.tgPollView];__weak TGMessageCell *weak=self;self.tgPollView.action=^(NSArray *options){TGMessageCell *c=weak;if(c.tgPollAction)c.tgPollAction(c.message,options);};self.tgPollView.votersAction=^{TGMessageCell *c=weak;if(c.tgPollVoters)c.tgPollVoters(c.message);};}[self.tgPollView configure:message[@"tgPoll"]];}else{[self.tgPollView configure:nil];}
    [self tgBotConfigure];[self tg93ConfigureComments];[self tg92ConfigurePreview];if(![message[@"document"][@"tgRoundVideo"] boolValue])[self.tgStreamButton setImage:self.tgStreamDefaultImage forState:UIControlStateNormal];
    [self tgConfigureAlbum];
    self.roundMetaCapsule.hidden=!TGCellRound(message);self.roundMetaCapsule.backgroundColor=TGThemeColor(@"surface");
    self.tgReactionStrip.hidden=YES;
    self.tgDatePill.hidden=![message[@"tgDateSeparator"] length];self.tgDatePill.text=message[@"tgDateSeparator"];
    self.tgEventPill.hidden=YES;self.tgSenderAvatar.hidden=YES;self.tgForwardButton.hidden=YES;self.tgBubbleTail.hidden=YES;
    UIColor *pill=[UIColor colorWithWhite:TGThemeIsDark()?.12:.27 alpha:.68];self.tgDatePill.backgroundColor=pill;self.tgEventPill.backgroundColor=pill;self.tgForwardButton.backgroundColor=pill;
    if([message[@"tgAlbumCollapsed"] boolValue]){self.bubble.hidden=YES;self.tgDatePill.hidden=YES;return;}
    if(TGIsServiceRow(message)){self.bubble.hidden=YES;self.tgPhotoIdentity=nil;self.tgEventPill.hidden=NO;self.tgEventPill.text=TGEventLabel(message);[self setNeedsLayout];return;}
    if(TGGroupAvatar(message)&&![message[@"tgGroupNext"] boolValue]){NSString *name=message[@"sender"];NSString *initial=[name substringWithRange:[name rangeOfComposedCharacterSequenceAtIndex:0]];self.tgSenderAvatar.image=TGAvatarImage(initial,[message[@"senderKey"] length]?message[@"senderKey"]:name);self.tgSenderAvatar.hidden=NO;UIImage *avatar=[TGChatAvatarService cachedAvatarForRow:message[@"tgSenderPeer"]];if(avatar)self.tgSenderAvatar.image=avatar;}
    self.tgForwardButton.hidden=![message[@"tgQuickForward"] boolValue];
    [self tgConfigureReactionCapsules];
    self.tgPhotoButton.backgroundColor=TGCellSticker(message)?[UIColor clearColor]:TGThemeColor(@"media");self.tgPhotoButton.clipsToBounds=[message[@"tgUploadRound"] boolValue]||TGPlainPhoto(message);self.tgPhotoImage.contentMode=[message[@"tgUploadRound"] boolValue]?UIViewContentModeScaleAspectFill:UIViewContentModeScaleAspectFit;[self.tgPhotoButton setTitleColor:TGThemeColor(@"secondary") forState:UIControlStateNormal];self.tgVideoImage.backgroundColor=[message[@"document"][@"tgRoundVideo"] boolValue]?[UIColor colorWithWhite:.16 alpha:1]:TGThemeColor(@"media");
    self.backgroundColor=TGMessageBackground();self.contentView.backgroundColor=TGMessageBackground();self.messageLabel.font=[UIFont systemFontOfSize:TG46EmojiCandidate(message)?56:TGThemeFontSize()];self.messageLabel.textAlignment=TG46EmojiCandidate(message)?NSTextAlignmentCenter:NSTextAlignmentLeft;self.messageLabel.textColor=TGThemeColor(@"text");self.senderLabel.textColor=[message[@"tgGroupPresentation"] boolValue]?TGGroupNameColor(message[@"senderKey"]?:@""):TGThemeColor(@"accent");self.tgDocDetail.textColor=TGThemeColor(@"secondary");self.bubble.layer.cornerRadius=TGThemeRadius();
    BOOL tgHasForward=[message[@"forwarded"] boolValue];BOOL tgHasReply=[message[@"replyID"] unsignedIntValue]!=0;
    UIColor *tgAccent=TGThemeColor(@"accent");
    self.tgForwardHeader.hidden=!tgHasForward;self.tgReplyHeader.hidden=!tgHasReply;self.tgReplyPreview.hidden=!tgHasReply;self.tgReplyBar.hidden=!tgHasReply;
    self.tgForwardHeader.text=tgHasForward?[NSString stringWithFormat:@"Forwarded from %@",message[@"forwardName"]?:@"Original sender unavailable"]:@"";
    self.tgForwardOriginLink.hidden=!tgHasForward||(![message[@"forwardPeerKey"] length]&&![message[@"tgForwardSavedKey"] length]);
    self.tgReplyLink.hidden=!tgHasReply;
    self.tgReplyHeader.text=message[@"replyName"]?:@"Reply";self.tgReplyPreview.text=message[@"replyPreview"]?:@"Original message unavailable";
    self.tgForwardHeader.textColor=tgAccent;self.tgReplyHeader.textColor=tgAccent;self.tgReplyBar.backgroundColor=tgAccent;self.tgReplyPreview.textColor=TGThemeColor(@"secondary");
    [self tgUpdateDocument];
    NSString *key=TGPhotoKey(TGCellPhoto(message),NO);
    if(![self.tgPhotoIdentity isEqualToString:key])self.tgPhotoLoading=NO;
    self.tgPhotoIdentity=key;
    self.tgPhotoButton.hidden=!key&&!TGUploadVisual(message)&&!TG45AnimatedSticker(message[@"document"]);
    if(!self.tg43GIFKey||!TG45AnimatedSticker(message[@"document"]))self.tgPhotoImage.image=TGUploadVisual(message)?message[@"tgUploadThumb"]:TGPhotoCached(TGCellPhoto(message),NO);
    [self.tgPhotoButton setTitle:(self.tgPhotoImage.image||[message[@"tgUploadRound"] boolValue])?nil:(TGCellSticker(message)?@"Load sticker":@"Photo - tap to open") forState:UIControlStateNormal];

    BOOL outgoing =
        TGDisplayOutgoing(message);

    self.bubble.backgroundColor=(TG46EmojiCandidate(message)||TGCellRound(message)||(TGCellSticker(message)&&!TG26MetadataHeight(message)))?[UIColor clearColor]:TGThemeColor(outgoing?@"outgoing":@"incoming");self.metaLabel.backgroundColor=[UIColor clearColor];self.metaLabel.layer.cornerRadius=TGCellRound(message)?8:0;self.metaLabel.clipsToBounds=TGCellRound(message);
    self.tgPhotoButton.accessibilityLabel=TGCellSticker(message)?@"Load sticker":@"Open photo";

    TGMentionLabel *formatted=(TGMentionLabel *)self.messageLabel;NSArray *entities=message[@"tg97Entities"];NSString *identity=[NSString stringWithFormat:@"%@|%@",message[@"peerKey"]?:@"",message[@"id"]?:@0];if(![formatted.tg99Identity isEqual:identity]||![formatted.mentionText isEqual:TG25Text(message)]||![formatted.tg97Entities isEqual:entities]){formatted.tg99Revealed=[NSMutableSet new];}formatted.tg99Identity=identity;formatted.tg97Entities=entities;self.messageLabel.attributedText=[formatted mentionStyle:TG25Text(message)];

    [self tg46PrepareEmoji];if(TG46EmojiCandidate(message)&&self.window)[self tg43RegisterGIF];
    self.senderLabel.text =
        (outgoing||[message[@"tgGroupPrev"] boolValue])
        ? @""
        : message[@"sender"];

    ((TG98MetaLabel *)self.metaLabel).showsViews=[message[@"tg98Views"] isKindOfClass:[NSNumber class]]&&[message[@"tg98Views"] longLongValue]>=0&&!message[@"tgUploadStatus"]&&![message[@"state"] isEqual:@"sending"]&&![message[@"state"] isEqual:@"failed"];
    self.metaLabel.text =
        TGMessageMeta(message);
    [self.metaLabel setNeedsDisplay];
    [self tgApplyReceipt:message];

    self.metaLabel.textColor =
        [message[@"state"]
            isEqualToString:@"failed"]
        ? TGThemeColor(@"danger")
        : TGThemeColor(@"secondary");

    [self tgRefreshUpload];
    [self tgSyncRound];
    [self setNeedsLayout];
}

- (void)tgSetSearchQuery:(NSString *)query {
    NSString *text=TG25Text(self.message);
    TGMentionLabel *formatted=(TGMentionLabel *)self.messageLabel;if([formatted tg99HiddenRanges].count){self.messageLabel.attributedText=[formatted mentionStyle:text];return;}
    if(!query.length||!text.length){self.messageLabel.attributedText=[(TGMentionLabel *)self.messageLabel mentionStyle:text];return;}
    if([self.message[@"tgAlbumCollapsed"] boolValue])return;
    NSRange match=[text rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch];
    if(match.location==NSNotFound){self.messageLabel.attributedText=[(TGMentionLabel *)self.messageLabel mentionStyle:text];return;}
    NSMutableAttributedString *marked=[(TGMentionLabel *)self.messageLabel mentionStyle:text];
    UIColor *background=TGThemeIsDark()?[UIColor colorWithRed:.48 green:.34 blue:.10 alpha:1]:[UIColor colorWithRed:1 green:.86 blue:.40 alpha:1];
    if([(TGMentionLabel *)self.messageLabel tgMarkExactHashtag:query inText:marked color:background]){self.messageLabel.attributedText=marked;return;}
    NSUInteger count=0;
    while(match.location!=NSNotFound&&match.length&&count++<128){
        [marked addAttribute:NSBackgroundColorAttributeName value:background range:match];
        NSUInteger next=NSMaxRange(match);if(next>=text.length)break;
        match=[text rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch range:NSMakeRange(next,text.length-next)];
    }
    self.messageLabel.attributedText=marked;
}
- (void)tgTapUpload {if(self.tgUploadAction&&self.message[@"tgUploadToken"])self.tgUploadAction(self.message);}
- (void)tgRefreshUpload {BOOL pending=self.message[@"tgUploadToken"]!=nil,visual=TGUploadVisual(self.message);BOOL confirmed=[self.message[@"tgUploadConfirmedID"] unsignedIntValue]!=0;self.tgUploadButton.hidden=!pending||confirmed;self.tgUploadName.hidden=!pending||visual;self.tgUploadDetail.hidden=!pending;if(!pending)return;self.tgUploadButton.backgroundColor=visual?[UIColor colorWithWhite:0 alpha:.55]:TGThemeColor(@"accent");self.tgUploadName.text=self.message[@"tgUploadTitle"];self.tgUploadName.textColor=TGThemeColor(@"text");self.tgUploadDetail.textColor=visual?[UIColor whiteColor]:TGThemeColor(@"secondary");self.tgUploadDetail.backgroundColor=visual?[UIColor colorWithWhite:0 alpha:.55]:[UIColor clearColor];self.tgUploadDetail.textAlignment=visual?NSTextAlignmentCenter:NSTextAlignmentLeft;self.tgUploadDetail.layer.cornerRadius=4;self.tgUploadDetail.clipsToBounds=YES;if([self.message[@"tgUploadRound"] boolValue]){unsigned n=(unsigned)MAX(0,MIN(60,[self.message[@"tgUploadDuration"] doubleValue]));self.tgUploadDetail.text=[NSString stringWithFormat:@"%u:%02u",n/60,n%60];}else self.tgUploadDetail.text=self.message[@"tgUploadBytes"];self.tgUploadButton.enabled=![self.message[@"tgUploadCommitting"] boolValue];self.tgUploadButton.accessibilityLabel=[self.message[@"state"] isEqual:@"failed"]?([self.message[@"tgUploadUncertain"] boolValue]?@"Delivery unconfirmed":@"Resume or discard upload"):@"Pause upload";[CATransaction begin];[CATransaction setDisableActions:YES];self.tgUploadRing.strokeEnd=MAX(0,MIN(1,[self.message[@"tgUploadFraction"] doubleValue]));BOOL failed=[self.message[@"state"] isEqual:@"failed"];NSInteger glyphState=failed?([self.message[@"tgUploadUncertain"] boolValue]?2:1):0;if(self.tgUploadGlyphState!=glyphState){self.tgUploadGlyphState=glyphState;UIBezierPath *glyph=[UIBezierPath bezierPath];if(glyphState==2){[glyph moveToPoint:CGPointMake(22,14)];[glyph addLineToPoint:CGPointMake(22,23)];[glyph moveToPoint:CGPointMake(22,28)];[glyph addLineToPoint:CGPointMake(22,29)];}else if(glyphState==1){[glyph addArcWithCenter:CGPointMake(22,22) radius:7 startAngle:-M_PI_2 endAngle:M_PI clockwise:YES];[glyph moveToPoint:CGPointMake(15,15)];[glyph addLineToPoint:CGPointMake(15,22)];[glyph addLineToPoint:CGPointMake(22,22)];}else{[glyph moveToPoint:CGPointMake(17,17)];[glyph addLineToPoint:CGPointMake(27,27)];[glyph moveToPoint:CGPointMake(27,17)];[glyph addLineToPoint:CGPointMake(17,27)];}self.tgUploadCross.path=glyph.CGPath;}self.tgUploadCross.hidden=[self.message[@"tgUploadCommitting"] boolValue];[CATransaction commit];}

- (void)tgUpdateVoiceReceipt:(BOOL)unread {
    if(!self.message)return;BOOL show=unread&&([self.message[@"document"][@"tgVoice"] boolValue]||[self.message[@"document"][@"tgRoundVideo"] boolValue]);
    if([self.message[@"tgVoiceUnreadDisplay"] boolValue]!=show){NSMutableDictionary *row=[self.message mutableCopy];row[@"tgVoiceUnreadDisplay"]=@(show);self.message=row;}
    self.tgVoiceDot.hidden=!show;self.tgVoiceDot.accessibilityLabel=[self.message[@"document"][@"tgRoundVideo"] boolValue]?@"Video message not watched":@"Voice message not listened to";self.tgVoiceDot.layer.borderWidth=[self.message[@"document"][@"tgRoundVideo"] boolValue]?1:0;self.tgVoiceDot.layer.borderColor=[UIColor colorWithWhite:0 alpha:.55].CGColor;self.tgVoiceDot.backgroundColor=TGDisplayOutgoing(self.message)?[UIColor colorWithRed:.35 green:.63 blue:.28 alpha:1]:TGThemeColor(@"accent");
}
- (void)tgApplyReceipt:(NSDictionary *)row {[self tgUpdateVoiceReceipt:[row[@"tgVoiceUnreadDisplay"] boolValue]];self.tgReceiptMark.hidden=!TGHasReceipt(row);BOOL read=[row[@"read"] boolValue];if(self.tgReceiptMark.doubleMark!=read){self.tgReceiptMark.doubleMark=read;[self.tgReceiptMark setNeedsDisplay];}self.tgReceiptMark.accessibilityLabel=read?@"Read":@"Sent";}
- (void)tgUpdateReceipt:(NSDictionary *)row {if(TGIsServiceRow(row)||[row[@"tgAlbumCollapsed"] boolValue]){self.message=row;return;}if(!row[@"tgUploadToken"]&&!TGCellRound(row)&&[self.message isEqual:row])return;if([row[@"tgUploadRound"] boolValue]&&row[@"tgUploadThumb"]!=self.tgPhotoImage.image)self.tgPhotoImage.image=row[@"tgUploadThumb"];BOOL reactionChanged=![(self.message[@"tgReactions"]?:@[]) isEqual:(row[@"tgReactions"]?:@[])]||self.message[@"tgReactionPeerAvatar"]!=row[@"tgReactionPeerAvatar"];BOOL botChanged=![(self.message[@"tgBotMarkup"]?:@{}) isEqual:(row[@"tgBotMarkup"]?:@{})]||[self.message[@"tgBotNative"] boolValue]!=[row[@"tgBotNative"] boolValue];self.message=row;if(botChanged)[self tgBotConfigure];if(reactionChanged)[self tgConfigureReactionCapsules];self.metaLabel.text=TGMessageMeta(row);self.metaLabel.textColor=[row[@"state"] isEqual:@"failed"]?TGThemeColor(@"danger"):TGThemeColor(@"secondary");[self tgApplyReceipt:row];[self tgRefreshUpload];[self tgSyncRound];if(!row[@"tgUploadToken"]||row[@"tgUploadConfirmedID"])[self setNeedsLayout];}
- (void)layoutSubviews
{
    double start=TGPerfEnabled()?CACurrentMediaTime():0;
    [self tg111LayoutSubviews];
    if(start){double ms=(CACurrentMediaTime()-start)*1000;if(ms>=2)TGPerfMetric(@"message_cell_layout_slow_ms",ms);}
}
- (void)tg111LayoutSubviews
{
    [super layoutSubviews];

    if (!self.message||[self.message[@"tgAlbumCollapsed"] boolValue])
        return;

    CGFloat width =
        CGRectGetWidth(
            self.contentView.bounds
        );

    CGFloat dateHeight=TGDateHeight(self.message);
    if(dateHeight){CGSize d=TGPillSize(self.tgDatePill.text,width);self.tgDatePill.frame=CGRectMake(floor((width-d.width)/2),4,d.width,24);}
    if(TGIsServiceRow(self.message)){CGSize d=TGPillSize(TGEventLabel(self.message),width);self.tgEventPill.frame=CGRectMake(floor((width-d.width)/2),dateHeight+5,d.width,d.height);return;}
    TGRenderCellLayouts++;
    CGSize size = [self tgRenderBubbleSizeForWidth:width];

    BOOL outgoing =
        TGDisplayOutgoing(self.message);

    CGFloat x =
        outgoing
        ? width - size.width - 12
        : (TGGroupAvatar(self.message)?46:12);

    self.bubble.transform=CGAffineTransformIdentity;
    self.bubble.frame =
        CGRectMake(
            x, dateHeight+TGGroupGap(self.message,YES),
            size.width,
            size.height
        );

    CGFloat bottom=CGRectGetMaxY(self.bubble.frame);
    CGFloat gridWidth=MIN(width-24,MAX(size.width,MIN(320,width-60)));
    CGFloat gridX=outgoing?width-12-gridWidth:x;
    gridWidth=MAX(1,MIN(gridWidth,width-gridX-8));
    [self tgBotLayoutAt:bottom x:gridX width:gridWidth];
    if(self.tg93CommentsButton&&!self.tg93CommentsButton.hidden)self.tg93CommentsButton.frame=CGRectMake(x,bottom+TGNativeBotHeight(self.message),MIN(width-x-8,MAX(120,size.width)),44);
    self.tgSenderAvatar.frame=CGRectMake(6,bottom-32,32,32);
    // Message presentation must not depend on first frame, loop, or playback visibility.
    BOOL freeEmoji=TG46EmojiCandidate(self.message);
    if(freeEmoji)self.bubble.backgroundColor=[UIColor clearColor];
    BOOL tail=!freeEmoji&&![self.message[@"tgGroupNext"] boolValue]&&!TGCellRound(self.message)&&!TGCellSticker(self.message)&&!TGVideoIsGIF(self.message[@"document"])&&self.tgSwipeOffset==0;
    if(!CGRectEqualToRect(self.tgBubbleTail.frame,self.contentView.bounds))self.tgBubbleTail.frame=self.contentView.bounds;
    BOOL tailHidden=!tail||self.bubble.hidden;if(self.tgBubbleTail.hidden!=tailHidden)self.tgBubbleTail.hidden=tailHidden;
    CGColorRef tailColor=self.bubble.backgroundColor.CGColor;if(tailColor&&(!self.tgBubbleTail.fillColor||!CGColorEqualToColor(self.tgBubbleTail.fillColor,tailColor)))self.tgBubbleTail.fillColor=tailColor;
    if(tail && (!self.tgBubbleTail.path || !CGRectEqualToRect(self.tgTailGeometry,self.bubble.frame) || self.tgTailOutgoing!=outgoing)){CGFloat edge=outgoing?CGRectGetMaxX(self.bubble.frame):x;CGFloat sign=outgoing?1:-1;UIBezierPath *tailPath=[UIBezierPath bezierPath];[tailPath moveToPoint:CGPointMake(edge-sign*10,bottom-12)];[tailPath addQuadCurveToPoint:CGPointMake(edge+sign*7,bottom) controlPoint:CGPointMake(edge,bottom-2)];[tailPath addLineToPoint:CGPointMake(edge-sign*13,bottom)];[tailPath closePath];self.tgBubbleTail.path=tailPath.CGPath;self.tgTailGeometry=self.bubble.frame;self.tgTailOutgoing=outgoing;}
    CGFloat fx=CGRectGetMaxX(self.bubble.frame)+8;self.tgForwardButton.frame=CGRectMake(fx,bottom-37,34,34);self.tgForwardButton.hidden=![self.message[@"tgQuickForward"] boolValue]||fx+34>width||self.tgSwipeOffset!=0;
    self.tgSwipeArrow.frame=CGRectMake(MIN(width-36,x+size.width-34),MAX(0,dateHeight+5+(size.height-32)/2),32,32);
    self.bubble.transform=CGAffineTransformMakeTranslation(-self.tgSwipeOffset,0);
    CGFloat senderHeight =
        self.senderLabel.text.length
        ? 18 : 0;

    self.senderLabel.frame =
        CGRectMake(
            12, 7,
            size.width - 24,
            senderHeight
        );

    self.senderLabel.hidden =
        senderHeight == 0;

    BOOL compactGIF=TG43CompactGIF(self.message)&&senderHeight==0;BOOL plainPhoto=TGPlainPhoto(self.message);CGFloat mediaLimit=size.width-(compactGIF?8:plainPhoto?0:24);CGSize media=TGMediaFit(self.message,mediaLimit);CGFloat photoHeight=TGInlinePhotoHeight(self.message,mediaLimit);
    CGFloat metadataHeight=TG26MetadataHeight(self.message);
    CGFloat headerY=8+senderHeight;
    CGFloat emojiHeaderHeight=senderHeight+metadataHeight;
    BOOL emojiHeader=freeEmoji&&emojiHeaderHeight>0;
    if(emojiHeader&&!self.tg90EmojiHeaderBackground){
        // Only the header is decorated, and only cells needing it allocate a view.
        self.tg90EmojiHeaderBackground=[UIView new];
        self.tg90EmojiHeaderBackground.userInteractionEnabled=NO;
        [self.bubble insertSubview:self.tg90EmojiHeaderBackground atIndex:0];
    }
    self.tg90EmojiHeaderBackground.hidden=!emojiHeader;
    if(emojiHeader){
        self.tg90EmojiHeaderBackground.frame=CGRectMake(0,0,size.width,emojiHeaderHeight+4);
        self.tg90EmojiHeaderBackground.layer.cornerRadius=TGThemeRadius();
        self.tg90EmojiHeaderBackground.backgroundColor=TGThemeColor(outgoing?@"outgoing":@"incoming");
    }
    self.tgForwardHeader.frame=CGRectMake(12,headerY,size.width-24,17);
    self.tgForwardOriginLink.frame=CGRectMake(8,headerY,MAX(0,size.width-16),21);
    if([self.message[@"forwarded"] boolValue])headerY+=21;
    self.tgReplyBar.frame=CGRectMake(12,headerY,3,35);
    self.tgReplyHeader.frame=CGRectMake(21,headerY,size.width-33,17);
    self.tgReplyPreview.frame=CGRectMake(21,headerY+17,size.width-33,17);
    // Only the 44-point quoted header is interactive, not the body/media.
    self.tgReplyLink.frame=CGRectMake(8,headerY,MAX(0,size.width-16),44);
    NSArray *album=self.message[@"tgAlbumRows"];TGAlbumRect albumRects[10];CGFloat albumHeight=TGAlbumGeometry(album,MIN(TGMaximumBubbleWidth(width),384)-24,albumRects);
    if(albumHeight>0){CGFloat used=TGAlbumUsedWidth(albumRects,album.count),left=albumRects[0].x;self.tgAlbumView.frame=CGRectMake((size.width-used)/2,8+senderHeight+metadataHeight,used,albumHeight);for(NSUInteger i=0;i<album.count;i++){UIButton *tile=self.tgAlbumTiles[i];TGAlbumRect r=albumRects[i];tile.frame=CGRectMake(r.x-left,r.y,r.w,r.h);UIImageView *iv=(UIImageView *)[tile viewWithTag:1];iv.frame=tile.bounds;UILabel *badge=(UILabel *)[tile viewWithTag:2];badge.frame=CGRectMake(4,4,MIN(62,MAX(0,r.w-8)),18);UIImageView *play=(UIImageView *)[tile viewWithTag:3];play.frame=CGRectMake((r.w-32)/2,(r.h-32)/2,32,32);}}
    CGFloat extra=(albumHeight>0?albumHeight+8:(photoHeight>0?photoHeight+8:0))+metadataHeight;
    self.tgPhotoButton.frame=CGRectMake((size.width-media.width)/2,8+senderHeight+metadataHeight,media.width,photoHeight);
    if(plainPhoto){self.tgPhotoButton.frame=CGRectMake(0,8+senderHeight+metadataHeight,size.width,photoHeight);}
    self.tgPhotoImage.frame=self.tgPhotoButton.bounds;self.tgPhotoButton.layer.cornerRadius=[self.message[@"tgUploadRound"] boolValue]?media.width/2:(plainPhoto?TGThemeRadius():0);self.tgPhotoImage.layer.cornerRadius=[self.message[@"tgUploadRound"] boolValue]?media.width/2:0;self.tgPhotoImage.clipsToBounds=YES;
    BOOL tgVideo=TGVideoIsVideo(self.message[@"document"]);
    BOOL pending=self.message[@"tgUploadToken"]!=nil;CGFloat docHeight=tgVideo?media.height+8:([self.message[@"document"] count]&&!TGCellSticker(self.message)?50:0);if(pending&&!TGUploadVisual(self.message))docHeight=62;
    CGFloat docY=compactGIF?4:8+senderHeight+extra;
    self.tgDocButton.frame=CGRectMake(10,docY,40,40);
    self.tgDocName.frame=CGRectMake(58,docY+2,MAX(0,size.width-70),18);
    self.tgDocDetail.frame=CGRectMake(58,docY+21,MAX(0,size.width-70),17);
    self.tgDocProgress.frame=CGRectZero;
    self.tgAudioWave.frame=CGRectMake(58,docY+1,MAX(0,size.width-70),21);
    self.tgAudioRate.frame=CGRectMake(size.width-52,docY+10,48,36);
    if([self.message[@"document"][@"tgVoice"] boolValue]){
        CGFloat width=MAX(0,size.width-110);self.tgDocDetail.frame=CGRectMake(58,docY+24,MAX(0,width-12),17);
        // Keep receipt outside the label and rate button; duration changes need no layout pass.
        CGFloat detailWidth=MIN(MAX(0,width-12),[self.tgDocDetail.text sizeWithAttributes:@{NSFontAttributeName:self.tgDocDetail.font}].width);
        self.tgVoiceDot.frame=CGRectMake(58+detailWidth+5,docY+29,7,7);self.tgVoiceDot.layer.cornerRadius=3.5;
    }
    BOOL isRound=[self.message[@"document"][@"tgRoundVideo"] boolValue];
    CALayer *imageLayer=self.tgVideoImage.layer;
    CGFloat oldRadius=((CALayer *)(imageLayer.presentationLayer?:imageLayer)).cornerRadius;
    self.tgVideoImage.contentMode=isRound?UIViewContentModeScaleAspectFill:UIViewContentModeScaleAspectFit;
    if(tgVideo){CGFloat vh=docHeight-8;self.tgVideoImage.frame=CGRectMake((size.width-media.width)/2,docY,media.width,vh);self.tgStreamButton.frame=self.tgVideoImage.frame;self.tgDocButton.frame=CGRectMake(size.width-58,docY+6,40,40);self.tgVideoInfo.frame=CGRectMake(18,docY+6,MAX(0,size.width-82),23);if(isRound){CGFloat dw=MAX(38,ceil([TGVideoDuration(self.message[@"document"]) sizeWithAttributes:@{NSFontAttributeName:self.tgVideoInfo.font}].width)+14);self.tgVideoInfo.frame=CGRectMake((size.width-dw)/2,docY+vh-28,dw,18);self.tgVoiceDot.frame=CGRectMake((size.width+dw)/2+4,docY+vh-22,8,8);self.tgVoiceDot.layer.cornerRadius=4;}}
    [CATransaction begin];[CATransaction setDisableActions:YES];imageLayer.masksToBounds=YES;imageLayer.cornerRadius=isRound?MIN(CGRectGetWidth(self.tgVideoImage.bounds),CGRectGetHeight(self.tgVideoImage.bounds))/2:TGVideoIsGIF(self.message[@"document"])?9:0;
    if(TGVideoIsGIF(self.message[@"document"])){CGRect f=self.tgVideoImage.frame;self.tgVideoInfo.frame=CGRectMake(CGRectGetMinX(f)+7,CGRectGetMaxY(f)-25,38,18);self.tg43Layer.frame=self.tgVideoImage.bounds;}
    if(isRound&&self.roundGeometryDuration>0)TGRoundAnimateLayer(imageLayer,@"cornerRadius",@(oldRadius),@(imageLayer.cornerRadius),self.roundGeometryDuration);
    if(self.roundPlayer&&self.roundLayer&&self.roundLayer.superlayer==self.tgVideoImage.layer){
        CALayer *old=self.roundLayer.presentationLayer?:self.roundLayer;
        NSValue *oldBounds=[NSValue valueWithCGRect:old.bounds],*oldPosition=[NSValue valueWithCGPoint:old.position];
        CAShapeLayer *oldRing=(CAShapeLayer *)(self.roundRing.presentationLayer?:self.roundRing);
        NSValue *ringBounds=[NSValue valueWithCGRect:oldRing.bounds],*ringPosition=[NSValue valueWithCGPoint:oldRing.position];
        CGPathRef oldPath=oldRing.path?CGPathCreateCopy(oldRing.path):NULL;
        self.roundLayer.frame=CGRectMake(0,0,media.width,media.height);self.roundRing.frame=self.roundLayer.bounds;
        CGFloat r=MAX(0,media.width/2-2);self.roundRing.path=[UIBezierPath bezierPathWithArcCenter:CGPointMake(media.width/2,media.height/2) radius:r startAngle:-M_PI_2 endAngle:3*M_PI_2 clockwise:YES].CGPath;
        if(self.roundGeometryDuration>0){
            TGRoundAnimateLayer(self.roundLayer,@"bounds",oldBounds,[NSValue valueWithCGRect:self.roundLayer.bounds],self.roundGeometryDuration);
            TGRoundAnimateLayer(self.roundLayer,@"position",oldPosition,[NSValue valueWithCGPoint:self.roundLayer.position],self.roundGeometryDuration);
            TGRoundAnimateLayer(self.roundRing,@"bounds",ringBounds,[NSValue valueWithCGRect:self.roundRing.bounds],self.roundGeometryDuration);
            TGRoundAnimateLayer(self.roundRing,@"position",ringPosition,[NSValue valueWithCGPoint:self.roundRing.position],self.roundGeometryDuration);
            if(oldPath)TGRoundAnimateLayer(self.roundRing,@"path",(__bridge id)oldPath,(__bridge id)self.roundRing.path,self.roundGeometryDuration);
        }
        if(oldPath)CGPathRelease(oldPath);
    }
    [CATransaction commit];
    if(self.roundTimeline.superview==self.bubble)self.roundTimeline.frame=self.tgVideoImage.frame;
    if(pending){BOOL visual=TGUploadVisual(self.message);self.tgUploadButton.frame=visual?CGRectMake((size.width-44)/2,8+senderHeight+metadataHeight+(photoHeight-44)/2,44,44):CGRectMake(10,docY+3,44,44);self.tgUploadName.frame=CGRectMake(62,docY+4,MAX(0,size.width-74),19);self.tgUploadDetail.frame=visual?CGRectMake((size.width-media.width)/2+5,8+senderHeight+metadataHeight+5,MAX(0,MIN(130,media.width-10)),18):CGRectMake(62,docY+25,MAX(0,size.width-74),18);}
    if([self.message[@"tgUploadRound"] boolValue]){CGFloat dw=MAX(34,ceil([self.tgUploadDetail.text sizeWithAttributes:@{NSFontAttributeName:self.tgUploadDetail.font}].width)+12);self.tgUploadDetail.frame=CGRectMake((size.width-dw)/2,8+senderHeight+metadataHeight+photoHeight-28,dw,18);self.tgUploadDetail.layer.cornerRadius=10;}
    CGFloat reactionHeight=TGReactionHeight(self.message,size.width-24);CGFloat previewHeight=TG92PreviewHeight(self.message);
    self.messageLabel.hidden=(self.tg46EmojiImage&&!self.tg46EmojiImage.hidden)||TG25Text(self.message).length==0||[self.message[@"tgPoll"][@"answers"] count]>0;self.messageLabel.frame=CGRectMake(12,8+senderHeight+extra+docHeight,size.width-24,MAX(0,size.height-34-senderHeight-extra-docHeight-reactionHeight-previewHeight));
    if(TG46EmojiCandidate(self.message)){
        CGRect r=self.messageLabel.frame;
        TG87EmojiRect e=TG87EmojiGeometry(r.origin.x,r.origin.y,r.size.width,r.size.height,metadataHeight>0||reactionHeight>0,outgoing);
        CGRect emojiFrame=CGRectMake(e.x,e.y,e.side,e.side);
        self.messageLabel.frame=emojiFrame;
        if(self.tg46EmojiImage)self.tg46EmojiImage.frame=emojiFrame;
    }
    if(!self.tgPollView.hidden)self.tgPollView.frame=self.messageLabel.frame;
    if(previewHeight){CGFloat pw=MAX(0,size.width-24);self.tg92PreviewView.frame=CGRectMake(12,size.height-34-reactionHeight-previewHeight,pw,96);BOOL thumb=TGPhotoKey(TG92Preview(self.message)[@"photo"],NO)!=nil;CGFloat tw=MAX(0,pw-14-(thumb?74:0));self.tg92Accent.frame=CGRectMake(0,3,3,88);self.tg92Site.frame=CGRectMake(10,2,tw,18);self.tg92Title.frame=CGRectMake(10,20,tw,36);self.tg92Description.frame=CGRectMake(10,57,tw,34);self.tg92Thumb.frame=CGRectMake(MAX(0,pw-70),10,70,70);}
    self.tgReactionStrip.frame=CGRectMake(12,size.height-23-reactionHeight,MAX(0,size.width-24),reactionHeight);
    [self tgLayoutReactionCapsules];

    self.metaLabel.frame =
        CGRectMake(
            8,
            size.height - 21,
            MAX(0,size.width - 20 - (TGHasReceipt(self.message)?21:0)),
            16
        );
    self.tgReceiptMark.frame=CGRectMake(size.width-29,size.height-20,18,16);
    self.roundMetaCapsule.hidden=!TGCellRound(self.message)&&!compactGIF;self.roundMetaCapsule.backgroundColor=compactGIF?[UIColor colorWithWhite:0 alpha:.65]:TGThemeColor(@"surface");
    if(TGCellRound(self.message)||compactGIF){
        CGFloat receipt=TGHasReceipt(self.message)?21:0;
        CGFloat tw=MIN(MAX(0,size.width-20-receipt),ceil([self.metaLabel.text sizeWithAttributes:@{NSFontAttributeName:self.metaLabel.font}].width));
        CGFloat capsule=tw+receipt+12,x=size.width-12-capsule;
        if(compactGIF)self.metaLabel.textColor=[UIColor whiteColor];self.roundMetaCapsule.frame=CGRectMake(x,size.height-22,capsule,18);
        self.metaLabel.frame=CGRectMake(x+6,size.height-21,tw,16);
        self.tgReceiptMark.frame=CGRectMake(x+6+tw+2,size.height-20,18,16);
    }
}


- (void)tgBotConfigure {
    NSArray *rows=TGNativeBotRows(self.message);if(!rows.count){self.tgBotGrid.hidden=YES;return;}
    BOOL reuse=self.tgBotGrid&&self.tgBotButtons.count==rows.count;
    for(NSUInteger i=0;reuse&&i<rows.count;i++)if([self.tgBotButtons[i] count]!=[rows[i] count])reuse=NO;
    if(reuse){self.tgBotGrid.hidden=NO;for(NSUInteger i=0;i<rows.count;i++)for(NSUInteger j=0;j<[rows[i] count];j++){UIButton *b=self.tgBotButtons[i][j];NSDictionary *item=rows[i][j];[b setTitle:item[@"text"] forState:UIControlStateNormal];b.accessibilityLabel=item[@"text"];b.enabled=![item[@"kind"] isEqual:@"unsupported"];b.backgroundColor=TGThemeColor(@"surface");[b setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];}[self tgBotSetBusy:self.tgBotGridBusy];return;}
    [self.tgBotGrid removeFromSuperview];self.tgBotGrid=nil;self.tgBotButtons=nil;
    UIView *grid=[UIView new];self.tgBotGrid=grid;[self.contentView addSubview:grid];NSMutableArray *lines=[NSMutableArray new];
    for(NSArray *row in rows){NSMutableArray *line=[NSMutableArray new];for(NSDictionary *item in row){
        UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.backgroundColor=TGThemeColor(@"surface");b.layer.cornerRadius=6;b.titleLabel.font=[UIFont boldSystemFontOfSize:13];b.titleLabel.numberOfLines=2;b.titleLabel.textAlignment=NSTextAlignmentCenter;b.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail;
        [b setTitle:item[@"text"] forState:UIControlStateNormal];[b setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];b.enabled=![item[@"kind"] isEqual:@"unsupported"];b.accessibilityLabel=item[@"text"];[b addTarget:self action:@selector(tgBotTap:) forControlEvents:UIControlEventTouchUpInside];[grid addSubview:b];[line addObject:b];
    }[lines addObject:line];}self.tgBotButtons=lines;[self tgBotSetBusy:self.tgBotGridBusy];
}
- (void)tgBotLayoutAt:(CGFloat)y x:(CGFloat)x width:(CGFloat)width {
    if(self.tgBotGrid.hidden||!self.tgBotGrid)return;self.tgBotGrid.frame=CGRectMake(x,y,width,TGNativeBotHeight(self.message));NSUInteger r=0;
    for(NSArray *line in self.tgBotButtons){CGFloat w=width/MAX((NSUInteger)1,line.count);NSUInteger c=0;for(UIButton *b in line){b.frame=CGRectMake(c*w+1,r*44+2,MAX(1,w-2),40);c++;}r++;}
}
- (void)tgBotTap:(UIButton *)sender {
    if(!self.tgBotAction||!sender.enabled)return;NSArray *rows=TGNativeBotRows(self.message);uint32_t mid=[self.message[@"id"] unsignedIntValue];
    for(NSUInteger i=0;i<self.tgBotButtons.count&&i<rows.count;i++){NSUInteger j=[self.tgBotButtons[i] indexOfObjectIdenticalTo:sender];if(j!=NSNotFound&&j<[rows[i] count]){self.tgBotAction(rows[i][j],mid);return;}}
}
- (void)tgBotSetBusy:(BOOL)busy {self.tgBotGridBusy=busy;self.tgBotGrid.userInteractionEnabled=!busy;self.tgBotGrid.alpha=busy?.45:1.0;}
- (BOOL)tgPollHit:(CGPoint)p {return self.tgPollView&&!self.tgPollView.hidden&&CGRectContainsPoint(self.tgPollView.bounds,[self convertPoint:p toView:self.tgPollView]);}
- (BOOL)tgBotHit:(CGPoint)p {return self.tgBotGrid&&!self.tgBotGrid.hidden&&CGRectContainsPoint(self.tgBotGrid.bounds,[self convertPoint:p toView:self.tgBotGrid]);}
- (void)tg93ConfigureComments {
    BOOL show=[self.message[@"tg93Comments"] boolValue]&&![self.message[@"tgAlbumCollapsed"] boolValue]&&!TGIsServiceRow(self.message);self.tg93CommentsButton.hidden=!show;if(!show)return;
    if(!self.tg93CommentsButton){UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.titleLabel.font=[UIFont boldSystemFontOfSize:14];b.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;b.contentEdgeInsets=UIEdgeInsetsMake(0,10,0,8);[b addTarget:self action:@selector(tg93CommentsTap) forControlEvents:UIControlEventTouchUpInside];[self.contentView addSubview:b];self.tg93CommentsButton=b;}
    NSUInteger count=[self.message[@"tg93CommentCount"] unsignedIntegerValue];NSString *title=count?[NSString stringWithFormat:@"%lu %@  ›",(unsigned long)count,count==1?@"comment":@"comments"]:@"Leave a comment  ›";[self.tg93CommentsButton setTitle:title forState:UIControlStateNormal];[self.tg93CommentsButton setTitleColor:TGThemeColor(@"accent") forState:UIControlStateNormal];self.tg93CommentsButton.backgroundColor=TGThemeColor(@"surface");self.tg93CommentsButton.hidden=NO;self.tg93CommentsButton.accessibilityLabel=title;
}
- (void)tg93CommentsTap {if(self.tg93OpenComments)self.tg93OpenComments(self.message);}
- (BOOL)tg93CommentsHit:(CGPoint)p {return self.tg93CommentsButton&&!self.tg93CommentsButton.hidden&&CGRectContainsPoint(self.tg93CommentsButton.bounds,[self convertPoint:p toView:self.tg93CommentsButton]);}
- (void)tg92ConfigurePreview {
    NSDictionary *p=TG92Preview(self.message);self.tg92PreviewView.hidden=!p;if(!p)self.tg92Pending=nil;if(!p){self.tg92Thumb.image=nil;return;}
    if(!self.tg92PreviewView){self.tg92PreviewView=[UIControl new];[self.tg92PreviewView addTarget:self action:@selector(tg92PreviewTap) forControlEvents:UIControlEventTouchUpInside];[self.bubble addSubview:self.tg92PreviewView];self.tg92Accent=[UIView new];self.tg92Site=[UILabel new];self.tg92Title=[UILabel new];self.tg92Description=[UILabel new];self.tg92Thumb=[UIImageView new];for(UIView *v in @[self.tg92Accent,self.tg92Site,self.tg92Title,self.tg92Description,self.tg92Thumb]){v.userInteractionEnabled=NO;[self.tg92PreviewView addSubview:v];}self.tg92Site.font=[UIFont boldSystemFontOfSize:12];self.tg92Title.font=[UIFont boldSystemFontOfSize:14];self.tg92Title.numberOfLines=2;self.tg92Description.font=[UIFont systemFontOfSize:12];self.tg92Description.numberOfLines=2;self.tg92Thumb.contentMode=UIViewContentModeScaleAspectFit;self.tg92PreviewView.isAccessibilityElement=YES;self.tg92PreviewView.accessibilityTraits=UIAccessibilityTraitLink;}
    self.tg92PreviewView.hidden=NO;self.tg92Accent.backgroundColor=TGThemeColor(@"accent");self.tg92Site.textColor=TGThemeColor(@"accent");self.tg92Title.textColor=TGThemeColor(@"text");self.tg92Description.textColor=TGThemeColor(@"secondary");self.tg92Site.text=p[@"site"];self.tg92Title.text=p[@"title"];self.tg92Description.text=p[@"description"];self.tg92PreviewView.accessibilityLabel=p[@"title"];NSDictionary *photo=p[@"photo"];NSString *key=TGPhotoKey(photo,NO);self.tg92Thumb.hidden=!key;if(![self.tg92Pending isEqual:key])self.tg92Pending=nil;self.tg92Thumb.image=TGPhotoCached(photo,NO);
}
- (void)tg92LoadPreviewPhoto {
    if(!self.tg92PreviewView||self.tg92PreviewView.hidden||self.tg92Thumb.image||!TGStorageAutoPreviewEnabled(NO))return;NSDictionary *photo=TG92Preview(self.message)[@"photo"];NSString *key=TGPhotoKey(photo,NO);if(!key||[self.tg92Pending isEqual:key])return;self.tg92Pending=key;__weak TGMessageCell *weak=self;
    BOOL started=TGPhotoFetch(photo,NO,^(UIImage *image,NSString *error){(void)error;TGMessageCell *c=weak;if(!c||![c.tg92Pending isEqual:key])return;c.tg92Pending=nil;if([TGPhotoKey(TG92Preview(c.message)[@"photo"],NO) isEqual:key])c.tg92Thumb.image=image;});if(!started)self.tg92Pending=nil;
}
- (void)tg92PreviewTap {NSString *url=TG92Preview(self.message)[@"url"];if(url.length&&self.tgOpenMention)self.tgOpenMention([@"url:" stringByAppendingString:url]);}
// Cheap touch-down gate: no TextKit layout or hit-region creation on a drag.
- (BOOL)tg115TextAreaContainsPoint:(CGPoint)p {
    TGMentionLabel *label=(TGMentionLabel *)self.messageLabel;
    if(self.bubble.hidden||label.hidden||!label.tg115HasTextAction||CGRectIsEmpty(label.bounds))return NO;
    if([self tgTimelineHit:p])return NO;
    if(!self.senderLabel.hidden&&CGRectContainsPoint(self.senderLabel.bounds,[self convertPoint:p toView:self.senderLabel]))return NO;
    if(!self.tgSenderAvatar.hidden&&CGRectContainsPoint(self.tgSenderAvatar.bounds,[self convertPoint:p toView:self.tgSenderAvatar]))return NO;
    return CGRectContainsPoint(self.bubble.bounds,[self convertPoint:p toView:self.bubble])&&
           CGRectContainsPoint(CGRectInset(label.bounds,-8.0,-22.0),[self convertPoint:p toView:label]);
}
- (void)tg115ActivateTextAtPoint:(CGPoint)p {
    if(![self tg115TextAreaContainsPoint:p])return;
    TGMentionLabel *label=(TGMentionLabel *)self.messageLabel;
    [label tg115ActivateAt:[self convertPoint:p toView:label]];
}
- (NSString *)tg92URLAtPoint:(CGPoint)p {TGMentionLabel *l=(TGMentionLabel *)self.messageLabel;NSString *hit=[self tg115TextAreaContainsPoint:p]?[l mentionAt:[self convertPoint:p toView:l]]:nil;if([hit hasPrefix:@"url:"])return [hit substringFromIndex:4];if(!self.tg92PreviewView.hidden&&self.tg92PreviewView&&CGRectContainsPoint(self.tg92PreviewView.bounds,[self convertPoint:p toView:self.tg92PreviewView]))return TG92Preview(self.message)[@"url"];return nil;}
- (void)tgSenderTap {NSDictionary *peer=self.message[@"tgSenderPeer"];if([self.message[@"tgGroupPresentation"] boolValue]&&[peer[@"peerKey"] length]&&self.tgOpenSender)self.tgOpenSender(peer);}
- (BOOL)tgTimelineHit:(CGPoint)p {return self.roundTimeline.superview==self.bubble&&[self.roundTimeline pointInside:[self convertPoint:p toView:self.roundTimeline] withEvent:nil];}
- (void)tgSetGroupAvatar:(UIImage *)image key:(NSString *)key {if(image&&!self.tgSenderAvatar.hidden&&[[TGChatAvatarService keyForRow:self.message[@"tgSenderPeer"]] isEqual:key])self.tgSenderAvatar.image=image;}
- (void)tgRoundContextAttachToView:(UIView *)view {
    if(self.roundPlayer!=TGRoundPlayer||!self.roundLayer||TGActiveRoundCell!=self||![self.roundMessageID isEqual:self.message[@"id"]])return;
    UIView *target=view?:self.tgVideoImage;
    if(self.roundLayer.superlayer!=target.layer){[CATransaction begin];[CATransaction setDisableActions:YES];[self.roundLayer removeAllAnimations];[self.roundLayer removeFromSuperlayer];[target.layer insertSublayer:self.roundLayer atIndex:0];self.roundLayer.frame=target.bounds;[CATransaction commit];}
    UIView *timelineHost=view?:self.bubble;CGRect timelineFrame=view?target.bounds:self.tgVideoImage.frame;
    if(self.roundTimeline.superview!=timelineHost){[self.roundTimeline removeFromSuperview];[timelineHost addSubview:self.roundTimeline];}self.roundTimeline.autoresizingMask=view?(UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight):UIViewAutoresizingNone;self.roundTimeline.frame=timelineFrame;
    [CATransaction begin];[CATransaction setDisableActions:YES];self.roundLayer.frame=target.bounds;[CATransaction commit];[target setNeedsLayout];
}
- (CGRect)tgRoundContextRectInView:(UIView *)view {return [self.tgVideoImage convertRect:self.tgVideoImage.bounds toView:view];}
- (UIView *)tgRoundContextSnapshotInView:(UIView *)view rect:(CGRect *)rect {
    if(!self.tgVideoImage.window||CGRectIsEmpty(self.tgVideoImage.bounds))return nil;
    if(rect)*rect=[self tgRoundContextRectInView:view];
    // One bounded thumbnail raster; do not duplicate a decoder or capture a live AVPlayerLayer.
    CGFloat side=MIN(374,MAX(1,CGRectGetWidth(self.tgVideoImage.bounds)*1.7));
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side,side),NO,MIN(2,[UIScreen mainScreen].scale));
    CGRect r=CGRectMake(0,0,side,side);[[UIBezierPath bezierPathWithOvalInRect:r] addClip];[TGThemeColor(@"surface") setFill];UIRectFill(r);
    UIImage *image=self.tgVideoImage.image;if(image&&image.size.width>0&&image.size.height>0){CGFloat k=MAX(side/image.size.width,side/image.size.height);CGSize z=CGSizeMake(image.size.width*k,image.size.height*k);[image drawInRect:CGRectMake((side-z.width)/2,(side-z.height)/2,z.width,z.height)];}
    UIImage *render=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();
    if(!render)return nil;UIImageView *preview=[[UIImageView alloc]initWithImage:render];preview.contentMode=UIViewContentModeScaleAspectFit;preview.userInteractionEnabled=NO;return preview;
}
- (CGRect)tgContextRectInView:(UIView *)view {return [self.bubble convertRect:self.bubble.bounds toView:view];}
- (void)tgContextSetBubbleHidden:(BOOL)hidden {self.bubble.hidden=hidden;self.tgBubbleTail.hidden=YES;if(!hidden)[self setNeedsLayout];}
- (UIView *)tgContextSnapshotInView:(UIView *)view rect:(CGRect *)rect {
    if(!self.bubble.window||CGRectIsEmpty(self.bubble.bounds))return nil;
    if(rect)*rect=[self.bubble convertRect:self.bubble.bounds toView:view];
    UIView *snapshot=[self.bubble snapshotViewAfterScreenUpdates:NO];
    snapshot.userInteractionEnabled=NO;return snapshot;
}
- (BOOL)tgReplyHit:(CGPoint)point {
    // Expand the invisible touch area, but never borrow a neighbouring row.
    if([self.message[@"tgAlbumCollapsed"] boolValue]||TGIsServiceRow(self.message))return NO;CGRect area=CGRectIntersection(CGRectInset(self.bubble.frame,-28.0,-10.0),self.contentView.bounds);
    return !CGRectIsNull(area)&&CGRectContainsPoint(area,[self convertPoint:point toView:self.contentView]);
}
- (void)tgTapForwardOrigin {if(!self.tgForwardOriginLink.hidden&&self.tgOpenForwardOrigin)self.tgOpenForwardOrigin(self.message);}
- (void)tgTapReplyLink {
    if(self.tgReplyLink.hidden||![self.message[@"replyID"] unsignedIntValue]||!self.tgOpenReply)return;
    self.tgOpenReply(self.message);
}
- (void)tgSetReplyJumpHighlighted:(BOOL)highlighted {
    if(!highlighted){[self.tgReplyJumpTint.layer removeAllAnimations];[self.tgReplyJumpTint removeFromSuperview];self.tgReplyJumpTint=nil;return;}
    if(self.tgReplyJumpTint)return;
    UIView *tint=[[UIView alloc]initWithFrame:self.contentView.bounds];
    tint.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    tint.userInteractionEnabled=NO;tint.isAccessibilityElement=NO;
    tint.backgroundColor=[UIColor colorWithRed:.18 green:.55 blue:.95 alpha:.24];
    [self.contentView addSubview:tint];self.tgReplyJumpTint=tint;
}
- (void)tgShowReplyJumpHighlightRemaining:(NSTimeInterval)remaining {
    if(remaining<=0){[self tgSetReplyJumpHighlighted:NO];return;}
    if(self.tgReplyJumpTint)return;
    [self tgSetReplyJumpHighlighted:YES];
    UIView *tint=self.tgReplyJumpTint;
    const NSTimeInterval fade=0.25;
    NSTimeInterval duration=MIN(fade,remaining);
    tint.alpha=MIN(1.0,remaining/fade);
    [UIView animateWithDuration:duration delay:MAX(0,remaining-fade)
                        options:UIViewAnimationOptionCurveEaseOut|UIViewAnimationOptionAllowUserInteraction
                     animations:^{tint.alpha=0.0;} completion:nil];
}
- (uint32_t)tgReplyMessageID {return TGIsServiceRow(self.message)?0:[self.message[@"id"] unsignedIntValue];}
- (void)tgTapQuickForward {if(!self.tgForwardButton.hidden&&self.tgQuickForward&&[self.message[@"tgQuickForward"] boolValue])self.tgQuickForward(self.message);}
- (void)tgReplyDrag:(CGFloat)distance armed:(BOOL)armed {
    self.tgSwipeOffset=MAX(0,MIN(82,distance));self.tgBubbleTail.hidden=YES;self.tgForwardButton.hidden=YES;
    if(self.tgSwipeArrow.hidden){self.tgSwipeArrow.backgroundColor=TGThemeColor(@"surface");self.tgSwipeArrow.hidden=NO;}
    UIColor *arrowTint=TGThemeColor(armed?@"accent":@"secondary");
    if(![self.tgSwipeArrow.tintColor isEqual:arrowTint])self.tgSwipeArrow.tintColor=arrowTint;
    self.tgSwipeArrow.alpha=MIN(1,self.tgSwipeOffset/44.0);
    self.bubble.transform=CGAffineTransformMakeTranslation(-self.tgSwipeOffset,0);
}
- (void)tgReplyReset:(BOOL)animated {
    self.tgSwipeOffset=0;
    if(!animated){[self.bubble.layer removeAllAnimations];[self.tgSwipeArrow.layer removeAllAnimations];self.bubble.transform=CGAffineTransformIdentity;self.tgSwipeArrow.hidden=YES;self.tgSwipeArrow.alpha=0;return;}
    [UIView animateWithDuration:.19 delay:0 options:UIViewAnimationOptionAllowUserInteraction|UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionCurveEaseOut animations:^{self.bubble.transform=CGAffineTransformIdentity;self.tgSwipeArrow.alpha=0;} completion:^(BOOL finished){if(finished&&self.tgSwipeOffset==0){self.tgSwipeArrow.hidden=YES;[self setNeedsLayout];}}];
}
// Reusable controls grow to the number of actual reactions.
- (void)tgConfigureReactionCapsules {[self tg73ConfigureReactionCapsulesFrom:nil];}
- (void)tg73ConfigureReactionCapsulesFrom:(NSDictionary *)previous {
    NSArray *rows=self.message[@"tgReactions"],*oldRows=previous[@"tgReactions"];
    BOOL sameAvatar=previous&&previous[@"tgReactionPeerAvatar"]==self.message[@"tgReactionPeerAvatar"]&&[previous[@"tgReactionMin"] boolValue]==[self.message[@"tgReactionMin"] boolValue];
    const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;
    self.tgReactionStrip.hidden=!rows.count;
    if(!self.tgReactionCapsules)self.tgReactionCapsules=[NSMutableArray new];
    while(self.tgReactionCapsules.count<rows.count){
        TG76ReactionButton *b=[[TG76ReactionButton alloc] initWithFrame:CGRectZero];b.tag=self.tgReactionCapsules.count+1;b.titleLabel.font=[UIFont systemFontOfSize:13];b.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail;b.layer.cornerRadius=TG67ReactionHeight/2;
        [b addTarget:self action:@selector(tgTapReactionCapsule:) forControlEvents:UIControlEventTouchUpInside];
        TG51ReactionIcon *iv=[TG51ReactionIcon new];iv.tag=51;iv.contentMode=UIViewContentModeScaleAspectFill;iv.layer.cornerRadius=8.5;iv.clipsToBounds=YES;iv.userInteractionEnabled=NO;[b addSubview:iv];
        [self.tgReactionStrip addSubview:b];[self.tgReactionCapsules addObject:b];
    }
    // Release surplus controls rather than retaining a large post's controls forever.
    NSMutableArray *pool=[self.tgReactionCapsules mutableCopy],*ordered=[NSMutableArray new];
    uint32_t mid=[self.message[@"id"] unsignedIntValue];
    for(NSDictionary *row in rows){
        id identity=TG75RowReaction(row);TG76ReactionButton *match=nil;
        if(identity)for(TG76ReactionButton *candidate in pool){if(candidate.tg76MessageID==mid&&[candidate.tg76Identity isEqual:identity]){match=candidate;break;}}
        if(match){[pool removeObjectIdenticalTo:match];[ordered addObject:match];}else [ordered addObject:[NSNull null]];
    }
    for(NSUInteger j=0;j<ordered.count;j++)if(ordered[j]==[NSNull null]){ordered[j]=pool.firstObject;[pool removeObjectAtIndex:0];}
    [ordered addObjectsFromArray:pool];self.tgReactionCapsules=ordered;
    while(self.tgReactionCapsules.count>MAX((NSUInteger)12,rows.count+4)){[self.tgReactionCapsules.lastObject removeFromSuperview];[self.tgReactionCapsules removeLastObject];}

    UIColor *accent=TGThemeColor(@"accent");
    UIColor *base=[TGThemeColor(@"text") colorWithAlphaComponent:TGThemeIsDark()?.16:.09];
    UIImage *peerAvatar=self.message[@"tgReactionPeerAvatar"];
    for(NSUInteger i=0;i<self.tgReactionCapsules.count;i++){
        TG76ReactionButton *b=self.tgReactionCapsules[i];TG51ReactionIcon *iv=(TG51ReactionIcon *)[b viewWithTag:51];
        BOOL samePosition=b.tag==i+1;BOOL stable=i<rows.count&&b.tg76MessageID==mid&&[b.tg76Identity isEqual:TG75RowReaction(rows[i])];b.tag=i+1;b.tg76Identity=i<rows.count?TG75RowReaction(rows[i]):nil;b.tg76MessageID=i<rows.count?[self.message[@"id"] unsignedIntValue]:0;
        if(samePosition&&stable&&sameAvatar&&i<rows.count&&i<oldRows.count&&!b.hidden&&[iv.slot isEqual:slot]&&[rows[i] isEqual:oldRows[i]])continue;
        if(previous&&i>=rows.count&&b.hidden)continue;
        iv.hidden=YES;b.hidden=i>=rows.count;if(!stable)b.transform=CGAffineTransformIdentity;
        if(b.hidden){TG51ResetReactionIcon(iv,nil,nil);continue;}
        NSDictionary *r=rows[i];BOOL custom=TG64GraphicReaction(r);TG51ResetReactionIcon(iv,b.tg76Identity,slot);BOOL chosen=[r[@"chosen"] boolValue];NSString *emoji=r[@"emoji"]?:@"?";
        // Only an unambiguous single remote reaction in a private chat gets the peer avatar.
        BOOL avatar=peerAvatar&&![self.message[@"tgReactionMin"] boolValue]&&!chosen&&[r[@"count"] integerValue]==1&&[r[@"kind"] isEqual:@"reactionEmoji"];
        iv.hidden=!custom;iv.contentMode=UIViewContentModeScaleAspectFit;iv.layer.cornerRadius=0;
        UIImageView *av=(UIImageView *)[b viewWithTag:52];if(avatar&&!av){av=[UIImageView new];av.tag=52;av.userInteractionEnabled=NO;av.clipsToBounds=YES;av.layer.cornerRadius=10;av.contentMode=UIViewContentModeScaleAspectFill;[b addSubview:av];}av.hidden=!avatar;av.image=avatar?peerAvatar:nil;
        NSString *title=custom?[NSString stringWithFormat:@"%@",r[@"count"]?:@0]:[NSString stringWithFormat:@"%@ %@",emoji,r[@"count"]?:@0];
        b.titleLabel.font=chosen?[UIFont boldSystemFontOfSize:13]:[UIFont systemFontOfSize:13];
        b.contentEdgeInsets=UIEdgeInsetsMake(0,custom?TG67ReactionIconSide+10:7,0,avatar?30:7);
        [b setTitle:title forState:UIControlStateNormal];[b setTitleColor:chosen?accent:TGThemeColor(@"text") forState:UIControlStateNormal];
        iv.tg72Selected=chosen;
        // The optimistic target exists for layout immediately; paint its selection only
        // on the shared animation start. No delayed server-driven highlight.
        UIView *reactionTable=self;while(reactionTable&&![reactionTable isKindOfClass:[UITableView class]])reactionTable=reactionTable.superview;
        BOOL matches=TG69TapTable==reactionTable&&[self.message[@"tg72IntentEmoji"] isEqual:((id)iv.documentID?:iv.standardEmoji)]&&TG69TapMessageID==[self.message[@"id"] unsignedIntValue]&&[iv.slot isEqual:TG69TapSlot];
        iv.tg72SelectionDeferred=TG72PendingSelection(CACurrentMediaTime(),TG69PendingUntil,matches,chosen);
        if(custom)TG72PaintSelection(iv,chosen&&!iv.tg72SelectionDeferred);
        else {b.backgroundColor=chosen?[accent colorWithAlphaComponent:TGThemeIsDark()?.30:.22]:base;b.layer.borderWidth=chosen?1:0;}
        b.layer.borderColor=accent.CGColor;
        b.accessibilityLabel=[NSString stringWithFormat:@"%@, %@ reactions%@",emoji,r[@"count"]?:@0,chosen?@", selected":@""];
        b.accessibilityTraits=UIAccessibilityTraitButton|(chosen?UIAccessibilityTraitSelected:0);
    }
    if(self.window&&TG51HasCustomReactions(self.message)){if(!previous)TG66WarmReactionCatalog();[self tg43RegisterGIF];[TGMessageCell tg55ScheduleGIFTick];}
}
- (void)tgLayoutReactionCapsules {
    NSArray *rows=self.message[@"tgReactions"];if(!rows.count||!self.tgReactionCapsules)return;
    CGFloat available=MAX(1,CGRectGetWidth(self.tgReactionStrip.bounds)),x=0,y=1;
    for(NSUInteger i=0;i<self.tgReactionCapsules.count&&i<rows.count;i++){
        UIButton *b=self.tgReactionCapsules[i];CGFloat w=TGReactionWidth(self.message,rows[i],available);
        CGRect frame=TGReactionNext(available,w,&x,&y);if(b.hidden)b.hidden=NO;if(!CGRectEqualToRect(b.frame,frame))b.frame=frame;
        UIImageView *iv=(UIImageView *)[b viewWithTag:51];CGRect iconFrame=CGRectMake(5,(TG67ReactionHeight-TG67ReactionIconSide)/2,TG67ReactionIconSide,TG67ReactionIconSide);if(!CGRectEqualToRect(iv.frame,iconFrame))iv.frame=iconFrame;UIView *av=[b viewWithTag:52];CGRect avatarFrame=CGRectMake(w-25,(TG67ReactionHeight-20)/2,20,20);if(av&&!CGRectEqualToRect(av.frame,avatarFrame))av.frame=avatarFrame;
    }
}
// 0: metadata only, 1: reaction strip only, 2: message geometry may change.
- (NSUInteger)tg73ApplyReactionRow:(NSDictionary *)row {
    NSDictionary *old=self.message;if(!old||![old[@"id"] isEqual:row[@"id"]])return 0;
    if(TGIsServiceRow(row)||[row[@"tgAlbumCollapsed"] boolValue])return 0;
    NSArray *keys=@[@"tgReactions",@"tgReactionMin",@"tgReactionListVisible",@"tgReactable",@"tgReactionPrivate",@"tgReactionPeerAvatar",@"tg72IntentEmoji"];
    NSMutableDictionary *next=[old mutableCopy];for(NSString *key in keys){if(row[key])next[key]=row[key];else [next removeObjectForKey:key];}
    if([next isEqual:old])return 0;
    BOOL changed=![(old[@"tgReactions"]?:@[]) isEqual:(next[@"tgReactions"]?:@[])]||old[@"tgReactionPeerAvatar"]!=next[@"tgReactionPeerAvatar"]||[old[@"tgReactionMin"] boolValue]!=[next[@"tgReactionMin"] boolValue];
    self.message=next;if(!changed)return 0;
    CGFloat width=CGRectGetWidth(self.tgReactionStrip.bounds);
    BOOL geometry=width<=0||(([old[@"tgReactions"] count]>0)!=([next[@"tgReactions"] count]>0))||fabs(TGReactionHeight(old,width)-TGReactionHeight(next,width))>.5;
    [self tg73ConfigureReactionCapsulesFrom:old];
    if(!geometry)[self tgLayoutReactionCapsules];
    return geometry?2:1;
}
// The cached center and around effects can start on the tap's own runloop turn.
- (void)tg73StartPendingReaction {
    if(!self.window||!TG69TapTable||TG69PendingUntil<=CACurrentMediaTime()||TG69TapMessageID!=[self.message[@"id"] unsignedIntValue])return;
    UIView *table=self;while(table&&![table isKindOfClass:[UITableView class]])table=table.superview;if(table!=TG69TapTable)return;
    NSString *slot=TG69TapSlot;if(!slot.length||!tg_auth_store_matches(slot.UTF8String))return;
    for(UIButton *b in self.tgReactionCapsules){
        TG51ReactionIcon *iv=(TG51ReactionIcon *)[b viewWithTag:51];
        if(b.hidden||iv.hidden||![iv.slot isEqual:slot]||![((id)iv.documentID?:iv.standardEmoji) isEqual:TG69TapEmoji])continue;
        if(TG69TappedIcon!=iv||!iv.tg68Replay){TG69TapIcon(iv);iv.tg69TapDeadline=TG69PendingUntil;}
        TG74ReactionPreparation *prepared=TG74CommitReady;
        if(prepared&&prepared.table==table&&prepared.mid==[self.message[@"id"] unsignedIntValue]&&[prepared.emoji isEqual:((id)iv.documentID?:iv.standardEmoji)]&&[prepared.slot isEqual:slot]){
            iv.document=prepared.document;
            if(prepared.poster){iv.image=prepared.poster;TG70SelectionPulse(iv,CACurrentMediaTime());TG69ConsumeTap(iv);return;}
            NSMutableSet *readyKeys=[NSMutableSet setWithObject:prepared.centerKey];if(prepared.effectKey)[readyKeys addObject:prepared.effectKey];TG73GIFSetTapWanted(readyKeys);
            TG70StartSynchronized(iv,prepared.centerKey,prepared.center,prepared.effectKey,prepared.effect);TG69ConsumeTap(iv);return;
        }
        if(!iv.document&&iv.standardEmoji)iv.document=TG71CachedStandardReaction(iv.standardEmoji,slot);
        NSDictionary *doc=iv.document;if(!doc)return;
        if(TG51StaticSticker(doc)){UIImage *poster=iv.image?:TG71CachedPoster(doc,slot);if(poster){iv.image=poster;TG70SelectionPulse(iv,CACurrentMediaTime());TG69ConsumeTap(iv);}return;}
        if(!TG45AnimatedSticker(doc))return;
        NSString *fullKey=TG68ReactionAnimationKey(doc,slot);NSDictionary *full=fullKey?TG41GIFCached(fullKey):nil;
        NSDictionary *effectDoc=iv.documentID?nil:TG70ReactionAround(iv.standardEmoji,slot);NSString *effectKey=effectDoc?TG71EffectKey(effectDoc,slot):nil;
        if([effectKey isEqual:fullKey])effectKey=nil;NSDictionary *effect=effectKey?TG41GIFCached(effectKey):nil;
        if(!TG70FramesReady(full)||(effectKey&&!TG70FramesReady(effect)))return;
        NSMutableSet *wanted=[NSMutableSet setWithObject:fullKey];if(effectKey)[wanted addObject:effectKey];TG73GIFSetTapWanted(wanted);
        TG70StartSynchronized(iv,fullKey,full,effectKey,effect);TG69ConsumeTap(iv);return;
    }
}
- (void)tgSetReactionPeerAvatar:(UIImage *)avatar {
    if(![self.message[@"tgReactionPrivate"] boolValue]||!self.message||!avatar||![self.message[@"tgReactions"] count])return;
    NSMutableDictionary *row=[self.message mutableCopy];row[@"tgReactionPeerAvatar"]=avatar;self.message=row;[self tgConfigureReactionCapsules];[self setNeedsLayout];
}
- (BOOL)tg76ReactionHit:(CGPoint)p {
    if(self.tgReactionStrip.hidden)return NO;
    for(UIButton *b in self.tgReactionCapsules)if(!b.hidden&&CGRectContainsPoint(b.bounds,[self convertPoint:p toView:b]))return YES;
    return NO;
}
- (void)tgTapReactionCapsule:(TG76ReactionButton *)button {
    // A control represents its rendered identity, not its previous array index.
    if(button.hidden||self.tgReactionStrip.hidden||!button.tg76MessageID||button.tg76MessageID!=[self.message[@"id"] unsignedIntValue])return;
    id reaction=button.tg76Identity;
    if(!TG75HasReaction(reaction)||!self.tgToggleReaction)return;
    // A stale or removed capsule must never send a different reaction.
    for(NSDictionary *r in self.message[@"tgReactions"]){
        if([TG75RowReaction(r) isEqual:reaction]){self.tgToggleReaction(self.message,reaction);return;}
    }
}
- (void)tgTapPhoto {if(TG45AnimatedSticker(self.message[@"document"])){self.tg43ManualGIF=YES;[self tg43RegisterGIF];[TGMessageCell tg43GIFTick:nil];return;}if(TGCellSticker(self.message)){[self tgLoadPhotoForced:YES];return;}if(self.tgOpenPhoto&&self.tgPhotoIdentity)self.tgOpenPhoto(self.message[@"photo"]);}
- (void)tgLoadPhoto {[self tgLoadPhotoForced:NO];[self tg92LoadPreviewPhoto];}
// Refresh only an explicitly identified sticker in its original account/chat.
- (void)tg52RefreshStickerReference{
    NSDictionary *origin=self.message[@"tg52StickerOrigin"],*doc=self.message[@"document"];
    NSString *slot=origin[@"tg93Slot"];NSNumber *mid=self.message[@"id"];
    if(self.tg52StickerRefreshAttempted||!self.window||!origin||![mid unsignedIntValue]||!slot.length||!tg_auth_store_matches(slot.UTF8String)||!TGCellSticker(self.message))return;
    self.tg52StickerRefreshAttempted=YES;
    __weak TGMessageCell *weak=self;
    [TGHistoryService fetchAround:origin messageID:mid.unsignedIntValue completion:^(NSArray *rows,BOOL more,NSString *error){
        (void)more;TGMessageCell *c=weak;
        if(!c||error||!c.window||!tg_auth_store_matches(slot.UTF8String)||![c.message[@"id"] isEqual:mid]||![c.message[@"tg52StickerOrigin"] isEqual:origin]||![c.message[@"document"][@"id"] isEqual:doc[@"id"]])return;
        for(NSDictionary *r in rows){NSDictionary *fresh=r[@"document"];
            if(![r[@"id"] isEqual:mid]||![fresh[@"id"] isEqual:doc[@"id"]]||![fresh[@"access_hash"] isEqual:doc[@"access_hash"]]||![fresh[@"size"] isEqual:doc[@"size"]]||![fresh[@"file_reference"] length]||[fresh[@"file_reference"] isEqual:doc[@"file_reference"]])continue;
            NSMutableDictionary *row=[c.message mutableCopy];row[@"document"]=fresh;c.message=row;
            c.tgPhotoIdentity=TGPhotoKey(TGCellPhoto(row),NO);TG52PhotoRetry(TGCellPhoto(row));c.tgPhotoLoading=NO;
            NSString *key=TG61GIFKey(fresh,slot,[c tg61ChatPixels]);TG42GIFRetryReference(key);
            [c tgLoadPhotoForced:YES];[c tg43RegisterGIF];NSLog(@"[Sticker52] expired reference refreshed");break;
        }
    }];
}
- (void)tgLoadPhotoForced:(BOOL)forced {
    if([self.message[@"tgAlbumRows"] count]>1){[self tgLoadAlbum];return;}
    NSString *key=self.tgPhotoIdentity;if(!key||self.tgPhotoLoading||self.tgPhotoImage.image||(!forced&&!TGCellSticker(self.message)&&!TGStorageAutoPreviewEnabled(NO)))return;
    self.tgPhotoLoading=YES;__weak TGMessageCell *weakSelf=self;
    BOOL started=TGPhotoFetch(TGCellPhoto(self.message),NO,^(UIImage *image,NSString *error){(void)error;TGMessageCell *c=weakSelf;if(!c||![c.tgPhotoIdentity isEqualToString:key])return;c.tgPhotoLoading=NO;if(image&&!c.tg43GIFKey){c.tgPhotoImage.image=image;[c.tgPhotoButton setTitle:nil forState:UIControlStateNormal];}else if(error.length&&[error rangeOfString:@"FILE_REFERENCE_"].location!=NSNotFound)[c tg52RefreshStickerReference];});
    if(!started)self.tgPhotoLoading=NO;
}
- (UIImage *)tgRoundPlayIcon {
    if(!self.roundPlayIcon){UIGraphicsBeginImageContextWithOptions(CGSizeMake(34,34),NO,0);[self.tgStreamDefaultImage drawInRect:CGRectMake(0,0,34,34)];self.roundPlayIcon=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();}return self.roundPlayIcon;
}
// State and controls shared by the inline cell and the existing media bar.
+ (BOOL)tgRoundStarting {return TGRoundStarting;}
+ (BOOL)tgRoundMatchesRow:(NSDictionary *)row peer:(NSString *)peer slot:(NSString *)slot {
    return TGRoundPlayer&&[row[@"document"][@"tgRoundVideo"] boolValue]&&[TGRoundDocument[@"tgOriginMessage"] isEqual:row[@"id"]]&&[TGRoundDocument[@"id"] isEqual:row[@"document"][@"id"]]&&[TGRoundDocument[@"tgOriginDialog"][@"peerKey"] isEqual:peer]&&[TGRoundDocument[@"tgVoiceReceiptSlot"] isEqual:slot];
}
+ (NSDictionary *)tgRoundState {
    if(!TGRoundPlayer||!TGRoundDocument)return nil;
    double duration=TGRoundSeconds(TGRoundPlayer.currentItem.duration);if(duration<=0)duration=[TGRoundDocument[@"duration"] doubleValue];if(!isfinite(duration)||duration<0)duration=0;
    return @{@"doc":TGRoundDocument,@"time":@(TGRoundCompleted?0:TGRoundSeconds(TGRoundPlayer.currentTime)),@"duration":@(MAX(0,duration)),@"playing":@(!TGRoundPaused&&!TGRoundCompleted),@"expanded":@(!TGRoundCompleted),@"rate":@1};
}
- (void)tgRoundControls {
    self.tgStreamButton.imageView.alpha=(!self.roundPlayer||TGRoundCompleted||TGRoundPaused||!self.roundLayer.readyForDisplay)?1:0;
    if(!self.roundPlayer)return;
    self.tgStreamButton.accessibilityLabel=TGRoundCompleted?@"Replay video note":TGRoundPaused?@"Resume video note":@"Pause video note";
}
- (void)tgRoundUpdateProgress {
    if(self.roundPlayer!=TGRoundPlayer||!TGRoundPlayer)return;
    if(self.roundLayer.readyForDisplay&&self.roundLayer.opacity==0){[CATransaction begin];[CATransaction setDisableActions:YES];self.roundLayer.opacity=1;[CATransaction commit];}
    double t=TGRoundSeconds(TGRoundPlayer.currentTime),d=TGRoundSeconds(TGRoundPlayer.currentItem.duration);
    if(d<=0)d=[TGRoundDocument[@"duration"] doubleValue];if(!isfinite(d)||d<0)d=0;
    if(TGRoundCompleted)t=d;
    if(!TGRoundSeeking)[self.roundTimeline updateTime:t duration:d];
    [CATransaction begin];[CATransaction setDisableActions:YES];self.roundRing.strokeEnd=d>0?MAX(0,MIN(1,t/d)):0;[CATransaction commit];
    if(self.roundTimeline)self.tgVideoInfo.hidden=YES;
    if(d>0){int remaining=(int)MAX(0,ceil(d-t));NSString *duration=[NSString stringWithFormat:@"%d:%02d",remaining/60,remaining%60];if(![self.tgVideoInfo.text isEqual:duration])self.tgVideoInfo.text=duration;}
    [self tgRoundControls];
}
- (void)tgDetachRound {
    if(!self.roundPlayer)return;
    if(TGActiveRoundCell==self){[self.roundLayer removeFromSuperlayer];[self.roundLayer removeAllAnimations];TGActiveRoundCell=nil;}
    [self.roundTimeline removeFromSuperview];self.roundTimeline=nil;self.tgVideoInfo.hidden=NO;[self.roundRing removeFromSuperlayer];self.roundLayer=nil;self.roundRing=nil;self.roundPlayer=nil;self.roundMessageID=nil;
    self.tgStreamButton.imageView.alpha=1;self.tgDocIconState=nil;
}
- (void)tgSyncRound {
    if(!self.window||![self.message[@"tgRoundActive"] boolValue]||!TGRoundPlayer||![TGRoundDocument[@"tgOriginMessage"] isEqual:self.message[@"id"]]||![TGRoundDocument[@"id"] isEqual:self.message[@"document"][@"id"]]){[self tgDetachRound];return;}
    if(self.roundPlayer==TGRoundPlayer&&TGActiveRoundCell==self){[self tgRoundUpdateProgress];return;}
    [TGActiveRoundCell tgDetachRound];[self tgDetachRound];TGActiveRoundCell=self;self.roundPlayer=TGRoundPlayer;self.roundMessageID=self.message[@"id"];
    self.roundLayer=TGRoundLayer;[CATransaction begin];[CATransaction setDisableActions:YES];self.roundLayer.frame=self.tgVideoImage.bounds;[self.tgVideoImage.layer addSublayer:self.roundLayer];[CATransaction commit];
    self.roundRing=[CAShapeLayer layer];self.roundRing.fillColor=[UIColor clearColor].CGColor;self.roundRing.strokeColor=TGThemeColor(@"accent").CGColor;self.roundRing.lineWidth=3;self.roundRing.lineCap=kCALineCapRound;self.roundRing.strokeEnd=0;[self.tgVideoImage.layer addSublayer:self.roundRing];self.roundRing.hidden=YES;
    self.roundTimeline=[[TGRoundTimelineView alloc]initWithFrame:self.tgVideoImage.bounds];self.tgVideoImage.userInteractionEnabled=YES;
    __weak TGMessageCell *weakCell=self;self.roundTimeline.canSeek=^BOOL{return weakCell&&TGActiveRoundCell==weakCell&&TGRoundPlayer&&!TGRoundSeeking;};
    self.roundTimeline.seek=^(double seconds){TGMessageCell *cell=weakCell;AVPlayer *p=TGRoundPlayer;if(!cell||TGActiveRoundCell!=cell||!p||TGRoundSeeking)return;BOOL resume=!TGRoundPaused&&!TGRoundCompleted;TGRoundCompleted=NO;TGRoundSeeking=YES;[p pause];__weak AVPlayer *weak=p;[p seekToTime:CMTimeMakeWithSeconds(seconds,600) toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL finished){dispatch_async(dispatch_get_main_queue(),^{AVPlayer *player=weak;if(!player||player!=TGRoundPlayer)return;TGRoundSeeking=NO;if(finished&&resume&&!TGRoundPaused)[player play];[TGActiveRoundCell tgRoundUpdateProgress];TGRoundNotify();});}];};
    [self.bubble addSubview:self.roundTimeline];self.roundTimeline.autoresizingMask=UIViewAutoresizingNone;self.roundTimeline.frame=self.tgVideoImage.frame;
    self.tgDocButton.hidden=YES;[self setNeedsLayout];[self tgRoundUpdateProgress];
}
- (void)tgSetRoundGeometry:(BOOL)expanded active:(BOOL)active duration:(NSTimeInterval)duration {
    if(![self.message[@"document"][@"tgRoundVideo"] boolValue])return;
    BOOL changed=[self.message[@"tgRoundExpanded"] boolValue]!=expanded;
    NSMutableDictionary *row=[self.message mutableCopy];row[@"tgRoundActive"]=@(active);row[@"tgRoundExpanded"]=@(expanded);self.message=row;
    [self tgSyncRound];
    if(changed){self.roundGeometryDuration=duration;[self setNeedsLayout];[self layoutIfNeeded];self.roundGeometryDuration=0;}
    else [self tgRoundUpdateProgress];
}
+ (void)tgStopActiveRound {
    if(!TGRoundPlayer)return;
    [TGRoundPlayer pause];if(TGRoundTimeObserver)[TGRoundPlayer removeTimeObserver:TGRoundTimeObserver];TGRoundTimeObserver=nil;
    if(TGRoundEndObserver)[[NSNotificationCenter defaultCenter] removeObserver:TGRoundEndObserver];TGRoundEndObserver=nil;
    if(TGRoundFailureObserver)[[NSNotificationCenter defaultCenter] removeObserver:TGRoundFailureObserver];TGRoundFailureObserver=nil;
    if(TGRoundInterruptionObserver)[[NSNotificationCenter defaultCenter] removeObserver:TGRoundInterruptionObserver];TGRoundInterruptionObserver=nil;
    TGMessageCell *cell=TGActiveRoundCell;[cell tgDetachRound];[TGRoundLayer removeFromSuperlayer];TGRoundLayer.player=nil;TGRoundLayer=nil;TGRoundPlayer=nil;TGRoundDocument=nil;
    TGRoundPaused=NO;TGRoundCompleted=NO;TGRoundSeeking=NO;TGRoundReceiptSent=NO;
    [cell tgUpdateDocument];TGRoundNotify();
}
+ (void)tgToggleActiveRound {
    AVPlayer *player=TGRoundPlayer;if(!player)return;
    if(TGRoundCompleted){
        if(TGRoundSeeking)return;[[AVAudioSession sharedInstance] setActive:YES error:NULL];TGRoundPaused=NO;TGRoundSeeking=YES;TGRoundCompleted=NO;TGRoundReceiptSent=NO;
        __weak AVPlayer *weakPlayer=player;
        [player seekToTime:kCMTimeZero toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL finished){dispatch_async(dispatch_get_main_queue(),^{AVPlayer *p=weakPlayer;if(!p||TGRoundPlayer!=p)return;TGRoundSeeking=NO;if(finished){if(!TGRoundPaused)[p play];}else{TGRoundCompleted=YES;TGRoundPaused=YES;}[TGActiveRoundCell tgRoundUpdateProgress];TGRoundNotify();});}];
    }else if(TGRoundPaused){TGRoundPaused=NO;[[AVAudioSession sharedInstance] setActive:YES error:NULL];if(!TGRoundSeeking)[player play];}
    else{TGRoundPaused=YES;[player pause];}
    [TGActiveRoundCell tgRoundUpdateProgress];TGRoundNotify();
}
- (void)tgPlayRoundPath:(NSString *)path document:(NSDictionary *)doc {[self tgPlayRoundPath:path document:doc automatic:NO];}
- (void)tgPlayRoundPath:(NSString *)path document:(NSDictionary *)doc automatic:(BOOL)automatic {
    // No view lifecycle, history load or scroll callback may start a video.
    if(automatic||!path.length||!self.window||![doc[@"tgRoundVideo"] boolValue]||![self.message[@"id"] isEqual:doc[@"tgOriginMessage"]])return;
    if(TGRoundSameDocument(doc)){[TGMessageCell tgToggleActiveRound];return;}
    TGRoundStarting=YES;[TGMessageCell tgStopActiveRound];TGAudioStop();
    AVAudioSession *session=[AVAudioSession sharedInstance];[session setCategory:AVAudioSessionCategoryPlayback error:NULL];[session setActive:YES error:NULL];
    TGRoundDocument=[doc copy];TGRoundPlayer=[AVPlayer playerWithURL:[NSURL fileURLWithPath:path]];TGRoundPlayer.muted=NO;TGRoundPaused=NO;TGRoundCompleted=NO;TGRoundSeeking=NO;TGRoundReceiptSent=NO;
    TGRoundLayer=[AVPlayerLayer playerLayerWithPlayer:TGRoundPlayer];TGRoundLayer.videoGravity=AVLayerVideoGravityResizeAspectFill;TGRoundLayer.opacity=0;
    __weak AVPlayer *weakPlayer=TGRoundPlayer;
    TGRoundTimeObserver=[TGRoundPlayer addPeriodicTimeObserverForInterval:CMTimeMake(1,10) queue:dispatch_get_main_queue() usingBlock:^(CMTime time){AVPlayer *p=weakPlayer;if(!p||TGRoundPlayer!=p)return;if(p.currentItem.status==AVPlayerItemStatusFailed){[TGMessageCell tgStopActiveRound];return;}if(!TGRoundReceiptSent&&p.rate>0&&TGRoundSeconds(time)>.05){TGRoundReceiptSent=YES;TGVoicePlaybackStarted(TGRoundDocument);}[TGActiveRoundCell tgRoundUpdateProgress];TGRoundNotify();}];
    TGRoundEndObserver=[[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:TGRoundPlayer.currentItem queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n){(void)n;AVPlayer *p=weakPlayer;if(!p||TGRoundPlayer!=p||TGRoundSeeking)return;if(!TGRoundReceiptSent&&TGRoundSeconds(p.currentTime)>.05){TGRoundReceiptSent=YES;TGVoicePlaybackStarted(TGRoundDocument);}[p pause];TGRoundCompleted=YES;TGRoundPaused=YES;[TGActiveRoundCell tgRoundUpdateProgress];TGRoundNotify();}];
    TGRoundFailureObserver=[[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemFailedToPlayToEndTimeNotification object:TGRoundPlayer.currentItem queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n){(void)n;AVPlayer *p=weakPlayer;if(p&&TGRoundPlayer==p)[TGMessageCell tgStopActiveRound];}];
    TGRoundInterruptionObserver=[[NSNotificationCenter defaultCenter] addObserverForName:AVAudioSessionInterruptionNotification object:session queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n){AVPlayer *p=weakPlayer;if(!p||TGRoundPlayer!=p||[n.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue]!=AVAudioSessionInterruptionTypeBegan)return;TGRoundPaused=YES;[p pause];[TGActiveRoundCell tgRoundUpdateProgress];TGRoundNotify();}];
    NSMutableDictionary *row=[self.message mutableCopy];row[@"tgRoundActive"]=@YES;self.message=row;[self tgSyncRound];[TGRoundPlayer play];TGRoundStarting=NO;TGRoundNotify();
}
static NSHashTable *TG43GIFCells;
static NSTimer *TG43GIFTimer;
static BOOL TG55TickQueued;
+ (void)tg55ScheduleGIFTick{
    if(TG55TickQueued)return;TG55TickQueued=YES;
    dispatch_async(dispatch_get_main_queue(),^{TG55TickQueued=NO;if(TG43GIFCells.count)[TGMessageCell tg43GIFTick:nil];});
}
- (void)dealloc{if(self.tg43EndObserver)[[NSNotificationCenter defaultCenter] removeObserver:self.tg43EndObserver];[self.tg43Player pause];}
- (void)tg46PrepareEmoji{
    if(!self.window||!TG46EmojiCandidate(self.message)||CACurrentMediaTime()<self.tg52EmojiRetry)return;
    const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;if(!slot.length||tg_auth_store_disabled())return;
    NSString *identity=[NSString stringWithFormat:@"%@:%@:%@:%@:%@",slot,self.message[@"peerKey"]?:@"",self.message[@"id"]?:@0,self.message[@"text"]?:@"",self.message[@"tg97Entities"]?:@[]];if([self.tg46EmojiIdentity isEqual:identity])return;
    self.tg46EmojiIdentity=identity;[self tg43RegisterGIF];__weak TGMessageCell *weak=self;
    TG46ResolveTextEmoji(self.message,slot,^(NSDictionary *doc){TGMessageCell *c=weak;if(!c||![c.tg46EmojiIdentity isEqual:identity]||!tg_auth_store_matches(slot.UTF8String))return;
        if(!c.window||(!TG45AnimatedSticker(doc)&&!TG51StaticSticker(doc))){c.tg46EmojiIdentity=nil;c.tg52EmojiRetry=CACurrentMediaTime()+5;return;}
        c.tg46EmojiDoc=doc;
        if(!c.tg46EmojiImage){c.tg46EmojiImage=[UIImageView new];c.tg46EmojiImage.contentMode=UIViewContentModeScaleAspectFit;c.tg46EmojiImage.hidden=YES;c.tg46EmojiImage.userInteractionEnabled=NO;[c.bubble addSubview:c.tg46EmojiImage];}
        [c setNeedsLayout];[c tg43RegisterGIF];[TGMessageCell tg55ScheduleGIFTick];
    });
}
- (NSUInteger)tg61ChatPixels{
    if(self.tg46EmojiDoc)return TG61Pixels(TG87_EMOJI_POINTS,[UIScreen mainScreen].scale);
    UIView *v=self.tgPhotoImage;
    CGFloat side=MAX(v.bounds.size.width,v.bounds.size.height);
    if(side<=0)side=128;
    return TG61Pixels(side,[UIScreen mainScreen].scale);
}
- (void)tg90ClearEmojiFrame{
    TG56StopPlayback(self.tg46EmojiImage);
    [self.tg46EmojiImage stopAnimating];
    self.tg46EmojiImage.animationImages=nil;
    self.tg46EmojiImage.image=nil;
    self.tg46EmojiImage.hidden=YES;
    self.messageLabel.hidden=TG25Text(self.message).length==0||[self.message[@"tgPoll"][@"answers"] count]>0;
}
- (void)tg43StopGIF{
    TG56StopPlayback(self.tgVideoImage);TG56StopPlayback(self.tgPhotoImage);TG56StopPlayback(self.tg46EmojiImage);
    [self.tg43Player pause];[self.tg43Layer removeFromSuperlayer];self.tg43Layer=nil;self.tg43Player=nil;
    if(self.tg43EndObserver)[[NSNotificationCenter defaultCenter] removeObserver:self.tg43EndObserver];self.tg43EndObserver=nil;
    [self.tgVideoImage stopAnimating];self.tgVideoImage.animationImages=nil;[self.tgPhotoImage stopAnimating];self.tgPhotoImage.animationImages=nil;if(self.tg46EmojiImage.image||(!self.tg46EmojiImage.hidden&&self.tg46EmojiImage)){
        [self.tg46EmojiImage stopAnimating];self.tg46EmojiImage.animationImages=nil;
        // Pausing/eviction/admission changes keep the last rendered frame.
        // Only an identity change or cell reuse clears the artwork.
        const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;
        if(!slot.length||tg_auth_store_disabled()||![self.tg46EmojiIdentity hasPrefix:[slot stringByAppendingString:@":"]]){
            [self tg90ClearEmojiFrame];
        }
    }self.tg43GIFKey=nil;self.tg55FrameStage=0;
}
- (void)tg43RegisterGIF{
    if(!TG43GIFCells){TG43GIFCells=[NSHashTable weakObjectsHashTable];
        [[NSNotificationCenter defaultCenter] addObserverForName:TG55AnimationReadyNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n){(void)n;[TGMessageCell tg55ScheduleGIFTick];}];}
    BOOL newCell=![TG43GIFCells containsObject:self];[TG43GIFCells addObject:self];if(newCell)[TGMessageCell tg55ScheduleGIFTick];
    if(!TG43GIFTimer){TG43GIFTimer=[NSTimer timerWithTimeInterval:.35 target:[TGMessageCell class] selector:@selector(tg43GIFTick:) userInfo:nil repeats:YES];[[NSRunLoop mainRunLoop] addTimer:TG43GIFTimer forMode:NSRunLoopCommonModes];}
}
- (BOOL)tg43GIFVisible{
    BOOL emoji=self.tg46EmojiDoc!=nil;BOOL sticker=TG45AnimatedSticker(self.message[@"document"]);UIView *image=emoji?self.tg46EmojiImage:(sticker?self.tgPhotoImage:self.tgVideoImage);if(!self.window||self.hidden||self.bubble.hidden||(!emoji&&(image.hidden||(!sticker&&!TGVideoIsGIF(self.message[@"document"])))))return NO;
    UIView *v=self;while(v&&![v isKindOfClass:[UITableView class]])v=v.superview;
    if(!v||v.hidden)return NO;CGRect rect=[image convertRect:image.bounds toView:v];CGRect intersection=CGRectIntersection(rect,v.bounds);
    return !CGRectIsNull(intersection)&&intersection.size.height>=MIN(30,rect.size.height*.4)&&intersection.size.width>0;
}
- (void)tg51ReactionTick:(NSString *)slot active:(BOOL)active wanted:(NSMutableSet *)keys jobs:(NSMutableArray *)jobs budget:(NSUInteger *)budget loops:(NSUInteger *)loops{
    NSArray *rows=self.message[@"tgReactions"];
    if(!active||!self.window||self.hidden||self.bubble.hidden||self.tgReactionStrip.hidden){for(UIButton *b in self.tgReactionCapsules){TG51ReactionIcon *iv=(TG51ReactionIcon *)[b viewWithTag:51];TG72RevealSelection(iv);TG56StopPlayback(iv);}return;}
    UIView *table=self;while(table&&![table isKindOfClass:[UITableView class]])table=table.superview;
    if(!table){for(UIButton *b in self.tgReactionCapsules)TG56StopPlayback((UIImageView *)[b viewWithTag:51]);return;}
    for(NSUInteger i=0;i<self.tgReactionCapsules.count&&i<rows.count;i++){
        NSDictionary *row=rows[i];if(!TG64GraphicReaction(row))continue;
        UIButton *b=self.tgReactionCapsules[i];TG51ReactionIcon *iv=(TG51ReactionIcon *)[b viewWithTag:51];
        if(![iv.slot isEqual:slot])continue;
        if(iv.tg72SelectionDeferred&&(TG69TapTable!=table||TG69PendingUntil<=CACurrentMediaTime()||TG69TapMessageID!=[self.message[@"id"] unsignedIntValue]))TG72RevealSelection(iv);
        if(iv.image&&iv.document&&!iv.tg68Replay&&!iv.tg71RestorePoster&&TG69TappedIcon!=iv&&TG69PendingUntil<=0&&TG70EffectOwner!=iv)continue;
        CGRect visible=CGRectIntersection([b convertRect:b.bounds toView:table],table.bounds);
        if(CGRectIsNull(visible)||CGRectIsEmpty(visible)){TG56StopPlayback(iv);TG70ClearEffectForIcon(iv);iv.tg68Replay=NO;continue;}
        if(TG70EffectOwner==iv){if(TG56PlaybackActive(TG70EffectView)){[keys addObject:TG70EffectKey];TG70PlaceEffect(iv);}else TG70ClearEffect();}
        CFTimeInterval now=CACurrentMediaTime();
        if(TG69PendingUntil>now&&TG69TapTable==table&&TG69TapMessageID==[self.message[@"id"] unsignedIntValue]&&[TG69TapSlot isEqual:slot]&&[((id)iv.documentID?:iv.standardEmoji) isEqual:TG69TapEmoji]&&(TG69TappedIcon!=iv||(!iv.tg68Replay&&!TG56PlaybackActive(iv)))){TG69TapIcon(iv);iv.tg69TapDeadline=TG69PendingUntil;}
        if(iv.tg68Replay&&now>=iv.tg69TapDeadline){if(TG69TappedIcon==iv)TG69ConsumeTap(iv);else iv.tg68Replay=NO;}
        if(iv.loading)continue;
        if(iv.image&&iv.document&&!iv.tg68Replay&&!iv.tg71RestorePoster&&!TG56PlaybackActive(iv)&&TG70EffectOwner!=iv)continue;
        if(!iv.tg68Replay&&!TG56PlaybackActive(iv)&&!iv.tg71RestorePoster&&(TG69PreviewViews.count||TG69TappedIcon.tg68Replay||TG56PlaybackActive(TG69TappedIcon)||TG70EffectView))continue;
        if(!iv.document&&iv.standardEmoji)iv.document=TG71CachedStandardReaction(iv.standardEmoji,slot);
        if(!iv.document){
            if(!*budget||CACurrentMediaTime()<iv.retryAt)continue;
            --*budget;iv.loading=YES;NSUInteger generation=iv.generation;__weak TG51ReactionIcon *weak=iv;
            void (^ready)(NSDictionary *)=^(NSDictionary *doc){TG51ReactionIcon *v=weak;if(!v||v.generation!=generation||![v.slot isEqual:slot]||!tg_auth_store_matches(slot.UTF8String))return;v.loading=NO;v.document=doc;v.retryAt=doc?0:CACurrentMediaTime()+3;if(doc)[TGMessageCell tg55ScheduleGIFTick];};
            if(iv.documentID)TG51ResolveCustomEmoji(iv.documentID,slot,ready);else TG64ResolveStandardReaction(iv.standardEmoji,slot,ready);
            continue;
        }
        NSDictionary *doc=iv.document;
        if(TG45AnimatedSticker(doc)){
            NSString *fullKey=TG68ReactionAnimationKey(doc,slot),*key=TG64ReactionPosterKey(doc,slot);if(!key||!fullKey)continue;
            NSDictionary *full=TG41GIFCached(fullKey),*a=TG41GIFCached(key);
            UIImage *poster=full[@"poster"]?:[full[@"frames"] firstObject]?:a[@"poster"]?:[a[@"frames"] firstObject];
            if(poster&&!iv.image){iv.image=poster;TGPerfMetric(@"reaction66_poster_displayed",1);}
            BOOL motion=TGThemeMotion()&&!UIAccessibilityIsReduceMotionEnabled();
            BOOL playing=TG56PlaybackActive(iv);
            BOOL terminalStill=full&&[full[@"frames"] count]<2&&(![fullKey hasSuffix:@".tgs"]||[full[@"tg55Stage"] intValue]>=3);
            if(terminalStill&&motion&&iv.tg68Replay&&TG69TappedIcon==iv){TG70SelectionPulse(iv,CACurrentMediaTime());TG69ConsumeTap(iv);}
            BOOL wants=TG69ReactionMayPlay(motion,!terminalStill,TG69TappedIcon==iv,iv.tg68Replay,playing);
            BOOL blocked=TG42GIFFailure(fullKey)!=nil&&!TG64ReactionPosterCanRequest(fullKey);
            BOOL admitted=wants&&!blocked&&*loops<1;
            if(admitted){
                ++*loops;[keys addObject:fullKey];
                BOOL ready=TG70FramesReady(full);
                if(playing){if(ready)TG68PresentReactionPlayback(iv,fullKey,full,YES);}
                else if(iv.tg68Replay){
                    // Request the center and optional Telegram around asset in parallel.
                    NSDictionary *effectDoc=iv.documentID?nil:TG70ReactionAround(iv.standardEmoji?:doc[@"tg63Alt"],slot);
                    NSString *effectKey=effectDoc?TG71EffectKey(effectDoc,slot):nil;
                    if([effectKey isEqual:fullKey])effectKey=nil;
                    NSDictionary *effect=effectKey?TG41GIFCached(effectKey):nil;
                    BOOL effectReady=TG70FramesReady(effect);
                    BOOL effectFailed=effectKey&&TG42GIFFailure(effectKey)!=nil&&!TG64ReactionPosterCanRequest(effectKey);
                    if(effectFailed&&[TG42GIFFailure(effectKey) isEqual:@"reference"]){TG64InvalidateStandardReaction(slot);TG42GIFRetryReference(effectKey);TG66WarmReactionCatalog();}
                    if(ready&&!iv.tg70CenterReadyAt)iv.tg70CenterReadyAt=now;
                    BOOL start=TG70ReactionCanStart(ready,effectKey!=nil,effectReady,effectFailed,iv.tg70CenterReadyAt?now-iv.tg70CenterReadyAt:0,iv.tg69TapDeadline-now);
                    if(start){
                        if(effectReady)[keys addObject:effectKey];
                        TG70StartSynchronized(iv,fullKey,full,effectReady?effectKey:nil,effectReady?effect:nil);TG69ConsumeTap(iv);
                    }else if(effectKey&&!effectReady&&!effectFailed){
                        [keys addObject:effectKey];if(*budget&&TG64ReactionPosterCanRequest(effectKey)&&![[jobs valueForKey:@"key"] containsObject:effectKey]){--*budget;[jobs addObject:@{@"doc":effectDoc,@"key":effectKey,@"full":@YES,@"effect":@YES}];}
                    }
                }
                if(!ready||[full[@"tg61Incomplete"] boolValue]){
                    if(*budget&&TG64ReactionPosterCanRequest(fullKey)&&![[jobs valueForKey:@"key"] containsObject:fullKey]){--*budget;[jobs addObject:@{@"doc":doc,@"key":fullKey,@"full":@YES}];}
                }
            }else if(playing){TG56StopPlayback(iv);}
            if(!TG56PlaybackActive(iv)&&poster&&(!wants||!admitted)){iv.image=TG101VisibleReactionImage(poster,iv.image);iv.tg71RestorePoster=NO;iv.alpha=1;}
            if(!poster&&!admitted){
                [keys addObject:key];if(*budget&&TG64ReactionPosterCanRequest(key)&&![[jobs valueForKey:@"key"] containsObject:key]){--*budget;[jobs addObject:@{@"doc":doc,@"key":key,@"full":@NO}];}
            }
            if(([TG42GIFFailure(fullKey) isEqual:@"reference"]||[TG42GIFFailure(key) isEqual:@"reference"])&&CACurrentMediaTime()>=iv.retryAt){
                if(iv.documentID)TG51InvalidateCustomEmoji(iv.documentID,slot);else TG64InvalidateStandardReaction(slot);
                iv.document=nil;iv.retryAt=CACurrentMediaTime()+3;TG42GIFRetryReference(key);TG42GIFRetryReference(fullKey);
            }
        }else if(TG51StaticSticker(doc)){
            if(iv.image){iv.tg71RestorePoster=NO;if(iv.tg68Replay&&TG69TappedIcon==iv&&TGThemeMotion()&&!UIAccessibilityIsReduceMotionEnabled()){TG70SelectionPulse(iv,CACurrentMediaTime());TG69ConsumeTap(iv);}continue;}
            NSMutableDictionary *photo=[TGStickerPhoto(doc) mutableCopy];if(!photo)continue;photo[@"tgPickerPreview"]=@YES;photo[@"tg64Reaction"]=@YES;UIImage *cached=TGPhotoCached(photo,NO);
            if(cached){iv.image=cached;TGPerfMetric(@"reaction66_static_displayed",1);continue;}
            if(!*budget||!photo||CACurrentMediaTime()<iv.retryAt)continue;
            --*budget;iv.loading=YES;NSUInteger generation=iv.generation;__weak TG51ReactionIcon *weak=iv;
            BOOL accepted=TGPhotoFetch(photo,NO,^(UIImage *im,NSString *error){
                TG51ReactionIcon *v=weak;if(!v||v.generation!=generation||![v.slot isEqual:slot]||!tg_auth_store_matches(slot.UTF8String))return;
                v.loading=NO;v.image=im;if(im)[TGMessageCell tg55ScheduleGIFTick];v.retryAt=CACurrentMediaTime()+3;TGPerfMetric(im?@"reaction66_static_displayed":@"reaction66_static_failed",1);
                if(error.length&&[error rangeOfString:@"FILE_REFERENCE_"].location!=NSNotFound){if(v.documentID)TG51InvalidateCustomEmoji(v.documentID,slot);else TG64InvalidateStandardReaction(slot);v.document=nil;}
            });
            if(!accepted){iv.loading=NO;iv.retryAt=CACurrentMediaTime()+.5;}
        }
    }
}
+ (void)tg43GIFTick:(NSTimer *)timer{
    (void)timer;NSMutableSet *keys=[NSMutableSet new];NSMutableArray *cells=[NSMutableArray new];const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;
    BOOL active=[[UIApplication sharedApplication] applicationState]==UIApplicationStateActive&&!tg_auth_store_disabled();
    if(!active||!TGThemeMotion()||UIAccessibilityIsReduceMotionEnabled()||(TG69TapSlot&&![TG69TapSlot isEqual:slot]))TG69CancelTap();
    if(TG70EffectView&&(!TG70EffectOwner.window||!TG56PlaybackActive(TG70EffectView)))TG70ClearEffect();
    if(TG69PendingUntil>0&&CACurrentMediaTime()>=TG69PendingUntil&&!TG56PlaybackActive(TG69TappedIcon)){
        UITableView *expiredTable=TG69TapTable;id expiredEmoji=TG69TapEmoji;TG69CancelTap();
        if(expiredTable.window&&[expiredEmoji isKindOfClass:[NSString class]]&&[expiredEmoji length])TG71WarmReactionMenu(expiredTable,@[expiredEmoji]);
    }
    NSMutableSet *reactionKeys=[NSMutableSet new];NSMutableArray *reactionJobs=[NSMutableArray new];NSUInteger reactionBudget=16,reactionLoops=0;
    for(TGMessageCell *c in TG43GIFCells.allObjects){
        [c tg51ReactionTick:slot active:active wanted:reactionKeys jobs:reactionJobs budget:&reactionBudget loops:&reactionLoops];
        BOOL candidate=TG46EmojiCandidate(c.message);
        if(c.tg46EmojiIdentity.length&&(!slot.length||![c.tg46EmojiIdentity hasPrefix:[slot stringByAppendingString:@":"]])){
            [c tg43StopGIF];[c tg90ClearEmojiFrame];c.tg46EmojiIdentity=nil;c.tg46EmojiDoc=nil;c.tg52EmojiRetry=0;c.tg52EmojiPhotoLoading=NO;
        }
        if(active&&c.window&&candidate&&!c.tg46EmojiDoc)[c tg46PrepareEmoji];
        BOOL emoji=c.tg46EmojiDoc!=nil;NSDictionary *doc=emoji?c.tg46EmojiDoc:c.message[@"document"];BOOL sticker=TG45AnimatedSticker(doc);BOOL gif=sticker||TGVideoIsGIF(doc);
        if(active&&emoji&&[c tg43GIFVisible]&&!c.tg43GIFKey&&c.tg46EmojiImage.hidden&&!c.tg52EmojiPhotoLoading&&CACurrentMediaTime()>=c.tg52EmojiRetry){
            BOOL colored=([doc[@"tg84Tone"] unsignedIntegerValue]>0||[doc[@"tg63TextColor"] boolValue])&&TG45AnimatedSticker(doc);
            NSDictionary *photo=colored?nil:TGStickerPhoto(doc);if(photo){
                c.tg52EmojiPhotoLoading=YES;NSString *identity=c.tg46EmojiIdentity;__weak TGMessageCell *weak=c;
                BOOL accepted=TGPhotoFetch(photo,NO,^(UIImage *im,NSString *error){(void)error;TGMessageCell *v=weak;if(!v||![v.tg46EmojiIdentity isEqual:identity]||!tg_auth_store_matches(slot.UTF8String))return;v.tg52EmojiPhotoLoading=NO;v.tg52EmojiRetry=CACurrentMediaTime()+5;if(im&&v.window&&!v.tg43GIFKey){v.tg46EmojiImage.image=im;v.tg46EmojiImage.hidden=NO;v.messageLabel.hidden=YES;[v setNeedsLayout];}});
                if(!accepted){c.tg52EmojiPhotoLoading=NO;c.tg52EmojiRetry=CACurrentMediaTime()+2;}
            }
        }
        if(!gif||!c.window){if(c.tg43GIFKey||c.tg43Player||!c.window)[c tg43StopGIF];if(!c.window||(!candidate&&!TG51HasCustomReactions(c.message)))[TG43GIFCells removeObject:c];continue;}
        BOOL play=active&&[c tg43GIFVisible]&&(c.tg43ManualGIF||((sticker?TG45StickerAutoplay():TG43GIFAutoplayEnabled())&&TGThemeMotion()&&!UIAccessibilityIsReduceMotionEnabled()));
        BOOL poster=sticker&&active&&[c tg43GIFVisible];if(poster&&!emoji&&!c.tgPhotoImage.image&&!c.tgPhotoLoading&&CACurrentMediaTime()>=c.tg52EmojiRetry){c.tg52EmojiRetry=CACurrentMediaTime()+5;[c tgLoadPhotoForced:NO];}NSString *key=(play||poster)?TG61GIFKey(doc,slot,[c tg61ChatPixels]):nil;
        if(!key||cells.count>=4){[c tg43StopGIF];if(!play)c.tg43ManualGIF=NO;c.tgStreamButton.hidden=sticker;continue;}
        if(c.tg43GIFKey&&![c.tg43GIFKey isEqual:key])[c tg43StopGIF];
        [keys addObject:key];[cells addObject:c];
    }
    TG43GIFSetChatWanted(keys);TG51GIFSetReactionWanted(reactionKeys);if(!TG74Preparing)TG73GIFSetTapWanted(nil);
    for(TGMessageCell *c in cells){
        BOOL emoji=c.tg46EmojiDoc!=nil;NSDictionary *doc=emoji?c.tg46EmojiDoc:c.message[@"document"];BOOL sticker=TG45AnimatedSticker(doc);UIImageView *image=emoji?c.tg46EmojiImage:(sticker?c.tgPhotoImage:c.tgVideoImage);NSUInteger pixels=[c tg61ChatPixels];NSString *key=TG61GIFKey(doc,slot,pixels);NSDictionary *a=TG41GIFCached(key);if([a[@"tg61Incomplete"] boolValue])TG61GIFRequest(doc,slot,pixels,nil);
        if(c.tg43Player&&c.tg43Player.currentItem.status==AVPlayerItemStatusFailed){[c.tg43Player pause];[c.tg43Layer removeFromSuperlayer];c.tg43Layer=nil;c.tg43Player=nil;if(c.tg43EndObserver)[[NSNotificationCenter defaultCenter] removeObserver:c.tg43EndObserver];c.tg43EndObserver=nil;if(c.tgVideoImage.animationImages.count)[c.tgVideoImage startAnimating];}
        if([a[@"tg56Total"] unsignedIntegerValue]){
            BOOL animate=(c.tg43ManualGIF||TG45StickerAutoplay())&&TGThemeMotion()&&!UIAccessibilityIsReduceMotionEnabled();
            if(![c.tg43GIFKey isEqual:key])[c tg43StopGIF];
            c.tg43GIFKey=key;c.tg55FrameStage=[a[@"tg55Stage"] unsignedIntegerValue];
            if(sticker)[c.tgPhotoButton setTitle:nil forState:UIControlStateNormal];
            TG56PresentPlayback(image,key,a,animate);
            if(emoji&&image.image&&image.hidden){image.hidden=NO;c.messageLabel.hidden=YES;[c setNeedsLayout];}
        }else if(a&&(![c.tg43GIFKey isEqual:key]||c.tg55FrameStage!=[a[@"tg55Stage"] unsignedIntegerValue])){
            [c tg43StopGIF];NSArray *frames=a[@"frames"];UIImage *posterFrame=a[@"poster"]?:frames.firstObject;if(posterFrame||!emoji)image.image=posterFrame;image.animationImages=frames;image.animationDuration=[a[@"duration"] doubleValue];image.animationRepeatCount=0;if(sticker)[c.tgPhotoButton setTitle:nil forState:UIControlStateNormal];c.tg43GIFKey=key;c.tg55FrameStage=[a[@"tg55Stage"] unsignedIntegerValue];
            // Use full-quality, full-duration native playback when the decoder works;
            // software decoded image loop remains the compatibility fallback.
            if(!sticker&&[a[@"native"] boolValue]&&[[NSFileManager defaultManager] fileExistsAtPath:a[@"path"]]){
                AVPlayer *p=[AVPlayer playerWithURL:[NSURL fileURLWithPath:a[@"path"]]];p.muted=YES;p.actionAtItemEnd=AVPlayerActionAtItemEndNone;c.tg43Player=p;
                AVPlayerLayer *layer=[AVPlayerLayer playerLayerWithPlayer:p];layer.videoGravity=AVLayerVideoGravityResizeAspect;layer.frame=c.tgVideoImage.bounds;[c.tgVideoImage.layer addSublayer:layer];c.tg43Layer=layer;
                __weak AVPlayer *wp=p;__weak TGMessageCell *wc=c;c.tg43EndObserver=[[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:p.currentItem queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n){(void)n;AVPlayer *player=wp;[player seekToTime:kCMTimeZero toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL done){if(done&&wp&&wc.tg43Player==wp)[wp play];}];}];[p play];
            }else {if(emoji&&image.image){image.hidden=NO;c.messageLabel.hidden=YES;[c setNeedsLayout];}if(!sticker||((c.tg43ManualGIF||TG45StickerAutoplay())&&TGThemeMotion()&&!UIAccessibilityIsReduceMotionEnabled())){if(frames.count>1)[image startAnimating];}}
        }else if(!a&&(!c.tg43GIFKey||(sticker&&[key hasSuffix:@".tgs"]&&!TG56PlaybackActive(image)))){if(sticker&&[TG42GIFFailure(key) isEqual:@"reference"]){if(emoji){TG53InvalidateTextEmoji(c.message,slot);TG42GIFRetryReference(key);[c tg90ClearEmojiFrame];c.tg46EmojiDoc=nil;c.tg46EmojiIdentity=nil;c.tg52EmojiRetry=CACurrentMediaTime()+5;}else [c tg52RefreshStickerReference];}else TG61GIFRequest(doc,slot,pixels,nil);}
        if(sticker&&c.tg43GIFKey&&![a[@"tg56Total"] unsignedIntegerValue]){BOOL animate=(c.tg43ManualGIF||TG45StickerAutoplay())&&TGThemeMotion()&&!UIAccessibilityIsReduceMotionEnabled();if(!animate)[image stopAnimating];else if(image.animationImages.count>1&&!image.isAnimating)[image startAnimating];}
        c.tgStreamButton.hidden=sticker||c.tg43GIFKey!=nil;
    }
    for(NSDictionary *job in reactionJobs)if([job[@"full"] boolValue]&&![job[@"effect"] boolValue])TG68ReactionAnimationRequest(job[@"doc"],slot);
    for(NSDictionary *job in reactionJobs)if([job[@"effect"] boolValue])TG71EffectRequest(job[@"doc"],slot);
    for(NSDictionary *job in reactionJobs)if(![job[@"full"] boolValue])TG64ReactionPosterRequest(job[@"doc"],slot);
    if(!TG43GIFCells.count){TG70ClearEffect();[TG43GIFTimer invalidate];TG43GIFTimer=nil;TG51GIFSetReactionWanted(nil);}
}
- (void)didMoveToWindow {[super didMoveToWindow];if(!self.window){for(UIButton *b in self.tgReactionCapsules){TG51ReactionIcon *iv=(TG51ReactionIcon *)[b viewWithTag:51];TG56StopPlayback(iv);[iv stopAnimating];iv.animationImages=nil;}if(!self.tg46EmojiDoc)self.tg46EmojiIdentity=nil;[self tgDetachRound];[self tg43StopGIF];[TG43GIFCells removeObject:self];}else{[self tgSyncRound];[self tg46PrepareEmoji];if(TG46EmojiCandidate(self.message)||self.tg46EmojiDoc||TGVideoIsGIF(self.message[@"document"])||TG45AnimatedSticker(self.message[@"document"])||TG51HasCustomReactions(self.message))[self tg43RegisterGIF];}}
- (void)prepareForReuse {
    [self tg43StopGIF];[self tg90ClearEmojiFrame];self.tg90EmojiHeaderBackground.hidden=YES;self.tg43ManualGIF=NO;self.tg46EmojiDoc=nil;self.tg46EmojiIdentity=nil;self.tg52EmojiRetry=0;self.tg52EmojiPhotoLoading=NO;self.tg52StickerRefreshAttempted=NO;[TG43GIFCells removeObject:self];
    self.tgRenderGeometryValid=NO;
    self.tgBotGrid.hidden=YES;self.tgBotAction=nil;self.tgBotGridBusy=NO;
    [self tgDetachRound];[self.tgVideoImage.layer removeAnimationForKey:@"tgRound.cornerRadius"];self.roundGeometryDuration=0;self.roundMetaCapsule.hidden=YES;[super prepareForReuse];TGMentionLabel *formatted=(TGMentionLabel *)self.messageLabel;formatted.tg99Identity=nil;[formatted.tg99Revealed removeAllObjects];self.tg93CommentsButton.hidden=YES;self.tg93OpenComments=nil;self.tg92PreviewView.hidden=YES;self.tg92Pending=nil;self.tg92Thumb.image=nil;self.tgDatePill.hidden=YES;self.tgEventPill.hidden=YES;self.tgSenderAvatar.hidden=YES;self.tgSenderAvatar.image=nil;self.tgForwardButton.hidden=YES;self.tgBubbleTail.hidden=YES;self.tgQuickForward=nil;self.tgOpenSender=nil;self.tgOpenForwardOrigin=nil;self.tgForwardOriginLink.hidden=YES;self.tgOpenMention=nil;self.tgVoiceDot.hidden=YES;[self tgSetReplyJumpHighlighted:NO];self.tgOpenReply=nil;self.tgReplyLink.hidden=YES;self.tgAlbumGeneration++;self.tgAlbumView.hidden=YES;[self.tgAlbumPending removeAllObjects];for(UIButton *tile in self.tgAlbumTiles){tile.hidden=YES;[(UIImageView *)[tile viewWithTag:1] setImage:nil];}self.bubble.hidden=NO;[self tgReplyReset:NO];self.tgUploadAction=nil;self.tgUploadButton.hidden=YES;self.tgPhotoIdentity=nil;self.tgPhotoLoading=NO;self.tgPhotoImage.image=nil;self.tgVideoIdentity=nil;self.tgVideoPending=nil;self.tgVideoImage.image=nil;self.tgDocIconState=nil;self.tgOpenPhoto=nil;self.tgOpenDocument=nil;self.tgPollAction=nil;self.tgPollVoters=nil;[self.tgPollView configure:nil];self.tgToggleReaction=nil;self.tgReactionStrip.hidden=YES;for(TG76ReactionButton *b in self.tgReactionCapsules){b.tg76Identity=nil;b.tg76MessageID=0;TG51ResetReactionIcon((TG51ReactionIcon *)[b viewWithTag:51],nil,nil);b.transform=CGAffineTransformIdentity;}
}

- (void)tgTapStream {if(TGVideoIsGIF(self.message[@"document"])){const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;if(!TG41GIFKey(self.message[@"document"],slot)){[self tgTapDocument];return;}self.tg43ManualGIF=YES;[self tg43RegisterGIF];[TGMessageCell tg43GIFTick:nil];return;}if(self.tgOpenDocument&&TGVideoIsVideo(self.message[@"document"])){NSMutableDictionary *doc=[self.message[@"document"] mutableCopy];doc[@"tgStreamRequested"]=@YES;if(self.message[@"id"])doc[@"tgOriginMessage"]=self.message[@"id"];if([self.message[@"tgNoForward"] boolValue])doc[@"tg106ExportBlocked"]=@YES;self.tgOpenDocument(doc);}}
- (void)tgAudioPlaybackChanged {if(TGAudioIsAudio(self.message[@"document"])){BOOL active=TGAudioMatches(self.message[@"document"]);BOOL wasPlaying=[self.tgDocIconState hasSuffix:@":playing"];BOOL playing=active&&[TGAudioState()[@"playing"] boolValue];if(wasPlaying!=playing||(!active&&!self.tgAudioRate.hidden))[self tgUpdateDocument];else if(active)[self tgRefreshAudio];}}
- (void)tgSeekAudio {if(TGAudioMatches(self.message[@"document"]))TGAudioSeek(self.tgAudioWave.progress);}
- (void)tgChangeAudioRate {if(TGAudioMatches(self.message[@"document"]))TGAudioRate();}
- (void)tgRefreshAudio {NSDictionary *doc=self.message[@"document"];if(!TGAudioIsAudio(doc))return;BOOL active=TGAudioMatches(doc);NSDictionary *a=active?TGAudioState():nil;BOOL voice=[doc[@"tgVoice"] boolValue];self.tgAudioWave.hidden=!voice;self.tgAudioWave.enabled=active;self.tgAudioWave.samples=doc[@"tgWaveform"];UIColor *accent=TGDisplayOutgoing(self.message)?[UIColor colorWithRed:.35 green:.63 blue:.28 alpha:1]:TGThemeColor(@"accent");self.tgAudioWave.accent=accent;self.tgAudioRate.tintColor=accent;self.tgAudioRate.hidden=!(voice&&active);int duration=[(a[@"duration"]?:doc[@"tgAudioDuration"]) intValue], elapsed=[a[@"time"] intValue];self.tgAudioWave.progress=active&&duration>0?[a[@"time"] doubleValue]/[a[@"duration"] doubleValue]:0;if(voice)self.tgDocName.hidden=YES;if(active){int shown=[a[@"playing"] boolValue]?elapsed:duration;self.tgDocDetail.text=[NSString stringWithFormat:@"%d:%02d",shown/60,shown%60];[self.tgAudioRate setTitle:[NSString stringWithFormat:@"%g×",[a[@"rate"] doubleValue]] forState:UIControlStateNormal];}}
- (void)tgTapDocument {if(self.tgOpenDocument&&[self.message[@"document"] count]){NSMutableDictionary *doc=[self.message[@"document"] mutableCopy];if(self.message[@"id"])doc[@"tgOriginMessage"]=self.message[@"id"];if([self.message[@"tgNoForward"] boolValue])doc[@"tg106ExportBlocked"]=@YES;self.tgOpenDocument(doc);}[self tgUpdateDocument];}
- (void)tgUpdateDocument {
    NSDictionary *doc=self.message[@"document"];BOOL exists=doc.count>0&&!TGCellSticker(self.message);
    self.tgDocButton.hidden=!exists||self.roundPlayer!=nil||[doc[@"tgRoundVideo"] boolValue];self.tgDocName.hidden=!exists;self.tgDocDetail.hidden=!exists;self.tgDocProgress.hidden=YES;
    self.tgAudioWave.hidden=YES;self.tgAudioRate.hidden=YES;BOOL gif=TGVideoIsGIF(doc);BOOL video=TGVideoIsVideo(doc);if(!gif&&!TG45AnimatedSticker(doc)&&!self.tg46EmojiDoc){[self tg43StopGIF];self.tg43ManualGIF=NO;if(!TG46EmojiCandidate(self.message)&&!TG51HasCustomReactions(self.message))[TG43GIFCells removeObject:self];}else{[self tg43RegisterGIF];self.tgDocButton.hidden=YES;}self.tgVideoImage.hidden=!video;self.tgVideoInfo.hidden=!video||self.roundTimeline!=nil;self.tgStreamButton.hidden=!video||(gif&&self.tg43GIFKey!=nil);if(!gif&&video)self.tgStreamButton.accessibilityLabel=@"Play video";
    if(!video){self.tgVideoImage.image=nil;self.tgVideoPending=nil;self.tgVideoIdentity=nil;}
    if(!exists)return;
    if(video){self.tgDocName.hidden=YES;self.tgDocDetail.hidden=YES;NSDictionary *thumb=TGVideoThumb(doc);NSString *key=TGPhotoKey(thumb,NO);UIImage *cached=TGPhotoCached(thumb,NO);NSString *identity=[NSString stringWithFormat:@"%@:%@",doc[@"id"]?:@0,key?:@""];BOOL same=[self.tgVideoIdentity isEqual:identity];if(!same){[self tg43StopGIF];self.tg43ManualGIF=NO;}self.tgVideoIdentity=identity;UIImage *shown=cached?:self.message[@"tgRoundLocalThumb"]?:((same&&([doc[@"tgRoundVideo"] boolValue]||gif))?self.tgVideoImage.image:nil);if(!self.tg43GIFKey&&shown!=self.tgVideoImage.image)self.tgVideoImage.image=shown;if(!cached&&key&&![key isEqualToString:self.tgVideoPending]&&self.window&&TGStorageAutoPreviewEnabled(YES)){__weak TGMessageCell *weakSelf=self;self.tgVideoPending=key;BOOL accepted=TGPhotoFetch(thumb,NO,^(UIImage *image,NSString *error){(void)error;TGMessageCell *cell=weakSelf;if(!cell||![cell.tgVideoPending isEqualToString:key])return;cell.tgVideoPending=nil;if(!cell.tg43GIFKey&&[TGPhotoKey(TGVideoThumb(cell.message[@"document"]),NO) isEqualToString:key])cell.tgVideoImage.image=image;});if(!accepted)self.tgVideoPending=nil;}}
    NSDictionary *status=TGDocumentStatus(doc);NSString *state=status[@"state"]?:@"idle";
    double progress=MAX(0,MIN(1,[status[@"progress"] doubleValue]));
    NSString *size=TGDocumentSize([doc[@"size"] unsignedLongLongValue]);
    NSString *action=size;
    if([state isEqual:@"loading"]){double speed=[status[@"speed"] doubleValue];double eta=[status[@"eta"] doubleValue];action=speed>0?[NSString stringWithFormat:@"%.0f%% · %.0f KiB/s · %.0fs",progress*100,speed/1024.0,eta]:[NSString stringWithFormat:@"%@ · %.0f%%",size,progress*100];}
    else if([state isEqual:@"paused"])action=[NSString stringWithFormat:@"%@ · Paused %.0f%%",size,progress*100];
    else if([state isEqual:@"failed"])action=status[@"error"]?:@"Download failed";
    if([status[@"refreshing"] boolValue])action=@"Refreshing file reference…";else if([status[@"queued"] boolValue])action=@"Queued";else if([status[@"wait"] doubleValue]>0)action=[NSString stringWithFormat:@"Server wait %.0fs",[status[@"wait"] doubleValue]];
    NSString *signature=[NSString stringWithFormat:@"%@:%d:%d",state,(int)(progress*100),TGDisplayOutgoing(self.message)];
    self.tgDocName.textColor=TGThemeColor(@"text");self.tgDocDetail.textColor=TGThemeColor(@"secondary");self.tgDocName.text=TGAudioIsAudio(doc)?([doc[@"tgVoice"] boolValue]?@"Voice message":doc[@"tgAudioTitle"]?:doc[@"name"]):doc[@"name"];self.tgDocDetail.text=action;if(video){BOOL round=[doc[@"tgRoundVideo"] boolValue];if(!round||!self.roundPlayer||TGRoundCompleted)self.tgVideoInfo.text=round?TGVideoDuration(doc):[NSString stringWithFormat:@"%@ · %@",TGVideoDuration(doc),action];self.tgVideoInfo.layer.cornerRadius=round?10:0;self.tgVideoInfo.clipsToBounds=round;if(round)self.tgStreamButton.accessibilityLabel=[NSString stringWithFormat:@"Video note, %@, %@",TGVideoDuration(doc),action];}
    if(gif){self.tgVideoInfo.text=@"GIF";self.tgVideoInfo.layer.cornerRadius=5;self.tgVideoInfo.clipsToBounds=YES;self.tgStreamButton.accessibilityLabel=@"Play GIF";self.tgDocButton.hidden=YES;return;}
    BOOL audio=TGAudioIsAudio(doc);BOOL playing=audio&&TGAudioMatches(doc)&&[TGAudioState()[@"playing"] boolValue];if(audio){if([state isEqual:@"ready"]||[state isEqual:@"idle"]){int d=[doc[@"tgAudioDuration"] intValue];self.tgDocDetail.text=[NSString stringWithFormat:@"%d:%02d",d/60,d%60];}[self tgRefreshAudio];}signature=[signature stringByAppendingString:playing?@":playing":[doc[@"tgRoundVideo"] boolValue]?@":round":video?@":video":@":file"];if([doc[@"tgVoice"] boolValue]&&!self.tgVoiceDot.hidden){CGRect f=self.tgVoiceDot.frame;f.origin.x=CGRectGetMinX(self.tgDocDetail.frame)+MIN(CGRectGetWidth(self.tgDocDetail.frame),[self.tgDocDetail.text sizeWithAttributes:@{NSFontAttributeName:self.tgDocDetail.font}].width)+5;self.tgVoiceDot.frame=f;}if([doc[@"tgVoice"] boolValue]&&!self.tgVoiceDot.hidden){CGRect f=self.tgVoiceDot.frame;f.origin.x=CGRectGetMinX(self.tgDocDetail.frame)+MIN(CGRectGetWidth(self.tgDocDetail.frame),[self.tgDocDetail.text sizeWithAttributes:@{NSFontAttributeName:self.tgDocDetail.font}].width)+5;self.tgVoiceDot.frame=f;}if([signature isEqualToString:self.tgDocIconState]){if([doc[@"tgRoundVideo"] boolValue]){[self tgRoundControls];if(self.roundPlayer)[self tgRoundUpdateProgress];}return;}
    self.tgDocIconState=signature;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(40,40),NO,2);
    CGContextRef ctx=UIGraphicsGetCurrentContext();
    if(ctx){
        UIColor *color=[doc[@"tgRoundVideo"] boolValue]?[UIColor colorWithWhite:0 alpha:.65]:(TGDisplayOutgoing(self.message)?[UIColor colorWithRed:.35 green:.63 blue:.28 alpha:1]:TGThemeColor(@"accent"));
        CGContextSetFillColorWithColor(ctx,color.CGColor);CGContextFillEllipseInRect(ctx,CGRectMake(0,0,40,40));
        CGContextSetStrokeColorWithColor(ctx,[UIColor whiteColor].CGColor);CGContextSetLineWidth(ctx,2);CGContextSetLineCap(ctx,kCGLineCapRound);CGContextSetLineJoin(ctx,kCGLineJoinRound);
        if(playing){CGContextMoveToPoint(ctx,16,13);CGContextAddLineToPoint(ctx,16,27);CGContextMoveToPoint(ctx,24,13);CGContextAddLineToPoint(ctx,24,27);}
        else if((video||TGAudioIsAudio(doc))&&[state isEqual:@"ready"]){CGContextMoveToPoint(ctx,16,12);CGContextAddLineToPoint(ctx,28,20);CGContextAddLineToPoint(ctx,16,28);CGContextClosePath(ctx);}
        else if([state isEqual:@"loading"]||[state isEqual:@"paused"]){
            CGContextSetAlpha(ctx,.3);CGContextStrokeEllipseInRect(ctx,CGRectMake(4,4,32,32));CGContextSetAlpha(ctx,1);
            CGContextAddArc(ctx,20,20,16,-1.5707963,-1.5707963+6.2831853*progress,0);CGContextStrokePath(ctx);
            if([state isEqual:@"loading"]){CGContextMoveToPoint(ctx,17,14);CGContextAddLineToPoint(ctx,17,26);CGContextMoveToPoint(ctx,23,14);CGContextAddLineToPoint(ctx,23,26);}else{CGContextMoveToPoint(ctx,17,14);CGContextAddLineToPoint(ctx,25,20);CGContextAddLineToPoint(ctx,17,26);CGContextClosePath(ctx);}
        }else if([state isEqual:@"ready"]){CGContextMoveToPoint(ctx,13,11);CGContextAddLineToPoint(ctx,22,11);CGContextAddLineToPoint(ctx,27,16);CGContextAddLineToPoint(ctx,27,29);CGContextAddLineToPoint(ctx,13,29);CGContextClosePath(ctx);CGContextMoveToPoint(ctx,22,11);CGContextAddLineToPoint(ctx,22,16);CGContextAddLineToPoint(ctx,27,16);}
        else{CGContextMoveToPoint(ctx,20,11);CGContextAddLineToPoint(ctx,20,27);CGContextMoveToPoint(ctx,13,20);CGContextAddLineToPoint(ctx,20,27);CGContextAddLineToPoint(ctx,27,20);}
        CGContextStrokePath(ctx);
    }
    UIImage *image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();
    [self.tgDocButton setTitle:nil forState:UIControlStateNormal];UIImage *glyph=[image imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];[self.tgDocButton setImage:glyph forState:UIControlStateNormal];if([doc[@"tgRoundVideo"] boolValue])[self.tgStreamButton setImage:[state isEqual:@"ready"]?[self tgRoundPlayIcon]:glyph forState:UIControlStateNormal];
    if([doc[@"tgRoundVideo"] boolValue])[self tgRoundControls];
    self.tgDocButton.accessibilityLabel=[state isEqual:@"loading"]?@"Pause download":[state isEqual:@"paused"]?@"Resume download":[state isEqual:@"ready"]?@"Open document":@"Download document";
}
@end
