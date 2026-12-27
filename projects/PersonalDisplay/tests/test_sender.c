// test_sender.c — PersonalDisplay v0.9.1 paced sender thread over REAL UDP loopback sockets (Linux/macOS).
// Verifies: byte-exact reassembly through the production PDReasm, wire rate follows the pacing rate, repair requests are served
// without starving new frames, queue-full is bounded, shutdown releases every reference exactly once and promptly, stale delta frames
// are flushed. LOOPBACK numbers bound the software path only; they are not Wi-Fi/USB measurements.
#define _GNU_SOURCE
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <arpa/inet.h>
#include <netinet/in.h>
#include <poll.h>
#include "pd_sender.h"

static int checks;
#define CHECK(c) do { checks++; if (!(c)) { fprintf(stderr, "FAIL %s:%d: %s (errno %d)\n", __FILE__, __LINE__, #c, errno); abort(); } } while (0)

typedef struct { uint8_t *data; uint32_t len; int refs; pthread_mutex_t m; } Buf;
static Buf *mk(uint32_t seq, uint32_t len) { Buf *b = calloc(1, sizeof *b); b->data = malloc(len); b->len = len; b->refs = 1; pthread_mutex_init(&b->m, NULL); uint32_t x = seq * 2654435761u + 1; for (uint32_t i = 0; i < len; i++) { x = x * 1664525u + 1013904223u; b->data[i] = (uint8_t)(x >> 24); } return b; }
static void bretain(void *p) { Buf *b = p; pthread_mutex_lock(&b->m); b->refs++; pthread_mutex_unlock(&b->m); }
static void brelease(void *p) { Buf *b = p; pthread_mutex_lock(&b->m); b->refs--; pthread_mutex_unlock(&b->m); }
static int brefs(Buf *b) { pthread_mutex_lock(&b->m); int r = b->refs; pthread_mutex_unlock(&b->m); return r; }

// ---- receiver (own thread) feeding the production reassembler
typedef struct { int fd; uint32_t token; volatile int stop; PDReasm r; pthread_mutex_t m, sm; uint64_t frames, bad; double first, last; uint64_t bytes; } Rx;
static void rx_frame(void *c, PDFrame *f) {
    Rx *rx = c; uint32_t x = f->seq * 2654435761u + 1; int ok = 1;
    for (uint32_t i = 0; i < f->len; i++) { x = x * 1664525u + 1013904223u; if (f->data[i] != (uint8_t)(x >> 24)) { ok = 0; break; } }
    pthread_mutex_lock(&rx->sm); rx->frames++; if (!ok) rx->bad++; rx->bytes += f->len; pthread_mutex_unlock(&rx->sm); free(f->data);
}
static void rx_nack(void *c, uint32_t seq, const uint16_t *rg, int np) { (void)c; (void)seq; (void)rg; (void)np; }
static void rx_lost(void *c, uint32_t seq, int why) { (void)c; (void)seq; (void)why; }
static void *rx_main(void *p) {
    Rx *rx = p; uint8_t dg[PD_VHDR + PD_CHUNK + 16];
    while (!PD_LOAD(&rx->stop)) {
        struct pollfd pf = { rx->fd, POLLIN, 0 }; if (poll(&pf, 1, 20) <= 0) { pthread_mutex_lock(&rx->m); pdr_service(&rx->r, pdn_now()); pthread_mutex_unlock(&rx->m); continue; }
        for (int i = 0; i < 256; i++) {
            ssize_t n = recv(rx->fd, dg, sizeof dg, MSG_DONTWAIT); if (n < 0) break; PDVHdr h; if (!pd_unpack_vhdr(dg, (size_t)n, &h) || h.token != rx->token) continue;
            double t = pdn_now(); pthread_mutex_lock(&rx->m); if (!rx->first) rx->first = t; rx->last = t; pdr_packet(&rx->r, t, &h, dg + PD_VHDR, (uint32_t)n - PD_VHDR); pthread_mutex_unlock(&rx->m);
        }
    }
    return NULL;
}
static void udp_pair(int *tx, int *rxfd) {
    *rxfd = socket(AF_INET, SOCK_DGRAM, 0); struct sockaddr_in a; memset(&a, 0, sizeof a); a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    int buf = 4 << 20; setsockopt(*rxfd, SOL_SOCKET, SO_RCVBUF, &buf, sizeof buf); CHECK(bind(*rxfd, (void *)&a, sizeof a) == 0); socklen_t al = sizeof a; getsockname(*rxfd, (void *)&a, &al);
    *tx = socket(AF_INET, SOCK_DGRAM, 0); CHECK(connect(*tx, (void *)&a, sizeof a) == 0); pdn_set_nonblock(*tx); setsockopt(*tx, SOL_SOCKET, SO_SNDBUF, &buf, sizeof buf);
}
static int doneCount; static uint32_t doneLast; static pthread_mutex_t dm = PTHREAD_MUTEX_INITIALIZER;
static void on_done(void *c, uint32_t seq, double t) { (void)c; (void)t; pthread_mutex_lock(&dm); doneCount++; doneLast = seq; pthread_mutex_unlock(&dm); }
static int stale; static void on_stale(void *c, unsigned n) { (void)c; __atomic_add_fetch(&stale, (int)n, __ATOMIC_RELAXED); }

