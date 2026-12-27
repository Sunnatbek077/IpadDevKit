// pd_rxacct.h — PersonalDisplay v0.9.1 host-side accounting of receiver reports (plain C99, host only).
// v0.9.0 summed per-interval deltas, so a lost or reordered UDP report silently shortened "coverage" and undercounted draws.
// v0.9.1 reports (PD_CAP_REPORT2) carry a report sequence, receiver uptime and CUMULATIVE counters: a window is
// last-minus-first, so missing reports cost resolution, never accuracy; reordered/duplicate reports are discarded.
// Legacy 20-word reports fall back to summing deltas and are flagged `legacy` (coverage then understates wall time).
// `maxOfReportP99Us` is the MAXIMUM of per-report p99 values, NOT a global p99 (a true global histogram exists only in the
// iPad's own log, [PRESENT-STATS] and [SESSION-SUMMARY]).
#ifndef PD_RXACCT_H
#define PD_RXACCT_H
#include "pd_proto.h"
typedef struct {
    int have, legacySeen, v2Seen; uint32_t lastSeq;
    uint32_t firstUp, lastUp, firstPres, lastPres, firstComp, lastComp, firstLost, lastLost;   // v2 cumulative bookkeeping
    uint64_t legMs, legPres, legComp, legLost;                                                 // legacy delta sums
    uint64_t reports, missing, reordered; uint32_t maxOfReportP99Us, maxActiveGapP99Us, stalls, vsyncMissed;
} PDRxAcct;
typedef struct { uint64_t coverageMs, presented, completed, lost, reports, missing, reordered; int legacy; double presentedFps; uint32_t maxOfReportP99Us, maxActiveGapP99Us, stalls, vsyncMissed; } PDRxWin;
static inline void pdra_init(PDRxAcct *a) { memset(a, 0, sizeof *a); }
// words: report words, n: count (>=20). Returns 1 if accepted.
static inline int pdra_add(PDRxAcct *a, const uint32_t *w, unsigned n) {
    if (n < PD_REPORT_WORDS) return 0;
    if (w[12] > a->maxOfReportP99Us) a->maxOfReportP99Us = w[12];
    if (n >= PD_REPORT_WORDS_V2) {
        uint32_t seq = w[20];
        if (a->have && (int32_t)(seq - a->lastSeq) <= 0) { a->reordered++; return 0; }
        if (a->have) a->missing += (uint32_t)(seq - a->lastSeq - 1);
        if (!a->v2Seen || !a->have) { a->firstUp = w[21]; a->firstPres = w[22]; a->firstComp = w[23]; a->firstLost = w[24]; }
        a->lastSeq = seq; a->lastUp = w[21]; a->lastPres = w[22]; a->lastComp = w[23]; a->lastLost = w[24];
        if (w[25] > a->maxActiveGapP99Us) a->maxActiveGapP99Us = w[25];
        a->stalls += w[26]; a->vsyncMissed += w[27]; a->v2Seen = 1; a->have = 1;
    } else { a->legMs += w[0]; a->legPres += w[11]; a->legComp += w[1]; a->legLost += w[2]; a->legacySeen = 1; }
    a->reports++; return 1;
}
// Close the current window and start the next one from the last accepted report (contiguous, no gaps between windows).
static inline PDRxWin pdra_window(PDRxAcct *a) {
    PDRxWin o; memset(&o, 0, sizeof o);
    if (a->v2Seen) { o.coverageMs = (uint32_t)(a->lastUp - a->firstUp); o.presented = (uint32_t)(a->lastPres - a->firstPres); o.completed = (uint32_t)(a->lastComp - a->firstComp); o.lost = (uint32_t)(a->lastLost - a->firstLost); }
    else { o.coverageMs = a->legMs; o.presented = a->legPres; o.completed = a->legComp; o.lost = a->legLost; o.legacy = 1; }
    o.reports = a->reports; o.missing = a->missing; o.reordered = a->reordered; o.maxOfReportP99Us = a->maxOfReportP99Us; o.maxActiveGapP99Us = a->maxActiveGapP99Us; o.stalls = a->stalls; o.vsyncMissed = a->vsyncMissed;
    o.presentedFps = o.coverageMs ? o.presented * 1000.0 / (double)o.coverageMs : 0;
    int v2 = a->v2Seen, have = a->have; uint32_t ls = a->lastSeq, lu = a->lastUp, lp = a->lastPres, lc = a->lastComp, ll = a->lastLost;
    memset(a, 0, sizeof *a); a->v2Seen = v2; a->have = have; a->lastSeq = ls; a->firstUp = a->lastUp = lu; a->firstPres = a->lastPres = lp; a->firstComp = a->lastComp = lc; a->firstLost = a->lastLost = ll;
    return o;
}
#endif
