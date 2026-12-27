// test_decoder.c — asynchronous decode controller (pd_decasync.h + pd_decslots.h) against a FAKE VideoToolbox: a thread that
// completes submitted frames late, out of order, twice, never, or with errors. Validates the lifecycle logic used by ipad/main.m.
// It does NOT exercise real VideoToolbox (no Apple SDK here).
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include "pd_decasync.h"

static int checks;
#define CHECK(c) do { __atomic_add_fetch(&checks, 1, __ATOMIC_RELAXED); if (!(c)) { fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #c); abort(); } } while (0)

typedef struct { uint32_t epoch; int64_t lastSeq; uint64_t presented, failed, statN; int outOfOrder, poisoned; uint32_t failSeqs[4096]; } Sink;
static uint32_t s_epoch(void *p) { Sink *s = p; CHECK(!s->poisoned); return __atomic_load_n(&s->epoch, __ATOMIC_ACQUIRE); }
static void s_fail(void *p, uint32_t seq, int why) { Sink *s = p; (void)why; CHECK(!s->poisoned); if (s->failed < 4096) s->failSeqs[s->failed] = seq; s->failed++; }
static void s_present(void *p, const PDDDone *d, const void *img, int64_t pts) { Sink *s = p; CHECK(!s->poisoned && img && pts >= 0); if ((int64_t)d->seq <= s->lastSeq) s->outOfOrder++; s->lastSeq = d->seq; s->presented++; }
static void s_stat(void *p, double ms) { Sink *s = p; CHECK(!s->poisoned && ms >= 0); s->statN++; }
static const PDDecOps OPS = { s_epoch, s_fail, s_present, s_stat };
static const char IMG[] = "x";

// ---- fake VT: queue of {token, delay, mode}; one thread delivers
typedef struct { uint32_t token; int mode; } Job;   // mode 0 ok, 1 error status, 2 dropped, 3 no image, 4 duplicate delivery
typedef struct { PDDecA *a; Job q[64]; int n; pthread_mutex_t m; int stop, paused, shuffle; pthread_t th; } Fake;
static void *fake_main(void *p) {
    Fake *f = p;
    for (;;) {
        pthread_mutex_lock(&f->m); if (f->stop && !f->n) { pthread_mutex_unlock(&f->m); break; }
        if (f->paused || !f->n) { pthread_mutex_unlock(&f->m); usleep(200); continue; }
        int i = f->shuffle ? (int)(rand() % f->n) : 0; Job j = f->q[i]; f->q[i] = f->q[--f->n]; if (!f->shuffle) { for (int k = i; k < f->n; k++) f->q[k] = f->q[k + 1 >= 64 ? 63 : k + 1]; }
        pthread_mutex_unlock(&f->m);
        usleep((useconds_t)(rand() % 150));
        pdda_on_output(f->a, j.token, j.mode == 1 ? -12909 : 0, j.mode == 2, j.mode == 3 ? NULL : IMG, 1000);
        if (j.mode == 4) pdda_on_output(f->a, j.token, 0, 0, IMG, 1000);   // duplicate callback
    }
    return NULL;
}
static void fake_start(Fake *f, PDDecA *a) { memset(f, 0, sizeof *f); f->a = a; pthread_mutex_init(&f->m, NULL); pthread_create(&f->th, NULL, fake_main, f); }
static void fake_push(Fake *f, uint32_t tk, int mode) { pthread_mutex_lock(&f->m); while (f->n >= 64) { pthread_mutex_unlock(&f->m); usleep(100); pthread_mutex_lock(&f->m); } f->q[f->n++] = (Job){ tk, mode }; pthread_mutex_unlock(&f->m); }
static void fake_stop(Fake *f) { pthread_mutex_lock(&f->m); f->stop = 1; f->paused = 0; pthread_mutex_unlock(&f->m); pthread_join(f->th, NULL); }

