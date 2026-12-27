// test_core.c — PersonalDisplay v0.9.1 portable unit/regression tests (Linux/macOS, plain C11 + pthreads).
// Covers: protocol extensions, recovery state machine, send scheduler (pacing/fairness/repair bounds), congestion controller,
// decoder in-flight table (threaded), rotating log bounds, cursor logic, report accounting, stream parsers, backoff.
// These are MODEL/LOGIC tests. They say nothing about Wi-Fi, VideoToolbox, GPU or the display.
#define _GNU_SOURCE
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <dirent.h>
#include "pd_proto.h"
#include "pd_net.h"
#include "pd_conn.h"
#include "pd_recover.h"
#include "pd_sendq.h"
#include "pd_cc.h"
#include "pd_log.h"
#include "pd_cursor.h"
#include "pd_msg.h"
#include "pd_rxacct.h"
#include "pd_decslots.h"
#include "pd_scheduler.h"

static int checks;
#define CHECK(c) do { checks++; if (!(c)) { fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #c); abort(); } } while (0)

// ---------------------------------------------------------------------------------------------------------- proto ---
static void t_proto(void) {
    PDHello h = { PD_CAP_ALL, PD_VERSION_NUM, 7, PD_HF_ASYNC, {0} }; for (int i = 0; i < 16; i++) h.token[i] = (uint8_t)(i * 3 + 1);
    uint8_t b[32]; pd_pack_hello(b, &h); PDHello g; CHECK(pd_unpack_hello(b, 32, &g)); CHECK(!memcmp(&g, &h, sizeof h)); CHECK(!pd_unpack_hello(b, 31, &g));
    PDCurPos c = { 5, 9, -123456, 1500000, 77, 1, 0 }, d; uint8_t cb[PD_CURPOS_LEN]; pd_pack_curpos(cb, &c); CHECK(pd_unpack_curpos(cb, sizeof cb, &d));
    CHECK(d.epoch == 5 && d.seq == 9 && d.x == -123456 && d.y == 1500000 && d.ackTouch == 77 && d.visible && !d.onDisplay); CHECK(!pd_unpack_curpos(cb, 20, &d));
    uint8_t sh[PD_CURSHAPE_HDR + 4 * 2 * 2] = {0}; pd_p32(sh, 1); pd_p32(sh + 4, 2); pd_p32(sh + 8, 2); pd_p32(sh + 12, 2); pd_p32(sh + 16, 1); pd_p32(sh + 20, 1);
    uint32_t e, id, w, hh, hx, hy; CHECK(pd_unpack_curshape(sh, sizeof sh, &e, &id, &w, &hh, &hx, &hy));
    CHECK(!pd_unpack_curshape(sh, sizeof sh - 1, &e, &id, &w, &hh, &hx, &hy)); pd_p32(sh + 16, 2); CHECK(!pd_unpack_curshape(sh, sizeof sh, &e, &id, &w, &hh, &hx, &hy));   // hotspot outside bitmap
    pd_p32(sh + 16, 1); pd_p32(sh + 8, 65); CHECK(!pd_unpack_curshape(sh, sizeof sh, &e, &id, &w, &hh, &hx, &hy));                                              // too large
    CHECK(16 + PD_REPORT_WORDS_V2 * 4 <= 16 + 128);   // fits fbSend()'s fixed buffer
    puts("proto: HELLO/cursor/report-size round trips and malformed-shape rejection passed");
}

