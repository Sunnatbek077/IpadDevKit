#ifndef TG_PICKER_WINDOW_53140_H
#define TG_PICKER_WINDOW_53140_H
#include <stdbool.h>
#include <stddef.h>
#include <math.h>
typedef struct { double start,end; } TG40Range;
static inline bool TG40AllowLookahead(size_t inflight){return inflight<8;}
static inline TG40Range TG40Lookahead(double y,double h,int direction){
    double before=direction<0?h*1.25:h*.25,after=direction<0?h*.25:h*1.25;
    TG40Range range={fmax(0,y-before),fmax(0,y+h+after)};return range;
}
static inline double TG40Distance(double middle,double y,double h,int direction){
    double d=middle<y?y-middle:middle>y+h?middle-y-h:0;
    bool behind=(direction<0?middle>y+h:middle<y);return d+(behind?h:0);
}
#endif
