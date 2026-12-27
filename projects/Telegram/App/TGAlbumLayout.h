#ifndef TG_ALBUM_LAYOUT_H
#define TG_ALBUM_LAYOUT_H
#include <math.h>
#include <stddef.h>
typedef struct { double x,y,w,h; } TGAlbumRect;
/* Ordered justified rows; choose breaks by minimizing height imbalance. */
static inline double TGAlbumLayout(const double *ratios,size_t n,double width,TGAlbumRect *rects){
    if(!ratios||!rects||n<2||n>10||!isfinite(width)||width<32)return 0;
    double a[10],cost[11],heights[10];unsigned next[10];
    for(size_t i=0;i<n;i++){double r=ratios[i];a[i]=isfinite(r)&&r>0?fmax(.55,fmin(2.5,r)):1;}
    const double gap=2,target=fmax(85,fmin(155,width*.42));cost[n]=0;
    for(int i=(int)n-1;i>=0;i--){cost[i]=1e30;double sum=0;for(unsigned k=1;k<=3&&i+(int)k<=(int)n;k++){sum+=a[i+k-1];double h=(width-gap*(k-1))/sum;double q=(h-target)/target;double c=q*q+cost[i+k]+(k==1&&n>2?.28:0);if(h<44)c+=2;if(c<cost[i]){cost[i]=c;next[i]=k;heights[i]=h;}}}
    double total=0;for(size_t i=0;i<n;i+=next[i])total+=heights[i]+(i?gap:0);
    /* Keep long albums compact without distorting tile ratios. */
    double scale=fmin(1,420.0/total),used=width*scale,y=0;
    for(size_t i=0;i<n;){unsigned k=next[i];double x=(width-used)/2,h=heights[i]*scale;for(unsigned j=0;j<k;j++){double w=a[i+j]*h;rects[i+j]=(TGAlbumRect){x,y,w,h};x+=w+gap*scale;}y+=h;i+=k;if(i<n)y+=gap*scale;}
    return y;
}
#endif