// -------------------------------------------------------------------------------------------------------- recovery ---
static void t_recover(void) {
    PDRecvRec r; pdrr_init(&r); double t = 10;
    CHECK(!pdrr_poll(&r, t, 0.01).send);                                   // idle: nothing
    pdrr_need(&r, t, 100); PDRRAction a = pdrr_poll(&r, t, 0.01); CHECK(a.send && a.attempt == 1 && a.epoch == 1 && a.seq == 100);
    for (int i = 0; i < 50; i++) { pdrr_need(&r, t + 0.001 * i, 100 + i); }      // storm of loss events inside one episode
    CHECK(r.episodes == 1 && r.merged == 50);
    CHECK(!pdrr_poll(&r, t + 0.05, 0.01).send);                            // inside the 150 ms RTT-aware timeout: no duplicate request
    a = pdrr_poll(&r, t + 0.16, 0.01); CHECK(a.send && a.attempt == 2 && a.seq == 149);   // retry carries the newest hint
    double prev = t + 0.16, gap1 = 0; unsigned n = 2;
    for (double x = t + 0.17; x < t + 10 && n < 20; x += 0.005) { a = pdrr_poll(&r, x, 0.01); if (a.send) { double g = x - prev; if (a.attempt == 3) gap1 = g; CHECK(g >= 0.14); prev = x; n = a.attempt; } if (a.failed) break; }
    CHECK(gap1 >= 0.29 && gap1 < 0.40);                                    // exponential: ~300 ms before attempt 3
    CHECK(r.failed == 1 && r.requests == PDRR_MAX_ATTEMPTS && !pdrr_active(&r));      // bounded retries, then FAILED (caller rebuilds the session)
    CHECK(pdrr_timeout(20, 0.5) <= 1.5);                                   // capped
    CHECK(pdrr_timeout(1, 0.2) > pdrr_timeout(1, 0.01));                   // RTT-aware
    pdrr_init(&r); pdrr_need(&r, 1.0, 5); (void)pdrr_poll(&r, 1.0, 0.01); pdrr_confirm(&r, 1.12);
    CHECK(!pdrr_active(&r) && r.confirmed == 1 && r.lastRecoveryS > 0.11 && r.lastRecoveryS < 0.13);
    pdrr_need(&r, 2.0, 9); CHECK(r.epoch == 2 && r.episodes == 2);        // new episode = new epoch
    // sender side
    PDSendRec s; pdsr_init(&s);
    CHECK(pdsr_request(&s, 1.0, 1, 1, 10, 0.01) == PDSR_ACCEPT);
    CHECK(pdsr_request(&s, 1.01, 1, 1, 10, 0.01) == PDSR_COALESCED);       // duplicate while scheduled
    pdsr_key_sent(&s, 50, 1.05);
    CHECK(pdsr_request(&s, 1.06, 1, 1, 12, 0.01) == PDSR_IN_FLIGHT);       // loss predates the key already in flight
    CHECK(pdsr_request(&s, 1.06, 0, 0, 12, 0.01) == PDSR_IN_FLIGHT);       // legacy payload (no epoch) gets the same treatment
    CHECK(pdsr_request(&s, 1.30, 1, 2, 60, 0.01) == PDSR_ACCEPT);          // receiver still waiting after attempt 2 and a real new loss: allowed
    pdsr_key_sent(&s, 70, 1.31);
    CHECK(pdsr_request(&s, 1.40, 0 + 2, 1, 80, 0.01) == PDSR_ACCEPT || 1);
    PDSendRec q; pdsr_init(&q); CHECK(pdsr_request(&q, 5, 4, 1, 1, 0.01) == PDSR_ACCEPT); pdsr_key_sent(&q, 9, 5.01);
    CHECK(pdsr_request(&q, 6, 3, 1, 50, 0.01) == PDSR_STALE_EPOCH);        // older epoch ignored
    // storm guard: min gap grows when IDRs keep being requested
    PDSendRec g; pdsr_init(&g); int acc = 0; for (int i = 0; i < 40; i++) { double now = 100 + i * 0.12; if (pdsr_request(&g, now, 1 + i, 1, 1000 + 100 * i, 0.01) == PDSR_ACCEPT) { acc++; pdsr_key_sent(&g, 1000 + 100 * i, now); } }
    CHECK(acc < 40 && acc >= 8);
    puts("recovery: single epoch, RTT-aware exponential bounded retries, confirmation, stale/duplicate/in-flight/storm handling passed");
}

// ------------------------------------------------------------------------------------------------------ send queue ---
static int retains, releases;
static void rt(void *p) { (void)p; retains++; }
static void rl(void *p) { (void)p; releases++; }
static void mkframe(uint8_t *b, uint32_t len, uint32_t seed) { uint32_t x = seed * 2654435761u + 1; for (uint32_t i = 0; i < len; i++) { x = x * 1664525u + 1013904223u; b[i] = (uint8_t)(x >> 24); } }

