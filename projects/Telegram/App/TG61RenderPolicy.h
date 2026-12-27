#ifndef TG61_RENDER_POLICY_H
#define TG61_RENDER_POLICY_H
#include <math.h>
#include <stddef.h>
#include <stdint.h>
#define TG61_MAX_PIXELS 256u
#define TG61_LOOP_BYTES (12u*1024u*1024u)
// Quantize physical pixels to stable cache classes. Avoid redecoding on tiny layout changes.
static inline unsigned TG61Pixels(double points,double scale){
    double p=points*scale;
    if(!isfinite(p)||p<=0)return 112;
    return p<=64?64:p<=112?112:p<=160?160:p<=192?192:256;
}
static inline unsigned TG61FrameCount(double duration,double source,double measured,unsigned w,unsigned h){
    if(!isfinite(duration)||duration<=0||!isfinite(source)||source<=0||!w||!h||w>TG61_MAX_PIXELS||h>TG61_MAX_PIXELS)return 1;
    double fps=fmin(source,60);
    if(isfinite(measured)&&measured>0)fps=fmin(fps,fmax(fmin(fps,24),.85/measured));
    unsigned byBytes=TG61_LOOP_BYTES/(w*h*4u);
    return (unsigned)fmax(1,fmin(fmin(byBytes,186),floor(duration*fps+.5)));
}
static inline int TG61RasterDimensions(unsigned w,unsigned h,unsigned count,unsigned tier){
    return w&&h&&w<=tier&&h<=tier&&(w==tier||h==tier)&&count>=2&&count<=186&&
           (uint64_t)w*h*4u*count<=TG61_LOOP_BYTES;
}
#endif
