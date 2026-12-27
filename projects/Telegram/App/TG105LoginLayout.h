#ifndef TG105_LOGIN_LAYOUT_H
#define TG105_LOGIN_LAYOUT_H
typedef struct {double width,x,y,qx,qy,contentHeight;int wide;} TG105LoginGeometry;
static inline TG105LoginGeometry TG105LoginMeasure(double width,double height,int both){
    TG105LoginGeometry g={0};g.wide=both&&width>=730;
    double total=width-32; if(total<1)total=1;
    if(total>(g.wide?820:440))total=g.wide?820:440;
    g.width=g.wide?(total-18)/2:total;
    double cardH=398,contentH=both&&!g.wide?cardH*2+18:cardH;
    g.x=(width-total)/2;g.y=(height-contentH)/2;if(g.y<18)g.y=18;
    g.qx=g.wide?g.x+g.width+18:g.x;g.qy=g.wide?g.y:g.y+cardH+18;
    g.contentHeight=g.y+contentH+18;if(g.contentHeight<height)g.contentHeight=height;
    return g;
}
#endif