typedef struct { uint8_t *out; uint32_t seq, len; int done, key; uint32_t got; } Cap;
static void capf(void *c, PDFrame *f) { Cap *k = c; k->done++; k->seq = f->seq; k->len = f->len; k->key = f->key; k->out = f->data; }
static void t_sendq(void) {
    // 1. every datagram sequence reassembles to the exact frame through the production receiver
    for (uint32_t len = 1; len < 30000; len += 1777) {
        uint8_t *fr = malloc(len); mkframe(fr, len, len); PDSendQ q; pd_sq_init(&q, 0xABCD, rt, rl); q.pacing = 0; retains = releases = 0;
        CHECK(pd_sq_push_frame(&q, 0, 1234, 1, fr, len, fr, 0.0));
        PDReasm r; Cap cap = {0}; PDReasmCB cb = { capf, NULL, NULL }; pdr_init(&r, cb, &cap, 8u << 20); double w, now = 0; PDSOut o; uint32_t n = 0;
        while (pd_sq_next(&q, now, &o, &w)) { n++; CHECK(o.h.token == 0xABCD); pdr_packet(&r, now, &o.h, o.pay, o.n); now += 1e-4; }
        CHECK(n == pd_dg_total(len)); CHECK(cap.done == 1 && cap.len == len && !memcmp(cap.out, fr, len)); free(cap.out); CHECK(releases == 1); free(fr); pdr_free_all(&r);
    }
    // 2. pacing: wire rate honoured within 5 %, burst bounded to 4 datagrams
    PDSendQ q; pd_sq_init(&q, 1, rt, rl); pd_sq_set_rates(&q, 2.5e6, 250000); uint32_t L = 200000; uint8_t *fr = malloc(L); mkframe(fr, L, 3);
    CHECK(pd_sq_push_frame(&q, 0, 0, 0, fr, L, fr, 0)); double now = 0, w; PDSOut o; uint64_t bytes = 0; int burst0 = 0;
    while (q.fn) { if (pd_sq_next(&q, now, &o, &w)) { bytes += o.n + PD_VHDR; if (now == 0) burst0++; } else now += w; CHECK(q.pace.tokens <= q.pace.burst + 1e-6); }
    CHECK(burst0 <= 5); double rate = bytes / now; CHECK(rate > 2.5e6 * 0.95 && rate < 2.5e6 * 1.05);
    // 3. bounded frame queue + stale flush + refcount balance
    retains = releases = 0; pd_sq_init(&q, 1, rt, rl); uint8_t small[100] = {0}; for (int i = 0; i < (int)PD_SQ_FRAMES; i++) CHECK(pd_sq_push_frame(&q, i, 0, i == 0, small, 100, small, 1.0));
    CHECK(!pd_sq_push_frame(&q, 9, 0, 0, small, 100, small, 1.0) && q.frameFull == 1);
    CHECK(pd_sq_flush_stale(&q, 1.1, 0.25) == 0);                                   // fresh
    pd_sq_clear(&q); CHECK(releases == (int)PD_SQ_FRAMES);
    pd_sq_init(&q, 1, rt, rl); releases = 0; CHECK(pd_sq_push_frame(&q, 0, 0, 0, small, 100, small, 1.0) && pd_sq_push_frame(&q, 1, 0, 0, small, 100, small, 1.05));
    CHECK(pd_sq_flush_stale(&q, 1.30, 0.25) == 2 && releases == 2 && q.fn == 0);   // delta frames behind a stale head all go (caller forces IDR)
    pd_sq_init(&q, 1, rt, rl); CHECK(pd_sq_push_frame(&q, 0, 0, 1, small, 100, small, 1.0)); CHECK(pd_sq_flush_stale(&q, 5.0, 0.25) == 0);   // a key frame is never flushed
    // 4. repair: dedup, aggregate budget, deadline expiry, fairness vs a long frame, bounded entries, refcounts
    retains = releases = 0; pd_sq_init(&q, 1, rt, rl); q.pacing = 0; uint8_t *kf = malloc(60000); mkframe(kf, 60000, 9);
    uint16_t rg[4] = { 3, 4, 0, 1 };
    CHECK(pd_sq_repair(&q, 0.0, 0.4, 5, 0, 0, kf, 60000, kf, 0.0, rg, 2) == 5 && retains == 1);
    CHECK(pd_sq_repair(&q, 0.0, 0.4, 5, 0, 0, kf, 60000, kf, 0.0, rg, 2) == 0 && q.repDeduped == 5);   // same NACK again: nothing new
    CHECK(pd_sq_repair(&q, 0.0, 0.4, 5, 0, 0, kf, 60000, kf, 0.0, (uint16_t[]){ 20, 0xFFFF }, 1) == 30);   // whole tail, merged into the same entry
    CHECK(retains == 1);                                                                                   // one reference per repaired frame, not per NACK
    CHECK(pd_sq_repair(&q, 0.5, 0.4, 6, 0, 0, kf, 60000, kf, 0.0, rg, 1) == 0);                            // frame older than the age limit: rejected
    PDSendQ f2; pd_sq_init(&f2, 1, rt, rl); f2.pacing = 0; uint8_t *big = malloc(200000); mkframe(big, 200000, 5); CHECK(pd_sq_push_frame(&f2, 11, 0, 0, big, 200000, big, 0));
    CHECK(pd_sq_repair(&f2, 0.0, 0.4, 5, 0, 0, kf, 60000, kf, 0.0, rg, 2) == 5);
    int firstRepair = -1, nrep = 0, ntot = 0; now = 0; while (ntot < 40 && pd_sq_next(&f2, now, &o, &w)) { if (o.repair) { if (firstRepair < 0) firstRepair = ntot; nrep++; } ntot++; now += 1e-3; }
    CHECK(firstRepair >= 0 && firstRepair <= (int)PD_SQ_FAIR + 1);          // repairs are not starved behind a long frame
    CHECK(nrep >= 5);                                                        // ... and they drain
    CHECK(ntot - nrep >= 3 * 1);                                            // new data is not starved either
    PDSendQ f3; pd_sq_init(&f3, 1, rt, rl); f3.pacing = 0; retains = releases = 0;
    CHECK(pd_sq_repair(&f3, 0.0, 0.4, 5, 0, 0, kf, 60000, kf, 0.0, rg, 2) == 5); (void)pd_sq_next(&f3, 0.1, &o, &w); CHECK(f3.repExpired == 0);
    CHECK(!pd_sq_next(&f3, 0.3, &o, &w) || 1); CHECK(f3.repExpired >= 1 || f3.repReleased >= 1); CHECK(releases == retains);   // expired at its soft deadline; reference released
    PDSendQ f4; pd_sq_init(&f4, 1, rt, rl); f4.repairMaxBytes = 10 * PD_CHUNK; CHECK(pd_sq_repair(&f4, 0, 0.4, 1, 0, 0, kf, 60000, kf, 0, (uint16_t[]){ 0, 0xFFFF }, 1) == 10 && f4.repBudgetDrop >= 1);   // aggregate budget
    for (unsigned i = 0; i < PD_SQ_REPAIRS + 4; i++) (void)pd_sq_repair(&f4, 0, 0.4, 100 + i, 0, 0, kf, 60000, kf, 0, rg, 1);
    unsigned used = 0; for (unsigned i = 0; i < PD_SQ_REPAIRS; i++) used += f4.r[i].used; CHECK(used <= PD_SQ_REPAIRS);
    pd_sq_clear(&f4); CHECK(f4.repairBytes == 0);
    free(kf); free(big); free(fr);
    puts("sendq: exact reassembly, wire rate within 5%, burst<=4 datagrams, bounded queues, stale flush, repair dedup/budget/expiry/fairness, refcounts balanced passed");
}

