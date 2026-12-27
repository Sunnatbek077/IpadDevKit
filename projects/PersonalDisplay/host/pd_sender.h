// pd_sender.h — PersonalDisplay v0.9.1 dedicated paced UDP sender thread (plain C99 + pthreads, host only).
//
// v0.9.0 paced INLINE: transmit() ran on the transport queue and paceWait() usleep()-ed there, and NACK retransmits were paced inline
// on the feedback thread, so a retransmit burst could delay report/IDR/PING handling (audit hypothesis, see ENGINEERING-REPORT.md).
// Here exactly ONE thread (the sender) ever sleeps for pacing. Everyone else only pushes into the bounded PDSendQ under a short lock.
//
// Lifetime rule (FIXED in the final v0.9.1 candidate): pd_sq_next() builds the complete datagram into PDSOut.pkt before it releases the
// queue's reference, so the sender never reads frame memory after release. The caller does NOT need to keep a reference alive for
// the sender's sake (the host txRing reference exists for NACK retransmit lookup only). Regression: tests/test_lifetime.c.
#ifndef PD_SENDER_H
#define PD_SENDER_H
#include <pthread.h>
#include <sys/socket.h>
#include <errno.h>
#include <unistd.h>
#include <sys/time.h>
#include <sched.h>
#include <stdint.h>
#include <string.h>
#include "pd_proto.h"
#include "pd_net.h"
#include "pd_sendq.h"

typedef struct {
    PDSendQ q; pthread_mutex_t m; pthread_cond_t c; pthread_t th; int started; volatile int stop;
    int fd;                                                        // connected, non-blocking UDP socket (owned by the caller)
    void (*frameSent)(void *ctx, uint32_t seq, double t); void (*staleFlushed)(void *ctx, unsigned n); void *ctx;
    double staleAge;                                               // flush not-yet-started delta frames older than this (0 = never)
    // counters (guarded by m)
    uint64_t dgSent, wireBytes, eagain, sendErr, sleeps, framesDone, maxQueueFrames; uint32_t lastErrno;
} PDSender;

static inline void pds_wake(PDSender *s) { pthread_cond_signal(&s->c); }

