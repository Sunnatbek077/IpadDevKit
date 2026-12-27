// sim2.c — PersonalDisplay v0.9.1 discrete-event simulation of the NEW transport stack: paced PDSendQ sender, deadline-aware
// receiver NACK, single-epoch IDR recovery (PDRecvRec/PDSendRec), congestion controller (PDCC), accounting (PDRxAcct), with a
// bottleneck-link / burst-loss / jitter / reorder / duplicate / malformed-packet / feedback-loss / blackout / idle channel.
// THIS IS A LOGIC MODEL. It is not a Wi-Fi radio, USB mux, VideoToolbox, GPU or display model; decode is a fixed 14 ms server.
// Build: cc -O2 -std=gnu11 -Ihost tests/sim2.c -lm -lpthread -o sim2 && ./sim2
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <assert.h>
#include "pd_proto.h"
#include "pd_sendq.h"
#include "pd_recover.h"
#include "pd_cc.h"
#include "pd_rxacct.h"

typedef struct { double t; int type; uint32_t seq, a, b; PDVHdr h; uint8_t *pay; uint16_t rg[32]; int np; uint32_t w[28]; } Ev;
enum { E_HOST, E_SEND, E_PKT, E_FB_NACK, E_FB_IDR, E_FB_REP, E_RSVC, E_DECODED, E_REPORT, E_SEC };
static Ev **hp; static size_t hn, hcap;
static double rnd(void) { return (rand() + 0.5) / ((double)RAND_MAX + 1.0); }
static void hpush(Ev *e) { if (hn == hcap) { hcap = hcap ? hcap * 2 : 1 << 16; hp = realloc(hp, hcap * sizeof *hp); } size_t i = hn++; hp[i] = e; while (i && hp[(i - 1) / 2]->t > hp[i]->t) { Ev *x = hp[i]; hp[i] = hp[(i - 1) / 2]; hp[(i - 1) / 2] = x; i = (i - 1) / 2; } }
static Ev *hpop(void) { Ev *top = hp[0]; hp[0] = hp[--hn]; size_t i = 0; for (;;) { size_t l = 2 * i + 1, r = l + 1, m = i; if (l < hn && hp[l]->t < hp[m]->t) m = l; if (r < hn && hp[r]->t < hp[m]->t) m = r; if (m == i) break; Ev *x = hp[i]; hp[i] = hp[m]; hp[m] = x; i = m; } return top; }
static void sched(double t, int type) { Ev *e = calloc(1, sizeof *e); e->t = t; e->type = type; hpush(e); }

typedef struct {
    const char *name; double dur; double lossGood, lossBad, pGB, pBG, base, jit, fbLoss, blackStart, blackEnd, linkBps, linkBufMs, dupP, reorderP, malformP;
    int adaptive, kbps, dropKeyN, idleStart, idleEnd, nonack;
} Scn;
static Scn S; static double now_t; static int bad;

// ---- shared state
typedef struct { uint8_t *data; int refs; } Own;
static void own_retain(void *p) { ((Own *)p)->refs++; }
static void own_release(void *p) { Own *o = p; if (--o->refs == 0) { free(o->data); free(o); } }
static PDSendQ sq; static PDTxRing txr; static uint32_t hseq, lastKeySeq; static int forceKey, awaitKey, haveKeySent; static double nextHostT, sendWakeAt;
static PDSendRec srec; static PDCC cc; static double linkFree; static int keysSeen;
static uint64_t malLabel, sentFrames, sentKeys, wireBytes, retxBytes, droppedBeforeEnc, dDep, idrReq, idrAcc, chanDrop, mal, linkDrop, bitrateChanges;
// receiver
static uint64_t lastRepSent; static PDReasm rx; static PDRecvRec rrec; static uint32_t expectNext; static int haveRef; static uint64_t violations, mismatches, delivered, presented, lostEv, decQmax_cur;
static double decFree; static unsigned decQ; static double reasmLat[4096]; static unsigned nReasm;
static uint64_t repFrames, repLost, repNacks, secPres, secBase; static double recoverStart = -1; static double recoveries[256]; static unsigned nRec;
static double lastPresT; static double gaps[1 << 17]; static unsigned nGaps; static double fpsSec[512]; static unsigned nSec; static uint64_t presSecStart;
static uint64_t lastDep; static uint32_t repSeq; static PDRxAcct acct; static double idleSkipFrom; static uint64_t reportsSent; static unsigned maxFrames; static size_t maxRepBytes;
static uint32_t cumP, cumC, cumL; static double lastActiveT;