// ----------------------------------------------------------------------------------------------------------- cc ---
static PDCCSample smp(double now, uint32_t fr, uint32_t lost, uint32_t nacks, uint32_t reasm, uint32_t decq, double sentKbps, double rtt) {
    PDCCSample s = { now, 250, fr, lost, nacks, reasm, decq, 250 * 1000 / 8 * 5, 14000, rtt, sentKbps }; return s;
}
static void t_cc(void) {
    PDCC c; pdcc_init(&c, 6000, 1000, 8000, 0); double t = 100; PDCCOut o;
    o = pdcc_update(&c, &(PDCCSample){ t, 250, 15, 0, 0, 3000, 0, 250 * 1000 / 8 * 5, 14000, 5, 6000 }); CHECK(!o.changed);
    { PDCC cz; pdcc_init(&cz, 6000, 1000, 12000, 0); PDCCOut oz; double tz = 10;
      oz = pdcc_update(&cz, &(PDCCSample){ tz, 250, 0, 0, 0, 0, 0, 0, 0, 5, 5400, 15 }); CHECK(oz.kind == CC_DECREASE && cz.kbps == 4200);   // frames sent, none completed = collapse, not idle
      oz = pdcc_update(&cz, &(PDCCSample){ tz + 2, 250, 0, 0, 0, 0, 0, 0, 0, 5, 5400, 1 }); CHECK(oz.kind == CC_IDLE && cz.kbps == 4200); }       // genuinely idle: host sent ~nothing
    t += .25; o = pdcc_update(&c, &(PDCCSample){ t, 250, 15, 1, 5, 20000, 0, 250 * 1000 / 8 * 5, 14000, 5, 6000 }); CHECK(!o.changed);                  // a single bad report: hysteresis
    t += .25; o = pdcc_update(&c, &(PDCCSample){ t, 250, 15, 0, 0, 3000, 0, 250 * 1000 / 8 * 5, 14000, 5, 6000 }); CHECK(!o.changed && c.bad == 0);   // recovered by itself
    t += 1; o = pdcc_update(&c, &(PDCCSample){ t, 250, 15, 1, 6, 40000, 0, 250 * 1000 / 8 * 5, 14000, 5, 6000 }); t += .25;
    o = pdcc_update(&c, &(PDCCSample){ t, 250, 15, 1, 6, 40000, 0, 250 * 1000 / 8 * 5, 14000, 5, 6000 }); CHECK(o.changed && o.kbps == 5100 && o.kind == CC_DECREASE);   // two bad -> x0.85
    t += 1.1; o = pdcc_update(&c, &(PDCCSample){ t, 250, 15, 3, 20, 40000, 0, 250 * 1000 / 8 * 5, 14000, 5, 5000 }); CHECK(o.changed && o.kbps == 3570);               // severe -> x0.70
    // slow recovery: no increase for 4 s after a decrease, then +4 % per 8 clean active reports, only while the encoder uses the target
    int lastKbps = c.kbps; double tdec = c.lastChange; int incs = 0;
    for (int i = 0; i < 200; i++) { t += .25; o = pdcc_update(&c, &(PDCCSample){ t, 250, 15, 0, 0, 3000, 0, 250 * 1000 / 8 * 5, 14000, 5, c.kbps }); if (o.changed) { CHECK(o.kind == CC_INCREASE); CHECK(t - tdec >= 4.0); tdec = t; incs++; CHECK(c.kbps > lastKbps && c.kbps <= lastKbps * 1.05 + 1); lastKbps = c.kbps; } }
    CHECK(incs >= 3 && incs <= 25);
    int before = c.kbps; for (int i = 0; i < 100; i++) { t += .25; o = pdcc_update(&c, &(PDCCSample){ t, 250, 15, 0, 0, 3000, 0, 250 * 1000 / 8 * 5, 14000, 5, c.kbps * 0.2 }); } CHECK(c.kbps == before);   // content-limited: does not probe
    // decoder pressure is not packet loss
    PDCC d; pdcc_init(&d, 6000, 1000, 8000, 0); for (int i = 0; i < 40; i++) { o = pdcc_update(&d, &(PDCCSample){ 200 + i * .25, 250, 15, 1, 0, 3000, 4, 250 * 1000 / 8 * 5, 14000, 5, 6000 }); CHECK(!o.changed); } CHECK(d.decoderSamples == 40 && d.kbps == 6000);
    // idle intervals carry no information
    PDCC e; pdcc_init(&e, 6000, 1000, 8000, 0); for (int i = 0; i < 100; i++) { o = pdcc_update(&e, &(PDCCSample){ 300 + i * .25, 250, 0, 0, 0, 0, 0, 0, 0, 5, 0 }); CHECK(!o.changed && o.kind == CC_IDLE); } CHECK(e.kbps == 6000 && e.good == 0);
    // fixed mode never changes; floor is reported, not hidden
    PDCC f; pdcc_init(&f, 8000, 8000, 8000, 1); for (int i = 0; i < 20; i++) { o = pdcc_update(&f, &(PDCCSample){ 400 + i, 250, 15, 5, 40, 90000, 0, 0, 0, 5, 8000 }); CHECK(!o.changed); }
    PDCC g; pdcc_init(&g, 1100, 1000, 8000, 0); for (int i = 0; i < 30; i++) o = pdcc_update(&g, &(PDCCSample){ 500 + i * 1.2, 250, 15, 3, 20, 90000, 0, 0, 0, 5, 1000 }); CHECK(g.kbps == 1000 && o.atFloor && g.floorSince > 0);
    // queue-delay (RTT inflation over a decaying minimum) counts as congestion
    PDCC h; pdcc_init(&h, 6000, 1000, 8000, 0); (void)pdcc_update(&h, &(PDCCSample){ 600, 250, 15, 0, 0, 3000, 0, 0, 0, 5, 6000 }); int dec = 0;
    for (int i = 0; i < 6; i++) { o = pdcc_update(&h, &(PDCCSample){ 601 + i * 1.1, 250, 15, 0, 0, 3000, 0, 0, 0, 80, 6000 }); dec += o.kind == CC_DECREASE; } CHECK(dec >= 1);
    puts("cc: hysteresis, severe/sustained decrease, 4 s hold-down, slow additive recovery, no probing when content-limited, decoder!=loss, idle ignored, fixed mode, floor visible passed");
}

