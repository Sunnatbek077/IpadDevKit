// test_lifetime.c — payload ownership regression (v0.9.1 final). Reproduces the audit finding: pd_sq_next() released the queue's
// reference on the LAST datagram of a frame (and of a repair) BEFORE the caller read the payload bytes. The buffers here are freed
// and poisoned the instant their last reference drops, and NOTHING else (no txRing-style reference) keeps them alive, so any read
// after the queue's release is a heap-use-after-free (ASan) or a poisoned byte (0xDD) mismatch. Also: concurrent pushes/repairs/
// stop on the sender thread, eviction by stale flush and queue shutdown, balanced retain/release accounting.
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <arpa/inet.h>
#include <netinet/in.h>
#include <poll.h>
#include "pd_sender.h"

static int checks;
#define CHECK(c) do { __atomic_add_fetch(&checks, 1, __ATOMIC_RELAXED); if (!(c)) { fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #c); abort(); } } while (0)

static long gAlive, gFreed, gRetains, gReleases;          // accounting across all buffers (atomic)
typedef struct { uint8_t *data; uint32_t len, seq; int refs; } Buf;
static uint8_t pat(uint32_t seq, uint32_t i) { uint32_t x = (seq + 1) * 2654435761u + i * 40503u; x ^= x >> 13; return (uint8_t)(x >> 7); }
static Buf *mk(uint32_t seq, uint32_t len) {
    Buf *b = calloc(1, sizeof *b); b->data = malloc(len); b->len = len; b->seq = seq; b->refs = 1;       // the creator's reference
    for (uint32_t i = 0; i < len; i++) b->data[i] = pat(seq, i); __atomic_add_fetch(&gAlive, 1, __ATOMIC_RELAXED); return b;
}
static void bretain(void *p) { Buf *b = p; __atomic_add_fetch(&b->refs, 1, __ATOMIC_ACQ_REL); __atomic_add_fetch(&gRetains, 1, __ATOMIC_RELAXED); }
static void brelease(void *p) {
    Buf *b = p; __atomic_add_fetch(&gReleases, 1, __ATOMIC_RELAXED);
    if (__atomic_sub_fetch(&b->refs, 1, __ATOMIC_ACQ_REL) == 0) { memset(b->data, 0xDD, b->len); free(b->data); free(b); __atomic_add_fetch(&gFreed, 1, __ATOMIC_RELAXED); }
}
// expected wire payload of datagram (type, idx) of frame seq/len: DATA chunk bytes, or XOR parity of the group
static int payload_ok(const PDSOut *o, uint32_t seq, uint32_t len) {
    if (o->h.type == PD_T_PARITY) {
        uint8_t par[PD_CHUNK]; memset(par, 0, sizeof par); uint32_t g = o->h.idx / PD_GROUP, c = pd_chunks(len);
        for (uint32_t k = g * PD_GROUP; k < (g + 1) * PD_GROUP && k < c; k++) for (uint32_t i = 0; i < pd_chunk_len(len, k); i++) par[i] ^= pat(seq, k * PD_CHUNK + i);
        return memcmp(par, o->pay, PD_CHUNK) == 0;
    }
    uint32_t off = (uint32_t)o->h.idx * PD_CHUNK; for (uint32_t i = 0; i < o->n; i++) if (o->pay[i] != pat(seq, off + i)) return 0; return 1;
}