static void t_ordered(void) {
    Sink s = { .lastSeq = -1 }; PDDecA a; pdda_init(&a, &OPS, &s, 3, 1); Fake f; fake_start(&f, &a); unsigned hi = 0;
    for (uint32_t i = 0; i < 3000; i++) {
        uint32_t tk = pdda_submit_begin(&a, i, i % 60 == 0, 0, 0, 2.0); CHECK(tk);
        unsigned n = pdds_inflight(&a.slots); if (n > hi) hi = n; CHECK(n <= 3);                     // bounded in flight
        fake_push(&f, tk, 0);
    }
    fake_stop(&f); CHECK(pdds_inflight(&a.slots) == 0); CHECK(s.presented == 3000 && s.outOfOrder == 0 && s.failed == 0); CHECK(hi == 3 || hi == 2);
    CHECK(pdda_close(&a, 1.0)); pdda_destroy(&a);
    printf("decoder: 3000 frames in submission order through the async controller, in-flight high-water %u <= 3, none dropped: passed\n", hi);
}
static void t_out_of_order_dups_errors(void) {
    Sink s = { .lastSeq = -1 }; PDDecA a; pdda_init(&a, &OPS, &s, 4, 2); Fake f; fake_start(&f, &a); f.shuffle = 1; int expectFail = 0;
    for (uint32_t i = 0; i < 4000; i++) {
        uint32_t tk = pdda_submit_begin(&a, i, 0, 0, 0, 2.0); CHECK(tk); int mode = 0; int r = rand() % 40;
        if (r == 0) { mode = 1; expectFail++; } else if (r == 1) { mode = 2; expectFail++; } else if (r == 2) { mode = 3; expectFail++; } else if (r == 3) mode = 4;
        fake_push(&f, tk, mode);
    }
    fake_stop(&f); CHECK(pdds_inflight(&a.slots) == 0);
    CHECK(s.outOfOrder == 0);                                                  // late/out-of-order completions are dropped, never presented
    CHECK(s.failed >= 1 && s.failed <= (uint64_t)expectFail);                  // errors reported once each (a failure completing after a newer frame was presented still counts as failure)
    CHECK(a.spurious >= 1);                                                    // duplicate deliveries recognised and ignored
    CHECK(s.presented + a.late + s.failed + a.stale == 4000);                  // every frame accounted for exactly once
    printf("decoder: shuffled completions (late dropped %llu), %llu error/dropped callbacks reported once, %llu duplicate callbacks ignored, 0 out-of-order presents: passed\n", (unsigned long long)a.late, (unsigned long long)s.failed, (unsigned long long)a.spurious);
    CHECK(pdda_close(&a, 1.0)); pdda_destroy(&a);
}
static void t_garbage_tokens(void) {
    Sink s = { .lastSeq = -1 }; PDDecA a; pdda_init(&a, &OPS, &s, 3, 3);
    uint32_t tk = pdda_submit_begin(&a, 1, 0, 0, 0, 1.0); CHECK(tk);
    pdda_on_output(&a, 0, 0, 0, IMG, 0); pdda_on_output(&a, tk ^ 0x10, 0, 0, IMG, 0); pdda_on_output(&a, 0xFFFFFFFFu, 0, 0, IMG, 0); pdda_on_output(&a, tk + 8, 0, 0, IMG, 0);
    CHECK(a.spurious == 4 && s.presented == 0 && pdds_inflight(&a.slots) == 1);
    pdda_on_output(&a, tk, 0, 0, IMG, 0); CHECK(s.presented == 1 && pdds_inflight(&a.slots) == 0); pdda_on_output(&a, tk, 0, 0, IMG, 0); CHECK(a.spurious == 5 && s.presented == 1);
    // synchronous DecodeFrame failure: slot freed by abort, a (late) callback for it is spurious
    tk = pdda_submit_begin(&a, 2, 0, 0, 0, 1.0); pdda_submit_failed(&a, tk); CHECK(pdds_inflight(&a.slots) == 0); pdda_on_output(&a, tk, 0, 0, IMG, 0); CHECK(s.presented == 1 && a.spurious == 6);
    CHECK(pdda_close(&a, 1.0)); pdda_destroy(&a); puts("decoder: unknown/duplicate/aborted tokens ignored, no double present: passed");
}
static void t_exhaustion(void) {
    Sink s = { .lastSeq = -1 }; PDDecA a; pdda_init(&a, &OPS, &s, 3, 4); uint32_t tk[3];
    for (int i = 0; i < 3; i++) tk[i] = pdda_submit_begin(&a, (uint32_t)i, 0, 0, 0, 1.0);
    double t0 = pdn_now(); CHECK(pdda_submit_begin(&a, 9, 0, 0, 0, 0.05) == 0); double dt = pdn_now() - t0;
    CHECK(dt >= 0.045 && dt < 0.5 && a.submitFull == 1 && pdds_inflight(&a.slots) == 3);                   // bounded wait, bounded memory
    CHECK(pdda_watchdog(&a, pdn_now() + 0.6, 0.5) == 1 && pdda_watchdog(&a, pdn_now(), 0.5) == 0);          // missing callbacks detected
    for (int i = 0; i < 3; i++) pdda_on_output(&a, tk[i], 0, 0, IMG, 0);
    CHECK(pdds_inflight(&a.slots) == 0 && s.presented == 3); CHECK(pdda_submit_begin(&a, 10, 0, 0, 0, 0.1) != 0);   // recovers once callbacks arrive
    pdds_wait_idle(&a.slots, 0); pdda_on_output(&a, pdda_submit_begin(&a, 11, 0, 0, 0, 0.1), 0, 0, IMG, 0);
    CHECK(pdda_close(&a, 0.05) == 0 || pdds_inflight(&a.slots) == 0);
    puts("decoder: slot exhaustion bounded (50 ms wait), watchdog trips on missing callbacks, recovers after callbacks: passed");
}
static void t_epoch(void) {
    Sink s = { .lastSeq = -1 }; PDDecA a; pdda_init(&a, &OPS, &s, 4, 5); uint32_t tk[4];
    for (int i = 0; i < 4; i++) tk[i] = pdda_submit_begin(&a, (uint32_t)i, 0, 0, 0, 1.0);          // submitted in epoch 0
    __atomic_store_n(&s.epoch, 1, __ATOMIC_RELEASE);                                                // resync happens while they are in flight
    for (int i = 0; i < 4; i++) pdda_on_output(&a, tk[i], 0, 0, IMG, 0);
    CHECK(s.presented == 0 && a.stale == 4 && pdds_inflight(&a.slots) == 0);                         // stale results never reach the presenter
    uint32_t t2 = pdda_submit_begin(&a, 10, 1, 0, 1, 1.0); pdda_on_output(&a, t2, 0, 0, IMG, 0); CHECK(s.presented == 1);
    uint32_t t3 = pdda_submit_begin(&a, 11, 0, 0, 1, 1.0); __atomic_store_n(&s.epoch, 2, __ATOMIC_RELEASE); pdda_on_output(&a, t3, -1, 0, NULL, 0); CHECK(s.failed == 0 && a.stale == 5);   // stale error does not trigger a second resync
    CHECK(pdda_close(&a, 1.0)); pdda_destroy(&a); puts("decoder: results from before a resync are flagged stale and never presented or re-failed: passed");
}
// teardown with callbacks still pending: sink is FREED and poisoned right after close; any later touch trips CHECK(!poisoned) / ASan
typedef struct { PDDecA *a; uint32_t tk[8]; int n; } Late;
static void *late_cb(void *p) { Late *l = p; for (int i = 0; i < l->n; i++) { usleep(100); pdda_on_output(l->a, l->tk[i], 0, 0, IMG, 0); } return NULL; }
static void t_teardown(void) {
    for (int it = 0; it < 300; it++) {
        Sink *s = calloc(1, sizeof *s); s->lastSeq = -1; PDDecA *a = calloc(1, sizeof *a); pdda_init(a, &OPS, s, 6, (uint32_t)it);
        Late l = { a, {0}, 0 }; for (int i = 0; i < 5; i++) { l.tk[l.n] = pdda_submit_begin(a, (uint32_t)i, 0, 0, 0, 1.0); l.n++; }
        pthread_t th; pthread_create(&th, NULL, late_cb, &l); usleep((useconds_t)(it % 6) * 100);
        int clean = pdda_close(a, 2.0); CHECK(clean);                       // VT thread retires everything -> safe to free
        s->poisoned = 1; memset(s, 0xDD, sizeof *s); free(s);               // receiver torn down; callbacks still running must not see it
        pthread_join(th, NULL); pdda_destroy(a); free(a);
    }
    // VT never retires frames: close times out, controller is intentionally leaked (a late callback must still be safe)
    Sink s2 = { .lastSeq = -1 }; PDDecA *leak = calloc(1, sizeof *leak); pdda_init(leak, &OPS, &s2, 3, 999); uint32_t tk = pdda_submit_begin(leak, 1, 0, 0, 0, 1.0); (void)tk;
    double t0 = pdn_now(); CHECK(pdda_close(leak, 0.1) == 0); CHECK(pdn_now() - t0 < 0.5); s2.poisoned = 1;
    pdda_on_output(leak, tk, 0, 0, IMG, 0); CHECK(leak->noSink == 1);       // late callback after close: slot retired, sink untouched
    pdda_destroy(leak); free(leak);          // (production would leak here; the test frees only after proving no callback is running)
    puts("decoder: 300x teardown with callbacks racing in on another thread (receiver freed+poisoned after close) and a never-retiring session: passed");
}
static void t_session_isolation(void) {
    Sink s1 = { .lastSeq = -1 }, s2 = { .lastSeq = -1 }; PDDecA a1, a2; pdda_init(&a1, &OPS, &s1, 3, 10); pdda_init(&a2, &OPS, &s2, 3, 11);
    uint32_t t1 = pdda_submit_begin(&a1, 1, 0, 0, 0, 1.0); uint32_t t2 = pdda_submit_begin(&a2, 1, 0, 0, 0, 1.0); CHECK(t1 != t2);
    CHECK(pdda_close(&a1, 0.01) == 0);                                        // old session still has a frame in flight
    pdda_on_output(&a2, t1, 0, 0, IMG, 0); CHECK(s2.presented == 0 && a2.spurious == 1);   // old token delivered to the NEW session is rejected
    pdda_on_output(&a1, t1, 0, 0, IMG, 0); CHECK(s1.presented == 0);          // old session ignores its own late result after close
    pdda_on_output(&a2, t2, 0, 0, IMG, 0); CHECK(s2.presented == 1);
    CHECK(pdda_close(&a1, 0.1) == 1); pdda_destroy(&a1); CHECK(pdda_close(&a2, 0.1)); pdda_destroy(&a2); puts("decoder: tokens from an old decoder session cannot reach a newer one: passed");
}
int main(void) {
    srand(12345); t_ordered(); t_out_of_order_dups_errors(); t_garbage_tokens(); t_exhaustion(); t_epoch(); t_teardown(); t_session_isolation();
    printf("test_decoder: ALL PASSED (%d checks)\n", checks); return 0;
}