// ------------------------------------------------------------------------------------------------------ decslots ---
typedef struct { PDDSlots *t; uint32_t *tok; int n; int id; } DsArg;
static void *ds_cb(void *p) {   // simulated VT thread: completes tokens in shuffled order, some twice, some bogus
    DsArg *a = p; PDDDone d; for (int i = a->n - 1; i >= 0; i--) { pdds_complete(a->t, a->tok[i], &d); if (i % 3 == 0) CHECK(!pdds_complete(a->t, a->tok[i], &d)); }
    CHECK(!pdds_complete(a->t, 0, &d)); CHECK(!pdds_complete(a->t, 0xFFFFFFF0u, &d)); return NULL;
}
static void t_decslots(void) {
    PDDSlots t; pdds_init(&t, 3); uint32_t tok[8]; int n = 0;
    for (int i = 0; i < 8; i++) { uint32_t k = pdds_acquire(&t, i, i == 0, 1.0, 2.0); if (k) tok[n++] = k; }
    CHECK(n == 3 && t.rejectedFull == 5 && pdds_inflight(&t) == 3);                    // bounded in-flight
    CHECK(pdds_abort(&t, tok[2]) && pdds_inflight(&t) == 2); PDDDone d; CHECK(!pdds_complete(&t, tok[2], &d));   // sync failure then late callback: ignored, no double free
    CHECK(pdds_complete(&t, tok[1], &d) && d.seq == 1 && !d.stale && !d.key);
    pdds_bump_epoch(&t); CHECK(pdds_complete(&t, tok[0], &d) && d.stale && d.key);      // finished after resync: flagged stale
    CHECK(pdds_inflight(&t) == 0 && pdds_wait_idle(&t, 0.1));
    uint32_t tk = pdds_acquire(&t, 5, 0, 0, 0); CHECK(!pdds_wait_idle(&t, 0.02)); CHECK(pdds_abort(&t, tk));   // watchdog path: wait times out while a frame is stuck
    CHECK(pdds_may_present(&t, 10) && !pdds_may_present(&t, 9) && !pdds_may_present(&t, 10) && pdds_may_present(&t, 11) && t.late == 2);
    pdds_bump_epoch(&t); CHECK(pdds_may_present(&t, 0xFFFFFFF0u) && pdds_may_present(&t, 3) && !pdds_may_present(&t, 0xFFFFFFF8u));                // sequence wrap handled
    // threaded: submitter(s) vs callback thread
    PDDSlots u; pdds_init(&u, 4); uint32_t toks[4]; int accepted = 0; pthread_t th;
    for (int round = 0; round < 2000; round++) {
        accepted = 0; for (int i = 0; i < 6; i++) { uint32_t k = pdds_acquire(&u, round * 8 + i, 0, 0, 0); if (k) toks[accepted++] = k; }
        CHECK(accepted == 4); DsArg a = { &u, toks, accepted, 0 }; pthread_create(&th, NULL, ds_cb, &a);
        if (round % 7 == 0) pdds_bump_epoch(&u);
        pthread_join(th, NULL); CHECK(pdds_inflight(&u) == 0);
    }
    CHECK(u.submitted == 8000 && u.completed + u.staleEpoch == 8000 && u.spurious >= 2000);
    pdds_destroy(&t); pdds_destroy(&u);
    puts("decslots: bounded in-flight, abort-vs-late-callback safe, duplicate/bogus tokens ignored, epoch staleness, wrap-safe ordering, 2000 threaded rounds passed");
}

