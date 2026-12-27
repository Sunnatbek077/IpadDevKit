// pd_net.h — PersonalDisplay v0.9.1 deadline-bounded socket I/O (plain C99 + POSIX). Shared verbatim by host/ and ipad/
// (keep both copies identical; tools/build-local.sh and tools/test.sh compare them).
//
// Rules implemented here (P0 item 1):
//   * every blocking-looking operation has an ABSOLUTE deadline and an optional cancel flag, polled in <=50 ms slices
//   * EINTR / EAGAIN / partial IO handled; POLLHUP/POLLERR still drain readable data before reporting EOF/error
//   * results are explicit (OK / EOF / TIMEOUT / ERR(errno) / CANCEL) so callers can log WHY a handshake failed
//   * no function closes a descriptor it did not create (ownership stays with the caller); cancellation uses the flag,
//     or shutdown() by the owner, never close() from another thread (prevents FD-reuse races)
#ifndef PD_NET_H
#define PD_NET_H
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <unistd.h>
#include <sys/types.h>
#include <sys/socket.h>
#include <sys/uio.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <arpa/inet.h>
#ifdef __APPLE__
#include <mach/mach_time.h>
#else
#include <time.h>
#endif

typedef enum { PDN_OK = 0, PDN_EOF, PDN_TIMEOUT, PDN_ERR, PDN_CANCEL, PDN_BADARG } PDNRes;
typedef struct { PDNRes r; int err; size_t done; } PDNStat;   // done = bytes actually transferred before stopping

static inline const char *pdn_str(PDNRes r) {
    switch (r) { case PDN_OK: return "ok"; case PDN_EOF: return "EOF (peer closed)"; case PDN_TIMEOUT: return "timeout";
                 case PDN_ERR: return "socket error"; case PDN_CANCEL: return "cancelled"; default: return "bad argument"; }
}

// Monotonic seconds. iOS 8 has no clock_gettime, so use mach time there.
static inline double pdn_now(void) {
#ifdef __APPLE__
    static mach_timebase_info_data_t tb; if (!tb.denom) mach_timebase_info(&tb);
    return (double)mach_absolute_time() * (double)tb.numer / (double)tb.denom / 1e9;
#else
    struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts); return (double)ts.tv_sec + ts.tv_nsec / 1e9;
#endif
}

// Cross-thread flags (cancel, stop, test hooks) are accessed with explicit atomics: `volatile` alone is not a C11 synchronisation primitive
// (ThreadSanitizer reports it). Acquire/release is enough for a "please stop" flag; relaxed for the test-only counters.
#define PD_LOAD(p)     __atomic_load_n((p), __ATOMIC_ACQUIRE)
#define PD_STORE(p, v) __atomic_store_n((p), (v), __ATOMIC_RELEASE)
#define PD_RLOAD(p)    __atomic_load_n((p), __ATOMIC_RELAXED)
#define PD_RSTORE(p,v) __atomic_store_n((p), (v), __ATOMIC_RELAXED)

// ---- fault injection (tests only; all zero = disabled) ------------------------------------------------------------
typedef struct {
    volatile int sendMax;        // if >0: each send()/writev() transfers at most this many bytes (partial writes)
    volatile int recvMax;        // if >0: each recv() returns at most this many bytes (fragmented reads)
    volatile int eintrEvery;     // if >0: every Nth syscall fails with EINTR first
    volatile int stallSendAfter; // if >0: after this many bytes have been sent, behave like a full send buffer (EAGAIN) forever
    volatile int sentTotal, calls;
} PDNFault;
static PDNFault pdn_fault;

static inline int pdn_inject_eintr(void) {
    int every = PD_RLOAD(&pdn_fault.eintrEvery);
    if (every > 0 && (__atomic_add_fetch(&pdn_fault.calls, 1, __ATOMIC_RELAXED) % every) == 0) { errno = EINTR; return 1; }
    return 0;
}

static inline int pdn_set_nonblock(int fd) {
    int f = fcntl(fd, F_GETFL, 0); if (f < 0) return -1;
    return (f & O_NONBLOCK) ? 0 : fcntl(fd, F_SETFL, f | O_NONBLOCK);
}
// Common TCP options. SO_NOSIGPIPE on BSD/Apple; MSG_NOSIGNAL is used on Linux in send paths.
static inline void pdn_tcp_prep(int fd) {
    int yes = 1;
    setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &yes, sizeof yes);
