// pd_listener.h — PersonalDisplay v0.9.1 handshake + non-blocking, newest-wins listener (plain C99 + pthreads). Shared (identical copies).
//
// v0.9.0 iPad listener (audited): ONE thread did accept() -> readAll(first word, SO_RCVTIMEO 60 s) -> whole session -> accept again, listen backlog 1.
// A silent or half-open connection (e.g. iproxy accepting on the Mac while the device side is stuck) therefore blocked every later
// connection for up to 60 s, and a dying session blocked its successor until the 5 s data watchdog. Here:
//   * the accept loop only accepts and hands the descriptor to a per-connection thread (bounded: PDLST_MAX_CONN, extras are closed)
//   * the first-word handshake has a hard deadline (PDLST_HS_S) and explicit failure reasons
//   * a verified connection calls pdg_begin(): NEWEST WINS - the active session is cancelled (flag + shutdown, never close()) and given
//     a bounded time to stop; if it does not, the new connection is refused cleanly instead of hanging
//   * descriptor ownership: the connection thread owns the fd and is the only one that close()s it (PDFd)
#ifndef PD_LISTENER_H
#define PD_LISTENER_H
#include "pd_proto.h"
#include "pd_net.h"
#include "pd_conn.h"

typedef enum { PDH_OK = 0, PDH_EOF, PDH_TIMEOUT, PDH_ERR, PDH_MAGIC, PDH_CANCEL, PDH_PORT } PDHRes;
static inline const char *pdh_str(PDHRes r) {
    switch (r) { case PDH_OK: return "ok"; case PDH_EOF: return "EOF during handshake"; case PDH_TIMEOUT: return "handshake timeout"; case PDH_ERR: return "socket error";
                 case PDH_MAGIC: return "magic mismatch"; case PDH_CANCEL: return "cancelled"; default: return "invalid UDP port"; }
}
static inline PDHRes pdh_from_net(PDNRes r) { return r == PDN_EOF ? PDH_EOF : r == PDN_TIMEOUT ? PDH_TIMEOUT : r == PDN_CANCEL ? PDH_CANCEL : PDH_ERR; }

// Host (client) side: send magic(+token), read the 8-byte ACCEPT. One total deadline for the exchange. `got` = bytes read on failure.
typedef struct { PDHRes r; int err; size_t got; uint32_t word, port; } PDHClient;
static inline PDHClient pdh_client(int fd, int udp, uint32_t token, double budgetS, volatile int *cancel) {
    PDHClient c = { PDH_OK, 0, 0, 0, 0 }; double dl = pdn_now() + budgetS; uint8_t out[8]; size_t n = 4;
    pd_p32(out, udp ? PD3_UDP_MAGIC : PD3_TCP_MAGIC); if (udp) { pd_p32(out + 4, token); n = 8; }
    PDNStat w = pdn_write_full(fd, out, n, dl, cancel); if (w.r != PDN_OK) { c.r = pdh_from_net(w.r); c.err = w.err; return c; }
    uint8_t in[8]; PDNStat r = pdn_read_full(fd, in, 8, dl, cancel); c.got = r.done; if (r.r != PDN_OK) { c.r = pdh_from_net(r.r); c.err = r.err; return c; }
    c.word = pd_g32(in); c.port = pd_g32(in + 4);
    if (c.word != PD3_ACCEPT) { c.r = PDH_MAGIC; return c; }
    if (udp && (!c.port || c.port > 65535)) { c.r = PDH_PORT; return c; }
    return c;
}

#define PDLST_MAX_CONN 4
#define PDLST_HS_S     3.0
typedef struct { PDFd fd; uint32_t gen, first, token; uint32_t peerIP; struct sockaddr_in peer; int haveToken; double accepted; } PDSessInfo;
typedef void (*PDSessFn)(void *user, PDSessInfo *s);   // runs the whole session; MUST return promptly once s->fd.cancel is set
typedef struct {
    int lfd; uint16_t port; volatile int stop; PDGate gate; pthread_t th; int started; PDSessFn fn; void *user;
    pthread_mutex_t m; unsigned live;
    unsigned accepted, refusedBusy, hsOk, hsEof, hsTimeout, hsErr, sessions, hsMagicUnknown;
    uint32_t acceptDelayMs;   // test hook
} PDListener;
typedef struct { PDListener *l; PDSessInfo *s; } PDConnArg;
static inline void pdl_cancel_cb(void *c) { pdfd_cancel(&((PDSessInfo *)c)->fd); }

