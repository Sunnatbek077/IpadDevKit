// pd_quarantine.h — bounded quarantine for decoder controllers that VideoToolbox may still reference (plain C99, pthread).
// Contract: a controller whose frames did not retire within the teardown wait is NEVER freed while a callback may arrive. It is parked here
// (capacity PDQ_CAP). pdq_sweep() polls `retired` and destroys an entry only after it reports no frame in flight and no callback running.
// When the quarantine is full pdq_room() is 0 and the caller MUST NOT create another async controller (falls back to the synchronous
// diagnostic decoder), so abandoned controllers are bounded by PDQ_CAP (+1 if a teardown races the last slot) regardless of how many
// watchdog events occur. If Apple APIs never retire a frame, the memory stays parked (bounded, documented), never force-freed.
#ifndef PD_QUARANTINE_H
#define PD_QUARANTINE_H
#include <pthread.h>
#include <stdint.h>
#define PDQ_CAP 4
typedef struct { void *p; int (*retired)(void *); void (*destroy)(void *); } PDQEnt;
typedef struct { pthread_mutex_t m; PDQEnt e[PDQ_CAP]; unsigned n; uint64_t added, reclaimed, overflow; } PDQuar;
static inline void pdq_init(PDQuar *q) { pthread_mutex_init(&q->m, NULL); q->n = 0; q->added = q->reclaimed = q->overflow = 0; }
static inline int pdq_room(PDQuar *q) { pthread_mutex_lock(&q->m); int r = q->n < PDQ_CAP; pthread_mutex_unlock(&q->m); return r; }
static inline unsigned pdq_count(PDQuar *q) { pthread_mutex_lock(&q->m); unsigned n = q->n; pthread_mutex_unlock(&q->m); return n; }
// Returns 1 if parked. 0 = no room: the object stays leaked (counted) and the caller must stop creating async controllers.
static inline int pdq_add(PDQuar *q, void *p, int (*retired)(void *), void (*destroy)(void *)) {
    pthread_mutex_lock(&q->m); int ok = q->n < PDQ_CAP;
    if (ok) { q->e[q->n].p = p; q->e[q->n].retired = retired; q->e[q->n].destroy = destroy; q->n++; q->added++; } else q->overflow++;
    pthread_mutex_unlock(&q->m); return ok;
}
// Destroys entries that report retired. Returns the number reclaimed. destroy() runs outside the lock.
static inline unsigned pdq_sweep(PDQuar *q) {
    PDQEnt done[PDQ_CAP]; unsigned nd = 0;
    pthread_mutex_lock(&q->m);
    for (unsigned i = 0; i < q->n;) {
        if (q->e[i].retired(q->e[i].p)) { done[nd++] = q->e[i]; q->e[i] = q->e[q->n - 1]; q->n--; } else i++;
    }
    q->reclaimed += nd; pthread_mutex_unlock(&q->m);
    for (unsigned i = 0; i < nd; i++) done[i].destroy(done[i].p);
    return nd;
}
#endif
