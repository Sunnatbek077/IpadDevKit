// pd_content.h — PersonalDisplay v0.9.1 content-aware encoder bitrate (plain C99, host only, portable, unit-tested).
// Classifies the screen from what the capture/encoder actually produced per interval (frames/s of NEW content, non-key bytes) and
// returns the encoder AverageBitRate. The congestion controller (pd_cc.h) stays the authority on what the LINK can carry:
//        encoderKbps <= ccKbps always;  pacing/repair budgets keep using ccKbps.
// Classes: IDLE (<3 new frames/s) · UI (interaction, 3..18/s) · SCROLL (>=18/s for <1.5 s or moderate) · VIDEO (>=24/s sustained >=1.5 s).
// Anti-oscillation: attack (more demand) applies at once; release needs 2 s of continuous lower class; applied value changes only if it
// differs >=12 % and >=0.75 s since the last change (attack exempt). Floor: never below max(minKbps, 40 % of ccKbps) — no collapse.
// Resolution, frame rate and frame duplication are never touched here.
#ifndef PD_CONTENT_H
#define PD_CONTENT_H
#include <math.h>
#include <stdint.h>
#include <string.h>
typedef enum { PDC_IDLE = 0, PDC_UI, PDC_SCROLL, PDC_VIDEO } PDContentClass;
static inline const char *pdc_name(PDContentClass c) { static const char *n[] = { "idle", "ui", "scroll", "video" }; return n[(int)c & 3]; }
typedef struct {
    PDContentClass cls, candidate; double candSince, busySince, fpsEwma, bpfEwma, lastChange; int encKbps; int init;
    uint64_t changes, attacks, releases, classChanges; uint32_t perClassIntervals[4];
} PDContent;
static inline void pdcontent_init(PDContent *c) { memset(c, 0, sizeof *c); c->cls = PDC_VIDEO; c->candidate = PDC_VIDEO; }   // start conservative: full rate
// One call per rate-control interval (~250 ms). dFrames/dBytes: NON-key frames and their bytes produced in the interval.
static inline PDContentClass pdc_classify(PDContent *c, double now, double interval, uint32_t dFrames, uint64_t dBytes) {
    if (interval < 0.05) interval = 0.05;
    double fps = dFrames / interval, bpf = dFrames ? (double)dBytes / dFrames : 0;
    c->fpsEwma = c->init ? 0.5 * c->fpsEwma + 0.5 * fps : fps; c->bpfEwma = dFrames ? (c->init ? 0.7 * c->bpfEwma + 0.3 * bpf : bpf) : c->bpfEwma; c->init = 1;
    if (c->fpsEwma >= 18.0) { if (c->busySince == 0) c->busySince = now; } else if (c->fpsEwma < 12.0) c->busySince = 0;
    PDContentClass raw;
    if (c->fpsEwma < 3.0) raw = PDC_IDLE;
    else if (c->fpsEwma < 18.0) raw = PDC_UI;
    else if (c->fpsEwma >= 24.0 && c->busySince > 0 && now - c->busySince >= 1.5) raw = PDC_VIDEO;
    else raw = PDC_SCROLL;
    c->perClassIntervals[raw]++;
    if (raw > c->cls) { c->cls = raw; c->candidate = raw; c->candSince = now; c->classChanges++; c->attacks++; }             // attack: immediate
    else if (raw < c->cls) {
        if (c->candidate != raw || c->candSince == 0) { c->candidate = raw; c->candSince = now; }
        if (now - c->candSince >= 2.0) { c->cls = raw; c->classChanges++; c->releases++; c->candSince = 0; }               // release: 2 s dwell
    } else { c->candidate = c->cls; c->candSince = 0; }
    return c->cls;
}
static inline double pdc_fraction(PDContentClass k) { return k == PDC_IDLE ? 0.40 : k == PDC_UI ? 0.60 : k == PDC_SCROLL ? 0.85 : 1.0; }
// Returns the encoder bitrate to apply (kbps). *changed=1 when it differs from the previously returned value.
static inline int pdc_encoder_kbps(PDContent *c, double now, int ccKbps, int minKbps, int *changed) {
    int want = (int)llround(ccKbps * pdc_fraction(c->cls));
    int floor_ = (int)llround(ccKbps * 0.40); if (floor_ < minKbps) floor_ = minKbps;
    if (floor_ > ccKbps) floor_ = ccKbps;
    if (want < floor_) want = floor_;
    if (want > ccKbps) want = ccKbps;
    *changed = 0;
    if (!c->encKbps) { c->encKbps = want; c->lastChange = now; *changed = 1; return want; }
    if (c->encKbps > ccKbps) { c->encKbps = ccKbps > floor_ ? ccKbps : floor_; if (c->encKbps > ccKbps) c->encKbps = ccKbps; c->lastChange = now; c->changes++; *changed = 1; return c->encKbps; }   // CC decrease is never delayed
    int up = want > c->encKbps; double rel = fabs((double)want - c->encKbps) / (c->encKbps ? c->encKbps : 1);
    if (up || (rel >= 0.12 && now - c->lastChange >= 0.75)) { if (want != c->encKbps && (up || rel >= 0.12)) { c->encKbps = want; c->lastChange = now; c->changes++; *changed = 1; } }
    return c->encKbps;
}
#endif
