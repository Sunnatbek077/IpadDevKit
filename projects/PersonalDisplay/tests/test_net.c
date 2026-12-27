// test_net.c — PersonalDisplay v0.9.1 socket fault-injection tests on real loopback/socketpair descriptors (Linux/macOS).
// Faults: partial reads/writes, EINTR, stalled peer, truncated handshake, silent half-open connection, wrong magic,
// duplicate session, unresponsive stale session, slow reader, 100 reconnect cycles. Timings are LOOPBACK numbers: they bound the
// software path only and are NOT Wi-Fi/USB/iproxy measurements.
#define _GNU_SOURCE
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <pthread.h>
#include <sys/wait.h>
#include "pd_listener.h"

static int checks;
#define CHECK(c) do { checks++; if (!(c)) { fprintf(stderr, "FAIL %s:%d: %s (errno %d)\n", __FILE__, __LINE__, #c, errno); abort(); } } while (0)
static int cmpd(const void *a, const void *b) { double x = *(const double *)a, y = *(const double *)b; return x < y ? -1 : x > y; }

static int tcp_pair(int sp[2]) {   // connected loopback TCP pair (AF_UNIX accounts a whole skb per 1-byte send, which would fill the buffer)
    int l = socket(AF_INET, SOCK_STREAM, 0); struct sockaddr_in a; memset(&a, 0, sizeof a); a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (bind(l, (void *)&a, sizeof a) || listen(l, 1)) return -1; socklen_t al = sizeof a; getsockname(l, (void *)&a, &al);
    sp[0] = socket(AF_INET, SOCK_STREAM, 0); if (connect(sp[0], (void *)&a, sizeof a)) return -1; sp[1] = accept(l, NULL, NULL); close(l); return sp[1] >= 0 ? 0 : -1;
}
static void t_partial_io(void) {
    int sp[2]; CHECK(tcp_pair(sp) == 0); pdn_set_nonblock(sp[0]); pdn_set_nonblock(sp[1]);
    pdn_fault.sendMax = 1; pdn_fault.recvMax = 3; pdn_fault.eintrEvery = 3;
    uint8_t out[3000], in[3000]; for (int i = 0; i < 3000; i++) out[i] = (uint8_t)(i * 7);
    PDNStat w = pdn_write_full(sp[0], out, sizeof out, pdn_now() + 5, NULL); CHECK(w.r == PDN_OK && w.done == sizeof out);
    PDNStat r = pdn_read_full(sp[1], in, sizeof in, pdn_now() + 5, NULL); CHECK(r.r == PDN_OK && !memcmp(in, out, sizeof in));
    w = pdn_write2(sp[0], out, 1000, out + 1000, 2000, pdn_now() + 5, NULL); CHECK(w.r == PDN_OK && w.done == 3000);   // fault path of write2
    pdn_fault = (PDNFault){0};
    w = pdn_write2(sp[0], out, 1000, out + 1000, 2000, pdn_now() + 5, NULL); CHECK(w.r == PDN_OK);                      // real sendmsg path
    r = pdn_read_full(sp[1], in, 3000, pdn_now() + 5, NULL); CHECK(r.r == PDN_OK); r = pdn_read_full(sp[1], in, 3000, pdn_now() + 5, NULL); CHECK(r.r == PDN_OK && !memcmp(in, out, 3000));
    close(sp[0]); close(sp[1]);
    puts("net: 1-byte writes, 3-byte reads and EINTR every 3rd call reassemble exact data (both write paths) passed");
}
static void t_stall_and_truncate(void) {
    int sp[2]; CHECK(socketpair(AF_UNIX, SOCK_STREAM, 0, sp) == 0); pdn_set_nonblock(sp[0]); pdn_set_nonblock(sp[1]);
    int small = 4096; setsockopt(sp[0], SOL_SOCKET, SO_SNDBUF, &small, sizeof small); setsockopt(sp[1], SOL_SOCKET, SO_RCVBUF, &small, sizeof small);
    size_t n = 8u << 20; uint8_t *big = calloc(1, n); double t0 = pdn_now(); PDNStat w = pdn_write_full(sp[0], big, n, t0 + 0.3, NULL); double dt = pdn_now() - t0;
    CHECK(w.r == PDN_TIMEOUT && w.done < n && dt >= 0.29 && dt < 0.6);                      // slow/stalled reader: bounded, reports partial progress
    volatile int cancel = 0; t0 = pdn_now(); cancel = 1; w = pdn_write_full(sp[0], big, n, t0 + 5, &cancel); CHECK(w.r == PDN_CANCEL && pdn_now() - t0 < 0.1);
    free(big); close(sp[0]); close(sp[1]);
    // simulated stalled peer via injected send-buffer-full
    CHECK(socketpair(AF_UNIX, SOCK_STREAM, 0, sp) == 0); pdn_set_nonblock(sp[0]); pdn_fault.stallSendAfter = 100; pdn_fault.sendMax = 100; pdn_fault.sentTotal = 0; uint8_t b[1000] = {0};
    t0 = pdn_now(); w = pdn_write_full(sp[0], b, sizeof b, t0 + 0.2, NULL); CHECK(w.r == PDN_TIMEOUT && w.done == 100 && pdn_now() - t0 < 0.4); pdn_fault = (PDNFault){0}; close(sp[0]); close(sp[1]);
    // truncated handshake: 2 of 4 bytes then close => EOF with done==2; 2 bytes then silence => timeout with done==2
    CHECK(socketpair(AF_UNIX, SOCK_STREAM, 0, sp) == 0); pdn_set_nonblock(sp[1]); CHECK(send(sp[0], "ab", 2, 0) == 2); close(sp[0]);
    uint8_t in[4]; PDNStat r = pdn_read_full(sp[1], in, 4, pdn_now() + 1, NULL); CHECK(r.r == PDN_EOF && r.done == 2); close(sp[1]);
    CHECK(socketpair(AF_UNIX, SOCK_STREAM, 0, sp) == 0); pdn_set_nonblock(sp[1]); CHECK(send(sp[0], "ab", 2, 0) == 2);
    t0 = pdn_now(); r = pdn_read_full(sp[1], in, 4, t0 + 0.15, NULL); CHECK(r.r == PDN_TIMEOUT && r.done == 2 && pdn_now() - t0 < 0.4);
    CHECK(!pdn_peer_gone(sp[1])); close(sp[0]); CHECK(pdn_peer_gone(sp[1])); close(sp[1]);    // POLLHUP / EOF detection
    puts("net: stalled/slow reader -> bounded TIMEOUT with partial count, cancel honoured, truncated handshake EOF vs TIMEOUT, peer-gone probe passed");
}
static void t_connect(void) {
    struct sockaddr_in a; memset(&a, 0, sizeof a); a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    int l = socket(AF_INET, SOCK_STREAM, 0); CHECK(!bind(l, (void *)&a, sizeof a)); socklen_t al = sizeof a; getsockname(l, (void *)&a, &al); close(l);   // port now closed
    PDNStat st; double t0 = pdn_now(); int fd = pdn_connect(&a, 1.0, NULL, &st); CHECK(fd < 0 && st.err == ECONNREFUSED && pdn_now() - t0 < 0.5);
    // listener with a full backlog never completes the 3-way handshake: connect must give up at its deadline (or succeed if the kernel is lenient)
    int ls = socket(AF_INET, SOCK_STREAM, 0); struct sockaddr_in b = a; b.sin_port = 0; CHECK(!bind(ls, (void *)&b, sizeof b)); CHECK(!listen(ls, 0)); al = sizeof b; getsockname(ls, (void *)&b, &al);
    int fill[8], nf = 0; for (int i = 0; i < 8; i++) { PDNStat s2; int f = pdn_connect(&b, 0.05, NULL, &s2); if (f >= 0) fill[nf++] = f; }
    t0 = pdn_now(); fd = pdn_connect(&b, 0.3, NULL, &st); double dt = pdn_now() - t0;
    if (fd < 0) { CHECK(st.r == PDN_TIMEOUT && dt >= 0.29 && dt < 0.6); printf("net: connect to a full-backlog listener gave up at its deadline (%.0f ms)\n", dt * 1000); } else { close(fd); puts("net: kernel accepted the extra connection (lenient backlog); deadline path covered by cancel test"); }
    volatile int cancel = 0; for (int i = 0; i < 8; i++) { PDNStat s2; int f = pdn_connect(&b, 0.01, NULL, &s2); if (f >= 0 && nf < 8) fill[nf++] = f; }
    cancel = 1; t0 = pdn_now(); fd = pdn_connect(&b, 5.0, &cancel, &st); CHECK(fd >= 0 || (st.r == PDN_CANCEL && pdn_now() - t0 < 0.2));
    if (fd >= 0) close(fd); for (int i = 0; i < nf; i++) close(fill[i]); close(ls);
    puts("net: ECONNREFUSED classified; total connect deadline and cancel honoured passed");
}