static void fillframe(uint32_t seq, uint32_t len, uint8_t *b) { uint32_t x = seq * 2654435761u + 12345u; for (uint32_t i = 0; i < len; i++) { x = x * 1664525u + 1013904223u; b[i] = (uint8_t)(x >> 24); } }
static int chanLoss(void) { if (now_t >= S.blackStart && now_t < S.blackEnd) return 1; if (bad) { if (rnd() < S.pBG) bad = 0; } else if (rnd() < S.pGB) bad = 1; return rnd() < (bad ? S.lossBad : S.lossGood); }
static double chanDelay(void) { return S.base - S.jit * log(rnd()); }

static void to_rx(double t, const PDVHdr *h, const uint8_t *pay, uint32_t n) {
    wireBytes += n + PD_VHDR; now_t = t;
    if (S.linkBps > 0) { double ser = (n + PD_VHDR) * 8.0 / S.linkBps, start = linkFree > t ? linkFree : t; if (start - t > S.linkBufMs / 1000.0) { linkDrop++; return; } linkFree = start + ser; t = linkFree; }
    if (chanLoss()) { chanDrop++; return; }
    int copies = 1 + (rnd() < S.dupP); for (int c = 0; c < copies; c++) {
        Ev *e = calloc(1, sizeof *e); e->type = E_PKT; e->t = t + chanDelay() + (rnd() < S.reorderP ? 0.004 * rnd() : 0); e->h = *h; e->pay = malloc(n ? n : 1); memcpy(e->pay, pay, n); e->a = n;
        if (rnd() < S.malformP) { mal++; int k = rand() % 4; if (k == 0) e->h.type = (uint8_t)(rand() % 7); else if (k == 1) e->h.count = (uint16_t)rand(); else if (k == 2) e->h.len ^= 1u << (rand() % 24); else e->h.idx = (uint16_t)rand(); if (k == 0 || k == 3) malLabel++; }
        hpush(e);
    }
}
static void fb_send(double t, int type, Ev *e) { if (rnd() < S.fbLoss) { free(e); return; } e->type = type; e->t = t + chanDelay() * 0.6; hpush(e); }

// ---- receiver callbacks
static void rx_frame(void *c, PDFrame *f) {
    (void)c; delivered++; if (nReasm < 4096) reasmLat[nReasm++] = (f->complete - f->first) * 1000;
    uint8_t *ref = malloc(f->len); fillframe(f->seq, f->len, ref); if (memcmp(ref, f->data, f->len)) mismatches++; free(ref);
    int key = f->key;
    if (key) { haveRef = 1; expectNext = f->seq + 1; } else { if (!haveRef || f->seq != expectNext) { if (!violations) fprintf(stderr, "first violation t=%.3f seq=%u expect=%u haveRef=%d synced=%d decQ=%u\n", now_t, f->seq, expectNext, haveRef, rx.synced, decQ); violations++; } expectNext = f->seq + 1; }
    free(f->data);
    if (decQ >= 4) { /* decoder overflow: resync, exactly like the iPad */ haveRef = 0; pdrr_need(&rrec, now_t, f->seq); decQ = 0; pdr_resync(&rx, f->seq); return; }
    decQ++; if (decQ > decQmax_cur) decQmax_cur = decQ; double st = decFree > now_t ? decFree : now_t; decFree = st + 0.014;
    Ev *e = calloc(1, sizeof *e); e->type = E_DECODED; e->t = decFree; e->a = key; e->seq = f->seq; hpush(e);
}
static void rx_nack(void *c, uint32_t seq, const uint16_t *rg, int np) { (void)c; if (S.nonack) return; repNacks++; Ev *e = calloc(1, sizeof *e); e->seq = seq; e->np = np; memcpy(e->rg, rg, np * 4); fb_send(now_t, E_FB_NACK, e); }
static void rx_lost(void *c, uint32_t seq, int why) { (void)c; (void)why; repLost++; lostEv++; haveRef = 0; if (recoverStart < 0) recoverStart = now_t; pdrr_need(&rrec, now_t, seq); }

