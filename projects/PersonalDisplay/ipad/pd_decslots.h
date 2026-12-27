// pd_decslots.h — PersonalDisplay v0.9.1 bounded in-flight table for asynchronous VideoToolbox decode (plain C99 + pthreads).
//
// Why a table instead of a pointer refCon: VideoToolbox hands our sourceFrameRefCon back from ITS thread, possibly after
// DecodeFrame returned an error (or never, or twice, depending on the OS build). A pointer to a heap context would then be a
// use-after-free or a leak. Here the refCon is a 32-bit TOKEN {generation|slot}. A callback with an unknown, stale or
// duplicate token is recognised and ignored (the caller still releases the image it was handed), so no sequence of
// callbacks can touch freed memory or release anything twice. The table itself lives inside the heap-allocated decoder
// object, which outlives the VT session (teardown waits / is watchdogged before the object is freed).
//   * at most `maxInflight` frames in flight (bounded memory, bounded latency)
//   * epoch guard: results that finish after a resync are flagged stale and never presented
//   * monotonic presentation guard: out-of-order or late completions are dropped, never shown
#ifndef PD_DECSLOTS_H
#define PD_DECSLOTS_H
#include <pthread.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>
#include "pd_net.h"   // pdn_now()

#define PD_DS_N 8u
typedef struct { uint32_t gen; int state; uint32_t seq, epoch; uint8_t key; double complete, submitT; } PDDSlot;   // state 0 free, 1 submitted
typedef struct { uint32_t seq, epoch; uint8_t key; double complete, submitT; int stale; } PDDDone;
typedef struct {
    pthread_mutex_t m; PDDSlot s[PD_DS_N]; uint32_t nextGen, epoch, lastShown; int haveShown; unsigned inflight, maxInflight, hiWater;
    uint64_t submitted, completed, staleEpoch, spurious, aborted, late, rejectedFull;
} PDDSlots;

static inline void pdds_init(PDDSlots *t, unsigned maxInflight) {
    memset(t, 0, sizeof *t); pthread_mutex_init(&t->m, NULL); t->maxInflight = maxInflight > PD_DS_N ? PD_DS_N : (maxInflight ? maxInflight : 1); t->nextGen = 1;
}
static inline void pdds_destroy(PDDSlots *t) { pthread_mutex_destroy(&t->m); }
// Returns a non-zero token, or 0 when the in-flight bound is reached (caller must not submit).
static inline uint32_t pdds_acquire_ep(PDDSlots *t, uint32_t seq, uint8_t key, double complete, double now, uint32_t epoch) {
    pthread_mutex_lock(&t->m);
    if (t->inflight >= t->maxInflight) { t->rejectedFull++; pthread_mutex_unlock(&t->m); return 0; }
    for (uint32_t i = 0; i < PD_DS_N; i++) if (t->s[i].state == 0) {
        uint32_t g = t->nextGen++ & 0x0FFFFFFFu; if (!g) g = t->nextGen++ & 0x0FFFFFFFu;
        t->s[i] = (PDDSlot){ g, 1, seq, epoch, key, complete, now };
        t->inflight++; if (t->inflight > t->hiWater) t->hiWater = t->inflight; t->submitted++;
        pthread_mutex_unlock(&t->m); return (g << 4) | i;
    }
    pthread_mutex_unlock(&t->m); return 0;   // unreachable while inflight < maxInflight <= PD_DS_N
}
static inline uint32_t pdds_acquire(PDDSlots *t, uint32_t seq, uint8_t key, double complete, double now) {
    pthread_mutex_lock(&t->m); uint32_t e = t->epoch; pthread_mutex_unlock(&t->m); return pdds_acquire_ep(t, seq, key, complete, now, e);
}
// VT output callback. Returns 1 if the token was live (out filled, slot freed); 0 for a spurious/duplicate/stale token.
// `curEpoch` is the receiver's CURRENT epoch (the caller's own epoch counter); out->stale = submit epoch != curEpoch.
static inline int pdds_complete_ep(PDDSlots *t, uint32_t token, uint32_t curEpoch, PDDDone *out) {
    uint32_t i = token & 15u, g = token >> 4; int ok = 0;
    pthread_mutex_lock(&t->m);
    if (token && i < PD_DS_N && t->s[i].state == 1 && t->s[i].gen == g) {
        PDDSlot *s = &t->s[i]; out->seq = s->seq; out->epoch = s->epoch; out->key = s->key; out->complete = s->complete; out->submitT = s->submitT;
        out->stale = s->epoch != curEpoch; if (out->stale) t->staleEpoch++; else t->completed++;
        memset(s, 0, sizeof *s); t->inflight--; ok = 1;
    } else t->spurious++;
    pthread_mutex_unlock(&t->m); return ok;
}
static inline int pdds_complete(PDDSlots *t, uint32_t token, PDDDone *out) {
    pthread_mutex_lock(&t->m); uint32_t e = t->epoch; pthread_mutex_unlock(&t->m); return pdds_complete_ep(t, token, e, out);
}
// Age (s) of the oldest in-flight slot, 0 if none. A growing value with no callbacks is the decoder watchdog condition.
static inline double pdds_oldest_age(PDDSlots *t, double now) {
    double a = 0; pthread_mutex_lock(&t->m);
    for (uint32_t i = 0; i < PD_DS_N; i++) if (t->s[i].state == 1 && now - t->s[i].submitT > a) a = now - t->s[i].submitT;
    pthread_mutex_unlock(&t->m); return a;
}
// DecodeFrame failed synchronously. Returns 1 if we freed the slot (so no callback may come), 0 if a callback already did.
static inline int pdds_abort(PDDSlots *t, uint32_t token) {
    uint32_t i = token & 15u, g = token >> 4; int ok = 0;
    pthread_mutex_lock(&t->m);
    if (token && i < PD_DS_N && t->s[i].state == 1 && t->s[i].gen == g) { memset(&t->s[i], 0, sizeof t->s[i]); t->inflight--; t->aborted++; ok = 1; }
    pthread_mutex_unlock(&t->m); return ok;
}
// Invalidate everything in flight (resync). Late results are flagged stale; slots are freed as their callbacks arrive.
static inline uint32_t pdds_bump_epoch(PDDSlots *t) { pthread_mutex_lock(&t->m); uint32_t e = ++t->epoch; t->haveShown = 0; pthread_mutex_unlock(&t->m); return e; }
static inline int pdds_may_present(PDDSlots *t, uint32_t seq) {
    int ok; pthread_mutex_lock(&t->m);
    ok = !t->haveShown || (int32_t)(seq - t->lastShown) > 0; if (ok) { t->lastShown = seq; t->haveShown = 1; } else t->late++;
    pthread_mutex_unlock(&t->m); return ok;
}
static inline unsigned pdds_inflight(PDDSlots *t) { pthread_mutex_lock(&t->m); unsigned n = t->inflight; pthread_mutex_unlock(&t->m); return n; }
// Teardown helper: wait (bounded) until all callbacks have retired their slots. Returns 1 when idle, 0 on timeout.
static inline int pdds_wait_idle(PDDSlots *t, double timeoutS) {
    double end = pdn_now() + timeoutS;
    for (;;) {
        if (pdds_inflight(t) == 0) return 1;
        if (pdn_now() >= end) return 0;
        usleep(1000);
    }
}
#endif
