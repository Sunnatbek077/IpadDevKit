#ifndef TG_GESTURE_53113_H
#define TG_GESTURE_53113_H
#include <math.h>
static inline int TG113ReplyDirection(double vx,double vy,double dx,double dy){
    if(!isfinite(vx)||!isfinite(vy)||!isfinite(dx)||!isfinite(dy))return 0;
    return vx<0 && fabs(vx)>1.35*fabs(vy) && dx<0 && fabs(dx)>1.35*fabs(dy);
}
static inline int TG113ReplyAbandon(double dx,double dy){
    return !isfinite(dx)||!isfinite(dy)||(fabs(dy)>=8 && fabs(dy)>=fabs(dx));
}
static inline int TG113ReplyActivate(double dx,double dy){
    return isfinite(dx)&&isfinite(dy)&&dx<=-60&&fabs(dx)>1.35*fabs(dy);
}
#endif