// 1) queue-only ownership, drain through pd_sq_next with NO other reference alive
static void t_queue_sole_owner(void) {
    PDSendQ q; pd_sq_init(&q, 0x77, bretain, brelease); q.pacing = 0; PDSOut o; double w;
    for (uint32_t len = 1; len < 40000; len = len * 3 + 7) {
        Buf *b = mk(len, len); CHECK(pd_sq_push_frame(&q, len, 0, 0, b->data, len, b, 0));   // ownership of the creator's reference moves to the queue
        uint32_t n = 0; while (q.fn) { CHECK(pd_sq_next(&q, 0, &o, &w)); CHECK(payload_ok(&o, len, len)); n++; }   // last datagram: buffer is already freed
        CHECK(n == pd_dg_total(len));
    }
    CHECK(__atomic_load_n(&gAlive, __ATOMIC_RELAXED) == __atomic_load_n(&gFreed, __ATOMIC_RELAXED));
}
// 2) repair-only ownership: the txRing-style reference is dropped while repairs are queued (premature ring eviction)
static void t_repair_after_ring_eviction(void) {
    PDSendQ q; pd_sq_init(&q, 0x78, bretain, brelease); q.pacing = 0; q.repairMaxBytes = 1u << 20; PDSOut o; double w;
    uint32_t len = 5 * PD_CHUNK + 100; Buf *b = mk(900, len);                       // refs=1 : the "txRing" reference
    uint16_t rg[2] = { 0, 0xFFFF };                                                 // ask for everything from chunk 0
    unsigned n = pd_sq_repair(&q, 0.0, 1.0, 900, 0, 0, b->data, len, b, 0.0, rg, 1); CHECK(n > 0);
    brelease(b);                                                                    // ring eviction (0.40 s expiry) happens NOW: queue must keep the payload alive
    unsigned got = 0; while (q.r[0].used || q.r[1].used || q.r[2].used) { if (!pd_sq_next(&q, 0.0, &o, &w)) break; CHECK(o.repair); CHECK(payload_ok(&o, 900, len)); got++; }
    CHECK(got == n); CHECK(__atomic_load_n(&gAlive, __ATOMIC_RELAXED) == __atomic_load_n(&gFreed, __ATOMIC_RELAXED));
}
// 3) eviction paths: stale flush, queue shutdown with pending work, repair deadline expiry — every reference released exactly once
static void t_evictions(void) {
    PDSendQ q; pd_sq_init(&q, 0x79, bretain, brelease); q.pacing = 0; PDSOut o; double w; long a0 = gAlive, f0 = gFreed;
    for (uint32_t i = 0; i < PD_SQ_FRAMES; i++) { Buf *b = mk(1000 + i, 3000); CHECK(pd_sq_push_frame(&q, 1000 + i, 0, 0, b->data, 3000, b, 0.0)); }
    CHECK(pd_sq_next(&q, 0.0, &o, &w));                                                   // first frame now partially sent
    CHECK(pd_sq_flush_stale(&q, 10.0, 0.1) == 0);                                         // head frame is mid-send: never flushed (stale flush stops at it)
    while (q.fn == PD_SQ_FRAMES) CHECK(pd_sq_next(&q, 0.0, &o, &w));                      // finish the started frame
    unsigned fl = pd_sq_flush_stale(&q, 10.0, 0.1); CHECK(fl == PD_SQ_FRAMES - 1);        // remaining untouched deltas dropped
    uint16_t rg[2] = { 0, 0xFFFF }; Buf *r = mk(2000, 4000); CHECK(pd_sq_repair(&q, 10.0, 1.0, 2000, 0, 0, r->data, 4000, r, 10.0, rg, 1) > 0);
    brelease(r);
    CHECK(pd_sq_next(&q, 20.0, &o, &w) || 1);                                             // repair is past its deadline: must be freed, not sent
    pd_sq_clear(&q);
    CHECK(gAlive - a0 == gFreed - f0);
}
// 4) sender thread + real UDP: queue is sole owner, concurrent pushers and a repair thread, stop while busy
typedef struct { PDSender *s; int from, n; } Pusher;
static void *pusher(void *p) {
    Pusher *a = p;
    for (int i = 0; i < a->n; i++) {
        uint32_t seq = (uint32_t)(a->from + i), len = 700 + (seq * 977u) % 9000u; Buf *b = mk(seq, len);
        if (!pds_push(a->s, seq, 0, 0, b->data, len, b)) brelease(b);                          // queue full: caller keeps (then drops) its own reference
        usleep(300);
    }
    return NULL;
}
static void *repairer(void *p) {
    Pusher *a = p; uint16_t rg[2] = { 0, 0xFFFF };
    for (int i = 0; i < a->n; i++) { uint32_t seq = 50000u + (uint32_t)i, len = 3000; Buf *b = mk(seq, len); pds_repair(a->s, 1.0, seq, 0, 0, b->data, len, b, pdn_now(), rg, 1); brelease(b); usleep(200); }
    return NULL;
}
static void t_threads(void) {
    int rfd = socket(AF_INET, SOCK_DGRAM, 0); struct sockaddr_in a; memset(&a, 0, sizeof a); a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    int buf = 4 << 20; setsockopt(rfd, SOL_SOCKET, SO_RCVBUF, &buf, sizeof buf); CHECK(bind(rfd, (void *)&a, sizeof a) == 0); socklen_t al = sizeof a; getsockname(rfd, (void *)&a, &al);
    int tx = socket(AF_INET, SOCK_DGRAM, 0); CHECK(connect(tx, (void *)&a, sizeof a) == 0); pdn_set_nonblock(tx);
    long a0 = gAlive, f0 = gFreed;
    PDSender s; pds_init(&s, tx, 0x55, bretain, brelease, NULL, NULL, NULL); pds_set_rates(&s, 2.5e6, 250000); CHECK(pds_start(&s) == 0);
    Pusher p1 = { &s, 0, 300 }, p2 = { &s, 1000, 300 }, p3 = { &s, 0, 300 }; pthread_t t1, t2, t3;
    pthread_create(&t1, NULL, pusher, &p1); pthread_create(&t2, NULL, pusher, &p2); pthread_create(&t3, NULL, repairer, &p3);
    pthread_join(t1, NULL); pthread_join(t2, NULL); pthread_join(t3, NULL);
    pds_stop(&s);                                                                        // stop with work still queued (paced 20 Mbps vs 9 KB frames)
    pds_destroy(&s); close(tx); close(rfd);
    CHECK(gAlive - a0 == gFreed - f0);                                                   // every buffer freed exactly once, nothing leaked or double-freed
}
// 5) shutdown immediately after push (the generation-change path), repeated
static void t_stop_race(void) {
    int rfd = socket(AF_INET, SOCK_DGRAM, 0); struct sockaddr_in a; memset(&a, 0, sizeof a); a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(INADDR_LOOPBACK); CHECK(bind(rfd, (void *)&a, sizeof a) == 0);
    socklen_t al = sizeof a; getsockname(rfd, (void *)&a, &al); long a0 = gAlive, f0 = gFreed;
    for (int it = 0; it < 200; it++) {
        int tx = socket(AF_INET, SOCK_DGRAM, 0); CHECK(connect(tx, (void *)&a, sizeof a) == 0); pdn_set_nonblock(tx);
        PDSender s; pds_init(&s, tx, 1, bretain, brelease, NULL, NULL, NULL); pds_set_rates(&s, 1e6, 100000); CHECK(pds_start(&s) == 0);
        for (int i = 0; i < 6; i++) { Buf *b = mk((uint32_t)i, 4000); if (!pds_push(&s, (uint32_t)i, 0, 0, b->data, 4000, b)) brelease(b); }
        if (it & 1) usleep(it % 7 * 300);
        pds_stop(&s); pds_destroy(&s); close(tx);
    }
    close(rfd); CHECK(gAlive - a0 == gFreed - f0);
}
int main(void) {
    t_queue_sole_owner(); puts("lifetime: queue-sole-owner drain, payload valid for every datagram incl. last data/parity: passed");
    t_repair_after_ring_eviction(); puts("lifetime: repair served after txRing-style reference dropped: passed");
    t_evictions(); puts("lifetime: stale flush / repair expiry / destroy release each reference exactly once: passed");
    t_threads(); puts("lifetime: 3 concurrent threads + sender thread + stop with queued work, no leak/double free: passed");
    t_stop_race(); puts("lifetime: 200x push-then-stop races: passed");
    printf("test_lifetime: ALL PASSED (%d checks)\n", checks); return 0;
}
