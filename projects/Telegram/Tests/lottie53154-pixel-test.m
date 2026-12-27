#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <float.h>
#include <stdlib.h>
#include <stdint.h>
#include <stdio.h>
#define TG45_MAX_VERTICES 512u
// Generated from the actual renderer, not a reimplementation of its behavior.
#include "TG54Renderer.inc"
static NSDictionary *TG54TestRect(double x,double y,double w,double h){
    return @{@"ty":@"rc",@"p":@{@"k":@[@(x),@(y)]},@"s":@{@"k":@[@(w),@(h)]}};
}
static NSDictionary *TG54TestEllipse(double size,int direction){
    return @{@"ty":@"el",@"p":@{@"k":@[@32,@32]},@"s":@{@"k":@[@(size),@(size)]},@"d":@(direction)};
}
static NSDictionary *TG54TestFill(double r,double g,double b){
    return @{@"ty":@"fl",@"c":@{@"k":@[@(r),@(g),@(b),@1]},@"o":@{@"k":@100},@"r":@1};
}
static NSDictionary *TG54TestGroup(NSArray *items){return @{@"ty":@"gr",@"it":items};}
static CGContextRef TG54TestPaint(NSArray *items){
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();
    CGContextRef c=CGBitmapContextCreate(NULL,64,64,8,256,cs,kCGBitmapByteOrder32Big|kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(cs);if(!c)exit(2);
    CGContextClearRect(c,CGRectMake(0,0,64,64));
    NSUInteger budget=20000;if(!TG54DrawGroup(c,items,0,0,&budget)){fprintf(stderr,"DrawGroup returned NO\n");exit(2);}
    return c;
}
static void TG54TestPixel(CGContextRef c,int x,int y,int channel,int lo,int hi,const char *name){
    CGContextFlush(c);const uint8_t *p=CGBitmapContextGetData(c);int actual=p[(y*64+x)*4+channel];
    if(actual<lo||actual>hi){fprintf(stderr,"FAIL %s: actual=%d expected=%d..%d\n",name,actual,lo,hi);exit(1);}
}
int main(void){@autoreleasepool{
    TG58RenderContext *cache=[TG58RenderContext new];[NSThread currentThread].threadDictionary[TG58ContextKey]=cache;
    NSDictionary *shape=TG54TestRect(32,32,20,20);
    CGPathRef a=TG54ShapePath(shape,0),b=TG54ShapePath(shape,10);
    if(!a||!b||!CGPathEqualToPath(a,b)||cache.pathHits!=1||cache.pathMisses!=1)return 3;
    CGPathRelease(a);CGPathRelease(b);
    NSDictionary *position=@{@"k":@[@{@"t":@0,@"s":@[@10,@20],@"e":@[@30,@20]},@{@"t":@10,@"s":@[@30,@20]}]};
    NSDictionary *moving=@{@"ty":@"rc",@"p":position,@"s":@{@"k":@[@10,@10]}};
    a=TG54ShapePath(moving,0);b=TG54ShapePath(moving,10);
    if(!a||!b||CGPathEqualToPath(a,b)||cache.pathHits!=1)return 4;
    CGPathRelease(a);CGPathRelease(b);
    id v=TG54Value(position,5);if(v!=TG54Value(position,5)||fabs(TG54Component(v,0,0)-20)>0.01)return 5;
    [[NSThread currentThread].threadDictionary removeObjectForKey:TG58ContextKey];

    CGContextRef c=TG54TestPaint(@[TG54TestGroup(@[TG54TestRect(32,32,20,20),TG54TestFill(1,0,0)]),TG54TestGroup(@[TG54TestRect(32,32,60,60),TG54TestFill(0,1,0)])]);
    TG54TestPixel(c,32,32,0,240,255,"front shape stays visible");TG54TestPixel(c,5,32,1,240,255,"background stays visible");CGContextRelease(c);
    c=TG54TestPaint(@[TG54TestRect(16,32,20,20),TG54TestFill(1,0,0),TG54TestRect(48,32,20,20),TG54TestFill(0,0,1)]);
    TG54TestPixel(c,16,32,0,240,255,"earlier red style");TG54TestPixel(c,48,32,2,240,255,"earlier style must not recolor later path");TG54TestPixel(c,48,32,0,0,15,"no style leakage");CGContextRelease(c);
    c=TG54TestPaint(@[TG54TestGroup(@[TG54TestRect(0,32,16,16),@{@"ty":@"tr",@"p":@{@"k":@[@32,@0]}}]),TG54TestFill(1,0,0)]);
    TG54TestPixel(c,32,32,0,240,255,"parent style paints transformed child");TG54TestPixel(c,8,32,3,0,15,"child transform applies once");CGContextRelease(c);
    c=TG54TestPaint(@[TG54TestEllipse(56,1),TG54TestEllipse(20,3),TG54TestFill(1,0,0)]);
    TG54TestPixel(c,32,32,3,0,15,"reverse winding punches hole");TG54TestPixel(c,12,32,0,240,255,"outer fill retained");CGContextRelease(c);
    NSDictionary *gradient=@{@"ty":@"gf",@"t":@1,@"s":@{@"k":@[@0,@32]},@"e":@{@"k":@[@64,@32]},@"g":@{@"p":@2,@"k":@{@"k":@[@0,@1,@0,@0,@1,@1,@0,@0,@0,@1,@0.5,@0,@1,@1]}}};
    c=TG54TestPaint(@[TG54TestRect(32,32,64,64),gradient]);TG54TestPixel(c,32,32,3,0,20,"independent middle opacity stop");TG54TestPixel(c,3,32,3,215,255,"gradient opaque edge");CGContextRelease(c);
    NSDictionary *half=@{@"ty":@"tr",@"o":@{@"k":@50}};
    c=TG54TestPaint(@[TG54TestGroup(@[TG54TestRect(32,32,20,20),TG54TestFill(1,0,0),half]),TG54TestGroup(@[TG54TestRect(32,32,60,60),TG54TestFill(0,0,1)])]);
    TG54TestPixel(c,32,32,0,115,145,"group opacity red");TG54TestPixel(c,32,32,2,115,145,"group opacity blue");CGContextRelease(c);
    NSDictionary *opaque=@{@"ty":@"tr",@"o":@{@"k":@100}};
    c=TG54TestPaint(@[TG54TestGroup(@[TG54TestRect(32,32,20,20),TG54TestFill(1,0,0),opaque]),TG54TestGroup(@[TG54TestRect(32,32,60,60),TG54TestFill(0,0,1)])]);
    TG54TestPixel(c,32,32,0,240,255,"opaque group fast path front");TG54TestPixel(c,5,32,2,240,255,"opaque group fast path background");CGContextRelease(c);
    puts("lottie53154-pixel-test PASS (actual CoreGraphics: stacking, paint scope, nested transforms, winding, gradient alpha, group opacity)");
}return 0;}
