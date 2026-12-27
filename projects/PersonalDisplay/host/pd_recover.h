// pd_recover.h — PersonalDisplay v0.9.1 IDR recovery state machine (plain C99). Shared by host/ and ipad/.
//
// Receiver half (PDRecvRec): ONE recovery episode ("epoch") at a time. Any number of loss/decoder events during an
// episode only refresh the hint sequence; they never open a second episode and never reset the retry timer.
// Requests are retried with exponential, RTT-aware timeouts, bounded in number. The episode ends only when the
// receiver CONFIRMS recovery (a key frame decoded and handed to the presenter) - sending a request is not recovery.
// While an episode is open the receiver must not spend repair traffic on dependent (non-key) frames.
//
// Sender half (PDSendRec): de-duplicates requests by epoch, ignores requests for a loss that a key frame already in
// flight will fix, honours a minimum IDR gap that grows when requests keep coming (storm guard), and tells the caller
// why a request was accepted or refused so it can be logged and counted.
#ifndef PD_RECOVER_H
#define PD_RECOVER_H
#include <stdint.h>
#include <string.h>
#include <math.h>

// ----------------------------------------------------------------------------------------------- receiver half ---
#define PDRR_MAX_ATTEMPTS 8      // after this many unanswered requests the episode is declared FAILED (caller rebuilds the session)
typedef enum { PDRR_IDLE = 0, PDRR_WAIT = 1 } PDRRState;
typedef struct {
    PDRRState st; uint32_t epoch, hintSeq; unsigned attempt; double started, nextSend, lastSent;
    uint64_t episodes, requests, confirmed, failed, merged; double lastRecoveryS, maxRecoveryS, sumRecoveryS;
} PDRecvRec;
static inline void pdrr_init(PDRecvRec *r) { memset(r, 0, sizeof *r); }
static inline int pdrr_active(const PDRecvRec *r) { return r->st != PDRR_IDLE; }
// Something needs a key frame (reassembly loss, decoder error, startup). `now` receiver monotonic seconds.
static inline void pdrr_need(PDRecvRec *r, double now, uint32_t seq) {
    if (r->st == PDRR_IDLE) {
        r->st = PDRR_WAIT; r->epoch++; r->hintSeq = seq; r->attempt = 0; r->started = now; r->nextSend = now; r->episodes++;
    } else { r->merged++; if ((int32_t)(seq - r->hintSeq) > 0) r->hintSeq = seq; }
}
// Timeout before the next retry after `attempt` requests: max(150 ms, 2.5*RTT+40 ms) * 2^(attempt-1), capped at 1.5 s.
static inline double pdrr_timeout(unsigned attempt, double rtt) {
    double base = 2.5 * rtt + 0.040; if (base < 0.150) base = 0.150;
    double d = base * ldexp(1.0, (int)(attempt ? attempt - 1 : 0)); return d > 1.5 ? 1.5 : d;
}
typedef struct { int send; int failed; uint32_t epoch, seq; unsigned attempt; } PDRRAction;
// Poll every loop iteration. send=1 -> transmit an IDR request {seq, reason, epoch, attempt}. failed=1 -> give up.
static inline PDRRAction pdrr_poll(PDRecvRec *r, double now, double rtt) {
    PDRRAction a = { 0, 0, r->epoch, r->hintSeq, r->attempt };
    if (r->st != PDRR_WAIT || now < r->nextSend) return a;
    if (r->attempt >= PDRR_MAX_ATTEMPTS) { a.failed = 1; r->failed++; r->st = PDRR_IDLE; return a; }
    r->attempt++; r->requests++; r->lastSent = now; r->nextSend = now + pdrr_timeout(r->attempt, rtt);
    a.send = 1; a.attempt = r->attempt; a.seq = r->hintSeq; return a;
}
// A key frame was decoded and presented/handed to the renderer: recovery confirmed.
static inline void pdrr_confirm(PDRecvRec *r, double now) {
    if (r->st != PDRR_WAIT) return;
    double d = now - r->started; r->st = PDRR_IDLE; r->confirmed++; r->lastRecoveryS = d; r->sumRecoveryS += d; if (d > r->maxRecoveryS) r->maxRecoveryS = d;
}
static inline void pdrr_reset(PDRecvRec *r) { r->st = PDRR_IDLE; }

// ------------------------------------------------------------------------------------------------- sender half ---
typedef enum { PDSR_ACCEPT = 0, PDSR_STALE_EPOCH, PDSR_IN_FLIGHT, PDSR_COALESCED, PDSR_RATE_LIMITED } PDSRDecision;
static inline const char *pdsr_str(PDSRDecision d) {
    switch (d) { case PDSR_ACCEPT: return "accept"; case PDSR_STALE_EPOCH: return "stale-epoch"; case PDSR_IN_FLIGHT: return "key-in-flight";
                 case PDSR_COALESCED: return "coalesced"; default: return "rate-limited"; }
}
typedef struct {
    uint32_t epoch; int haveEpoch; int scheduled;            // key frame requested but not yet emitted
    int haveKey; uint32_t lastKeySeq; double lastKeyT;
    double acc[8]; unsigned nacc;                            // accept times for the storm guard
    uint64_t counts[5];
} PDSendRec;
static inline void pdsr_init(PDSendRec *s) { memset(s, 0, sizeof *s); }
static inline double pdsr_min_gap(PDSendRec *s, double now) {
    unsigned recent = 0; for (unsigned i = 0; i < s->nacc; i++) if (now - s->acc[i] < 2.0) recent++;
    return recent > 3 ? 0.50 : (recent > 1 ? 0.20 : 0.10);   // storm guard: back off when IDRs keep being requested
}
// legacy (v0.9.0 payload, no epoch): epoch=0 attempt=0 is passed by the caller.
static inline PDSRDecision pdsr_request(PDSendRec *s, double now, uint32_t epoch, unsigned attempt, uint32_t failedSeq, double rtt) {
    PDSRDecision d = PDSR_ACCEPT;
    if (epoch && s->haveEpoch && (int32_t)(epoch - s->epoch) < 0) d = PDSR_STALE_EPOCH;
    else if (s->scheduled) d = PDSR_COALESCED;
    else if (s->haveKey && (int32_t)(failedSeq - s->lastKeySeq) < 0 && attempt <= 1 && now - s->lastKeyT < fmax(0.10, 2.0 * rtt)) d = PDSR_IN_FLIGHT;
    else if (s->haveKey && now - s->lastKeyT < pdsr_min_gap(s, now) * (attempt > 2 ? 1.0 : 1.0)) d = PDSR_RATE_LIMITED;
    if (epoch && (!s->haveEpoch || (int32_t)(epoch - s->epoch) > 0)) { s->epoch = epoch; s->haveEpoch = 1; }
    s->counts[d]++;
    if (d == PDSR_ACCEPT) {
        s->scheduled = 1;
        if (s->nacc < 8) s->acc[s->nacc++] = now; else { memmove(s->acc, s->acc + 1, 7 * sizeof s->acc[0]); s->acc[7] = now; }
    }
    return d;
}
static inline void pdsr_key_sent(PDSendRec *s, uint32_t seq, double now) { s->scheduled = 0; s->haveKey = 1; s->lastKeySeq = seq; s->lastKeyT = now; }
static inline void pdsr_reset(PDSendRec *s) { pdsr_init(s); }
#endif
