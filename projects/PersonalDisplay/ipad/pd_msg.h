// pd_msg.h — PersonalDisplay v0.9.1 incremental, bounds-checked stream parsers (plain C99). Shared (identical copies).
//   PDCtl : TCP control messages  {u32 type, u32 len, u32 a, u32 b} + len bytes   (len <= maxLen, else PDM_BAD)
//   PDAux : aux channel messages  {u32 PD_AUX_MAGIC, u16 type, u16 len} + len bytes (len <= PD_AUX_MAX, bad magic => PDM_BAD)
//   PDTch : 24-byte touch packets {EVENT, type, x, y, dx, dy}; validates ranges
// Feed arbitrary byte fragments; the parser never reads past its buffers, never allocates more than maxLen, and reports
// malformed input as PDM_BAD (caller closes the session). Fixed internal storage: no malloc.
#ifndef PD_MSG_H
#define PD_MSG_H
#include "pd_proto.h"
#define PDM_NEED 0
#define PDM_MSG  1
#define PDM_BAD  (-1)
#define PDM_BODY_MAX 4096u
typedef struct { uint8_t h[16]; size_t hgot, got; uint32_t type, len, a, b; int stage; size_t maxLen; uint8_t body[PDM_BODY_MAX]; } PDCtl;
static inline void pdc_init(PDCtl *p, size_t maxLen) { memset(p, 0, sizeof *p); p->maxLen = maxLen > PDM_BODY_MAX ? PDM_BODY_MAX : maxLen; }
// Consumes from [d, d+n). *used = bytes consumed. Returns PDM_MSG when a full message is in p->type/len/a/b/body.
static inline int pdc_feed(PDCtl *p, const uint8_t *d, size_t n, size_t *used) {
    size_t u = 0;
    while (u < n || (p->stage == 1 && p->got == p->len)) {
        if (p->stage == 0) {
            size_t t = 16 - p->hgot; if (t > n - u) t = n - u; memcpy(p->h + p->hgot, d + u, t); p->hgot += t; u += t;
            if (p->hgot < 16) break;
            p->type = pd_g32(p->h); p->len = pd_g32(p->h + 4); p->a = pd_g32(p->h + 8); p->b = pd_g32(p->h + 12); p->hgot = 0; p->got = 0;
            if (p->len > p->maxLen) { *used = u; return PDM_BAD; }
            p->stage = 1;
        }
        if (p->stage == 1) {
            size_t t = p->len - p->got; if (t > n - u) t = n - u; memcpy(p->body + p->got, d + u, t); p->got += t; u += t;
            if (p->got == p->len) { p->stage = 0; *used = u; return PDM_MSG; }
            break;
        }
    }
    *used = u; return PDM_NEED;
}
typedef struct { uint8_t h[8]; size_t hgot, got; uint32_t type, len; int stage; uint8_t body[PD_AUX_MAX]; } PDAux;
static inline void pda_init(PDAux *p) { memset(p, 0, sizeof *p); }
static inline int pda_feed(PDAux *p, const uint8_t *d, size_t n, size_t *used) {
    size_t u = 0;
    while (u < n || (p->stage == 1 && p->got == p->len)) {
        if (p->stage == 0) {
            size_t t = 8 - p->hgot; if (t > n - u) t = n - u; memcpy(p->h + p->hgot, d + u, t); p->hgot += t; u += t;
            if (p->hgot < 8) break;
            if (pd_g32(p->h) != PD_AUX_MAGIC) { *used = u; return PDM_BAD; }
            p->type = pd_g16(p->h + 4); p->len = pd_g16(p->h + 6); p->hgot = 0; p->got = 0;
            if (p->len > PD_AUX_MAX) { *used = u; return PDM_BAD; }
            p->stage = 1;
        }
        if (p->stage == 1) {
            size_t t = p->len - p->got; if (t > n - u) t = n - u; memcpy(p->body + p->got, d + u, t); p->got += t; u += t;
            if (p->got == p->len) { p->stage = 0; *used = u; return PDM_MSG; }
            break;
        }
    }
    *used = u; return PDM_NEED;
}
#define PD_TOUCH_EVENT_MAGIC 0x50444937u
typedef struct { uint8_t b[24]; size_t got; uint32_t type, x, y; int32_t dx, dy; } PDTch;
static inline void pdt_init(PDTch *p) { memset(p, 0, sizeof *p); }
static inline int pdt_feed(PDTch *p, const uint8_t *d, size_t n, size_t *used) {
    size_t t = 24 - p->got; if (t > n) t = n; memcpy(p->b + p->got, d, t); p->got += t; *used = t;
    if (p->got < 24) return PDM_NEED;
    p->got = 0;
    p->type = pd_g32(p->b + 4); p->x = pd_g32(p->b + 8); p->y = pd_g32(p->b + 12); p->dx = (int32_t)pd_g32(p->b + 16); p->dy = (int32_t)pd_g32(p->b + 20);
    if (pd_g32(p->b) != PD_TOUCH_EVENT_MAGIC || p->type < 1 || p->type > PD_TOUCH_HEARTBEAT || p->x > 1000000u || p->y > 1000000u || p->dx < -4096 || p->dx > 4096 || p->dy < -4096 || p->dy > 4096) return PDM_BAD;
    return PDM_MSG;
}
#endif
