#ifndef TG_BUBBLE_CACHE_53111_H
#define TG_BUBBLE_CACHE_53111_H
#include <stddef.h>
#include <math.h>
static inline int TG111BubbleEligible(double width,size_t text,size_t sender,size_t meta,int dynamic) {
    return !dynamic && isfinite(width) && width>0 && text<=1024 && sender<=128 && meta<=128;
}
#endif
