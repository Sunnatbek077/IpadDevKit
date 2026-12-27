#include <assert.h>
#include <stdio.h>
#include "TGContextMenuLayout.h"
static void check(TGCMRect r,double w,double h,double bottom){assert(r.x>=10&&r.y>=10&&r.w>=0&&r.h>=0&&r.x+r.w<=w-10&&r.y+r.h<=h-TGCMMax(10,bottom));}
int main(void){TGCMRect a={970,20,44,44};TGCMRect r=TGCMLayout(1024,768,0,0,a,252,378);check(r,1024,768,0);assert(r.w==252&&r.h==378&&r.y==71);r=TGCMLayout(500,768,0,400,(TGCMRect){450,20,44,44},252,450);check(r,500,768,400);assert(r.h<450);r=TGCMLayout(320,568,0,0,(TGCMRect){280,490,40,44},280,260);check(r,320,568,0);assert(r.y+r.h<=483);r=TGCMLayout(230,300,0,0,(TGCMRect){190,20,40,44},280,900);check(r,230,300,0);assert(r.w==210&&r.h<900);puts("context-menu-layout: PASS");return 0;}
