// test_quarantine.c — repeated decoder watchdog/teardown with never-retiring frames: abandoned controllers stay bounded, nothing is
// force-freed, late callbacks are safe, reclamation happens only after retirement. FAKE VideoToolbox (portable); not Apple API behaviour.
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include "pd_decasync.h"
#include "pd_quarantine.h"
static long pass, fail;
#define CK(c) do{ if(c) pass++; else { fail++; printf("FAIL %s:%d %s\n",__FILE__,__LINE__,#c);} }while(0)
typedef struct { int poisoned; long calls; } Sink;
static uint32_t s_epoch(void *p) { Sink *s = p; CK(!s->poisoned); return 0; }
static void s_fail(void *p, uint32_t seq, int why) { Sink *s = p; (void)seq; (void)why; CK(!s->poisoned); }
static void s_present(void *p, const PDDDone *d, const void *img, int64_t pts) { Sink *s = p; (void)d; (void)img; (void)pts; CK(!s->poisoned); s->calls++; }
static void s_stat(void *p, double ms) { Sink *s = p; (void)ms; CK(!s->poisoned); }
static const PDDecOps OPS = { s_epoch, s_fail, s_present, s_stat };
static int retiredFn(void *p) { return pdda_wait((PDDecA *)p, 0.0); }
static _Atomic long destroyed;
static void destroyFn(void *p) { pdda_destroy((PDDecA *)p); free(p); atomic_fetch_add(&destroyed, 1); }
typedef struct { PDDecA *a; uint32_t tk; } Held;
static PDQuar Q;
// Mirrors ipad/main.m decMake/decDestroy policy.
static long syncForced, asyncCreated;
static PDDecA *make(Sink *s, uint32_t gen) {
    pdq_sweep(&Q);
    if (!pdq_room(&Q)) { syncForced++; return NULL; }
    PDDecA *a = calloc(1, sizeof *a); pdda_init(a, &OPS, s, 3, gen); asyncCreated++; return a;
}
static int teardown(PDDecA *a) {   // returns 1 if freed, 0 if quarantined
    pdda_detach(a);
    if (pdda_wait(a, 0.001)) { pdda_destroy(a); free(a); return 1; }
    CK(pdq_add(&Q, a, retiredFn, destroyFn) || 1); return 0;
}
static void *late_cb(void *p) { Held *h = p; for (int i = 0; i < 4; i++) { pdda_on_output(h->a, h->tk, 0, 0, "x", 1); } return NULL; }
int main(void) {
    pdq_init(&Q); Sink sink = {0}; static Held held[PDQ_CAP + 2]; unsigned nh = 0;
    // 1) healthy cycles: complete frames, never quarantined
    for (int i = 0; i < 2000; i++) {
        PDDecA *a = make(&sink, (uint32_t)i + 1); CK(a != NULL);
        uint32_t tk = pdda_submit_begin(a, (uint32_t)i, 0, 0, 0, 0.1); CK(tk != 0);
        pdda_on_output(a, tk, 0, 0, "x", 1); CK(teardown(a) == 1);
    }
    CK(Q.added == 0 && pdq_count(&Q) == 0 && sink.calls == 2000);
    // 2) 1000 watchdog events with frames that never retire: abandoned controllers bounded by PDQ_CAP, async creation refused afterwards
    long live0 = asyncCreated - destroyed;
    for (int i = 0; i < 1000; i++) {
        PDDecA *a = make(&sink, 5000u + (uint32_t)i);
        if (!a) continue;                               // quarantine full: production uses the synchronous decoder
        uint32_t tk = pdda_submit_begin(a, 1, 0, 0, 0, 0.1); CK(tk != 0);
        if (nh < PDQ_CAP + 2) { held[nh].a = a; held[nh].tk = tk; nh++; }
        CK(teardown(a) == 0);
    }
    CK(pdq_count(&Q) == PDQ_CAP && Q.added == PDQ_CAP && Q.overflow == 0);
    CK(asyncCreated - destroyed - live0 == PDQ_CAP);    // memory bound: at most PDQ_CAP abandoned controllers, however many events
    CK(syncForced == 1000 - PDQ_CAP && nh == PDQ_CAP);
    CK(pdq_sweep(&Q) == 0 && pdq_count(&Q) == PDQ_CAP); // nothing retired: nothing freed (never force-free)
    // 3) late callbacks arrive concurrently (other threads) after the owner gave up: sink is not touched, entries retire, sweep reclaims once
    sink.poisoned = 1;                                  // any sink access now fails the test
    pthread_t th[PDQ_CAP]; for (unsigned i = 0; i < nh; i++) pthread_create(&th[i], NULL, late_cb, &held[i]);
    for (int k = 0; k < 50; k++) pdq_sweep(&Q);         // sweeps race with callbacks (TSan)
    for (unsigned i = 0; i < nh; i++) pthread_join(th[i], NULL);
    pdq_sweep(&Q);
    CK(pdq_count(&Q) == 0 && Q.reclaimed == PDQ_CAP && atomic_load(&destroyed) == 2000 * 0 + PDQ_CAP);
    sink.poisoned = 0;
    // 4) after reclamation async decoding is allowed again; repeated sweeps never double-free
    PDDecA *a = make(&sink, 99999); CK(a != NULL); CK(teardown(a) == 1); CK(pdq_sweep(&Q) == 0 && Q.reclaimed == PDQ_CAP);
    // 5) overflow path: parking beyond capacity is refused and counted (caller leaks and stops creating async controllers)
    PDQuar q2; pdq_init(&q2); PDDecA *keep[PDQ_CAP + 1]; uint32_t ktk[PDQ_CAP + 1];
    for (int i = 0; i <= PDQ_CAP; i++) { keep[i] = calloc(1, sizeof(PDDecA)); pdda_init(keep[i], &OPS, &sink, 3, 7); ktk[i] = pdda_submit_begin(keep[i], 1, 0, 0, 0, 0.1); pdda_detach(keep[i]); int ok = pdq_add(&q2, keep[i], retiredFn, destroyFn); CK(ok == (i < PDQ_CAP)); }
    CK(q2.overflow == 1 && pdq_count(&q2) == PDQ_CAP);
    // test-only cleanup (production never frees these): retire their frames then free
    for (int i = 0; i <= PDQ_CAP; i++) pdda_on_output(keep[i], ktk[i], 0, 0, "x", 1);
    pdq_sweep(&q2); CK(pdq_count(&q2) == 0); destroyFn(keep[PDQ_CAP]);   // overflow object was never parked: free it here
    printf("test_quarantine: %ld PASS, %ld FAIL (async controllers created %ld, forced-sync %ld, destroyed %ld)\n", pass, fail, asyncCreated, syncForced, (long)atomic_load(&destroyed));
    return fail ? 1 : 0;
}