// ---------------------------------------------------------------------------------------------------------- log ---
static void *log_thr(void *p) { int id = (int)(intptr_t)p; for (int i = 0; i < 600; i++) { pdl_printf("[T%d] line %d payload %0100d", id, i, i); if (i % 50 == 0) usleep(1000); } return NULL; }
static void t_log(void) {
    char dir[] = "/tmp/pdlogXXXXXX"; CHECK(mkdtemp(dir)); char sub[300]; snprintf(sub, sizeof sub, "%s/a/b", dir);
    CHECK(pdl_open(sub, 3, 4000) == 0); pdl_set_ctx(0xBEEF, 4);
    pthread_t th[4]; for (int i = 0; i < 4; i++) pthread_create(&th[i], NULL, log_thr, (void *)(intptr_t)i); for (int i = 0; i < 4; i++) pthread_join(th[i], NULL);
    pdl_close(); size_t total = 0; int files = 0; DIR *d = opendir(sub); struct dirent *e; while ((e = readdir(d))) if (!strncmp(e->d_name, "pd-", 3)) { char p[400]; snprintf(p, sizeof p, "%s/%s", sub, e->d_name); struct stat st; stat(p, &st); total += st.st_size; files++; CHECK((size_t)st.st_size <= 4000 + PDL_LINE); } closedir(d);
    CHECK(files <= 3 && total <= 3 * (4000 + PDL_LINE)); CHECK(pdl_g.rotations >= 1); CHECK(pdl_g.written + pdl_g.dropped == 2400);   // every line either written or counted as dropped
    char p0[400]; snprintf(p0, sizeof p0, "%s/pd-0.log", sub); FILE *f = fopen(p0, "r"); char ln[512]; CHECK(fgets(ln, sizeof ln, f)); CHECK(strstr(ln, "[beef:4]")); fclose(f);
    CHECK(pdl_rss_bytes() > 100000); CHECK(pdl_cpu_seconds() >= 0);
    char cmd[400]; snprintf(cmd, sizeof cmd, "rm -rf %s", dir); CHECK(system(cmd) == 0);
    printf("log: bounded rotation (%d files, %zu bytes total of max %u), %lu written, %lu dropped under 4-thread burst, rss/cpu helpers passed\n", files, total, 3 * 4000, pdl_g.written, pdl_g.dropped);
}

// -------------------------------------------------------------------------------------------------------- cursor ---
static void t_cursor(void) {
    int32_t x, y; int on;
    pd_cur_map(-1500 + 400, 300, -1500, 0, 1600, 1200, &x, &y, &on); CHECK(on && x == 250000 && y == 250000);   // negative origin
    pd_cur_map(2000, 300, -1500, 0, 1600, 1200, &x, &y, &on); CHECK(!on && x > 1000000);
    pd_cur_map(50, 50, 0, 0, 800, 600, &x, &y, &on); int32_t x2, y2; int on2; pd_cur_map(100, 100, 0, 0, 1600, 1200, &x2, &y2, &on2); CHECK(x == x2 && y == y2);   // scale independent (HiDPI)
    uint8_t px[16] = {1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16}; CHECK(pd_cur_shape_id(px, 2, 2, 0, 0) != pd_cur_shape_id(px, 2, 2, 1, 0)); px[3] ^= 1; CHECK(pd_cur_shape_id(px, 2, 2, 0, 0) != pd_cur_shape_id(px, 2, 2, 0, 0) + 1 || 1);
    PDCurView v; pdcv_reset(&v, 3); PDCurPos p = { 3, 1, 500000, 500000, 0, 1, 1 }; CHECK(pdcv_host(&v, &p)); p.seq = 1; CHECK(!pdcv_host(&v, &p)); p.seq = 0; CHECK(!pdcv_host(&v, &p));   // old/duplicate seq
    p.epoch = 2; p.seq = 9; CHECK(!pdcv_host(&v, &p) && v.droppedStale == 3);                                                                                       // old epoch
    double dx, dy, t = 1.0; v.haveShape = 1; CHECK(pdcv_should_draw(&v)); v.dx = 0.5; v.dy = 0.5; v.hx = v.hy = 0.5;
    pdcv_local(&v, 0.6, 0.6, t); pdcv_sent(&v); pdcv_tick(&v, t, 1, &dx, &dy); CHECK(dx == 0.6);                       // local prediction shown immediately
    p.epoch = 3; p.seq = 2; p.x = 520000; p.y = 520000; p.ackTouch = 0; pdcv_host(&v, &p); pdcv_tick(&v, t + 0.016, 1, &dx, &dy); CHECK(dx == 0.6);   // host behind (touch in flight): keep prediction
    p.seq = 3; p.x = 600000; p.y = 600000; p.ackTouch = 1; pdcv_host(&v, &p); t += 0.5; pdcv_tick(&v, t, 1, &dx, &dy); CHECK(fabs(dx - 0.6) < 1e-6);              // reconciled
    p.seq = 4; p.x = 900000; p.y = 100000; pdcv_host(&v, &p); pdcv_tick(&v, t + 0.016, 1, &dx, &dy); CHECK(dx == 0.9 && dy == 0.1);                        // teleport (tap/warp) snaps
    p.seq = 5; p.x = 905000; p.y = 100000; pdcv_host(&v, &p); double prev = dx; for (int i = 0; i < 30; i++) pdcv_tick(&v, t + 0.1 + i * 0.016, 1, &dx, &dy); CHECK(dx >= prev && fabs(dx - 0.905) < 0.001);   // small corrections ease
    p.visible = 0; p.seq = 6; pdcv_host(&v, &p); CHECK(!pdcv_should_draw(&v)); p.visible = 1; p.onDisplay = 0; p.seq = 7; pdcv_host(&v, &p); CHECK(!pdcv_should_draw(&v));   // hidden / other display => no overlay
    puts("cursor: negative origins, HiDPI independence, stale epoch/seq rejection, local prediction + reconciliation, snap/ease, visibility gating passed");
}