#ifdef SO_NOSIGPIPE
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof yes);
#endif
    pdn_set_nonblock(fd);
}
#ifdef MSG_NOSIGNAL
#define PDN_SENDFLAGS MSG_NOSIGNAL
#else
#define PDN_SENDFLAGS 0
#endif

// Poll one fd for `events` until absolute `deadline`, in <=50 ms slices so `cancel` is honoured. *rev gets revents.
static inline PDNRes pdn_wait(int fd, short events, double deadline, volatile int *cancel, short *rev, int *err) {
    for (;;) {
        if (cancel && PD_LOAD(cancel)) return PDN_CANCEL;
        double left = deadline - pdn_now();
        if (left <= 0) return PDN_TIMEOUT;
        int ms = left > 0.05 ? 50 : (int)(left * 1000.0) + 1;
        struct pollfd p = { .fd = fd, .events = events, .revents = 0 };
        int n = poll(&p, 1, ms);
        if (n < 0) { if (errno == EINTR) continue; if (err) *err = errno; return PDN_ERR; }
        if (n > 0) { if (rev) *rev = p.revents; return PDN_OK; }
    }
}

// Create a non-blocking TCP socket and connect with a TOTAL deadline. Returns fd (>=0, non-blocking, prepped) or -1.
static inline int pdn_connect(const struct sockaddr_in *addr, double timeoutS, volatile int *cancel, PDNStat *st) {
    st->r = PDN_ERR; st->err = 0; st->done = 0;
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) { st->err = errno; return -1; }
    pdn_tcp_prep(fd);
    double deadline = pdn_now() + timeoutS;
    int rc = connect(fd, (const struct sockaddr *)addr, sizeof *addr);
    if (rc != 0 && errno != EINPROGRESS && errno != EINTR) { st->err = errno; close(fd); return -1; }
    if (rc != 0) {
        short rev = 0; int e = 0;
        PDNRes w = pdn_wait(fd, POLLOUT, deadline, cancel, &rev, &e);
        if (w != PDN_OK) { st->r = w; st->err = e; close(fd); return -1; }
        int so = 0; socklen_t sl = sizeof so;
        if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &so, &sl) != 0) so = errno;
        if (so) { st->err = so; close(fd); return -1; }
    }
    st->r = PDN_OK; return fd;
}

// Read exactly n bytes or stop at deadline/EOF/error/cancel. Works on non-blocking or blocking sockets.
static inline PDNStat pdn_read_full(int fd, void *buf, size_t n, double deadline, volatile int *cancel) {
    PDNStat st = { PDN_OK, 0, 0 }; uint8_t *p = buf;
    while (st.done < n) {
        if (cancel && PD_LOAD(cancel)) { st.r = PDN_CANCEL; return st; }
        if (pdn_inject_eintr()) continue;
        size_t want = n - st.done; if (PD_RLOAD(&pdn_fault.recvMax) > 0 && want > (size_t)PD_RLOAD(&pdn_fault.recvMax)) want = (size_t)PD_RLOAD(&pdn_fault.recvMax);
        ssize_t k = recv(fd, p + st.done, want, MSG_DONTWAIT);
        if (k > 0) { st.done += (size_t)k; continue; }
        if (k == 0) { st.r = PDN_EOF; return st; }
        if (errno == EINTR) continue;
        if (errno != EAGAIN && errno != EWOULDBLOCK) { st.r = PDN_ERR; st.err = errno; return st; }
        short rev = 0; int e = 0;
        PDNRes w = pdn_wait(fd, POLLIN, deadline, cancel, &rev, &e);   // POLLHUP/POLLERR also wake us: next recv reports EOF/errno
        if (w != PDN_OK) { st.r = w; st.err = e; return st; }
    }
    return st;
}

