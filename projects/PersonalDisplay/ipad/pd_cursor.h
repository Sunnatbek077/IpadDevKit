// pd_cursor.h — PersonalDisplay v0.9.1 cursor overlay logic (plain C99). Shared by host/ and ipad/ (identical copies).
//   host : global pointer -> display-normalised coordinates (negative origins, any scale), shape change detection hash
//   ipad : local touch prediction with reconciliation against host-reported positions, driven at display-link rate (60 Hz)
// Coordinates, shape, visibility, sequence and epoch are SEPARATE fields on the wire (see PDCurPos / PD_AX_CURSHAPE).
// An epoch change (display geometry change, new session, overlay re-arm) invalidates every older message.
#ifndef PD_CURSOR_H
#define PD_CURSOR_H
#include <stdint.h>
#include <math.h>
#include <string.h>
#include "pd_proto.h"

// ---- host side ---------------------------------------------------------------------------------------------------
// gx,gy: pointer location in global display space (points, top-left origin, may be negative). bounds: target display in the
// same space. Result in 1e-6 units of the display; onDisplay=0 when the pointer is elsewhere (x,y still reported, clamped to +-8.0).
static inline void pd_cur_map(double gx, double gy, double bx, double by, double bw, double bh, int32_t *x, int32_t *y, int *onDisplay) {
    if (bw < 1) bw = 1;
    if (bh < 1) bh = 1;
    double nx = (gx - bx) / bw, ny = (gy - by) / bh;
    *onDisplay = nx >= 0 && nx < 1 && ny >= 0 && ny < 1;
    if (nx < -8) nx = -8;
    if (nx > 8) nx = 8;
    if (ny < -8) ny = -8;
    if (ny > 8) ny = 8;
    *x = (int32_t)llround(nx * 1e6); *y = (int32_t)llround(ny * 1e6);
}
static inline uint32_t pd_fnv1a(const uint8_t *p, size_t n) { uint32_t h = 2166136261u; for (size_t i = 0; i < n; i++) { h ^= p[i]; h *= 16777619u; } return h; }
// Shape identity: hash of pixels + size + hotspot. Zero is reserved for "no shape".
static inline uint32_t pd_cur_shape_id(const uint8_t *rgba, uint32_t w, uint32_t h, uint32_t hx, uint32_t hy) {
    uint32_t id = pd_fnv1a(rgba, (size_t)w * h * 4u); id ^= (w << 24) ^ (h << 16) ^ (hx << 8) ^ hy; return id ? id : 1u;
}

// ---- iPad side ---------------------------------------------------------------------------------------------------
typedef struct {
    int haveHost, visible, onDisplay, haveShape; uint32_t epoch, shapeId, lastSeq; int haveSeq;
    double hx, hy;               // last host position, normalised 0..1
    double px, py, lastLocal;    // local prediction (trackpad mode)
    uint32_t sentTouch, ackTouch;
    double dx, dy, lastTick;     // displayed position
    uint64_t droppedStale, snaps, eased;
} PDCurView;
static inline void pdcv_reset(PDCurView *v, uint32_t epoch) { memset(v, 0, sizeof *v); v->epoch = epoch; }
// Local touch moved the pointer (trackpad mode). Prediction is shown immediately; sentTouch counts packets sent to the host.
static inline void pdcv_local(PDCurView *v, double nx, double ny, double now) { v->px = nx; v->py = ny; v->lastLocal = now; }
static inline void pdcv_sent(PDCurView *v) { v->sentTouch++; }
// Returns 1 if applied, 0 if stale (older epoch or older sequence).
static inline int pdcv_host(PDCurView *v, const PDCurPos *p) {
    if (p->epoch != v->epoch) { v->droppedStale++; return 0; }
    if (v->haveSeq && (int32_t)(p->seq - v->lastSeq) <= 0) { v->droppedStale++; return 0; }
    v->haveSeq = 1; v->lastSeq = p->seq; v->haveHost = 1; v->visible = p->visible; v->onDisplay = p->onDisplay;
    v->hx = p->x / 1e6; v->hy = p->y / 1e6; v->ackTouch = p->ackTouch; return 1;
}
// 60 Hz: compute where to draw. `predict`: trackpad mode with a local pointer.
static inline void pdcv_tick(PDCurView *v, double now, int predict, double *x, double *y) {
    double dt = v->lastTick ? now - v->lastTick : 1.0 / 60.0; if (dt < 0 || dt > 0.25) dt = 1.0 / 60.0; v->lastTick = now;
    int inflight = (int32_t)(v->sentTouch - v->ackTouch) > 0;
    if (predict && (inflight || now - v->lastLocal < 0.12)) { v->dx = v->px; v->dy = v->py; }   // trust local while host has not caught up
    else if (!v->haveHost) { /* keep last */ }
    else {
        double ex = v->hx - v->dx, ey = v->hy - v->dy, d = sqrt(ex * ex + ey * ey);
        if (d < 0.0008 || d > 0.20) { v->dx = v->hx; v->dy = v->hy; v->snaps++; }   // converged, or a teleport (tap/warp): snap
        else { double k = 25.0 * dt; if (k > 1) k = 1; v->dx += ex * k; v->dy += ey * k; v->eased++; }
        v->px = v->dx; v->py = v->dy;
    }
    *x = v->dx; *y = v->dy;
}
// Overlay may be drawn only if: epoch matches, a shape is installed, host says visible and pointer is on this display.
static inline int pdcv_should_draw(const PDCurView *v) { return v->haveHost && v->haveShape && v->visible && v->onDisplay; }
#endif
