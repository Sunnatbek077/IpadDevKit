// pd_cc.h — PersonalDisplay v0.9.1 congestion controller (plain C99, host only, pure function of its inputs).
//
// Replaces the v0.9.0 inline heuristics in handleReport(). Design goals (P0 item 2):
//   * hysteresis: decrease needs two consecutive bad reports (one if severe); increase needs ~2 s of clean, ACTIVE reports
//   * robust signals: frame loss after repair, NACK rate, reassembly-delay p95, queue delay = RTT median minus a decaying
//     minimum, and ACTUAL delivered goodput (receiver byte counter), not the target
//   * idle-aware: reports that cover an idle screen (almost no frames) carry no information and neither raise nor lower quality
//   * slow recovery: hold-down after a decrease, additive increase only while the encoder actually uses the target
//     (content-limited streams never "probe"), gentler near the last bitrate that failed
//   * decoder pressure is NOT packet loss: a busy decoder lowers the offered FPS (pd_flow), never the bitrate
//   * every decision carries a reason string; the floor is reported, never hidden
#ifndef PD_CC_H
#define PD_CC_H
#include <math.h>
#include <string.h>
#include <stdint.h>

typedef struct {
    double now;
    uint32_t intervalMs, frames, lost, nacks, reasmP95Us, decQMax, rxBytes, decodeP95Us;
    double rttMs;              // median RTT proxy over the last interval (<=0: unknown)
    double sentKbps;           // media bitrate the encoder actually produced over the interval (host-side)
    uint32_t sentFrames;       // frames the HOST sent in the interval (host-side); lets a collapse be told apart from an idle screen
} PDCCSample;
typedef enum { CC_HOLD = 0, CC_IDLE, CC_DECREASE, CC_INCREASE, CC_DECODER } PDCCKind;
typedef struct { PDCCKind kind; int changed; int kbps; const char *reason; double goodputKbps, queueDelayMs; int atFloor; } PDCCOut;

typedef struct {
    int kbps, minKbps, maxKbps; int fixed;
    unsigned bad, good, idle; double lastChange, lastBadKbpsT; int lastBadKbps; double minRtt, goodput;
    double floorSince; uint64_t decreases, increases, idleSamples, decoderSamples;
} PDCC;

static inline void pdcc_init(PDCC *c, int startKbps, int minKbps, int maxKbps, int fixed) {
    memset(c, 0, sizeof *c); c->kbps = startKbps; c->minKbps = minKbps; c->maxKbps = maxKbps; c->fixed = fixed; c->minRtt = 1e9;
}
static inline PDCCOut pdcc_update(PDCC *c, const PDCCSample *s) {
    PDCCOut o = { CC_HOLD, 0, c->kbps, "hold", 0, 0, 0 };
    double iv = s->intervalMs ? (double)s->intervalMs : 250.0;
    o.goodputKbps = s->rxBytes * 8.0 / iv;                             // kbit/ms == Mbit/s*1000/1000 -> kbps
    if (s->rttMs > 0) c->minRtt = c->minRtt > 1e8 ? s->rttMs : fmin(c->minRtt + 0.01, s->rttMs);   // min filter that decays slowly upward
    o.queueDelayMs = (s->rttMs > 0 && c->minRtt < 1e8) ? fmax(0, s->rttMs - c->minRtt) : 0;
    if (c->fixed) { o.reason = "fixed bitrate"; return o; }
    // idle-aware: <3 completed frames in a ~250 ms report = <12 FPS offered = screen (nearly) idle -> no evidence either way
    // collapse != idle: the host offered >=8 frames in the interval but the receiver completed <3 -> the path is starving the stream
    int collapse = s->frames < 3 && s->sentFrames >= 8;
    if (s->frames < 3 && !collapse) { c->idle++; c->idleSamples++; o.kind = CC_IDLE; o.reason = "idle interval ignored"; return o; }
    c->idle = 0; c->goodput = c->goodput ? 0.8 * c->goodput + 0.2 * o.goodputKbps : o.goodputKbps;
    double nackRate = (double)s->nacks / (double)(s->frames ? s->frames : 1);
    int decoderCaused = s->decQMax >= 3 && s->reasmP95Us < 15000 && nackRate < 0.10;       // receiver busy, network clean
    int severe = collapse || (!decoderCaused && (s->lost >= 2 || nackRate > 0.80));
    int bad = collapse || (!decoderCaused && (s->lost > 0 || nackRate > 0.30 || s->reasmP95Us > 30000 || o.queueDelayMs > 40.0));
    int good = s->lost == 0 && nackRate < 0.08 && s->reasmP95Us < 12000 && o.queueDelayMs < 15.0 && !(s->decQMax >= 3);
    if (decoderCaused && (s->lost > 0 || s->decQMax >= 3)) { c->decoderSamples++; o.kind = CC_DECODER; o.reason = "decoder pressure (not network): FPS cap handles it, bitrate unchanged"; c->bad = 0; c->good = 0; return o; }
    c->bad = bad ? c->bad + 1 : 0; c->good = good ? c->good + 1 : 0;
    int b = c->kbps, nb = b;
    if ((severe || c->bad >= 2) && s->now - c->lastChange >= 1.0) {
        nb = (int)(b * (severe ? 0.70 : 0.85)); if (nb < c->minKbps) nb = c->minKbps;
        if (nb < b) { o.kind = CC_DECREASE; o.reason = collapse ? "delivery collapse (frames sent, none completed)" : severe ? "severe loss/NACK storm" : "sustained loss/queueing"; c->lastBadKbps = b; c->lastBadKbpsT = s->now; c->decreases++; }
    } else if (c->good >= 8 && s->now - c->lastChange >= 4.0 && b < c->maxKbps) {
        int usingTarget = s->sentKbps >= 0.60 * b;                      // content-limited streams do not probe
        double step = fmax(100.0, b * 0.04);
        if (c->lastBadKbps && s->now - c->lastBadKbpsT < 20.0 && b + step >= c->lastBadKbps * 0.9) step = fmax(50.0, b * 0.015);
        if (usingTarget && o.goodputKbps >= 0.35 * b) { nb = (int)fmin((double)c->maxKbps, b + step); if (nb > b) { o.kind = CC_INCREASE; o.reason = "clean active intervals, encoder at target"; c->increases++; } }
        else o.reason = usingTarget ? "hold: delivered goodput below target" : "hold: content-limited (encoder below target)";
    }
    if (nb != b) { c->kbps = nb; c->lastChange = s->now; c->good = c->bad = 0; o.changed = 1; o.kbps = nb; }
    o.atFloor = c->kbps <= c->minKbps;
    if (o.atFloor) { if (!c->floorSince) c->floorSince = s->now; } else c->floorSince = 0;
    return o;
}
#endif