// Write exactly n bytes or stop at deadline/error/cancel. A peer that stops reading yields PDN_TIMEOUT with done<n.
static inline PDNStat pdn_write_full(int fd, const void *buf, size_t n, double deadline, volatile int *cancel) {
    PDNStat st = { PDN_OK, 0, 0 }; const uint8_t *p = buf;
    while (st.done < n) {
        if (cancel && PD_LOAD(cancel)) { st.r = PDN_CANCEL; return st; }
        if (pdn_inject_eintr()) continue;
        size_t want = n - st.done; if (PD_RLOAD(&pdn_fault.sendMax) > 0 && want > (size_t)PD_RLOAD(&pdn_fault.sendMax)) want = (size_t)PD_RLOAD(&pdn_fault.sendMax);
        ssize_t k;
        if (PD_RLOAD(&pdn_fault.stallSendAfter) > 0 && PD_RLOAD(&pdn_fault.sentTotal) >= PD_RLOAD(&pdn_fault.stallSendAfter)) { k = -1; errno = EAGAIN; }
        else k = send(fd, p + st.done, want, PDN_SENDFLAGS | MSG_DONTWAIT);
        if (k > 0) { st.done += (size_t)k; __atomic_add_fetch(&pdn_fault.sentTotal, (int)k, __ATOMIC_RELAXED); continue; }
        if (k < 0 && errno == EINTR) continue;
        if (k < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == ENOBUFS)) {
            short rev = 0; int e = 0;
            if (PD_RLOAD(&pdn_fault.stallSendAfter) > 0 && PD_RLOAD(&pdn_fault.sentTotal) >= PD_RLOAD(&pdn_fault.stallSendAfter)) {   // simulated stalled peer
                double left = deadline - pdn_now(); if (left <= 0) { st.r = PDN_TIMEOUT; return st; }
                if (cancel && PD_LOAD(cancel)) { st.r = PDN_CANCEL; return st; }
                usleep(left > 0.01 ? 10000 : 1000); continue;
            }
            PDNRes w = pdn_wait(fd, POLLOUT, deadline, cancel, &rev, &e);
            if (w != PDN_OK) { st.r = w; st.err = e; return st; }
            if (rev & (POLLERR | POLLHUP)) { /* let the next send() report the precise errno */ }
            continue;
        }
        st.r = PDN_ERR; st.err = (k == 0) ? EPIPE : errno; return st;
    }
    return st;
}

// Two-segment write (header + payload) without copying; same contract as pdn_write_full.
static inline PDNStat pdn_write2(int fd, const void *a, size_t an, const void *b, size_t bn, double deadline, volatile int *cancel) {
    if (PD_RLOAD(&pdn_fault.sendMax) > 0 || PD_RLOAD(&pdn_fault.stallSendAfter) > 0) {   // fault-injection path: reuse the scalar writer
        PDNStat s1 = pdn_write_full(fd, a, an, deadline, cancel); if (s1.r != PDN_OK) return s1;
        PDNStat s2 = pdn_write_full(fd, b, bn, deadline, cancel); s2.done += s1.done; return s2;
    }
    PDNStat st = { PDN_OK, 0, 0 }; size_t total = an + bn;
    while (st.done < total) {
        if (cancel && PD_LOAD(cancel)) { st.r = PDN_CANCEL; return st; }
        if (pdn_inject_eintr()) continue;
        struct iovec iov[2]; int ni = 0; size_t off = st.done;
        if (off < an) { iov[ni].iov_base = (void *)((const uint8_t *)a + off); iov[ni].iov_len = an - off; ni++; iov[ni].iov_base = (void *)b; iov[ni].iov_len = bn; ni++; }
        else { iov[ni].iov_base = (void *)((const uint8_t *)b + (off - an)); iov[ni].iov_len = total - off; ni++; }
        struct msghdr m; memset(&m, 0, sizeof m); m.msg_iov = iov; m.msg_iovlen = ni;
        ssize_t k = sendmsg(fd, &m, PDN_SENDFLAGS | MSG_DONTWAIT);
        if (k > 0) { st.done += (size_t)k; continue; }
        if (k < 0 && errno == EINTR) continue;
        if (k < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == ENOBUFS)) {
            short rev = 0; int e = 0; PDNRes w = pdn_wait(fd, POLLOUT, deadline, cancel, &rev, &e);
            if (w != PDN_OK) { st.r = w; st.err = e; return st; }
            continue;
        }
        st.r = PDN_ERR; st.err = (k == 0) ? EPIPE : errno; return st;
    }
    return st;
}

// Non-blocking "is the connection dead?" probe: POLLHUP/POLLERR or recv()==0 with nothing pending.
static inline int pdn_peer_gone(int fd) {
    struct pollfd p = { .fd = fd, .events = POLLIN, .revents = 0 };
    if (poll(&p, 1, 0) <= 0) return 0;
    if (p.revents & (POLLERR | POLLNVAL)) return 1;
    if (p.revents & (POLLIN | POLLHUP)) { char c; ssize_t k = recv(fd, &c, 1, MSG_PEEK | MSG_DONTWAIT); return k == 0 || (k < 0 && errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR); }
    return 0;
}
#endif