// ---- host
static void host_wake(double t) { if (sendWakeAt < 0 || t < sendWakeAt) { sendWakeAt = t; sched(t, E_SEND); } }
static void host_tick(double t) {
    int active = !(t >= S.idleStart && t < S.idleEnd);
    int key = (hseq == 0) || forceKey;
    if (!active && !key) return;                                   // idle screen: no capture callbacks, no frames (heartbeat/report path is separate)
    if (active) lastActiveT = t;
    if (!key) { if (pd_sq_frames(&sq) >= 2) { droppedBeforeEnc++; return; } if (awaitKey) { dDep++; return; } }
    double scale = (double)cc.kbps / 8000.0;
    uint32_t len = key ? (uint32_t)((150000 + rnd() * 250000) * scale) : (uint32_t)((2000 + pow(rnd(), 3) * 60000) * scale); if (len < 400) len = 400;
    Own *o = malloc(sizeof *o); o->data = malloc(len); o->refs = 1; uint32_t seq = hseq++; fillframe(seq, len, o->data);
    pdtx_store(&txr, seq, (uint64_t)(t * 1e6), (uint8_t)key, o->data, len, o, own_release, t); o->refs++;   // the retransmit ring holds its own reference
    if (!pd_sq_push_frame(&sq, seq, (uint64_t)(t * 1e6), key, o->data, len, o, t)) { own_release(o); awaitKey = 1; forceKey = 1; return; }
    sentFrames++; if (key) { sentKeys++; keysSeen++; pdsr_key_sent(&srec, seq, t); lastKeySeq = seq; forceKey = 0; awaitKey = 0; haveKeySent = 1; }
    if (pd_sq_frames(&sq) > maxFrames) maxFrames = pd_sq_frames(&sq);
    host_wake(t);
}
static void host_send(double t) {
    sendWakeAt = -1; PDSOut o; double w;
    for (int guard = 0; guard < 64; guard++) {
        if (!pd_sq_next(&sq, t, &o, &w)) { host_wake(t + (w < 0.0002 ? 0.0002 : w)); break; }
        int drop = 0; if (S.dropKeyN > 0 && o.h.flags & PD_F_KEY && !(o.h.flags & PD_F_RETX) && (int)o.h.seq == -1) drop = 1;
        if (S.dropKeyN > 0 && (o.h.flags & PD_F_KEY) && keysSeen == S.dropKeyN && !(o.h.flags & PD_F_RETX) && o.h.type == PD_T_DATA) drop = 1;   // lose a whole key frame's data packets (parity too below)
        if (S.dropKeyN > 0 && (o.h.flags & PD_F_KEY) && keysSeen == S.dropKeyN && o.h.type == PD_T_PARITY) drop = 1;
        if (o.repair) retxBytes += o.n; if (!drop) to_rx(t, &o.h, o.pay, o.n); else wireBytes += o.n + PD_VHDR;
    }
    if (sq.repairBytes > maxRepBytes) maxRepBytes = sq.repairBytes;
}
static void host_nack(double t, Ev *e) {
    PDTxEnt *x = pdtx_find(&txr, e->seq, t);
    if (x && pdtx_reserve_repair(x, e->rg, (unsigned)e->np, t)) { pd_sq_repair(&sq, t, 0.4, x->seq, x->pts, x->key, x->data, x->len, x->owner, x->sent, e->rg, (unsigned)e->np); host_wake(t); }
}
static void host_idr(double t, Ev *e) {
    idrReq++; PDSRDecision d = pdsr_request(&srec, t, e->a, e->b, e->seq, 0.01);
    if (d == PDSR_ACCEPT) { idrAcc++; forceKey = 1; awaitKey = 1; }
}
static void host_report(double t, Ev *e) {
    pdra_add(&acct, e->w, 28);
    uint32_t *w = e->w; PDCCSample s = { t, w[0], w[1], w[2], w[6], w[7], w[13], w[14], w[9], rx.rtt * 1000, 0 };
    s.sentKbps = (double)cc.kbps * 0.9; s.sentFrames = (uint32_t)(sentFrames - lastRepSent); lastRepSent = sentFrames;   // model: encoder uses the target while the screen is active
    if (S.adaptive) { PDCCOut o = pdcc_update(&cc, &s); if (o.changed) bitrateChanges++; }
    double rate = fmin(150e6, fmax(40e6, 5.0 * cc.kbps * 1000)) / 8.0; pd_sq_set_rates(&sq, rate, fmax(250000.0, 0.30 * cc.kbps * 125.0));
}
// ---- receiver periodic
static void rx_report(double t) {
    uint32_t w[28] = { 0 }; w[0] = 250; w[2] = (uint32_t)(repLost); w[6] = (uint32_t)repNacks;
    double p95 = 0; if (nReasm) { double tmp[4096]; memcpy(tmp, reasmLat, nReasm * sizeof(double)); for (unsigned i = 0; i < nReasm; i++) for (unsigned j = i + 1; j < nReasm; j++) if (tmp[j] < tmp[i]) { double x = tmp[i]; tmp[i] = tmp[j]; tmp[j] = x; } p95 = tmp[(unsigned)(0.95 * (nReasm - 1))]; }
    w[7] = (uint32_t)(p95 * 1000); w[13] = (uint32_t)decQmax_cur; w[14] = (uint32_t)(wireBytes / 400 + 1); w[9] = 14000; w[11] = (uint32_t)(presented - secPres);
    w[1] = (uint32_t)(delivered - repFrames); w[20] = ++repSeq; w[21] = (uint32_t)(t * 1000); w[22] = (uint32_t)presented; w[23] = (uint32_t)delivered; w[24] = (uint32_t)lostEv;
    repFrames = delivered; repLost = 0; repNacks = 0; nReasm = 0; secPres = presented; decQmax_cur = decQ; reportsSent++;
    Ev *e = calloc(1, sizeof *e); memcpy(e->w, w, sizeof w); fb_send(t, E_FB_REP, e);
}
static int cmp(const void *a, const void *b) { double x = *(const double *)a, y = *(const double *)b; return x < y ? -1 : x > y; }
static void run(Scn sc) {
    S = sc; srand(12345); bad = 0; now_t = 0; hn = 0; hseq = 0; forceKey = awaitKey = 0; haveKeySent = 0; sendWakeAt = -1; linkFree = 0; keysSeen = 0;
    malLabel = 0; lastRepSent = 0; sentFrames = sentKeys = wireBytes = retxBytes = droppedBeforeEnc = dDep = idrReq = idrAcc = chanDrop = mal = linkDrop = bitrateChanges = 0;
    violations = mismatches = delivered = presented = lostEv = decQmax_cur = 0; decFree = 0; decQ = 0; nReasm = 0; repFrames = repLost = repNacks = secPres = 0; recoverStart = -1; nRec = 0;
    lastPresT = 0; nGaps = 0; nSec = 0; repSeq = 0; maxFrames = 0; maxRepBytes = 0; reportsSent = 0; lastActiveT = 0; expectNext = 0; haveRef = 0; cumP = cumC = cumL = 0;
    pd_sq_init(&sq, 77, own_retain, own_release); pdtx_init(&txr, 8u << 20, 0.40); pdsr_init(&srec); pdcc_init(&cc, S.kbps, 1000, 8000, !S.adaptive); pdra_init(&acct);
    pd_sq_set_rates(&sq, fmax(40e6, 5.0 * S.kbps * 1000) / 8.0, fmax(250000.0, 0.30 * S.kbps * 125.0));
    PDReasmCB cb = { rx_frame, rx_nack, rx_lost }; pdr_init(&rx, cb, NULL, 12u << 20); pdrr_init(&rrec);
    lastDep = 0; nextHostT = 0; sched(0, E_HOST); sched(0.25, E_REPORT); sched(1.0, E_SEC); sched(0.002, E_RSVC); uint64_t secLast = 0; (void)secLast;
    double lastReq = -1;
    while (hn) {
        Ev *e = hpop(); double t = e->t; now_t = t; if (t > S.dur) { free(e->pay); free(e); break; }
        switch (e->type) {
        case E_HOST: host_tick(t); sched(t + 1.0 / 60.0, E_HOST); break;
        case E_SEND: host_send(t); break;
        case E_PKT: { PDVHdr h = e->h; if (h.token == 77) pdr_packet(&rx, t, &h, e->pay, e->a); break; }
        case E_FB_NACK: host_nack(t, e); break;
        case E_FB_IDR: host_idr(t, e); break;
        case E_FB_REP: host_report(t, e); break;
        case E_RSVC: {
            pdr_service(&rx, t); double rtt = rx.rtt; PDRRAction a;
            if (!rx.synced && rx.depDrop != lastDep) { lastDep = rx.depDrop; if (!pdrr_active(&rrec)) { pdrr_need(&rrec, t, 0); if (recoverStart < 0) recoverStart = t; } }   // starvation rule: dependent frames arriving with no key frame in sight a = pdrr_poll(&rrec, t, rtt);
            a = pdrr_poll(&rrec, t, rtt);
            if (a.send) { Ev *x = calloc(1, sizeof *x); x->seq = a.seq; x->a = a.epoch; x->b = a.attempt; fb_send(t, E_FB_IDR, x); lastReq = t; }
            if (a.failed) { rx.synced = 0; pdrr_need(&rrec, t, a.seq); }
            sched(t + 0.002, E_RSVC); break; }
        case E_DECODED: {
            if (decQ) decQ--; presented++; cumP++;
            if (lastPresT > 0) { double g = (t - lastPresT) * 1000; int idleGap = lastActiveT < t - 0.05 || (t >= S.idleStart && lastPresT < S.idleEnd && t - lastPresT > 100); if (!idleGap && nGaps < (1u << 17)) gaps[nGaps++] = g; }
            lastPresT = t;
            if (e->a && pdrr_active(&rrec)) { pdrr_confirm(&rrec, t); if (recoverStart >= 0 && nRec < 256) recoveries[nRec++] = t - recoverStart; recoverStart = -1; }
            break; }
        case E_REPORT: rx_report(t); sched(t + 0.25, E_REPORT); break;
        case E_SEC: if (nSec < 512) { fpsSec[nSec++] = (double)(presented - presSecStart); presSecStart = presented; } sched(t + 1.0, E_SEC); break;
        }
        free(e->pay); free(e);
    }
    while (hn) { Ev *e = hpop(); free(e->pay); free(e); }
    (void)lastReq; (void)cumC; (void)cumL;
    // metrics
    double mean = 0, mn = 1e9; unsigned warm = nSec > 3 ? 2 : 0, cnt = 0; double tmp[512]; for (unsigned i = warm; i < nSec; i++) { mean += fpsSec[i]; if (fpsSec[i] < mn) mn = fpsSec[i]; tmp[cnt++] = fpsSec[i]; } if (cnt) mean /= cnt; qsort(tmp, cnt, sizeof tmp[0], cmp);
    double p5 = cnt ? tmp[(unsigned)(0.05 * (cnt - 1))] : 0; qsort(gaps, nGaps, sizeof gaps[0], cmp); double gp99 = nGaps ? gaps[(unsigned)(0.99 * (nGaps - 1))] : 0, gmax = nGaps ? gaps[nGaps - 1] : 0;
    qsort(recoveries, nRec, sizeof recoveries[0], cmp); double rmax = nRec ? recoveries[nRec - 1] : 0, r50 = nRec ? recoveries[nRec / 2] : 0;
    PDRxWin w = pdra_window(&acct);
    printf("%-30s unique-FPS mean %5.1f p5 %5.1f min %4.0f | active gap p99 %5.1f max %6.1f ms | frames sent %5llu deliv %5llu | keys %3llu IDR req %3llu acc %3llu | recov n=%2u p50 %5.0f max %6.0f ms | wire %5.1f Mbps retx %4.2f MB | bitrate chg %2llu final %4d kbps | linkdrop %4llu mal %3llu | acct fps %5.1f (missing rpt %llu) | viol %llu mism %llu | maxQ %u repQ %zuKB\n",
        S.name, mean, p5, cnt ? mn : 0, gp99, gmax, (unsigned long long)sentFrames, (unsigned long long)delivered, (unsigned long long)sentKeys, (unsigned long long)idrReq, (unsigned long long)idrAcc, nRec, r50 * 1000, rmax * 1000,
        wireBytes * 8.0 / S.dur / 1e6, retxBytes / 1e6, (unsigned long long)bitrateChanges, cc.kbps, (unsigned long long)linkDrop, (unsigned long long)mal, w.presentedFps, (unsigned long long)w.missing, (unsigned long long)violations, (unsigned long long)mismatches, maxFrames, maxRepBytes / 1024);
    /* Mislabelled-but-structurally-valid datagrams (type/idx rewritten) are undetectable without a per-datagram checksum; the real network is covered by the UDP checksum. They are the ONLY permitted source of payload mismatch. */
    assert(violations == 0 && mismatches <= malLabel); assert(rx.bytes <= rx.maxBytes); assert(maxFrames <= PD_SQ_FRAMES); assert(maxRepBytes <= sq.repairMaxBytes + PD_CHUNK);
    pd_sq_clear(&sq); pdtx_clear(&txr); pdr_free_all(&rx);
    // scenario-specific expectations (loose: the model exists to catch regressions, not to promise hardware numbers)
    if (!strcmp(S.name, "clean LAN fixed 8 Mbps")) { assert(mean > 58.5 && idrReq == 0); }
    if (!strcmp(S.name, "long idle 20 s then motion")) { assert(idrReq <= 1 && cc.kbps == S.kbps && delivered > 600); }
    if (!strcmp(S.name, "low capacity 5 Mbps, adaptive")) { assert(bitrateChanges >= 1 && mean > 30.0 && cc.kbps < S.kbps); }   // collapse must not be mistaken for idle
    if (!strcmp(S.name, "low capacity 5 Mbps, fixed 8")) { assert(cc.kbps == 8000); }   // fixed mode is never touched (and honestly collapses)
    if (!strcmp(S.name, "250 ms blackout")) { assert(nRec >= 1 && rmax < 2.0); }
    if (!strcmp(S.name, "key frame lost")) { assert(nRec >= 1 && rmax < 2.0); }
}
int main(void) {
    printf("sim2: v0.9.1 transport stack model (PDSendQ + deadline NACK + epoch IDR + PDCC), 40 s each unless noted. LOGIC MODEL ONLY.\n");
    Scn base = { "", 40, 0, 0, 0, 1, 0.003, 0.0005, 0, 99, 99, 0, 0, 0, 0, 0, 0, 8000, 0, 999, 999, 0 };
    Scn s;
    s = base; s.name = "clean LAN fixed 8 Mbps"; run(s);
    s = base; s.name = "burst loss ~1% + NACK"; s.lossGood = 0.002; s.lossBad = 0.5; s.pGB = 0.004; s.pBG = 0.3; run(s);
    s = base; s.name = "burst loss ~3% + NACK"; s.lossGood = 0.005; s.lossBad = 0.6; s.pGB = 0.012; s.pBG = 0.3; run(s);
    s = base; s.name = "burst loss ~3% no NACK (FEC only)"; s.lossGood = 0.005; s.lossBad = 0.6; s.pGB = 0.012; s.pBG = 0.3; s.nonack = 1; run(s);
    s = base; s.name = "jitter 6ms+reorder+dup+malformed"; s.lossGood = 0.01; s.jit = 0.006; s.reorderP = 0.05; s.dupP = 0.03; s.malformP = 0.01; run(s);
    s = base; s.name = "3% loss + 20% feedback loss"; s.lossGood = 0.005; s.lossBad = 0.6; s.pGB = 0.012; s.pBG = 0.3; s.fbLoss = 0.2; run(s);
    s = base; s.name = "250 ms blackout"; s.blackStart = 20; s.blackEnd = 20.25; run(s);
    s = base; s.name = "key frame lost"; s.dropKeyN = 1; run(s);
    s = base; s.name = "low capacity 5 Mbps, fixed 8"; s.linkBps = 5e6; s.linkBufMs = 50; run(s);
    s = base; s.name = "low capacity 5 Mbps, adaptive"; s.linkBps = 5e6; s.linkBufMs = 50; s.adaptive = 1; s.kbps = 6000; run(s);
    s = base; s.name = "long idle 20 s then motion"; s.adaptive = 1; s.kbps = 6000; s.idleStart = 8; s.idleEnd = 28; s.dur = 40; run(s);
    printf("sim2: ALL ASSERTIONS PASSED (dependency and memory assertions; inspect per-scenario mismatch counters, including injected malformed traffic)\n"); return 0;
}