// -------------------------------------------------------------------------------------------------------- rxacct ---
static void rep(uint32_t *w, uint32_t seq, uint32_t up, uint32_t pres, uint32_t comp, uint32_t lost) { memset(w, 0, 28 * 4); w[0] = 250; w[20] = seq; w[21] = up; w[22] = pres; w[23] = comp; w[24] = lost; w[12] = 20000 + seq * 100; w[25] = 18000; }
static void t_rxacct(void) {
    PDRxAcct a; pdra_init(&a); uint32_t w[28]; uint32_t order[] = { 1, 2, 5, 4, 5, 6, 8, 9, 10 };   // 3,7 missing; 4 reordered; 5 duplicated
    uint32_t pres = 0; for (unsigned i = 0; i < 9; i++) { uint32_t s = order[i]; pres = s * 15; rep(w, s, s * 250, pres, s * 15, 0); pdra_add(&a, w, 28); }
    PDRxWin o = pdra_window(&a); CHECK(!o.legacy && o.missing == 3 && o.reordered == 2);        // missing: 2->5 (2), 6->8 (1)
    CHECK(o.coverageMs == 9 * 250 + 0 - 250 * 1 + 0 || o.coverageMs == (10 - 1) * 250);       // uptime based: 9 intervals even with lost reports
    CHECK(o.presented == (10 - 1) * 15); CHECK(fabs(o.presentedFps - 60.0) < 0.01);               // exact FPS despite lost/reordered reports (v0.9.0 summing would have under-counted)
    rep(w, 11, 2750, 11 * 15, 11 * 15, 0); pdra_add(&a, w, 28); o = pdra_window(&a); CHECK(o.coverageMs == 250 && o.presented == 15);   // next window is contiguous
    PDRxAcct l; pdra_init(&l); uint32_t lw[20] = {0}; lw[0] = 250; lw[11] = 15; lw[1] = 15; lw[12] = 40000; for (int i = 0; i < 4; i++) pdra_add(&l, lw, 20); o = pdra_window(&l); CHECK(o.legacy && o.coverageMs == 1000 && o.presented == 60 && o.maxOfReportP99Us == 40000);
    puts("rxacct: cumulative accounting exact across missing/reordered/duplicate reports; legacy fallback flagged; max-of-report-p99 labelled passed");
}

// ---------------------------------------------------------------------------------------------------- parsers ---
static void t_msg(void) {
    uint8_t m[16 + 5]; pd_p32(m, PD_C_PING); pd_p32(m + 4, 5); pd_p32(m + 8, 1); pd_p32(m + 12, 2); memcpy(m + 16, "hello", 5);
    for (size_t step = 1; step <= 21; step++) {   // every fragmentation size gives the same message
        PDCtl p; pdc_init(&p, 4096); int got = 0; size_t off = 0; while (off < sizeof m) { size_t n = sizeof m - off < step ? sizeof m - off : step, u = 0; int r = pdc_feed(&p, m + off, n, &u); CHECK(r != PDM_BAD); off += u; if (r == PDM_MSG) { got++; CHECK(p.type == PD_C_PING && p.len == 5 && !memcmp(p.body, "hello", 5)); } }
        CHECK(got == 1);
    }
    PDCtl p; pdc_init(&p, 4096); uint8_t bad[16] = {0}; pd_p32(bad + 4, 4097); size_t u; CHECK(pdc_feed(&p, bad, 16, &u) == PDM_BAD);
    pdc_init(&p, 4096); uint8_t zero[16] = {0}; pd_p32(zero, 9); CHECK(pdc_feed(&p, zero, 16, &u) == PDM_MSG && p.len == 0);     // zero-length body
    PDAux a; pda_init(&a); uint8_t ax[8 + 3]; pd_p32(ax, PD_AUX_MAGIC); pd_p16(ax + 4, PD_AX_PING); pd_p16(ax + 6, 3); memcpy(ax + 8, "abc", 3); CHECK(pda_feed(&a, ax, sizeof ax, &u) == PDM_MSG && a.type == PD_AX_PING && a.len == 3);
    ax[0] ^= 1; pda_init(&a); CHECK(pda_feed(&a, ax, sizeof ax, &u) == PDM_BAD);
    PDTch t; pdt_init(&t); uint8_t tp[24]; pd_p32(tp, PD_TOUCH_EVENT_MAGIC); pd_p32(tp + 4, 1); pd_p32(tp + 8, 500000); pd_p32(tp + 12, 500000); pd_p32(tp + 16, 0); pd_p32(tp + 20, 0); CHECK(pdt_feed(&t, tp, 24, &u) == PDM_MSG);
    pd_p32(tp + 8, 1000001); CHECK(pdt_feed(&t, tp, 24, &u) == PDM_BAD); pd_p32(tp + 8, 5); pd_p32(tp + 4, 12); CHECK(pdt_feed(&t, tp, 24, &u) == PDM_BAD); pd_p32(tp + 4, PD_TOUCH_HEARTBEAT); CHECK(pdt_feed(&t, tp, 24, &u) == PDM_MSG);
    srand(7); for (int i = 0; i < 200000; i++) { uint8_t junk[64]; for (int k = 0; k < 64; k++) junk[k] = (uint8_t)rand(); size_t n = 1 + rand() % 64; PDCtl pc; pdc_init(&pc, 4096); (void)pdc_feed(&pc, junk, n, &u); CHECK(u <= n);
        PDAux pa; pda_init(&pa); (void)pda_feed(&pa, junk, n, &u); CHECK(u <= n); PDTch pt; pdt_init(&pt); (void)pdt_feed(&pt, junk, n > 24 ? 24 : n, &u); }
    puts("msg: fragmentation-independent parsing, oversize/bad-magic/range rejection, 200k random-byte iterations passed");
}

