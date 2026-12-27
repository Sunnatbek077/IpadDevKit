// pd_playout.h — PersonalDisplay v0.9.1 presentation/jitter buffer (plain C99). Used by ipad/main.m (offerFrame:/tick:) and unit-tested.
// Frames are opaque handles (CVPixelBuffer in the app). The CALLER retains before pdp_offer(); this module releases through `rel`
// exactly once for every handle it drops (overflow, clock reset, superseded-by-newer-due, reset), and hands ownership of the
// presented handle to the caller from pdp_take_due(). Bounded: count <= PDP_CAP, so at most PDP_CAP decoded surfaces are held here.
// Delay = clamp(8 ms + 2*EWMA(|dArrival - dPTS|), 8 ms, mode/60 s). Clocks: sender PTS and iPad time are unrelated; `anchor` tracks
// the minimum (now - pts) with 0.1 ms/frame relaxation. A PTS regression/jump or >150 ms arrival gap restarts the clock (queue flushed).
// Not thread-safe: caller serialises (App @synchronized).
#ifndef PD_PLAYOUT_H
#define PD_PLAYOUT_H
#include <stdint.h>
#include <math.h>
#define PDP_CAP 3
typedef void (*PDPRel)(void *h);
typedef struct {
    void *buf[PDP_CAP]; double due[PDP_CAP], arrival[PDP_CAP], completed[PDP_CAP], pts[PDP_CAP];
    unsigned count, mode;                      // mode 1..PDP_CAP = queue depth in frames (0 is handled by the caller: latest-only)
    double anchor, prevPts, prevArr, jitter; int clockValid;
    uint64_t offered, overflow, late, clockResets;
} PDPlayout;
static inline void pdp_flush(PDPlayout *p, PDPRel rel, int countAsLate) {
    for (unsigned i = 0; i < p->count; i++) rel(p->buf[i]);
    if (countAsLate) p->late += p->count;
    p->count = 0;
}
static inline void pdp_reset(PDPlayout *p, PDPRel rel) {
    pdp_flush(p, rel, 0); p->clockValid = 0; p->anchor = p->prevPts = p->prevArr = p->jitter = 0;
    p->offered = p->overflow = p->late = 0;
}
static inline void pdp_set_mode(PDPlayout *p, unsigned mode, PDPRel rel) { pdp_flush(p, rel, 0); p->clockValid = 0; p->mode = mode > PDP_CAP ? PDP_CAP : mode; }
// Returns the due time assigned.
static inline double pdp_offer(PDPlayout *p, void *h, double now, double pts, double complete, PDPRel rel) {
    int valid = isfinite(pts); unsigned mode = p->mode ? p->mode : 1;
    if (!p->clockValid || !valid || pts <= p->prevPts || pts - p->prevPts > 0.15 || now - p->prevArr > 0.15) {
        if (p->clockValid || p->count) p->clockResets++;
        pdp_flush(p, rel, 1); p->anchor = valid ? now - pts : now; p->jitter = 0; p->clockValid = valid;
    } else {
        double var = fabs((now - p->prevArr) - (pts - p->prevPts)); p->jitter = 0.9 * p->jitter + 0.1 * var;
        double a = now - pts; p->anchor = fmin(p->anchor + 0.0001, a);
    }
    p->prevPts = pts; p->prevArr = now; p->offered++;
    double delay = fmin(mode / 60.0, fmax(0.008, 0.008 + 2.0 * p->jitter));
    double target = valid ? p->anchor + pts + delay : now;
    target = fmin(now + mode / 60.0, fmax(now, target));
    if (p->count >= mode) {                    // overflow: drop the OLDEST queued frame
        rel(p->buf[0]); p->overflow++;
        for (unsigned i = 1; i < p->count; i++) { p->buf[i-1] = p->buf[i]; p->due[i-1] = p->due[i]; p->arrival[i-1] = p->arrival[i]; p->completed[i-1] = p->completed[i]; p->pts[i-1] = p->pts[i]; }
        p->count--;
    }
    if (p->count && target < p->due[p->count - 1]) target = p->due[p->count - 1];   // display order is preserved
    unsigned n = p->count++; p->buf[n] = h; p->due[n] = target; p->arrival[n] = now; p->completed[n] = complete; p->pts[n] = valid ? pts : 0;
    return target;
}
// Presentation tick. If one or more frames are due, ALL but the newest due frame are released (counted late) and the newest is
// returned to the caller (ownership transferred). *queueDrained=1 when nothing else is due immediately after (caller records residence).
static inline int pdp_take_due(PDPlayout *p, double now, PDPRel rel, void **h, double *arrival, double *completed, double *pts, int *queueDrained) {
    int got = 0;
    while (p->count && p->due[0] <= now + 0.001) {
        if (got) { rel(*h); p->late++; }
        *h = p->buf[0]; *arrival = p->arrival[0]; *completed = p->completed[0]; *pts = p->pts[0]; got = 1;
        for (unsigned i = 1; i < p->count; i++) { p->buf[i-1] = p->buf[i]; p->due[i-1] = p->due[i]; p->arrival[i-1] = p->arrival[i]; p->completed[i-1] = p->completed[i]; p->pts[i-1] = p->pts[i]; }
        p->count--;
    }
    *queueDrained = got && (!p->count || p->due[0] > now + 0.001);
    return got;
}
#endif
