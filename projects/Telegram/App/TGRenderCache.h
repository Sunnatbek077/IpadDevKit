#ifndef TG_RENDER_CACHE_H
#define TG_RENDER_CACHE_H
#include <stddef.h>
#include <math.h>
/* Exact width: even sub-point changes may affect line wrapping. */
static inline int TGRenderMetricEligible(size_t length, int rich, double width) {
    return !rich && length <= 2048 && isfinite(width) && width > 0;
}
static inline int TGRenderGeometryHit(int valid, double cachedWidth, double width,
                                     unsigned long cachedRevision, unsigned long revision) {
    return valid && isfinite(width) && width > 0 && cachedWidth == width && cachedRevision == revision;
}
#endif