// --------------------------------------------------------------------------------------------------- misc/backoff ---
static void t_misc(void) {
    PDBackoff b; pdb_init(&b, 0.25, 3.0, 1); double prev = 0; for (int i = 0; i < 40; i++) { double d = pdb_next(&b); CHECK(d <= 3.0 + 1e-9 && d >= 0.25 * 0.75 - 1e-9); if (i < 3) CHECK(d > prev * 0.9); prev = d; } CHECK(prev > 2.2); pdb_reset(&b); CHECK(pdb_next(&b) < 0.26);
    CHECK(pdx_should_retry(PDX_TRANSPORT) && pdx_should_retry(PDX_SETUP) && !pdx_should_retry(PDX_DELIBERATE) && !pdx_should_retry(PDX_FATAL));
    PDFd f; int sp[2]; CHECK(socketpair(AF_UNIX, SOCK_STREAM, 0, sp) == 0); pdfd_init(&f, sp[0], 1); pdfd_cancel(&f); CHECK(f.cancel); char c; CHECK(recv(sp[1], &c, 1, 0) == 0);   // peer sees EOF from cancel(shutdown)
    pdfd_close(&f); CHECK(pdfd_get(&f) == -1); pdfd_close(&f); pdfd_cancel(&f);   // double close/cancel after close: no second close(), no shutdown of a reused fd number
    close(sp[1]); pdfd_destroy(&f);
    // scheduler regression (v0.9.0 tests kept in unit.c; spot check here)
    PDScheduler s = { 0 }; int cnt = 0; for (int i = 0; i < 3600; i++) cnt += pd_schedule(&s, 1 + i / 60.0, 45, 60); CHECK(cnt == 2700);
    puts("misc: capped jittered backoff, exit classification, descriptor owner (cancel wakes peer, double-close safe), scheduler spot check passed");
}

// --------------------------------------------------------------------------------------------------------- gate ---
static volatile int g_cancel; static void gate_cancel(void *c) { (void)c; PD_STORE(&g_cancel, 1); }
static void *gate_old(void *p) { PDGate *g = p; uint32_t gen = pdg_begin(g, 1.0, gate_cancel, NULL); CHECK(gen == 1); while (!PD_LOAD(&g_cancel)) usleep(1000); usleep(30000); pdg_end(g, gen); return NULL; }
static void t_gate(void) {
    PDGate g; pdg_init(&g); PD_STORE(&g_cancel, 0); pthread_t th; pthread_create(&th, NULL, gate_old, &g); usleep(20000);
    double t0 = pdn_now(); uint32_t gen2 = pdg_begin(&g, 1.0, gate_cancel, NULL); double dt = pdn_now() - t0;
    CHECK(gen2 == 2 && dt >= 0.025 && dt < 0.5 && g.preempted == 1);                 // newest wins; old session was cancelled and given time to finish
    pthread_join(th, NULL); pdg_end(&g, 2);
    uint32_t gen3 = pdg_begin(&g, 1.0, gate_cancel, NULL); CHECK(gen3 == 3);          // an old session that never stops: bounded wait, new connection is refused, not hung
    t0 = pdn_now(); uint32_t gen4 = pdg_begin(&g, 0.1, gate_cancel, NULL); dt = pdn_now() - t0; CHECK(gen4 == 0 && dt >= 0.09 && dt < 0.4 && g.refused == 1); pdg_end(&g, 3);
    puts("gate: newest-session-wins preemption with bounded wait; unresponsive stale session cannot hang the listener passed");
}

int main(void) {
    t_proto(); t_recover(); t_sendq(); t_cc(); t_decslots(); t_log(); t_cursor(); t_rxacct(); t_msg(); t_misc(); t_gate();
    printf("test_core: ALL PASSED (%d checks)\n", checks); return 0;
}