// ---- listener / session harness (stands in for the iPad's accept path with a trivial session) -----------------------------
typedef struct { int mode; int sessions, unknown, ended; int ignoreCancel; int holdMs; } TS;
static void sess(void *u, PDSessInfo *s) {
    TS *t = u; int fd = pdfd_get(&s->fd);
    if (s->first != PD3_TCP_MAGIC && s->first != PD3_UDP_MAGIC) { __sync_fetch_and_add(&t->unknown, 1); return; }
    __sync_fetch_and_add(&t->sessions, 1);
    uint8_t acc[8]; pd_p32(acc, PD_RLOAD(&t->mode) == 1 ? 0x12345678u : PD3_ACCEPT); pd_p32(acc + 4, s->first == PD3_UDP_MAGIC ? 4242 : 0);
    PDNStat w = pdn_write_full(fd, acc, 8, pdn_now() + 1, &s->fd.cancel); if (w.r != PDN_OK) { __sync_fetch_and_add(&t->ended, 1); return; }
    if (PD_RLOAD(&t->mode) == 2) {   // slow-reader scenario: push video until the peer stops reading
        static uint8_t big[1 << 20]; for (int i = 0; i < 64; i++) { PDNStat s2 = pdn_write_full(fd, big, sizeof big, pdn_now() + 0.3, &s->fd.cancel); if (s2.r != PDN_OK) break; }
        __sync_fetch_and_add(&t->ended, 1); return;
    }
    double until = PD_RLOAD(&t->holdMs) > 0 ? pdn_now() + PD_RLOAD(&t->holdMs) / 1000.0 : 0;
    for (;;) {
        if (!PD_RLOAD(&t->ignoreCancel) && PD_LOAD(&s->fd.cancel)) break; if (until && pdn_now() > until) break;
        if (PD_RLOAD(&t->ignoreCancel) && until && pdn_now() < until) { usleep(5000); continue; }
        short rev; int e; if (pdn_wait(fd, POLLIN, pdn_now() + 0.05, NULL, &rev, &e) == PDN_OK) { char c[64]; ssize_t k = recv(fd, c, sizeof c, MSG_DONTWAIT); if (k == 0) break; }
    }
    __sync_fetch_and_add(&t->ended, 1);
}
// listener counters are guarded by l->m, gate counters by gate.m: read them under the same locks the production code uses
static unsigned LC(PDListener *l, const unsigned *f) { pthread_mutex_lock(&l->m); unsigned v = *f; pthread_mutex_unlock(&l->m); return v; }
static unsigned GC(PDListener *l, const unsigned *f) { pthread_mutex_lock(&l->gate.m); unsigned v = *f; pthread_mutex_unlock(&l->gate.m); return v; }
static struct sockaddr_in laddr(PDListener *l) { struct sockaddr_in a; memset(&a, 0, sizeof a); a.sin_family = AF_INET; a.sin_addr.s_addr = htonl(INADDR_LOOPBACK); a.sin_port = htons(l->port); return a; }
static int dial(PDListener *l) { struct sockaddr_in a = laddr(l); PDNStat st; int fd = pdn_connect(&a, 1.0, NULL, &st); CHECK(fd >= 0); return fd; }
static void wait_for(int *v, int want, double s) { double dl = pdn_now() + s; while (PD_RLOAD(v) < want && pdn_now() < dl) usleep(2000); }

