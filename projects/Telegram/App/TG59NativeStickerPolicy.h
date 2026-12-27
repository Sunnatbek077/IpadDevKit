#ifndef TG59_NATIVE_STICKER_POLICY_H
#define TG59_NATIVE_STICKER_POLICY_H
#include <stdint.h>
#include <stddef.h>
#include <math.h>
// rlottie produces native-endian premultiplied ARGB32 (BGRA bytes on ARM).
// Keep CoreGraphics/our on-disk cache in premultiplied RGBA byte order.
static inline int TG59BGRAtoRGBA(uint8_t *p,size_t pixels){
    int visible=0;
    for(size_t i=0;i<pixels;i++,p+=4){uint8_t b=p[0];p[0]=p[2];p[2]=b;visible|=(p[3]!=0);}
    return visible;
}
static inline size_t TG59SourceFrame(size_t i,size_t output,size_t source){
    if(!source||!output)return 0;
    if(i>=output)return source-1;
    // caller enforces both frame counts <=186
    return i*source/output;
}
static inline unsigned TG59NativePrebuffer(unsigned count,double fps,double elapsedPerFrame){
    if(!count||!isfinite(fps)||fps<=0)return count;
    // A short cushion for a fast renderer; extra frames if measured throughput
    // cannot sustain the intended rate. Never change source timing to hide lag.
    double producer=isfinite(elapsedPerFrame)&&elapsedPerFrame>0?.85/elapsedPerFrame:fps;
    double cushion=fmax(4,ceil(fps*.10));
    return (unsigned)fmin(count,ceil(count*fmax(0,1-producer/fps)+cushion));
}
#endif
