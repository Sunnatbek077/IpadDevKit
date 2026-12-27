#ifndef TG68_REACTION_GEOMETRY_H
#define TG68_REACTION_GEOMETRY_H
#include <stddef.h>
#include <stdint.h>
/* Normalized visible alpha bounds, sampled from premultiplied RGBA.
 * Ignore nearly transparent antialias fringe. No allocation or UIKit. */
typedef struct { double x,y,w,h; } TG68Bounds;
static inline int TG68AlphaBounds(const uint8_t *rgba,size_t w,size_t h,size_t stride,TG68Bounds *out){
    if(!rgba||!out||!w||!h||w>128||h>128||stride<w*4)return 0;
    size_t x0=w,y0=h,x1=0,y1=0;
    for(size_t y=0;y<h;y++)for(size_t x=0;x<w;x++)if(rgba[y*stride+x*4+3]>=32){
        if(x<x0)x0=x;
        if(y<y0)y0=y;
        if(x+1>x1)x1=x+1;
        if(y+1>y1)y1=y+1;
    }
    if(x1<=x0||y1<=y0)return 0;
    *out=(TG68Bounds){(double)x0/w,(double)y0/h,(double)(x1-x0)/w,(double)(y1-y0)/h};return 1;
}
/* Map visible artwork into a single optical box, without stretching.
 * A tiny first-frame spark must not trigger unlimited magnification. */
static inline TG68Bounds TG68ArtworkFrame(TG68Bounds b,double sourceW,double sourceH,double box){
    double extent=b.w*sourceW>b.h*sourceH?b.w*sourceW:b.h*sourceH;
    double full=sourceW>sourceH?sourceW:sourceH;
    if(extent<full*.25)extent=full*.25;
    double scale=box*.90/extent;
    return (TG68Bounds){box*.5-(b.x+b.w*.5)*sourceW*scale,box*.5-(b.y+b.h*.5)*sourceH*scale,sourceW*scale,sourceH*scale};
}
#endif