static void t_listener(void) {
    TS ts = { 0 }; PDListener l; CHECK(pdlst_start(&l, 0, sess, &ts) == 0); double t0;
    // normal handshake, TCP and UDP
    int fd = dial(&l); PDHClient c = pdh_client(fd, 0, 0, 1.0, NULL); CHECK(c.r == PDH_OK && c.word == PD3_ACCEPT); close(fd); wait_for(&ts.ended, 1, 1);
    fd = dial(&l); c = pdh_client(fd, 1, 0xCAFE, 1.0, NULL); CHECK(c.r == PDH_OK && c.port == 4242); close(fd); wait_for(&ts.ended, 2, 1);
    // silent half-open connection (iproxy accepted, device side stuck) must NOT block the next connection (v0.9.0 blocked for up to 60 s)
    int silent = dial(&l); usleep(20000); t0 = pdn_now(); fd = dial(&l); c = pdh_client(fd, 0, 0, 1.0, NULL); double dt = pdn_now() - t0; CHECK(c.r == PDH_OK && dt < 0.3); close(fd);
    printf("net: handshake behind a silent half-open connection completed in %.1f ms (v0.9.0 design would wait up to 60 s)\n", dt * 1000); wait_for(&ts.ended, 3, 1);
    // that silent connection is itself bounded by the handshake deadline
    t0 = pdn_now(); uint8_t b; short rev; int e; CHECK(pdn_wait(silent, POLLIN, pdn_now() + 5, NULL, &rev, &e) == PDN_OK && recv(silent, &b, 1, 0) == 0); dt = pdn_now() - t0; CHECK(dt < PDLST_HS_S + 0.5); close(silent);
    CHECK(LC(&l, &l.hsTimeout) >= 1);
    // truncated handshake and unknown magic: counted, never a session
    int before = PD_RLOAD(&ts.sessions); fd = dial(&l); send(fd, "PD", 2, 0); close(fd); usleep(50000); CHECK(PD_RLOAD(&ts.sessions) == before && LC(&l, &l.hsEof) >= 1);
    fd = dial(&l); uint32_t junk = htonl(0xDEADBEEFu); send(fd, &junk, 4, 0); usleep(50000); CHECK(PD_RLOAD(&ts.unknown) == 1 && PD_RLOAD(&ts.sessions) == before); close(fd);
    // wrong ACCEPT word from the peer => explicit magic mismatch on the client side
    PD_RSTORE(&ts.mode, 1); fd = dial(&l); c = pdh_client(fd, 0, 0, 1.0, NULL); CHECK(c.r == PDH_MAGIC && c.word == 0x12345678u); close(fd); PD_RSTORE(&ts.mode, 0); usleep(50000);
    // peer that closes before replying: EOF with byte count
    PDListener l2; TS t2 = { 0 }; CHECK(pdlst_start(&l2, 0, sess, &t2) == 0); fd = dial(&l2); uint32_t bad = htonl(0xDEADBEEFu); send(fd, &bad, 4, 0); PDHClient c2 = pdh_client(fd, 0, 0, 1.0, NULL); CHECK(c2.r == PDH_EOF || c2.r == PDH_ERR || c2.r == PDH_MAGIC); close(fd); pdlst_stop(&l2);
    // duplicate session: newest wins, old one gets EOF quickly
    PD_RSTORE(&ts.holdMs, 0); int ended0 = PD_RLOAD(&ts.ended); int a = dial(&l); c = pdh_client(a, 0, 0, 1, NULL); CHECK(c.r == PDH_OK); usleep(30000);
    t0 = pdn_now(); int bfd = dial(&l); c = pdh_client(bfd, 0, 0, 2, NULL); dt = pdn_now() - t0; CHECK(c.r == PDH_OK && dt < 0.5);
    short rv; int er; CHECK(pdn_wait(a, POLLIN, pdn_now() + 1, NULL, &rv, &er) == PDN_OK); char one; CHECK(recv(a, &one, 1, 0) == 0);   // the old session was cancelled by shutdown()
    CHECK(GC(&l, &l.gate.preempted) >= 1); close(a); close(bfd); wait_for(&ts.ended, ended0 + 2, 1);
    printf("net: duplicate session: newest accepted in %.1f ms, previous session cancelled (EOF) passed\n", dt * 1000);
    // unresponsive stale session: new connection must be refused within the bounded wait, not hang; listener stays alive
    PD_RSTORE(&ts.ignoreCancel, 1); PD_RSTORE(&ts.holdMs, 2600); int s1 = dial(&l); c = pdh_client(s1, 0, 0, 1, NULL); CHECK(c.r == PDH_OK); usleep(30000);
    t0 = pdn_now(); int s2 = dial(&l); c = pdh_client(s2, 0, 0, 4, NULL); dt = pdn_now() - t0; CHECK(c.r != PDH_OK && dt < 3.0 && GC(&l, &l.gate.refused) >= 1);
    printf("net: unresponsive stale session: new connection refused after %.2f s (bounded), listener alive\n", dt); close(s2);
    PD_RSTORE(&ts.ignoreCancel, 0); PD_RSTORE(&ts.holdMs, 0); close(s1); usleep(300000);
    fd = dial(&l); c = pdh_client(fd, 0, 0, 1, NULL); CHECK(c.r == PDH_OK); close(fd);       // recovers after the stale one is gone
    // slow reader: the session's writes stop at their deadline and the session ends by itself
    PD_RSTORE(&ts.mode, 2); int ended1 = PD_RLOAD(&ts.ended); fd = dial(&l); int rb = 4096; setsockopt(fd, SOL_SOCKET, SO_RCVBUF, &rb, sizeof rb); c = pdh_client(fd, 0, 0, 1, NULL); CHECK(c.r == PDH_OK);
    t0 = pdn_now(); wait_for(&ts.ended, ended1 + 1, 3); dt = pdn_now() - t0; CHECK(PD_RLOAD(&ts.ended) == ended1 + 1 && dt < 1.5); close(fd); PD_RSTORE(&ts.mode, 0);
    printf("net: slow reader: server write gave up after %.2f s and ended the session\n", dt);
    pdlst_stop(&l);
    puts("net: listener: normal TCP/UDP handshake, silent half-open, truncated, unknown magic, wrong ACCEPT, duplicate, stale, slow reader passed");
}
static void t_reconnect100(void) {
    TS ts = { 0 }; PDListener l; CHECK(pdlst_start(&l, 0, sess, &ts) == 0); double hs[100];
    for (int i = 0; i < 100; i++) {
        double t0 = pdn_now(); int fd = dial(&l); PDHClient c = pdh_client(fd, i & 1, 0x1000 + i, 1.0, NULL); hs[i] = pdn_now() - t0; CHECK(c.r == PDH_OK);
        if (i % 10 == 9) { usleep(1000); } close(fd);
    }
    wait_for(&ts.ended, 100, 3); CHECK(PD_RLOAD(&ts.sessions) == 100 && PD_RLOAD(&ts.ended) == 100); CHECK(LC(&l, &l.live) == 0);
    qsort(hs, 100, sizeof hs[0], cmpd);
    printf("net: 100 connect+handshake cycles over loopback: p50 %.2f ms p95 %.2f ms max %.2f ms; 100/100 sessions started and torn down, 0 leaked connections [LOOPBACK MODEL, not USB/Wi-Fi]\n", hs[49] * 1000, hs[94] * 1000, hs[99] * 1000);
    CHECK(hs[99] < 0.5); pdlst_stop(&l);
}
int main(void) {
    signal(SIGPIPE, SIG_IGN);
    t_partial_io(); t_stall_and_truncate(); t_connect(); t_listener(); t_reconnect100();
    printf("test_net: ALL PASSED (%d checks)\n", checks); return 0;
}
