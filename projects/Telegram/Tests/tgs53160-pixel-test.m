#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <assert.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
static unsigned released=0;
static void releaseFrame(void *info,const void *data,size_t size){(void)info;(void)size;released++;free((void *)data);}
int main(void){@autoreleasepool{
    // Two distinct premultiplied BGRA pixels; verify the actual CoreGraphics
    // byte-order contract and provider ownership on the Mac host.
    uint8_t *src=malloc(8);assert(src);
    const uint8_t bgra[]={10,20,40,128,60,110,220,255};
    memcpy(src,bgra,8);
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();assert(cs);
    CGDataProviderRef p=CGDataProviderCreateWithData(NULL,src,8,releaseFrame);assert(p);
    CGImageRef image=CGImageCreate(2,1,8,32,8,cs,kCGBitmapByteOrder32Little|kCGImageAlphaPremultipliedFirst,p,NULL,false,kCGRenderingIntentDefault);assert(image);
    CGDataProviderRelease(p);assert(released==0);
    uint8_t rgba[8]={0};CGContextRef ctx=CGBitmapContextCreate(rgba,2,1,8,8,cs,kCGBitmapByteOrder32Big|kCGImageAlphaPremultipliedLast);assert(ctx);
    CGContextSetBlendMode(ctx,kCGBlendModeCopy);CGContextDrawImage(ctx,CGRectMake(0,0,2,1),image);
    assert(abs((int)rgba[0]-40)<=1&&abs((int)rgba[1]-20)<=1&&abs((int)rgba[2]-10)<=1&&rgba[3]==128);
    assert(rgba[4]==220&&rgba[5]==110&&rgba[6]==60&&rgba[7]==255);
    CGContextRelease(ctx);CGImageRelease(image);CGColorSpaceRelease(cs);assert(released==1);
    puts("tgs53160-pixel-test PASS (BGRA premultiplied colors and ownership)");
}return 0;}
