#ifndef TG51_STICKER_POLICY_H
#define TG51_STICKER_POLICY_H
#include <stdint.h>
#include <stddef.h>
#include <math.h>
#define TG51_PAIR_CAP 8u
/* -1 drops stale color, +1 drops stale alpha, 0 matches. Unknown timestamps
 * are paired in decoder output order; never apply a known wrong alpha plane. */
static inline int TG51PairOrder(int64_t color,int64_t alpha,int64_t unknown){
    if(color==unknown||alpha==unknown||color==alpha)return 0;
    return color<alpha?-1:1;
}
static inline unsigned TG51StickerSampleCount(double duration){
    if(!isfinite(duration)||duration<=0)return 1;
    double n=ceil(duration*12.0);return n>24?24:n<1?1:(unsigned)n;
}
/* TGS only: align a sparse whole-loop preview with the final uniform grid.
 * At most 90 decoded 112px frames, preserving source FPS up to 30. */
#define TG55_TGS_MAX_FRAMES 90u
static inline unsigned TG55TGSFrameCount(double duration,double sourceFPS){
    if(!isfinite(duration)||duration<=0||!isfinite(sourceFPS)||sourceFPS<=0)return 1;
    double samples=ceil(duration*fmin(sourceFPS,30.0));
    unsigned n=(unsigned)fmin(TG55_TGS_MAX_FRAMES,fmax(1,samples));
    return n>=8?n-n%4:n;
}
static inline unsigned TG55TGSPreviewStep(unsigned count){return count>=32&&count%8==0?8:count>=24&&count%6==0?6:count>=8?4:1;}
/* Select one fixed rate based on measured first-frame render throughput.
 * Headroom accommodates scheduling and CoreGraphics complexity changes. */
#define TG56_TGS_MAX_FRAMES 186u
static inline double TG56Rate(double source,double measuredSeconds){
    if(!isfinite(source)||source<=0)return 1;
    double cap=fmin(source,60.0);
    if(!isfinite(measuredSeconds)||measuredSeconds<=0)return fmin(cap,30.0);
    double sustainable=.75/measuredSeconds;
    // Keep at least the proven 30 FPS target for >=30 FPS assets.
    // Slower producers require a deeper prebuffer, not a low-rate first loop.
    return cap<=sustainable?cap:fmin(cap,30.0);
}
static inline unsigned TG56Count(double duration,double rate){
    if(!isfinite(duration)||duration<=0||!isfinite(rate)||rate<=0)return 1;
    return (unsigned)fmin(TG56_TGS_MAX_FRAMES,fmax(1,floor(duration*rate+.5)));
}
static inline unsigned TG56Prebuffer(unsigned count,double fps,double measuredSeconds){
    if(!count||!isfinite(fps)||fps<=0)return count;
    double producer=isfinite(measuredSeconds)&&measuredSeconds>0?.75/measuredSeconds:fps;
    double cushion=fmax(2,ceil(fps*.25));
    double deficit=count*fmax(0,1-producer/fps);
    return (unsigned)fmin(count,ceil(deficit+cushion));
}
static inline unsigned TG56FrameIndex(double seconds,double fps,unsigned total){
    if(!total||!isfinite(seconds)||seconds<0||!isfinite(fps)||fps<=0)return 0;
    return (unsigned)fmod(floor(seconds*fps),total);
}
static inline int TG51KeepPoster(size_t frames,int stillWanted){return frames>0&&stillWanted;}
#endif