static inline void *pds_main(void *p) {
    PDSender *s = p; pthread_mutex_lock(&s->m);
    while (!s->stop) {
        double now = pdn_now(); unsigned flushed = 0;
        if (s->staleAge > 0) flushed = pd_sq_flush_stale(&s->q, now, s->staleAge);
        if (flushed && s->staleFlushed) { pthread_mutex_unlock(&s->m); s->staleFlushed(s->ctx, flushed); pthread_mutex_lock(&s->m); if (s->stop) break; }
        PDSOut o; double wait = 0.05; unsigned fnBefore = s->q.fn;
        if (pd_sq_next(&s->q, now, &o, &wait)) {
            const uint8_t *pkt = o.pkt;   // self-contained copy made inside pd_sq_next while the queue still owned the frame
            ssize_t w = send(s->fd, pkt, o.n + PD_VHDR, 0);
            if (w < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == ENOBUFS || errno == EINTR)) { sched_yield(); w = send(s->fd, pkt, o.n + PD_VHDR, 0); }
            if (w == (ssize_t)(o.n + PD_VHDR)) { s->dgSent++; s->wireBytes += (uint64_t)w; }
            else if (w < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == ENOBUFS)) s->eagain++;   // local congestion: receiver NACKs it
            else { s->sendErr++; s->lastErrno = (uint32_t)errno; }                                          // e.g. ECONNREFUSED: control TCP reports the peer gone
            if (s->q.fn > s->maxQueueFrames) s->maxQueueFrames = s->q.fn;
            if (!o.repair && s->q.fn < fnBefore) {                                                         // this datagram completed its frame
                s->framesDone++; uint32_t seq = o.h.seq; void (*cb)(void *, uint32_t, double) = s->frameSent;
                if (cb) { pthread_mutex_unlock(&s->m); cb(s->ctx, seq, pdn_now()); pthread_mutex_lock(&s->m); }
            }
            continue;
        }
        s->sleeps++;
        if (wait <= 0.003) { pthread_mutex_unlock(&s->m); double us = wait * 1e6; if (us < 100) us = 100; if (us > 3000) us = 3000; usleep((useconds_t)us); pthread_mutex_lock(&s->m); }
        else {
            struct timeval tv; gettimeofday(&tv, NULL); double t = (double)tv.tv_sec + tv.tv_usec * 1e-6 + (wait > 0.05 ? 0.05 : wait);
            struct timespec ts; ts.tv_sec = (time_t)t; ts.tv_nsec = (long)((t - (double)ts.tv_sec) * 1e9);
            pthread_cond_timedwait(&s->c, &s->m, &ts);
        }
    }
    pthread_mutex_unlock(&s->m); return NULL;
}
static inline void pds_init(PDSender *s, int fd, uint32_t token, void (*retain)(void *), void (*release)(void *),
                            void (*frameSent)(void *, uint32_t, double), void (*staleFlushed)(void *, unsigned), void *ctx) {
    memset(s, 0, sizeof *s); pthread_mutex_init(&s->m, NULL); pthread_cond_init(&s->c, NULL);
    pd_sq_init(&s->q, token, retain, release); s->fd = fd; s->frameSent = frameSent; s->staleFlushed = staleFlushed; s->ctx = ctx;
}
static inline int pds_start(PDSender *s) { s->stop = 0; if (pthread_create(&s->th, NULL, pds_main, s) != 0) return -1; s->started = 1; return 0; }
// Stops the thread and releases every queued reference exactly once.
static inline void pds_stop(PDSender *s) {
    if (s->started) { pthread_mutex_lock(&s->m); s->stop = 1; pthread_cond_signal(&s->c); pthread_mutex_unlock(&s->m); pthread_join(s->th, NULL); s->started = 0; }
    pthread_mutex_lock(&s->m); pd_sq_clear(&s->q); pthread_mutex_unlock(&s->m);
}
static inline void pds_destroy(PDSender *s) { pds_stop(s); pthread_mutex_destroy(&s->m); pthread_cond_destroy(&s->c); }
// Takes ownership of one reference to `owner` on success (return 1); on 0 the caller still owns it (queue full).
static inline int pds_push(PDSender *s, uint32_t seq, uint64_t pts, int key, const uint8_t *data, uint32_t len, void *owner) {
    pthread_mutex_lock(&s->m); int ok = pd_sq_push_frame(&s->q, seq, pts, key, data, len, owner, pdn_now()); if (s->q.fn > s->maxQueueFrames) s->maxQueueFrames = s->q.fn;
    pthread_mutex_unlock(&s->m); if (ok) pds_wake(s); return ok;
}
static inline unsigned pds_repair(PDSender *s, double maxAge, uint32_t seq, uint64_t pts, int key, const uint8_t *data, uint32_t len, void *owner, double sentAt, const uint16_t *rg, unsigned np) {
    pthread_mutex_lock(&s->m); unsigned n = pd_sq_repair(&s->q, pdn_now(), maxAge, seq, pts, key, data, len, owner, sentAt, rg, np); pthread_mutex_unlock(&s->m);
    if (n) pds_wake(s); return n;
}
static inline void pds_set_rates(PDSender *s, double paceBps, double repairBps) { pthread_mutex_lock(&s->m); pd_sq_set_rates(&s->q, paceBps, repairBps); pthread_mutex_unlock(&s->m); }
static inline void pds_set_pacing(PDSender *s, int on) { pthread_mutex_lock(&s->m); s->q.pacing = on; pthread_mutex_unlock(&s->m); }
static inline unsigned pds_queued(PDSender *s) { pthread_mutex_lock(&s->m); unsigned n = s->q.fn; pthread_mutex_unlock(&s->m); return n; }
#endif
