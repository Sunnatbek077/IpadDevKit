#include "TG68ReactionGeometry.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
static unsigned char pixels[64*64*4];
static void mark(int x,int y,int w,int h){
    memset(pixels,0,sizeof pixels);
    for(int j=y;j<y+h;++j)for(int i=x;i<x+w;++i)pixels[(j*64+i)*4+3]=255;
    pixels[3]=12; // ignore near-transparent fringe
}
static void near(double a,double b){assert(fabs(a-b)<.00001);}
int main(void){
    TG68Bounds a,b,f,g;
    assert(!TG68AlphaBounds(pixels,64,64,256,&a));
    mark(16,16,32,32);assert(TG68AlphaBounds(pixels,64,64,256,&a));
    mark(4,4,56,56);assert(TG68AlphaBounds(pixels,64,64,256,&b));
    f=TG68ArtworkFrame(a,64,64,24);g=TG68ArtworkFrame(b,64,64,24);
    near(f.w*a.w,21.6);near(g.w*b.w,21.6);
    near(f.x+(a.x+a.w/2)*f.w,12);near(g.y+(b.y+b.h/2)*g.h,12);
    mark(8,10,12,40);assert(TG68AlphaBounds(pixels,64,64,256,&a));
    f=TG68ArtworkFrame(a,64,64,24);near(f.h*a.h,21.6);near(f.x+(a.x+a.w/2)*f.w,12);near(f.y+(a.y+a.h/2)*f.h,12);
    mark(1,1,1,1);assert(TG68AlphaBounds(pixels,64,64,256,&a));
    f=TG68ArtworkFrame(a,64,64,24);assert(f.w<=86.41);
    puts("reaction53168-geometry-test PASS (visible artwork scale, centering, aspect, transparent fringe, zoom bound)");
}
