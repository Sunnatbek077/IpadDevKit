#ifndef TG60_STARTUP_POLICY_H
#define TG60_STARTUP_POLICY_H
#include <stdint.h>
#include <stddef.h>
#include <math.h>
#include "TG59NativeStickerPolicy.h"
/* Existing 0/1 cache entries are RGBA, 2 is native premultiplied BGRA. */
enum { TG60RasterLegacyRGBA=0, TG60RasterNativeRGBA=1, TG60RasterNativeBGRA=2 };
static inline int TG60RasterFormatValid(uint32_t f){return f<=TG60RasterNativeBGRA;}
static inline int TG60HasAlphaBGRA(const uint32_t *p,size_t pixels){
    for(size_t i=0;i<pixels;i++)if(p[i]>>24)return 1;
    return 0;
}
/* Do not reduce the proven buffer until four frames have been observed.
 * Account for wall clock contention (including other serial jobs). If
 * throughput is at least 2x playback, a 5-frame cushion at 60Hz suffices
 * for a 20ms serial render slice plus scheduling headroom. */
static inline unsigned TG60NativePrebuffer(unsigned count,double fps,double wallPerFrame,unsigned sampled){
    unsigned normal=TG59NativePrebuffer(count,fps,wallPerFrame);
    if(sampled<4||!isfinite(fps)||fps<=0||!isfinite(wallPerFrame)||wallPerFrame<=0||
       wallPerFrame*fps>.5)return normal;
    return (unsigned)fmin(normal,fmax(3,ceil(fps*.08)));
}
#endif