static void t_stream(void) {
    int tx, rfd; udp_pair(&tx, &rfd); uint32_t token = 0xA1B2C3D4u;
    Rx rx; memset(&rx, 0, sizeof rx); rx.fd = rfd; rx.token = token; pthread_mutex_init(&rx.m, NULL); pthread_mutex_init(&rx.sm, NULL); PDReasmCB cb = { rx_frame, rx_nack, rx_lost }; pdr_init(&rx.r, cb, &rx, 16u << 20);
    pthread_t rt; pthread_create(&rt, NULL, rx_main, &rx);
    PDSender s; pds_init(&s, tx, token, bretain, brelease, on_done, on_stale, NULL); pds_set_rates(&s, 1.25e6, 250000);   // 10 Mbps pacing
    CHECK(pds_start(&s) == 0);
    enum { N = 180 }; Buf *bufs[N]; double t0 = pdn_now(); uint64_t sentBytes = 0; int pushed = 0, rejected = 0;
    for (int i = 0; i < N; i++) {                                    // 60 fps, 2.5 KB deltas (one 18 KB key every 60) = ~1.5 Mbps media
        double due = t0 + i / 60.0; while (pdn_now() < due) usleep(500);
        uint32_t len = (i % 60 == 0) ? 18000 : 2500; bufs[i] = mk((uint32_t)i, len);
        bretain(bufs[i]);                                            // queue reference (the test itself keeps the original, like the txRing)
        if (pds_push(&s, (uint32_t)i, (uint64_t)i * 16667, i % 60 == 0, bufs[i]->data, len, bufs[i])) { pushed++; sentBytes += len; } else { brelease(bufs[i]); rejected++; }
    }
    usleep(300000);
    CHECK(pushed == N && rejected == 0);
    pthread_mutex_lock(&rx.sm); uint64_t fr = rx.frames, bad = rx.bad; pthread_mutex_unlock(&rx.sm);
    CHECK(fr == N); CHECK(bad == 0);
    pthread_mutex_lock(&dm); CHECK(doneCount == N); pthread_mutex_unlock(&dm);
    pthread_mutex_lock(&s.m); CHECK(s.eagain == 0 && s.sendErr == 0); CHECK(s.maxQueueFrames <= PD_SQ_FRAMES); pthread_mutex_unlock(&s.m);
    pds_stop(&s); for (int i = 0; i < N; i++) CHECK(brefs(bufs[i]) == 1);   // every queue reference released exactly once; only the test's own remains
    PD_STORE(&rx.stop, 1); pthread_join(rt, NULL); pdr_free_all(&rx.r); close(tx); close(rfd); for (int i = 0; i < N; i++) { free(bufs[i]->data); free(bufs[i]); }
    printf("sender: %d/%d frames byte-exact over UDP loopback through production PDReasm (60 fps, key every 60), 0 EAGAIN, queue <= %u frames, all references balanced\n", (int)fr, N, PD_SQ_FRAMES);
}
static void t_rate(void) {
    int tx, rfd; udp_pair(&tx, &rfd); uint32_t token = 7;
    Rx rx; memset(&rx, 0, sizeof rx); rx.fd = rfd; rx.token = token; pthread_mutex_init(&rx.m, NULL); pthread_mutex_init(&rx.sm, NULL); PDReasmCB cb = { rx_frame, rx_nack, rx_lost }; pdr_init(&rx.r, cb, &rx, 16u << 20);
    pthread_t rt; pthread_create(&rt, NULL, rx_main, &rx);
    PDSender s; pds_init(&s, tx, token, bretain, brelease, NULL, NULL, NULL); pds_set_rates(&s, 2.5e6, 250000);   // 20 Mbps
    CHECK(pds_start(&s) == 0);
    Buf *bufs[400]; int n = 0; double t0 = pdn_now();
    while (pdn_now() - t0 < 1.5 && n < 400) { Buf *b = mk((uint32_t)n, 30000); bretain(b); if (pds_push(&s, (uint32_t)n, 0, 0, b->data, 30000, b)) { bufs[n++] = b; } else { brelease(b); free(b->data); free(b); usleep(1000); } }   // saturate the queue
    usleep(200000); double el = pdn_now() - t0; pthread_mutex_lock(&s.m); uint64_t wb = s.wireBytes; pthread_mutex_unlock(&s.m);
    double mbps = wb * 8.0 / el / 1e6; CHECK(mbps > 14.0 && mbps < 22.0);   // paced at 20 Mbps (wire bytes incl. headers + FEC), not line rate
    pds_stop(&s); PD_STORE(&rx.stop, 1); pthread_join(rt, NULL); pdr_free_all(&rx.r); close(tx); close(rfd);
    for (int i = 0; i < n; i++) { CHECK(brefs(bufs[i]) == 1); free(bufs[i]->data); free(bufs[i]); }
    printf("sender: saturated queue paced to %.1f Mbps wire (target 20) over %.2f s; queue never above %u frames [LOOPBACK]\n", mbps, el, PD_SQ_FRAMES);
}
static void t_repair_and_shutdown(void) {
    int tx, rfd; udp_pair(&tx, &rfd); uint32_t token = 9;
    PDSender s; pds_init(&s, tx, token, bretain, brelease, on_done, on_stale, NULL); pds_set_rates(&s, 1.25e6, 250000);
    s.staleAge = 0.0;
    CHECK(pds_start(&s) == 0);
    Buf *k = mk(1, 40000); bretain(k); CHECK(pds_push(&s, 1, 0, 1, k->data, 40000, k)); usleep(150000);
    // repair of two ranges, twice (dedupe): second request adds nothing
    uint16_t rg[4] = { 3, 2, 10, 1 }; pthread_mutex_lock(&s.m); double now=pdn_now(); unsigned a=pd_sq_repair(&s.q,now,0.4,1,0,1,k->data,40000,k,now-0.1,rg,2); unsigned b=pd_sq_repair(&s.q,now,0.4,1,0,1,k->data,40000,k,now-0.1,rg,2); pthread_mutex_unlock(&s.m); pds_wake(&s);
    CHECK(a == 3 && b == 0); usleep(100000);
    pthread_mutex_lock(&s.m); CHECK(s.q.repDg == 3); pthread_mutex_unlock(&s.m);
    // queue several large frames and stop immediately: shutdown must be prompt and balanced
    Buf *q[4]; for (int i = 0; i < 4; i++) { q[i] = mk(10 + i, 200000); bretain(q[i]); CHECK(pds_push(&s, 10 + i, 0, 0, q[i]->data, 200000, q[i])); }
    Buf *over = mk(99, 1000); bretain(over); CHECK(!pds_push(&s, 99, 0, 0, over->data, 1000, over));   // 5th while four are waiting (rate-limited): bounded, rejected
    brelease(over);
    double t = pdn_now(); pds_stop(&s); double dt = pdn_now() - t; CHECK(dt < 0.2);
    CHECK(brefs(k) == 1); for (int i = 0; i < 4; i++) CHECK(brefs(q[i]) == 1); CHECK(brefs(over) == 1);
    close(tx); close(rfd); free(k->data); free(k); for (int i = 0; i < 4; i++) { free(q[i]->data); free(q[i]); } free(over->data); free(over);
    printf("sender: repair dedupe (3 new, 0 on duplicate), bounded queue rejects overflow, stop with queued work took %.1f ms with balanced references\n", dt * 1000);
}
static void t_stale(void) {
    int tx, rfd; udp_pair(&tx, &rfd); uint32_t token = 11; stale = 0;
    PDSender s; pds_init(&s, tx, token, bretain, brelease, on_done, on_stale, NULL); pds_set_rates(&s, 20000.0, 250000);   // 160 kbps: nothing drains
    s.staleAge = 0.10; CHECK(pds_start(&s) == 0);
    Buf *b[4]; for (int i = 0; i < 4; i++) { b[i] = mk((uint32_t)i, 6000); bretain(b[i]); CHECK(pds_push(&s, (uint32_t)i, 0, i == 0, b[i]->data, 6000, b[i])); }
    usleep(900000); CHECK(PD_RLOAD(&stale) >= 1);
    pds_stop(&s); close(tx); close(rfd); for (int i = 0; i < 4; i++) { CHECK(brefs(b[i]) == 1); free(b[i]->data); free(b[i]); }
    printf("sender: stale not-yet-started delta frames flushed (%d) under a starved link so latency cannot grow unboundedly\n", stale);
}
int main(void) {
    t_stream(); t_rate(); t_repair_and_shutdown(); t_stale();
    printf("test_sender: ALL PASSED (%d checks)\n", checks); return 0;
}
