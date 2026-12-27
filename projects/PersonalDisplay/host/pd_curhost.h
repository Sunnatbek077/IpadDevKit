// pd_curhost.h — PersonalDisplay v0.9.1 host cursor engine (plain C99, host only, no Apple APIs).
// Pure state machine: the platform glue (touch.h) feeds it pointer samples / shape bitmaps and writes the returned PDA8 messages
// to the aux socket (single writer). Owns: epoch+sequence, change detection (<=60 Hz), shape de-duplication, and the
// double-cursor protocol:  baked cursor ON (SCK showsCursor)  ->  overlay armed (shape+pos sent, CURSTATE overlay=1 baked=1)
// ->  host drops baked cursor  ->  CURSTATE overlay=1 baked=0.   Aux down => baked cursor restored immediately.
// CURSTATE flags: bit0 overlay requested, bit1 baked cursor on, bit2 iPad must use its built-in arrow (shape unavailable).
#ifndef PD_CURHOST_H
#define PD_CURHOST_H
#include "pd_proto.h"
#include "pd_cursor.h"
#include <string.h>
#define PDCH_MSG_MAX (8u + PD_CURSHAPE_HDR + PD_AX_CURMAX_PX * PD_AX_CURMAX_PX * 4u)
enum { PDCH_OFF = 0, PDCH_ARMED = 1, PDCH_ON = 2 };
enum { PDCH_A_NONE = 0, PDCH_A_BAKE_OFF = 1, PDCH_A_BAKE_ON = 2 };
typedef struct {
    uint32_t epoch, seq; int overlay, havePos, fallbackArrow;
    int32_t lx, ly; uint8_t lvis, lon; uint32_t lack, lshape; double lastSend;
    uint64_t posSent, shapeSent, stateSent, suppressed, epochs;
} PDCurHost;
static inline void pdch_init(PDCurHost *h, uint32_t epoch) { memset(h, 0, sizeof *h); h->epoch = epoch; }
// New geometry / session / clamshell: invalidates everything the iPad holds; overlay must be re-armed.
static inline void pdch_new_epoch(PDCurHost *h) { h->epoch++; h->seq = 0; h->havePos = 0; h->lshape = 0; h->overlay = PDCH_OFF; h->epochs++; }
static inline size_t pdch_frame(uint8_t *o, uint32_t type, size_t len) { pd_p32(o, PD_AUX_MAGIC); pd_p16(o + 4, (uint16_t)type); pd_p16(o + 6, (uint16_t)len); return 8 + len; }
// Logical (points) cursor image -> bitmap in captured FRAME pixels. fpp = frame pixels per logical point (frameWidth / displayBoundsWidth:
// 1.0 for a 1x display mode, 2.0 for a Retina "2x" mode). Clamped to 64 px keeping aspect; hotspot scaled the same way and kept inside.
static inline void pdch_shape_dims(double ptW, double ptH, double hotX, double hotY, double fpp, uint32_t *W, uint32_t *H, uint32_t *hx, uint32_t *hy) {
    double k = (fpp > 0.25 && fpp < 8.0) ? fpp : 1.0, s = 1.0;
    if (ptW < 1) ptW = 1;
    if (ptH < 1) ptH = 1;
    if (ptW * k > PD_AX_CURMAX_PX || ptH * k > PD_AX_CURMAX_PX) { double a = PD_AX_CURMAX_PX / (ptW * k), b = PD_AX_CURMAX_PX / (ptH * k); s = a < b ? a : b; }
    double w = floor(ptW * k * s), h = floor(ptH * k * s); if (w < 1) w = 1;
    if (h < 1) h = 1;
    double x = floor(hotX * k * s), y = floor(hotY * k * s);
    if (x < 0) x = 0;
    if (y < 0) y = 0;
    if (x > w - 1) x = w - 1;
    if (y > h - 1) y = h - 1;
    *W = (uint32_t)w; *H = (uint32_t)h; *hx = (uint32_t)x; *hy = (uint32_t)y;
}
// Position message. Returns message length or 0 (unchanged / rate-limited). 1 Hz keep-alive even when unchanged.
static inline size_t pdch_pos(PDCurHost *h, double now, double gx, double gy, double bx, double by, double bw, double bh,
                              int visible, uint32_t ackTouch, uint8_t *out) {
    PDCurPos c; int on; pd_cur_map(gx, gy, bx, by, bw, bh, &c.x, &c.y, &on);
    c.visible = visible ? 1 : 0; c.onDisplay = (uint8_t)on; c.ackTouch = ackTouch;
    int same = h->havePos && c.x == h->lx && c.y == h->ly && c.visible == h->lvis && c.onDisplay == h->lon && ackTouch == h->lack;
    if (same && now - h->lastSend < 1.0) return 0;
    if (!same && h->havePos && now - h->lastSend < 1.0 / 60.0 - 0.0005) { h->suppressed++; return 0; }
    c.epoch = h->epoch; c.seq = ++h->seq; pd_pack_curpos(out + 8, &c);
    h->lx = c.x; h->ly = c.y; h->lvis = c.visible; h->lon = c.onDisplay; h->lack = ackTouch; h->havePos = 1; h->lastSend = now; h->posSent++;
    return pdch_frame(out, PD_AX_CURPOS, PD_CURPOS_LEN);
}
// Shape message (rgba premultiplied, w,h <= 64). Returns 0 if identical to the last one sent in this epoch or invalid.
static inline size_t pdch_shape(PDCurHost *h, const uint8_t *rgba, uint32_t w, uint32_t ht, uint32_t hx, uint32_t hy, uint8_t *out) {
    if (!rgba || !w || !ht || w > PD_AX_CURMAX_PX || ht > PD_AX_CURMAX_PX || hx >= w || hy >= ht) { h->fallbackArrow = 1; return 0; }
    h->fallbackArrow = 0;
    uint32_t id = pd_cur_shape_id(rgba, w, ht, hx, hy); if (id == h->lshape) return 0;
    uint8_t *p = out + 8; pd_p32(p, h->epoch); pd_p32(p + 4, id); pd_p32(p + 8, w); pd_p32(p + 12, ht); pd_p32(p + 16, hx); pd_p32(p + 20, hy);
    memcpy(p + PD_CURSHAPE_HDR, rgba, (size_t)w * ht * 4u); h->lshape = id; h->shapeSent++;
    return pdch_frame(out, PD_AX_CURSHAPE, PD_CURSHAPE_HDR + (size_t)w * ht * 4u);
}
static inline size_t pdch_state(PDCurHost *h, int overlay, int baked, uint8_t *out) {
    uint32_t f = (overlay ? 1u : 0u) | (baked ? 2u : 0u) | (h->fallbackArrow ? 4u : 0u);
    pd_p32(out + 8, h->epoch); pd_p32(out + 12, f); h->stateSent++; return pdch_frame(out, PD_AX_CURSTATE, 8);
}
// Overlay arming. Call once the first shape (or fallback) and position were written. Returns the arm message (baked still on).
static inline size_t pdch_arm(PDCurHost *h, uint8_t *out) { if (h->overlay != PDCH_OFF || !h->havePos) return 0; h->overlay = PDCH_ARMED; return pdch_state(h, 1, 1, out); }
// After the arm message was written: caller drops the baked cursor, then calls pdch_baked_off() for the final state message.
static inline size_t pdch_baked_off(PDCurHost *h, uint8_t *out) { if (h->overlay != PDCH_ARMED) return 0; h->overlay = PDCH_ON; return pdch_state(h, 1, 0, out); }
// Aux channel lost / epoch reset: the baked cursor must be on again at once. Returns the action required.
static inline int pdch_aux_down(PDCurHost *h) { int was = h->overlay; h->overlay = PDCH_OFF; h->havePos = 0; h->lshape = 0; return was == PDCH_ON || was == PDCH_ARMED ? PDCH_A_BAKE_ON : PDCH_A_NONE; }
// Epoch change while the overlay is on: iPad hides it until re-armed; baked cursor back on first (no cursor-less gap).
static inline int pdch_geometry_change(PDCurHost *h) { int a = h->overlay == PDCH_ON ? PDCH_A_BAKE_ON : PDCH_A_NONE; pdch_new_epoch(h); return a; }
#endif
