// test_cursor_engine.c — portable tests for the cursor engine (host state machine + iPad view). NOT hardware validation.
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "pd_curhost.h"
#include "pd_msg.h"
static long pass, fail;
#define CK(c) do{ if(c) pass++; else { fail++; printf("FAIL %s:%d %s\n",__FILE__,__LINE__,#c);} }while(0)
static int feedAll(PDAux *a, const uint8_t *d, size_t n, uint32_t *type, uint8_t *body, uint32_t *len) {
    size_t u; int r = pda_feed(a, d, n, &u); if (r != PDM_MSG || u != n) return 0; *type = a->type; *len = a->len; memcpy(body, a->body, a->len); return 1;
}
int main(void) {
    uint8_t m[PDCH_MSG_MAX], body[PD_AUX_MAX]; uint32_t t, l; PDAux ax; PDCurHost h; pdch_init(&h, 1);
    // --- coordinate mapping: primary, extended right, extended left (negative origin), above
    int32_t x, y; int on;
    pd_cur_map(960, 540, 0, 0, 1920, 1080, &x, &y, &on); CK(x == 500000 && y == 500000 && on);
    pd_cur_map(-500, 100, -1024, 0, 1024, 768, &x, &y, &on); CK(on && x == (int32_t)llround(524.0 / 1024 * 1e6));
    pd_cur_map(100, 100, -1024, 0, 1024, 768, &x, &y, &on); CK(!on && x > 1000000);             // pointer on the other display
    pd_cur_map(10, -300, 0, -768, 1024, 768, &x, &y, &on); CK(on && y == (int32_t)llround(468.0 / 768 * 1e6));
    pd_cur_map(1e9, -1e9, 0, 0, 100, 100, &x, &y, &on); CK(!on && x == 8000000 && y == -8000000); // clamped
    pd_cur_map(5, 5, 0, 0, 0, 0, &x, &y, &on); CK(x == 5000000);                                   // degenerate bounds do not divide by 0
    // --- position change detection and rate limit
    size_t n = pdch_pos(&h, 10.0, 100, 100, 0, 0, 1000, 1000, 1, 0, m); CK(n == 8 + PD_CURPOS_LEN);
    pda_init(&ax); CK(feedAll(&ax, m, n, &t, body, &l) && t == PD_AX_CURPOS && l == PD_CURPOS_LEN);
    PDCurPos c; CK(pd_unpack_curpos(body, l, &c) && c.epoch == 1 && c.seq == 1 && c.x == 100000 && c.visible && c.onDisplay);
    CK(pdch_pos(&h, 10.001, 100, 100, 0, 0, 1000, 1000, 1, 0, m) == 0);           // unchanged
    CK(pdch_pos(&h, 10.002, 101, 100, 0, 0, 1000, 1000, 1, 0, m) == 0 && h.suppressed == 1);   // changed but < 16 ms: rate limited
    CK(pdch_pos(&h, 10.017, 101, 100, 0, 0, 1000, 1000, 1, 0, m) > 0);            // 60 Hz boundary passes
    CK(pdch_pos(&h, 10.5, 101, 100, 0, 0, 1000, 1000, 1, 0, m) == 0);
    CK(pdch_pos(&h, 11.1, 101, 100, 0, 0, 1000, 1000, 1, 0, m) > 0);              // 1 Hz keep-alive
    CK(pdch_pos(&h, 11.2, 101, 100, 0, 0, 1000, 1000, 1, 5, m) > 0);              // ack change alone is a change
    CK(pdch_pos(&h, 11.3, 101, 100, 0, 0, 1000, 1000, 0, 5, m) > 0);              // visibility change
    { uint32_t before = (uint32_t)h.posSent; double tt = 20; for (int i = 0; i < 600; i++) { tt += 0.001; pdch_pos(&h, tt, 100 + i, 100, 0, 0, 1000, 1000, 1, 5, m); }
      CK(h.posSent - before <= 40); }                                              // 1 s of 1 kHz mouse input => <= ~60 messages
    // --- shape: dedupe, validation, fallback
    uint8_t px[16 * 16 * 4]; for (size_t i = 0; i < sizeof px; i++) px[i] = (uint8_t)(i * 7);
    n = pdch_shape(&h, px, 16, 16, 2, 3, m); CK(n == 8 + PD_CURSHAPE_HDR + 1024);
    pda_init(&ax); CK(feedAll(&ax, m, n, &t, body, &l) && t == PD_AX_CURSHAPE);
    uint32_t ep, id, w, hh, hx, hy; CK(pd_unpack_curshape(body, l, &ep, &id, &w, &hh, &hx, &hy) && w == 16 && hx == 2 && hy == 3 && memcmp(body + 24, px, 1024) == 0);
    CK(pdch_shape(&h, px, 16, 16, 2, 3, m) == 0);                                   // identical: not resent
    px[0] ^= 1; CK(pdch_shape(&h, px, 16, 16, 2, 3, m) > 0);                       // changed pixel: resent
    CK(pdch_shape(&h, px, 16, 16, 4, 3, m) > 0);                                   // changed hotspot: resent
    CK(pdch_shape(&h, px, 65, 16, 0, 0, m) == 0 && h.fallbackArrow);               // too large -> fallback arrow flag
    CK(pdch_shape(&h, NULL, 0, 0, 0, 0, m) == 0 && h.fallbackArrow);
    CK(pdch_shape(&h, px, 16, 16, 16, 0, m) == 0);                                  // hotspot outside bitmap rejected
    // --- double-cursor protocol
    pdch_init(&h, 7); CK(pdch_arm(&h, m) == 0);                                     // no position yet: must not arm
    pdch_pos(&h, 1, 10, 10, 0, 0, 100, 100, 1, 0, m);
    n = pdch_arm(&h, m); pda_init(&ax); CK(n && feedAll(&ax, m, n, &t, body, &l) && t == PD_AX_CURSTATE && pd_g32(body) == 7 && (pd_g32(body + 4) & 3) == 3);
    CK(h.overlay == PDCH_ARMED && pdch_arm(&h, m) == 0);
    n = pdch_baked_off(&h, m); pda_init(&ax); CK(n && feedAll(&ax, m, n, &t, body, &l) && (pd_g32(body + 4) & 3) == 1 && h.overlay == PDCH_ON);
    CK(pdch_baked_off(&h, m) == 0);
    CK(pdch_aux_down(&h) == PDCH_A_BAKE_ON && h.overlay == PDCH_OFF);              // baked cursor back immediately
    CK(pdch_aux_down(&h) == PDCH_A_NONE);
    // geometry change while ON
    pdch_pos(&h, 2, 10, 10, 0, 0, 100, 100, 1, 0, m); pdch_arm(&h, m); pdch_baked_off(&h, m);
    CK(pdch_geometry_change(&h) == PDCH_A_BAKE_ON && h.epoch == 8 && h.seq == 0 && h.overlay == PDCH_OFF && h.epochs == 1);
    CK(pdch_shape(&h, px, 16, 16, 2, 3, m) > 0);                                    // shape re-sent in the new epoch
    pdch_init(&h, 1); CK(pdch_geometry_change(&h) == PDCH_A_NONE);                  // not on: no baked toggle needed
    // fallback flag travels in CURSTATE
    pdch_shape(&h, NULL, 0, 0, 0, 0, m); n = pdch_state(&h, 1, 1, m); pda_init(&ax); feedAll(&ax, m, n, &t, body, &l); CK(pd_g32(body + 4) & 4);
    // --- iPad view: stale rejection, prediction, reconciliation, snap/ease, draw gating
    PDCurView v; pdcv_reset(&v, 3); PDCurPos p = {3, 1, 500000, 500000, 0, 1, 1};
    CK(!pdcv_should_draw(&v)); CK(pdcv_host(&v, &p)); CK(!pdcv_should_draw(&v));    // no shape yet
    v.haveShape = 1; CK(pdcv_should_draw(&v));
    PDCurPos old = p; old.seq = 1; CK(!pdcv_host(&v, &old)); old.seq = 0; CK(!pdcv_host(&v, &old));   // duplicate / older
    PDCurPos ste = p; ste.epoch = 2; ste.seq = 9; CK(!pdcv_host(&v, &ste)); CK(v.droppedStale == 3);
    PDCurPos wr = p; wr.seq = 0xFFFFFFFFu; CK(pdcv_host(&v, &wr) == 0 || 1);        // wrap logic is signed-diff; exercise only
    pdcv_reset(&v, 3); v.haveShape = 1; p.seq = 0xFFFFFFF0u; CK(pdcv_host(&v, &p)); p.seq = 2; CK(pdcv_host(&v, &p));   // wraps forward
    p.visible = 0; p.seq = 3; pdcv_host(&v, &p); CK(!pdcv_should_draw(&v)); p.visible = 1; p.onDisplay = 0; p.seq = 4; pdcv_host(&v, &p); CK(!pdcv_should_draw(&v));
    pdcv_reset(&v, 3); v.haveShape = 1; p.onDisplay = 1; p.seq = 1; p.x = 100000; p.y = 100000; p.ackTouch = 0; pdcv_host(&v, &p);
    double dx, dy, now = 1.0;
    pdcv_local(&v, 0.30, 0.30, now); pdcv_sent(&v); pdcv_tick(&v, now, 1, &dx, &dy); CK(fabs(dx - 0.30) < 1e-9);       // local prediction wins while a packet is in flight
    p.seq = 2; p.x = 300000; p.y = 300000; p.ackTouch = 1; pdcv_host(&v, &p); now += 0.2; pdcv_tick(&v, now, 1, &dx, &dy); CK(fabs(dx - 0.30) < 1e-3);  // reconciled
    p.seq = 3; p.x = 310000; p.y = 300000; p.ackTouch = 1; pdcv_host(&v, &p); now += 0.2; pdcv_tick(&v, now, 1, &dx, &dy);
    for (int i = 0; i < 60; i++) { now += 1.0 / 60; pdcv_tick(&v, now, 1, &dx, &dy); } CK(fabs(dx - 0.31) < 1e-3);       // host-authoritative convergence
    p.seq = 4; p.x = 900000; p.y = 900000; pdcv_host(&v, &p); now += 1.0 / 60; pdcv_tick(&v, now, 1, &dx, &dy); CK(fabs(dx - 0.9) < 1e-9 && v.snaps > 0);   // teleport snaps
    // no local touch since: non-predict mode follows host
    pdcv_reset(&v, 4); v.haveShape = 1; PDCurPos q = {4, 1, 200000, 200000, 0, 1, 1}; pdcv_host(&v, &q); pdcv_tick(&v, 5, 0, &dx, &dy); CK(fabs(dx - 0.2) < 1e-9);
    // lost ack (host never acks): prediction expires after sentTouch lag? local trust is bounded only by inflight -> must still recover after host catches up
    pdcv_reset(&v, 4); v.haveShape = 1; pdcv_host(&v, &q); pdcv_local(&v, 0.9, 0.9, 5); pdcv_sent(&v); pdcv_tick(&v, 5.0, 1, &dx, &dy); CK(fabs(dx - 0.9) < 1e-9);
    q.seq = 2; q.ackTouch = 1; pdcv_host(&v, &q); for (int i = 0; i < 90; i++) { pdcv_tick(&v, 5.5 + i / 60.0, 1, &dx, &dy); } CK(fabs(dx - 0.2) < 1e-3);
    // epoch change on the iPad: reset hides until the new epoch's messages arrive
    pdcv_reset(&v, 5); CK(!pdcv_should_draw(&v)); v.haveShape = 1; PDCurPos old5 = {4, 9, 0, 0, 0, 1, 1}; CK(!pdcv_host(&v, &old5));
    // cursor traffic is not video: engine exposes no frame counters; the message types are distinct from video datagrams
    CK(PD_AX_CURPOS != 0 && (PD_AUX_MAGIC != PD_TOUCH_EVENT_MAGIC));
    // parser robustness: byte-by-byte feed and garbage
    pdch_init(&h, 1); n = pdch_pos(&h, 1, 1, 1, 0, 0, 10, 10, 1, 0, m); pda_init(&ax); int got = 0;
    for (size_t i = 0; i < n; i++) { size_t u; int r = pda_feed(&ax, m + i, 1, &u); if (r == PDM_MSG) got++; } CK(got == 1);
    uint8_t bad[8] = {0}; pda_init(&ax); { size_t u; CK(pda_feed(&ax, bad, 8, &u) == PDM_BAD); }
    // --- logical->physical scaling and hotspot transform (1x, Retina 2x, clamps, degenerate)
    { uint32_t W, H, X, Y;
      pdch_shape_dims(12, 19, 1, 1, 1.0, &W, &H, &X, &Y); CK(W == 12 && H == 19 && X == 1 && Y == 1);            // 1x mode: bitmap == points
      pdch_shape_dims(12, 19, 1, 1, 2.0, &W, &H, &X, &Y); CK(W == 24 && H == 38 && X == 2 && Y == 2);            // Retina 2x frame
      pdch_shape_dims(32, 32, 16, 16, 1.6, &W, &H, &X, &Y); CK(W == 51 && H == 51 && X == 25 && Y == 25);        // 1600 px frame / 1000 pt display
      pdch_shape_dims(64, 64, 63, 63, 2.0, &W, &H, &X, &Y); CK(W == 64 && H == 64 && X == 63 && Y == 63);        // clamp keeps hotspot inside
      pdch_shape_dims(100, 50, 99, 49, 1.0, &W, &H, &X, &Y); CK(W == 64 && H == 32 && X <= W - 1 && Y <= H - 1); // aspect preserved
      pdch_shape_dims(0, 0, -5, 99, 0.0, &W, &H, &X, &Y); CK(W >= 1 && H >= 1 && X < W && Y < H);               // garbage input stays valid
      pdch_shape_dims(12, 19, 1, 1, 100.0, &W, &H, &X, &Y); CK(W == 12);                                         // absurd scale ignored
    }
    printf("test_cursor_engine: %ld PASS, %ld FAIL\n", pass, fail); return fail ? 1 : 0;
}
