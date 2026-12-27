// pd_decasync.h — PersonalDisplay v0.9.1 asynchronous decode controller (portable C + pthreads; the VideoToolbox calls stay in main.m).
//
// main.m calls pdda_submit_begin() before VTDecompressionSessionDecodeFrame(..., EnableAsynchronousDecompression, token) and
// pdda_on_output() from the VT output callback. Everything that decides what is presented, dropped, or failed lives HERE so it can be
// tested with a fake "VideoToolbox" thread (tests/test_decoder.c).
//
// Guarantees (see test_decoder.c):
//   * in-flight frames <= maxInflight (bounded memory: each in-flight frame pins one compressed sample)
//   * the callback context outlives every callback: the controller is heap allocated by the iPad app and freed only after
//     pdda_close() reports no callback is running; if VT never retires a frame the context is LEAKED (tiny) rather than freed under it
//   * the sink (receiver state) is reachable only under `m`; pdda_close() clears it under `m`, so a callback can never touch a receiver
//     that has been torn down, and a stale session's callbacks cannot reach a newer session (each session owns its own PDDecA)
//   * unknown / duplicate / stale-token callbacks are counted and ignored; stale-epoch frames are never presented
//   * presentation order is strictly increasing in seq (late/out-of-order completions are dropped, never shown)
//   * error / dropped-frame callbacks trigger exactly one fail() per frame, which forces a key-frame resync
#ifndef PD_DECASYNC_H
#define PD_DECASYNC_H
#include "pd_decslots.h"
#include <stdatomic.h>

typedef struct {
    uint32_t (*epoch)(void *sink);                                                  // receiver's current epoch
    void (*fail)(void *sink, uint32_t seq, int why);                                // decoder error: caller marks needKey + epoch++ (resync)
    void (*present)(void *sink, const PDDDone *d, const void *image, int64_t pts);  // image is borrowed for the duration of the call
    void (*stat)(void *sink, double decodeMs);
} PDDecOps;
enum { PDDA_OK = 0, PDDA_ERR_STATUS = 1, PDDA_ERR_NOIMAGE = 2, PDDA_ERR_DROPPED = 3, PDDA_ERR_SUBMIT = 4, PDDA_ERR_TIMEOUT = 5 };

typedef struct {
    pthread_mutex_t m; void *sink; const PDDecOps *ops; PDDSlots slots; int closed;
    uint64_t presented, failed, stale, late, spurious, noSink, wdTrips, submitFull;
    double lastCallbackT;
} PDDecA;

// sessionId seeds the token generation so a token from an older decoder session can never match a live slot of a newer one (defence in depth:
// callbacks are already routed to the controller that created them via the VT output refCon).
static inline void pdda_init(PDDecA *a, const PDDecOps *ops, void *sink, unsigned maxInflight, uint32_t sessionId) {
    memset(a, 0, sizeof *a); pthread_mutex_init(&a->m, NULL); a->ops = ops; a->sink = sink; pdds_init(&a->slots, maxInflight); a->lastCallbackT = pdn_now();
    a->slots.nextGen = 1u + (((sessionId + 1u) * 0x9E3779B1u) >> 8 & 0x0FFFFFFu);
}
// Decode queue thread. Returns a token (>0), or 0 if no slot became free within waitS (caller: treat as decoder stall -> resync).
static inline uint32_t pdda_submit_begin(PDDecA *a, uint32_t seq, uint8_t key, double complete, uint32_t epoch, double waitS) {
    double t0 = pdn_now(), dl = t0 + waitS;
    for (;;) {
        uint32_t tk = pdds_acquire_ep(&a->slots, seq, key, complete, pdn_now(), epoch); if (tk) return tk;
        if (pdn_now() >= dl) { pthread_mutex_lock(&a->m); a->submitFull++; pthread_mutex_unlock(&a->m); return 0; }
        usleep(300);
    }
}
// Decode queue thread: VTDecompressionSessionDecodeFrame returned an error. If the slot is still ours, free it (no callback will come).
static inline void pdda_submit_failed(PDDecA *a, uint32_t token) { pdds_abort(&a->slots, token); }

// VT output thread. status/image exactly as VideoToolbox gave them; dropped = (infoFlags & kVTDecodeInfo_FrameDropped).
static inline void pdda_on_output(PDDecA *a, uint32_t token, int status, int dropped, const void *image, int64_t pts) {
    PDDDone d; pthread_mutex_lock(&a->m);
    void *sink = a->sink; uint32_t cur = (sink && a->ops->epoch) ? a->ops->epoch(sink) : 0;
    if (!pdds_complete_ep(&a->slots, token, cur, &d)) { a->spurious++; pthread_mutex_unlock(&a->m); return; }   // unknown / duplicate / already aborted
    a->lastCallbackT = pdn_now();
    if (!sink) { a->noSink++; pthread_mutex_unlock(&a->m); return; }                                           // session closed: slot retired, nothing presented
    if (status != 0 || !image || dropped) {
        if (!d.stale) { a->failed++; a->ops->fail(sink, d.seq, status != 0 ? PDDA_ERR_STATUS : dropped ? PDDA_ERR_DROPPED : PDDA_ERR_NOIMAGE); }
        else a->stale++;
        pthread_mutex_unlock(&a->m); return;
    }
    if (d.stale) { a->stale++; pthread_mutex_unlock(&a->m); return; }
    if (!pdds_may_present(&a->slots, d.seq)) { a->late++; pthread_mutex_unlock(&a->m); return; }
    a->presented++; a->ops->present(sink, &d, image, pts);
    if (a->ops->stat) a->ops->stat(sink, (pdn_now() - d.submitT) * 1000.0);
    pthread_mutex_unlock(&a->m);
}
// Network/watchdog thread: 1 when frames are in flight but nothing has completed for limitS (missing callbacks). Counted once per call that trips.
static inline int pdda_watchdog(PDDecA *a, double now, double limitS) {
    double age = pdds_oldest_age(&a->slots, now); if (age < limitS) return 0;
    pthread_mutex_lock(&a->m); a->wdTrips++; pthread_mutex_unlock(&a->m); return 1;
}
// Teardown step 1 (owner thread): detach the sink. After this returns no callback can reach the receiver (they only retire their slots).
static inline void pdda_detach(PDDecA *a) { pthread_mutex_lock(&a->m); a->sink = NULL; a->closed = 1; pthread_mutex_unlock(&a->m); }
// Teardown step 2: wait (bounded) for callbacks to retire. Returns 1 if clean and the struct may be destroyed/freed; 0 if frames never
// retired (caller must LEAK the struct: VideoToolbox may still call back into it).
static inline int pdda_wait(PDDecA *a, double timeoutS) {
    int idle = pdds_wait_idle(&a->slots, timeoutS);
    pthread_mutex_lock(&a->m); pthread_mutex_unlock(&a->m);   // a callback may still be inside the lock after retiring its slot
    return idle;
}
static inline int pdda_close(PDDecA *a, double timeoutS) { pdda_detach(a); return pdda_wait(a, timeoutS); }
static inline void pdda_destroy(PDDecA *a) { pdds_destroy(&a->slots); pthread_mutex_destroy(&a->m); }
#endif
