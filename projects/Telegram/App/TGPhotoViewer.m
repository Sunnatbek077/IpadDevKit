#import <math.h>
#import "TGPhotoViewer.h"
#import "TGPhotoService.h"
#import "TGAppearance.h"
#import "TGDocument.h"
#import <QuartzCore/QuartzCore.h>
@interface TGPhotoViewer () <UIScrollViewDelegate,UIGestureRecognizerDelegate>
@property(nonatomic,strong) NSDictionary *photo;
@property(nonatomic,strong) UIPanGestureRecognizer *dismissPan;
@property(nonatomic) BOOL dismissDragging;
@property(nonatomic) BOOL dismissSettling;
@property(nonatomic) BOOL albumMode;
@property(nonatomic) NSUInteger albumLoadGeneration;
@property(nonatomic,strong) UIButton *albumPlay;
@property(nonatomic,weak) UIImageView *expansionSource;
@property(nonatomic,strong) NSDictionary *expansionPhoto;
@property(nonatomic) CGRect expansionRect;
@property(nonatomic,strong) UIImage *expansionImage;
@property(nonatomic) CGFloat expansionRadius;
@property(nonatomic) BOOL expanding;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UIImageView *imageView;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,strong) UIButton *done;
@property(nonatomic,strong) UIButton *retry;
@property(nonatomic,assign) BOOL loading;
@property(nonatomic,assign) CGSize lastSize;
@property(nonatomic,copy) void (^galleryNavigation)(NSInteger,TGGalleryReply);
@property(nonatomic,copy) NSString *galleryCaption;
@property(nonatomic,strong) UILabel *counter;
@property(nonatomic,assign) BOOL paging;
@property(nonatomic,assign) BOOL closed;
@property(nonatomic,assign) BOOL initialLoadStarted;
@property(nonatomic,copy) void (^galleryManagement)(NSInteger,NSDictionary *);
@property(nonatomic,strong) UIButton *menu;
@property(nonatomic,strong) UIView *profileCanvas;
@property(nonatomic,assign) CGFloat profileZoom;
@property(nonatomic,assign) BOOL profileLayoutReady;
@property(nonatomic,copy) NSDictionary *(^neighborProvider)(NSInteger);
@property(nonatomic,strong) UIImageView *neighborView;
@property(nonatomic,assign) NSInteger dragDirection;
@property(nonatomic,assign) BOOL draggingPage;
@property(nonatomic,assign) CGFloat dragOffset;
@property(nonatomic,assign) BOOL dragHasNeighbor;
@end
@implementation TGPhotoViewer
@synthesize galleryManagement = _galleryManagement;
@synthesize expansionSource = _expansionSource;
- (instancetype)initWithPhoto:(NSDictionary *)photo {
    self=[super init];if(self){self.photo=photo;self.modalPresentationStyle=UIModalPresentationOverFullScreen;}return self;
}
- (instancetype)initWithAlbum:(NSArray *)pages index:(NSUInteger)index {
    if(!pages.count||index>=pages.count)return nil;
    self=[self initWithPhoto:pages[index]];if(!self)return nil;
    self.albumMode=YES;NSArray *items=[pages copy];__block NSInteger position=(NSInteger)index;
    [self setGalleryNavigation:^(NSInteger direction,TGGalleryReply reply){
        NSInteger next=position+direction;
        if(next<0||next>=(NSInteger)items.count){reply(nil,nil,nil);return;}
        position=next;reply(items[(NSUInteger)position],[NSString stringWithFormat:@"%ld / %lu",(long)position+1,(unsigned long)items.count],nil);
    } caption:[NSString stringWithFormat:@"%lu / %lu",(unsigned long)index+1,(unsigned long)items.count]];
    [self configureGalleryNeighbors:^NSDictionary *(NSInteger direction){NSInteger next=position+direction;return next>=0&&next<(NSInteger)items.count?items[(NSUInteger)next]:nil;}];
    return self;
}
- (void)playAlbumVideo {
    if(self.closed||self.paging||self.draggingPage||self.dismissDragging||self.dismissSettling||self.presentedViewController)return;
    NSDictionary *doc=self.photo[@"tgViewerVideo"];if(doc)TGStreamDocument(doc,self);
}
- (void)setExpansionSource:(UIImageView *)source {
    // Assign the weak backing ivar directly; the property setter is this method.
    _expansionSource=source;self.expansionPhoto=self.photo;
    self.expansionImage=source.image;self.expansionRadius=source.layer.cornerRadius;
    self.expansionRect=source.window?[source convertRect:source.bounds toView:source.window]:CGRectZero;
    // Keep the actual presenting view visible behind the interactive backdrop.
    self.modalPresentationStyle=UIModalPresentationOverFullScreen;

}
static BOOL TGViewerRectValid(CGRect r){return !CGRectIsNull(r)&&!CGRectIsInfinite(r)&&isfinite(r.origin.x)&&isfinite(r.origin.y)&&isfinite(r.size.width)&&isfinite(r.size.height)&&r.size.width>0&&r.size.height>0;}
- (CGRect)expansionFit:(UIImage *)image {
    CGRect box=[self.imageView convertRect:self.imageView.bounds toView:self.view];
    if(!image||image.size.width<=0||image.size.height<=0||!TGViewerRectValid(box))return CGRectZero;
    CGFloat scale=MIN(box.size.width/image.size.width,box.size.height/image.size.height);
    CGSize size=CGSizeMake(image.size.width*scale,image.size.height*scale);
    return CGRectMake(CGRectGetMidX(box)-size.width/2,CGRectGetMidY(box)-size.height/2,size.width,size.height);
}
- (void)animateExpansion:(BOOL)opening completion:(void (^)(void))done {
    UIImageView *source=self.expansionSource;UIImage *image=opening?self.expansionImage:(self.imageView.image?:self.expansionImage);
    UIWindow *window=self.view.window;CGRect rect=self.expansionRect;
    if(!opening&&source.window==window&&window)rect=[source convertRect:source.bounds toView:window];
    [self.view layoutIfNeeded];CGRect fit=[self expansionFit:image];
    if(!window||!image||!TGViewerRectValid(rect)||!TGViewerRectValid(fit)||!TGThemeMotion()||(!opening&&(!source||source.window!=window||![self.photo[@"id"] isEqual:self.expansionPhoto[@"id"]]))){self.view.backgroundColor=[UIColor blackColor];self.imageView.hidden=NO;if(done)done();return;}
    rect=[self.view convertRect:rect fromView:window];if(!TGViewerRectValid(rect)){self.view.backgroundColor=[UIColor blackColor];if(done)done();return;}
    UIImageView *moving=[[UIImageView alloc]initWithImage:image];moving.contentMode=UIViewContentModeScaleAspectFill;moving.clipsToBounds=YES;moving.frame=opening?rect:fit;moving.layer.cornerRadius=opening?MIN(self.expansionRadius,MIN(rect.size.width,rect.size.height)/2):0;
    self.expanding=YES;self.imageView.hidden=YES;[self.view addSubview:moving];self.view.backgroundColor=[UIColor colorWithWhite:0 alpha:opening?0:1];
    [UIView animateWithDuration:opening?.30:.25 delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{moving.frame=opening?fit:rect;moving.layer.cornerRadius=opening?0:MIN(self.expansionRadius,MIN(rect.size.width,rect.size.height)/2);self.view.backgroundColor=[UIColor colorWithWhite:0 alpha:opening?1:0];} completion:^(BOOL finished){(void)finished;[moving removeFromSuperview];self.imageView.hidden=NO;self.expanding=NO;if(done)done();}];
}
- (void)setGalleryNavigation:(void (^)(NSInteger,TGGalleryReply))navigation caption:(NSString *)caption {
    self.galleryNavigation=navigation;self.galleryCaption=caption;
}
// setGalleryManagement: is synthesized from the nonatomic, copy property.
- (void)configureGalleryNeighbors:(NSDictionary *(^)(NSInteger))provider {
    self.neighborProvider=[provider copy];
}
- (void)didReceiveMemoryWarning {
    [super didReceiveMemoryWarning];
    self.neighborView.image=nil;
}
- (void)galleryAction:(NSInteger)action {
    if(self.closed||self.paging||self.draggingPage)return;
    NSDictionary *photo=self.photo;void (^callback)(NSInteger,NSDictionary *)=self.galleryManagement;
    self.closed=YES;[self dismissViewControllerAnimated:YES completion:^{if(callback)callback(action,photo);}];
}
- (void)saveFinished:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)context {
    if(self.closed)return;self.status.hidden=NO;self.status.text=error?error.localizedDescription:@"Saved to Camera Roll";
}
- (void)showMenu {
    if(self.closed||self.paging||self.draggingPage||self.dismissDragging||self.dismissSettling||self.presentedViewController)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Profile Photo" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *titles=@[@"Add New Photo",@"Take Photo",@"Set as Main Photo",@"Delete This Photo"];
    for(NSUInteger i=0;i<titles.count;i++){
        [a addAction:[UIAlertAction actionWithTitle:titles[i] style:i==3?UIAlertActionStyleDestructive:UIAlertActionStyleDefault handler:^(UIAlertAction *act){
            [self galleryAction:i];
        }]];
    }
    if(self.imageView.image&&!self.loading&&self.retry.hidden)[a addAction:[UIAlertAction actionWithTitle:@"Save to Camera Roll" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){UIImageWriteToSavedPhotosAlbum(self.imageView.image,self,@selector(saveFinished:didFinishSavingWithError:contextInfo:),NULL);}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView=self.menu;a.popoverPresentationController.sourceRect=self.menu.bounds;
    [self presentViewController:a animated:YES completion:nil];
}
- (BOOL)isProfileGallery {return self.galleryNavigation != nil;}
- (void)profilePinch:(UIPinchGestureRecognizer *)g {
    if(!self.imageView.image||self.paging||self.draggingPage||self.dismissDragging||self.dismissSettling)return;
    if(g.state==UIGestureRecognizerStateBegan||g.state==UIGestureRecognizerStateChanged){
        self.profileZoom=MAX(1,MIN(3,self.profileZoom*g.scale));g.scale=1;
        self.imageView.transform=CGAffineTransformMakeScale(self.profileZoom,self.profileZoom);
        if(self.profileZoom<=1.01)self.imageView.center=CGPointMake(CGRectGetMidX(self.profileCanvas.bounds),CGRectGetMidY(self.profileCanvas.bounds));
    }
}
- (void)profilePan:(UIPanGestureRecognizer *)g {
    if(self.draggingPage || self.profileZoom<=1.01){[self pagePan:g];return;}
    CGPoint d=[g translationInView:self.profileCanvas];[g setTranslation:CGPointZero inView:self.profileCanvas];
    CGSize b=self.profileCanvas.bounds.size;CGPoint c=self.imageView.center;
    CGFloat dx=b.width*(self.profileZoom-1)/2,dy=b.height*(self.profileZoom-1)/2;
    self.imageView.center=CGPointMake(MAX(b.width/2-dx,MIN(b.width/2+dx,c.x+d.x)),MAX(b.height/2-dy,MIN(b.height/2+dy,c.y+d.y)));
}
- (void)viewDidLoad {
    [super viewDidLoad];self.view.opaque=NO;self.view.backgroundColor=self.expansionImage&&TGThemeMotion()?[UIColor clearColor]:[UIColor blackColor];
    if([self isProfileGallery]){
        NSLog(@"[TGProfileViewer] viewDidLoad canvas");
        self.profileZoom=1;self.profileCanvas=[[UIView alloc] initWithFrame:CGRectZero];self.profileCanvas.clipsToBounds=YES;
        self.imageView=[[UIImageView alloc] initWithFrame:CGRectZero];self.imageView.contentMode=UIViewContentModeScaleAspectFit;
        self.neighborView=[[UIImageView alloc] initWithFrame:CGRectZero];self.neighborView.contentMode=UIViewContentModeScaleAspectFit;self.neighborView.hidden=YES;
        [self.profileCanvas addSubview:self.neighborView];
        [self.profileCanvas addSubview:self.imageView];[self.view addSubview:self.profileCanvas];
        UIPinchGestureRecognizer *pinch=[[UIPinchGestureRecognizer alloc] initWithTarget:self action:@selector(profilePinch:)];[self.profileCanvas addGestureRecognizer:pinch];
        UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(profilePan:)];pan.delegate=self;pan.maximumNumberOfTouches=1;[self.profileCanvas addGestureRecognizer:pan];
        // Downward dismissal is handled by the shared viewer pan below.
    }else{
    self.scroll=[[UIScrollView alloc] initWithFrame:CGRectZero];self.scroll.delegate=self;self.scroll.minimumZoomScale=1;self.scroll.maximumZoomScale=3;self.scroll.showsVerticalScrollIndicator=NO;self.scroll.showsHorizontalScrollIndicator=NO;
    self.imageView=[[UIImageView alloc] initWithFrame:CGRectZero];self.imageView.contentMode=UIViewContentModeScaleAspectFit;[self.scroll addSubview:self.imageView];[self.view addSubview:self.scroll];
    }
    self.dismissPan=[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(tgDismissPan:)];
    self.dismissPan.maximumNumberOfTouches=1;self.dismissPan.delegate=self;
    [self.view addGestureRecognizer:self.dismissPan];
    if(self.scroll)[self.scroll.panGestureRecognizer requireGestureRecognizerToFail:self.dismissPan];
    for(UIGestureRecognizer *g in self.profileCanvas.gestureRecognizers)if([g isKindOfClass:[UIPanGestureRecognizer class]])[g requireGestureRecognizerToFail:self.dismissPan];
    self.status=[[UILabel alloc] initWithFrame:CGRectZero];self.status.textColor=[UIColor whiteColor];self.status.font=[UIFont systemFontOfSize:14];self.status.textAlignment=NSTextAlignmentCenter;self.status.numberOfLines=2;self.status.backgroundColor=[UIColor colorWithWhite:0 alpha:.65];[self.view addSubview:self.status];
    self.done=[UIButton buttonWithType:UIButtonTypeSystem];[self.done setTitle:@"Done" forState:UIControlStateNormal];[self.done setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];[self.done addTarget:self action:@selector(closeViewer) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:self.done];
    self.retry=[UIButton buttonWithType:UIButtonTypeSystem];[self.retry setTitle:@"Retry" forState:UIControlStateNormal];[self.retry setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];[self.retry addTarget:self action:@selector(loadPhoto) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:self.retry];self.retry.hidden=YES;
    UITapGestureRecognizer *doubleTap=[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(doubleTap:)];doubleTap.numberOfTapsRequired=2;[(self.profileCanvas ?: self.scroll) addGestureRecognizer:doubleTap];
    if(self.galleryNavigation){
        self.counter=[UILabel new];self.counter.textColor=[UIColor whiteColor];self.counter.textAlignment=NSTextAlignmentCenter;self.counter.text=self.galleryCaption;[self.view addSubview:self.counter];
        if(!self.profileCanvas)for(NSNumber *direction in @[@(UISwipeGestureRecognizerDirectionLeft),@(UISwipeGestureRecognizerDirectionRight)]){
            UISwipeGestureRecognizer *swipe=[[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(gallerySwipe:)];swipe.direction=[direction unsignedIntegerValue];swipe.delegate=self;[(self.profileCanvas ?: self.scroll) addGestureRecognizer:swipe];
        }

    }
    if(self.albumMode){self.albumPlay=[UIButton buttonWithType:UIButtonTypeSystem];[self.albumPlay setTitle:@"Play" forState:UIControlStateNormal];[self.albumPlay setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];[self.albumPlay addTarget:self action:@selector(playAlbumVideo) forControlEvents:UIControlEventTouchUpInside];self.albumPlay.hidden=!self.photo[@"tgViewerVideo"];[self.view addSubview:self.albumPlay];}
    if(self.galleryManagement){self.menu=[UIButton buttonWithType:UIButtonTypeSystem];[self.menu setTitle:@"•••" forState:UIControlStateNormal];[self.menu setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];[self.menu addTarget:self action:@selector(showMenu) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:self.menu];}
    if(![self isProfileGallery])self.imageView.image=TGPhotoCached(self.photo,YES)?:TGPhotoCached(self.photo,NO);
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if(self.initialLoadStarted||self.closed)return;self.initialLoadStarted=YES;
    if(self.expansionImage){self.imageView.image=self.expansionImage;[self animateExpansion:YES completion:nil];}else self.view.backgroundColor=[UIColor blackColor];
    dispatch_async(dispatch_get_main_queue(), ^{if(!self.closed){
        if([self isProfileGallery]){NSLog(@"[TGProfileViewer] appeared");self.imageView.image=TGPhotoCached(self.photo,YES)?:TGPhotoCached(self.photo,NO)?:self.expansionImage;}
        [self loadPhoto];
    }});
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];if(self.dismissDragging||self.dismissSettling)return;CGRect b=self.view.bounds;CGFloat top=MAX(20,self.topLayoutGuide.length);CGFloat w=CGRectGetWidth(b),h=CGRectGetHeight(b);
    self.counter.frame=CGRectMake(84,top,MAX(0,w-168),44);self.done.frame=CGRectMake(8,top,68,44);self.menu.frame=CGRectMake(w-64,top,56,44);self.retry.frame=CGRectMake(w-(self.menu?136:80),top,72,44);self.albumPlay.frame=CGRectMake(w-76,top,68,44);
    if(self.profileCanvas){
        CGRect frame=CGRectMake(0,top+44,w,MAX(0,h-top-44));
        if(!self.profileLayoutReady||!CGRectEqualToRect(self.profileCanvas.frame,frame)){
            self.profileLayoutReady=YES;self.profileCanvas.frame=frame;[self resetPageVisuals];[self fitImage];
            NSLog(@"[TGProfileViewer] canvas layout complete");
        }
    }else self.scroll.frame=CGRectMake(0,top+44,w,MAX(0,h-top-44));self.status.frame=CGRectMake(12,MAX(top+44,h-62),MAX(0,w-24),50);
    if(self.profileCanvas)return;
    CGSize size=self.scroll.bounds.size;if(!CGSizeEqualToSize(size,self.lastSize)){self.lastSize=size;[self fitImage];}
}
- (void)fitImage {
    if(self.profileCanvas){self.profileZoom=1;self.imageView.transform=CGAffineTransformIdentity;self.imageView.frame=self.profileCanvas.bounds;return;}
    [self.scroll setZoomScale:1 animated:NO];self.imageView.frame=(CGRect){CGPointZero,self.scroll.bounds.size};self.scroll.contentSize=self.scroll.bounds.size;
}
- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {(void)scrollView;return self.imageView;}
- (void)scrollViewDidZoom:(UIScrollView *)scrollView {
    (void)scrollView;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {
    if(self.profileCanvas)return NO;
    return self.scroll.zoomScale<=1.01 && (([a isKindOfClass:[UISwipeGestureRecognizer class]]&&b==self.scroll.panGestureRecognizer)||([b isKindOfClass:[UISwipeGestureRecognizer class]]&&a==self.scroll.panGestureRecognizer));
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    if(g!=self.dismissPan)return YES;
    for(UIView *v=touch.view;v&&v!=self.view;v=v.superview)if([v isKindOfClass:[UIControl class]])return NO;
    return YES;
}
- (void)tgApplyDismissOffset:(CGFloat)y progress:(CGFloat)p {
    UIView *media=self.profileCanvas ?: self.scroll;
    CGFloat scale=1-.30*p;
    media.transform=CGAffineTransformMake(scale,0,0,scale,0,y);
    self.view.backgroundColor=[UIColor colorWithWhite:0 alpha:1-p];
    self.done.alpha=self.retry.alpha=self.counter.alpha=self.menu.alpha=self.status.alpha=self.albumPlay.alpha=1-p;
}
- (void)tgDismissPan:(UIPanGestureRecognizer *)g {
    UIWindow *window=self.view.window;if(!window)return;
    if(g.state==UIGestureRecognizerStateBegan){self.dismissDragging=YES;return;}
    if(!self.dismissDragging)return;
    CGFloat y=MAX(0,[g translationInView:window].y),h=MAX(1,self.view.bounds.size.height);
    CGFloat p=MIN(1,y/(h*.32));
    if(g.state==UIGestureRecognizerStateChanged){[self tgApplyDismissOffset:y progress:p];return;}
    if(g.state!=UIGestureRecognizerStateEnded&&g.state!=UIGestureRecognizerStateCancelled&&g.state!=UIGestureRecognizerStateFailed)return;
    BOOL commit=g.state==UIGestureRecognizerStateEnded&&(y>h*.20||(y>35&&[g velocityInView:window].y>650));
    self.dismissDragging=NO;self.dismissSettling=YES;
    if(commit)self.closed=YES;
    [UIView animateWithDuration:.24 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionCurveEaseOut animations:^{
        [self tgApplyDismissOffset:commit?MAX(y,h):0 progress:commit?1:0];
    } completion:^(BOOL finished){(void)finished;self.dismissSettling=NO;if(commit)[self dismissViewControllerAnimated:NO completion:nil];else [self.view setNeedsLayout];}];
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    if(self.dismissDragging||self.dismissSettling)return NO;
    if(gesture==self.dismissPan){
        if(self.closed||self.paging||self.expanding||self.draggingPage||self.presentedViewController)return NO;
        if((self.profileCanvas?self.profileZoom:self.scroll.zoomScale)>1.01)return NO;
        CGPoint v=[self.dismissPan velocityInView:self.view];return v.y>0&&v.y>fabs(v.x)*1.25;
    }
    if(self.profileCanvas&&[gesture isKindOfClass:[UIPanGestureRecognizer class]]){
        if(self.closed||self.paging||self.expanding)return NO;
        if(self.profileZoom>1.01)return YES;
        CGPoint v=[(UIPanGestureRecognizer *)gesture velocityInView:self.profileCanvas];
        return (!self.loading||self.albumMode)&&self.galleryNavigation&&fabs(v.x)>fabs(v.y);
    }
    if(self.profileCanvas&&(self.paging||self.draggingPage))return NO;
    if([gesture isKindOfClass:[UISwipeGestureRecognizer class]])return !self.closed&&!self.loading&&!self.paging&&(self.profileCanvas?self.profileZoom:self.scroll.zoomScale)<=1.01;
    return YES;
}
// Only one adjacent preview is retained, and only already-decoded thumbnails
// are used. Never submit network work from a gesture callback.
- (void)resetPageVisuals {
    self.draggingPage=NO;self.dragOffset=0;self.dragDirection=0;self.dragHasNeighbor=NO;
    self.imageView.transform=CGAffineTransformIdentity;
    self.neighborView.transform=CGAffineTransformIdentity;
    self.neighborView.hidden=YES;self.neighborView.image=nil;
}
- (void)movePage:(CGFloat)x {
    CGFloat w=self.profileCanvas.bounds.size.width;
    self.imageView.transform=CGAffineTransformMakeTranslation(x,0);
    self.neighborView.transform=CGAffineTransformMakeTranslation(x+self.dragDirection*w,0);
}
- (void)snapPageBack {
    self.draggingPage=NO;self.paging=YES;
    [UIView animateWithDuration:.20 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionCurveEaseOut animations:^{[self movePage:0];} completion:^(BOOL finished){
        (void)finished;[self resetPageVisuals];self.paging=NO;
    }];
}
- (void)pagePan:(UIPanGestureRecognizer *)g {
    if(self.closed||self.paging||self.expanding)return;
    CGFloat w=self.profileCanvas.bounds.size.width;if(w<1)return;
    if(g.state==UIGestureRecognizerStateBegan){self.draggingPage=YES;return;}
    if(!self.draggingPage)return;
    CGFloat x=[g translationInView:self.profileCanvas].x;
    if(g.state==UIGestureRecognizerStateChanged){
        NSInteger direction=x<0?1:-1;
        if(direction!=self.dragDirection){
            self.dragDirection=direction;
            NSDictionary *neighbor=self.neighborProvider?self.neighborProvider(direction):nil;
            self.dragHasNeighbor=neighbor!=nil;
            self.neighborView.image=neighbor?TGPhotoCached(neighbor,NO):nil;
            self.neighborView.transform=CGAffineTransformIdentity;
            self.neighborView.frame=self.profileCanvas.bounds;self.neighborView.hidden=NO;
        }
        self.dragOffset=MAX(-w,MIN(w,self.dragHasNeighbor?x:x*.35));[self movePage:self.dragOffset];return;
    }
    if(g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed){[self snapPageBack];return;}
    if(g.state!=UIGestureRecognizerStateEnded)return;
    CGFloat v=[g velocityInView:self.profileCanvas].x;
    NSInteger direction=x<0?1:-1;
    if(fabs(x)<w*.25 && !(fabs(x)>20&&fabs(v)>550&&x*v>0)){[self snapPageBack];return;}
    self.draggingPage=NO;self.paging=YES;
    __weak TGPhotoViewer *weakSelf=self;
    self.galleryNavigation(direction, ^(NSDictionary *photo,NSString *caption,NSString *error){
        TGPhotoViewer *c=weakSelf;if(!c||c.closed)return;
        if(!photo){if(error){c.status.hidden=NO;c.status.text=error;}[c snapPageBack];return;}
        if(c.albumMode){c.albumLoadGeneration++;c.loading=NO;c.status.hidden=YES;c.retry.hidden=YES;c.albumPlay.hidden=YES;}
        c.photo=photo;c.counter.text=caption;
        UIImage *preview=TGPhotoCached(photo,NO);
        c.neighborView.image=preview;c.neighborView.hidden=NO;
        c.dragDirection=direction;c.neighborView.transform=CGAffineTransformIdentity;c.neighborView.frame=c.profileCanvas.bounds;
        [c movePage:c.dragOffset];
        [UIView animateWithDuration:.24 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionCurveEaseOut animations:^{[c movePage:-direction*c.profileCanvas.bounds.size.width];} completion:^(BOOL finished){
            (void)finished;if(c.closed)return;
            c.imageView.image=TGPhotoCached(photo,YES)?:preview;
            [c resetPageVisuals];[c fitImage];c.paging=NO;[c loadPhoto];
        }];
    });
}
- (void)gallerySwipe:(UISwipeGestureRecognizer *)gesture {
    if(!self.galleryNavigation||self.loading||self.paging||self.closed||self.dismissDragging||self.dismissSettling||(self.profileCanvas?self.profileZoom:self.scroll.zoomScale)>1.01)return;
    NSInteger direction=gesture.direction==UISwipeGestureRecognizerDirectionLeft?1:-1;
    self.paging=YES;
    __weak TGPhotoViewer *weakSelf=self;
    self.galleryNavigation(direction, ^(NSDictionary *photo,NSString *caption,NSString *error){
        TGPhotoViewer *c=weakSelf;if(!c||c.closed)return;c.paging=NO;
        if(!photo){if(error){c.status.hidden=NO;c.status.text=error;}return;}
        c.photo=photo;c.counter.text=caption;c.imageView.image=TGPhotoCached(photo,YES)?:TGPhotoCached(photo,NO);[c fitImage];[c loadPhoto];
    });
}
- (void)doubleTap:(UITapGestureRecognizer *)tap {
    if(!self.imageView.image||self.paging||self.draggingPage||self.dismissDragging||self.dismissSettling)return;
    if(self.profileCanvas){if(self.profileZoom>1.01){[self fitImage];}else{self.profileZoom=2.5;self.imageView.transform=CGAffineTransformMakeScale(2.5,2.5);}return;}
    if(self.scroll.zoomScale>1.1){[self.scroll setZoomScale:1 animated:YES];return;}
    CGPoint p=[tap locationInView:self.imageView];CGSize s=self.scroll.bounds.size;CGFloat scale=2.5;
    [self.scroll zoomToRect:CGRectMake(p.x-s.width/scale/2,p.y-s.height/scale/2,s.width/scale,s.height/scale) animated:YES];
}
- (void)prefetchExpansionNeighbor {
    if((!self.expansionSource&&!self.albumMode)||self.closed||!self.neighborProvider)return;
    NSDictionary *next=self.neighborProvider(-1)?:self.neighborProvider(1);
    if(next&&!TGPhotoCached(next,NO))TGPhotoFetch(next,NO,nil);
}
- (void)loadPhoto {
    if(self.loading||self.closed)return;
    if(self.albumMode){self.albumPlay.hidden=!self.photo[@"tgViewerVideo"];if(self.photo[@"tgViewerVideo"]&&!TGPhotoKey(self.photo,YES)){self.status.hidden=YES;self.retry.hidden=YES;return;}}
    NSUInteger generation=++self.albumLoadGeneration;
    if(self.profileCanvas)NSLog(@"[TGProfileViewer] loadPhoto entry");UIImage *cached=TGPhotoCached(self.photo,YES);if(cached){self.imageView.image=cached;self.status.hidden=YES;self.retry.hidden=YES;[self prefetchExpansionNeighbor];return;}self.loading=YES;self.status.hidden=NO;self.status.text=@"Loading photo...";self.retry.hidden=YES;
    __weak TGPhotoViewer *weakSelf=self;
    BOOL started=TGPhotoFetch(self.photo,YES,^(UIImage *image,NSString *error){TGPhotoViewer *c=weakSelf;if(!c||c.closed||c.albumLoadGeneration!=generation)return;c.loading=NO;if(image){c.imageView.image=image;c.status.hidden=YES;c.retry.hidden=YES;[c prefetchExpansionNeighbor];}else{c.status.text=error?:@"Photo unavailable";c.retry.hidden=c.albumMode&&c.photo[@"tgViewerVideo"]!=nil;}});
    if(self.profileCanvas)NSLog(@"[TGProfileViewer] fetch returned %d",(int)started);
    if(!started){self.loading=NO;self.status.text=@"Download busy or cooling down. Retry shortly.";self.retry.hidden=self.albumMode&&self.photo[@"tgViewerVideo"]!=nil;}
}
- (void)closeViewer {if(self.closed||self.expanding||self.dismissDragging||self.dismissSettling)return;self.closed=YES;if(self.expansionSource&&self.modalPresentationStyle==UIModalPresentationOverFullScreen){[self animateExpansion:NO completion:^{[self dismissViewControllerAnimated:NO completion:nil];}];}else [self dismissViewControllerAnimated:YES completion:nil];}
@end
