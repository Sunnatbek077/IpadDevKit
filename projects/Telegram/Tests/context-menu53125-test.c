#include <assert.h>
#include <stdio.h>
#include <math.h>
#include "TGContextMenuLayout.h"
static void check(double w,double h,double top,double keyboard,TGCMRect a,double dw,double dh){
    TGCMRect r=TGCMManagementLayout(w,h,top,keyboard,a,dw,dh);
    assert(isfinite(r.x)&&isfinite(r.y)&&isfinite(r.w)&&isfinite(r.h));
    assert(r.x>=10&&r.y>=TGCMMax(10,top)&&r.w>=0&&r.h>=0);
    assert(r.x+r.w<=w-10+.0001&&r.y+r.h<=h-TGCMMax(10,keyboard)+.0001);
    assert(r.h==TGCMMin(dh,h-TGCMMax(10,keyboard)-TGCMMax(10,top)));
}
int main(void){
    TGCMRect a={0,152,390,76};
    TGCMRect r=TGCMManagementLayout(1024,768,0,0,a,280,470);
    assert(r.x+r.w<=390&&r.h==470&&r.y>=235);
    r=TGCMManagementLayout(1024,768,0,0,(TGCMRect){0,340,390,76},280,620);
    assert(r.h==620&&r.x+r.w<=390); // tall menu overlaps anchor instead of clipping to half-screen
    const double sizes[][2]={{320,480},{320,568},{390,700},{768,1024},{1024,768}};
    unsigned cases=0;
    for(unsigned i=0;i<sizeof sizes/sizeof sizes[0];i++){
        double w=sizes[i][0],h=sizes[i][1];
        for(unsigned j=0;j<13;j++)for(unsigned k=0;k<4;k++)for(unsigned l=0;l<5;l++){
            double kb=k*h/8.0,dh=90+l*130;
            check(w,h,20,kb,(TGCMRect){j%2?w-40:0,j*h/12,40,44},280,dh);cases++;
        }
    }
    r=TGCMManagementLayout(320,480,0,280,(TGCMRect){0,120,320,44},280,600);
    assert(r.h==190&&r.y==10);
    r=TGCMLayout(1024,768,0,0,(TGCMRect){970,20,44,44},252,378);
    assert(r.y==71&&r.w==252&&r.h==378); // original header menu unchanged
    printf("context-menu53125-test PASS (%u portrait/landscape/keyboard cases, anchored tall list)\n",cases);return 0;
}