static inline void *pdlst_conn(void *p) {
    PDConnArg *a = p; PDListener *l = a->l; PDSessInfo *s = a->s; free(a);
    int fd = pdfd_get(&s->fd); uint8_t w[4]; double dl = pdn_now() + PDLST_HS_S;
    PDNStat r = pdn_read_full(fd, w, 4, dl, &s->fd.cancel);
    pthread_mutex_lock(&l->m);
    if (r.r == PDN_OK) l->hsOk++; else if (r.r == PDN_EOF) l->hsEof++; else if (r.r == PDN_TIMEOUT) l->hsTimeout++; else l->hsErr++;
    pthread_mutex_unlock(&l->m);
    if (r.r == PDN_OK) {
        s->first = pd_g32(w); int ok = 1;
        if (s->first == PD3_UDP_MAGIC) { uint8_t t[4]; PDNStat tr = pdn_read_full(fd, t, 4, dl, &s->fd.cancel); if (tr.r == PDN_OK) { s->token = pd_g32(t); s->haveToken = 1; } else ok = 0; }
        if (ok) {
            s->gen = pdg_begin(&l->gate, 2.0, pdl_cancel_cb, s);
            if (s->gen) { pthread_mutex_lock(&l->m); l->sessions++; pthread_mutex_unlock(&l->m); l->fn(l->user, s); pdg_end(&l->gate, s->gen); }
        }
    }
    pdfd_destroy(&s->fd); free(s);
    pthread_mutex_lock(&l->m); l->live--; pthread_mutex_unlock(&l->m); return NULL;
}
static inline void *pdlst_accept(void *p) {
    PDListener *l = p;
    while (!PD_LOAD(&l->stop)) {
        struct pollfd pf = { .fd = l->lfd, .events = POLLIN }; int n = poll(&pf, 1, 100); if (n <= 0) continue;
        struct sockaddr_in peer; socklen_t pl = sizeof peer; int fd = accept(l->lfd, (struct sockaddr *)&peer, &pl); if (fd < 0) continue;
        pdn_tcp_prep(fd);
        pthread_mutex_lock(&l->m); int busy = l->live >= PDLST_MAX_CONN; if (!busy) l->live++; l->accepted++; if (busy) l->refusedBusy++; pthread_mutex_unlock(&l->m);
        if (busy) { close(fd); continue; }
        PDSessInfo *s = calloc(1, sizeof *s); PDConnArg *a = malloc(sizeof *a);
        if (!s || !a) { free(s); free(a); close(fd); pthread_mutex_lock(&l->m); l->live--; pthread_mutex_unlock(&l->m); continue; }
        pdfd_init(&s->fd, fd, 0); s->peer = peer; s->peerIP = peer.sin_addr.s_addr; s->accepted = pdn_now(); a->l = l; a->s = s;
        pthread_attr_t at; pthread_attr_init(&at); pthread_attr_setdetachstate(&at, PTHREAD_CREATE_DETACHED); pthread_attr_setstacksize(&at, 1u << 20);
        pthread_t t; if (pthread_create(&t, &at, pdlst_conn, a) != 0) { pdfd_destroy(&s->fd); free(s); free(a); pthread_mutex_lock(&l->m); l->live--; pthread_mutex_unlock(&l->m); }
        pthread_attr_destroy(&at);
    }
    return NULL;
}
// bind port (0 = ephemeral; actual port in l->port). backlog 8 so a burst of reconnects is never refused by the kernel.
static inline int pdlst_start(PDListener *l, uint16_t port, PDSessFn fn, void *user) {
    memset(l, 0, sizeof *l); pthread_mutex_init(&l->m, NULL); pdg_init(&l->gate); l->fn = fn; l->user = user;
    l->lfd = socket(AF_INET, SOCK_STREAM, 0); if (l->lfd < 0) return -1;
    int yes = 1; setsockopt(l->lfd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof yes);
    struct sockaddr_in a; memset(&a, 0, sizeof a); a.sin_family = AF_INET; a.sin_port = htons(port); a.sin_addr.s_addr = htonl(INADDR_ANY);
    if (bind(l->lfd, (struct sockaddr *)&a, sizeof a) || listen(l->lfd, 8)) { close(l->lfd); return -1; }
    socklen_t al = sizeof a; getsockname(l->lfd, (struct sockaddr *)&a, &al); l->port = ntohs(a.sin_port); pdn_set_nonblock(l->lfd);
    l->started = 1; return pthread_create(&l->th, NULL, pdlst_accept, l);
}
static inline void pdlst_stop(PDListener *l) {
    if (!l->started) return;
    PD_STORE(&l->stop, 1); pthread_join(l->th, NULL);
    pthread_mutex_lock(&l->m); PDGate *g = &l->gate; (void)g; pthread_mutex_unlock(&l->m);
    for (int i = 0; i < 300; i++) { pthread_mutex_lock(&l->m); unsigned n = l->live; pthread_mutex_unlock(&l->m); if (!n) break; pthread_mutex_lock(&l->gate.m); if (l->gate.cancel) l->gate.cancel(l->gate.ctx); pthread_mutex_unlock(&l->gate.m); usleep(10000); }
    close(l->lfd); l->started = 0;
}
#endif
