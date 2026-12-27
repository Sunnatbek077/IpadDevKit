#ifndef TG_CONTEXT_MENU_LAYOUT_H
#define TG_CONTEXT_MENU_LAYOUT_H
/* Coordinates are in the hosting view, not screen pixels. */
typedef struct { double x,y,w,h; } TGCMRect;
static inline double TGCMMin(double a,double b){return a<b?a:b;}
static inline double TGCMMax(double a,double b){return a>b?a:b;}
static inline TGCMRect TGCMLayout(double w,double h,double top,double bottom,TGCMRect anchor,double desiredW,double desiredH){
    const double margin=10,gap=7;
    double left=margin,right=TGCMMax(left,w-margin),lo=TGCMMax(margin,top),hi=TGCMMax(lo,h-TGCMMax(margin,bottom));
    double width=TGCMMin(TGCMMax(0,right-left),TGCMMax(0,desiredW));
    double below=TGCMMax(lo,TGCMMin(hi,anchor.y+anchor.h+gap)),above=TGCMMax(lo,TGCMMin(hi,anchor.y-gap));
    double roomBelow=hi-below,roomAbove=above-lo;
    int down=roomBelow>=desiredH||roomBelow>=roomAbove;
    double height=TGCMMin(TGCMMax(0,desiredH),down?roomBelow:roomAbove);
    double x=TGCMMax(left,TGCMMin(right-width,anchor.x+anchor.w-width));
    return (TGCMRect){x,down?below:above-height,width,height};
}
/* Tall management lists prefer the nearest anchor side, but may overlap the
 * anchor instead of unnecessarily clipping half the actions. */
static inline TGCMRect TGCMManagementLayout(double w,double h,double top,double bottom,TGCMRect a,double dw,double dh){
    TGCMRect r=TGCMLayout(w,h,top,bottom,a,dw,dh);
    double lo=TGCMMax(10,top),hi=TGCMMax(lo,h-TGCMMax(10,bottom));
    double full=TGCMMin(TGCMMax(0,dh),hi-lo);
    if(r.h<full){
        r.h=full;
        r.y=TGCMMax(lo,TGCMMin(hi-full,a.y+a.h*.5-full*.5));
    }
    return r;
}
#endif
