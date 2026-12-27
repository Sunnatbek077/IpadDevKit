#ifndef TG87_EMOJI_LAYOUT_H
#define TG87_EMOJI_LAYOUT_H
#include <math.h>
typedef struct {double x,y,side;} TG87EmojiRect;
#define TG87_EMOJI_POINTS 88.0
static inline TG87EmojiRect TG87EmojiGeometry(double x,double y,double w,double h,int anchored,int outgoing){
    double side=fmax(0,fmin(TG87_EMOJI_POINTS,fmin(w,h)));
    TG87EmojiRect r={x+(anchored?(outgoing?fmax(0,w-side):0):fmax(0,w-side)/2),y+fmax(0,h-side)/2,side};
    return r;
}
#endif
