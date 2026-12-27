// pd_conn.h — PersonalDisplay v0.9.1 session lifecycle primitives (plain C99 + pthreads). Shared by host/ and ipad/.
//   PDFd       descriptor with single ownership, generation stamp and race-free shutdown/close (no use-after-close, no FD reuse)
//   PDBackoff  capped exponential reconnect delay with jitter
//   PDExit     classification of why a session ended (deliberate vs transport failure vs setup failure)
//   PDGate     "newest session wins" gate: a new connection cancels the active one and waits for it with a bound,
//              so a stale or half-dead session can never block the listener
#ifndef PD_CONN_H
#define PD_CONN_H
#include <pthread.h>
#include <stdint.h>
#include <unistd.h>
#include <sys/socket.h>
#include <math.h>
#include <errno.h>
#include <string.h>
#include <time.h>
#include "pd_net.h"   // pdn_now(): mach time on iOS 8 (no clock_gettime before iOS 10)

// ------------------------------------------------------------------------------------------------ descriptor owner ---
typedef struct { int fd; uint32_t gen; volatile int cancel; pthread_mutex_t m; } PDFd;
static inline void pdfd_init(PDFd *f, int fd, uint32_t gen) { f->fd = fd; f->gen = gen; f->cancel = 0; pthread_mutex_init(&f->m, NULL); }
// Any thread: ask everything using this descriptor to stop. Wakes blocked poll/recv. Never closes.
static inline void pdfd_cancel(PDFd *f) {
    pthread_mutex_lock(&f->m); PD_STORE(&f->cancel, 1); if (f->fd >= 0) shutdown(f->fd, SHUT_RDWR); pthread_mutex_unlock(&f->m);
}
// Owner thread only, after all users have stopped: close exactly once.
static inline void pdfd_close(PDFd *f) {
    pthread_mutex_lock(&f->m); int fd = f->fd; f->fd = -1; PD_STORE(&f->cancel, 1); pthread_mutex_unlock(&f->m);
    if (fd >= 0) close(fd);
}
static inline int pdfd_get(PDFd *f) { pthread_mutex_lock(&f->m); int fd = f->fd; pthread_mutex_unlock(&f->m); return fd; }
static inline void pdfd_destroy(PDFd *f) { pdfd_close(f); pthread_mutex_destroy(&f->m); }

// ------------------------------------------------------------------------------------------------------- backoff ---
typedef struct { unsigned attempt; double base, cap; uint32_t rng; } PDBackoff;
static inline void pdb_init(PDBackoff *b, double base, double cap, uint32_t seed) { b->attempt = 0; b->base = base; b->cap = cap; b->rng = seed ? seed : 0x9e3779b9u; }
static inline void pdb_reset(PDBackoff *b) { b->attempt = 0; }
// delay = min(cap, base * 2^(attempt-1)) * [0.75, 1.0); never above cap, never below base*0.75
static inline double pdb_next(PDBackoff *b) {
    if (b->attempt < 30) b->attempt++;
    double d = b->base * ldexp(1.0, (int)(b->attempt - 1)); if (d > b->cap) d = b->cap;
    b->rng = b->rng * 1664525u + 1013904223u;
    double j = 0.75 + 0.25 * ((double)(b->rng >> 8) / 16777216.0);
    return d * j;
}

// ---------------------------------------------------------------------------------------------- exit classification ---
typedef enum { PDX_NONE = 0, PDX_DELIBERATE = 1, PDX_TRANSPORT = 2, PDX_SETUP = 3, PDX_FATAL = 4 } PDExit;
static inline const char *pdx_str(PDExit x) {
    switch (x) { case PDX_NONE: return "none"; case PDX_DELIBERATE: return "deliberate"; case PDX_TRANSPORT: return "transport-failure";
                 case PDX_SETUP: return "setup-failure"; default: return "fatal"; }
}
// Only transport and setup failures reconnect; a deliberate exit (signal, user, peer BYE after our request) and fatal
// errors (no display, no permission) end the process loop. `peerBye`: the iPad sent BYE; the host treats that as a
// session end it should re-establish (the iPad app may simply have been re-launched), but not as an error.
static inline int pdx_should_retry(PDExit x) { return x == PDX_TRANSPORT || x == PDX_SETUP; }

// ------------------------------------------------------------------------------------------------ newest-wins gate ---
typedef struct {
    pthread_mutex_t m; pthread_cond_t c;
    uint32_t gen; int active; uint32_t activeGen;
    void (*cancel)(void *ctx); void *ctx;        // how to ask the active session to stop (must be async-signal-simple: set flag + shutdown)
    unsigned preempted, refused;
} PDGate;
static inline void pdg_init(PDGate *g) { memset(g, 0, sizeof *g); pthread_mutex_init(&g->m, NULL); pthread_cond_init(&g->c, NULL); }
static inline double pdg_now_(void) { return pdn_now(); }
// Try to become the active session. Newest wins: cancels the current one and waits up to `waitS` for it to finish.
// Returns the new generation (>0) or 0 if the old session did not stop in time (caller must refuse the new connection).
static inline uint32_t pdg_begin(PDGate *g, double waitS, void (*cancel)(void *), void *ctx) {
    pthread_mutex_lock(&g->m);
    uint32_t my = ++g->gen;
    if (g->active) {
        g->preempted++;
        if (g->cancel) g->cancel(g->ctx);   // called UNDER the gate lock: pdg_end() cannot retire (and the owner cannot free) ctx meanwhile
        double dl = pdg_now_() + waitS;
        while (g->active) {   // short unlock/sleep slices: portable (no CLOCK_MONOTONIC condvars on Apple)
            pthread_mutex_unlock(&g->m); usleep(2000); pthread_mutex_lock(&g->m);
            if (pdg_now_() >= dl) break;
        }
        if (g->active) { g->refused++; pthread_mutex_unlock(&g->m); return 0; }
    }
    if (g->gen != my) { pthread_mutex_unlock(&g->m); return 0; }   // an even newer connection arrived meanwhile: it wins
    g->active = 1; g->activeGen = my; g->cancel = cancel; g->ctx = ctx;
    pthread_mutex_unlock(&g->m); return my;
}
static inline void pdg_end(PDGate *g, uint32_t gen) {
    pthread_mutex_lock(&g->m);
    if (g->active && g->activeGen == gen) { g->active = 0; g->cancel = NULL; g->ctx = NULL; }
    pthread_mutex_unlock(&g->m);
}
static inline int pdg_is_current(PDGate *g, uint32_t gen) { pthread_mutex_lock(&g->m); int r = g->gen == gen; pthread_mutex_unlock(&g->m); return r; }
#endif
