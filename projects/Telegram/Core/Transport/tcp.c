#include "tcp.h"

#include <errno.h>
#include <pthread.h>
#include <time.h>
#ifdef __APPLE__
#include <mach/mach_time.h>
#endif
#include <fcntl.h>
#include <poll.h>
#include <string.h>
#include <unistd.h>
#include <arpa/inet.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/ioctl.h>
#include <netinet/tcp.h>

typedef struct { TGTCPContinue callback; void *context; } TGTCPScope;
static pthread_key_t scope_key;
static pthread_once_t scope_once=PTHREAD_ONCE_INIT;
static int scope_error;
static void scope_init(void){scope_error=pthread_key_create(&scope_key,NULL);}
static TGTCPScope *scope_get(void){pthread_once(&scope_once,scope_init);return scope_error?NULL:pthread_getspecific(scope_key);}
/* Each worker owns its scope; no heap allocation or descriptor sharing. */
#include <stdlib.h>
void tg_tcp_set_continue(TGTCPContinue cb,void *ctx){
    TGTCPScope *s=scope_get();
    if(scope_error)return;
    if(!cb){if(s){pthread_setspecific(scope_key,NULL);free(s);}return;}
    if(!s){s=malloc(sizeof(*s));if(!s)return;if(pthread_setspecific(scope_key,s)){free(s);return;}}
    s->callback=cb;s->context=ctx;
}
static bool tcp_continue(void){TGTCPScope *s=scope_get();if(s&&!s->callback(s->context)){errno=ECANCELED;return false;}return true;}
static double tcp_now(void){
#ifdef __APPLE__
    mach_timebase_info_data_t t;mach_timebase_info(&t);return (double)mach_absolute_time()*t.numer/t.denom/1e9;
#else
    struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+t.tv_nsec/1e9;
#endif
}
static int tcp_wait(int fd,short events,double deadline){
    for(;;){if(!tcp_continue())return -1;double remaining=deadline-tcp_now();if(remaining<=0){errno=ETIMEDOUT;return -1;}
        int ms=(int)(remaining*1000);if(ms<1)ms=1;if(ms>100)ms=100;
        struct pollfd p={fd,events,0};int n=poll(&p,1,ms);if(n>0)return tcp_continue()?1:-1;if(n<0&&errno!=EINTR)return -1;
    }
}
int tg_tcp_connect(
    const char *ip,
    uint16_t port,
    int timeout
)
{
    if (timeout <= 0 || timeout > 60) {
        errno = EINVAL;
        return -1;
    }

    if (!tcp_continue()) return -1;
    int fd = socket(AF_INET, SOCK_STREAM, 0);

    if (fd < 0)
        return -1;

#ifdef SO_NOSIGPIPE
    int one = 1;

    if (setsockopt(fd, SOL_SOCKET,
        SO_NOSIGPIPE, &one, sizeof(one)) < 0)
        goto fail;
#endif

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));

    addr.sin_family = AF_INET;
    addr.sin_port = htons(port);

    if (inet_pton(AF_INET, ip,
                  &addr.sin_addr) != 1) {
        errno = EINVAL;
        goto fail;
    }

    int flags = fcntl(fd, F_GETFL, 0);

    if (flags < 0 ||
        fcntl(fd, F_SETFL,
              flags | O_NONBLOCK) < 0)
        goto fail;

    int result = connect(
        fd,
        (struct sockaddr *)&addr,
        sizeof(addr)
    );

    if (result < 0) {
        if (errno != EINPROGRESS)
            goto fail;

        struct pollfd pfd;
        pfd.fd = fd;
        pfd.events = POLLOUT;
        pfd.revents = 0;

        result = scope_get() ? tcp_wait(fd,POLLOUT,tcp_now()+timeout) : poll(&pfd, 1, timeout * 1000);

        if (result <= 0) {
            if (result == 0)
                errno = ETIMEDOUT;
            goto fail;
        }

        int error = 0;
        socklen_t len = sizeof(error);

        if (getsockopt(fd, SOL_SOCKET,
            SO_ERROR, &error, &len) < 0)
            goto fail;

        if (error) {
            errno = error;
            goto fail;
        }
    }

    if (fcntl(fd, F_SETFL, flags) < 0)
        goto fail;

    int no_delay=1;
    if(setsockopt(fd,IPPROTO_TCP,TCP_NODELAY,&no_delay,sizeof(no_delay))<0)goto fail;
    struct timeval tv;
    tv.tv_sec = timeout;
    tv.tv_usec = 0;

    if (setsockopt(fd, SOL_SOCKET,
        SO_RCVTIMEO, &tv, sizeof(tv)) < 0)
        goto fail;

    if (setsockopt(fd, SOL_SOCKET,
        SO_SNDTIMEO, &tv, sizeof(tv)) < 0)
        goto fail;

    return fd;

fail:
    {
        int saved = errno;
        close(fd);
        errno = saved;
    }
    return -1;
}

bool tg_tcp_send(
    int fd, const void *data, size_t size
)
{
    const uint8_t *p = data;

    double deadline=scope_get()?tcp_now()+15.0:0;
    while (size) {
        if(scope_get()&&!tcp_continue())return false;

#ifdef MSG_NOSIGNAL
        ssize_t n = send(fd, p, size, MSG_NOSIGNAL | (scope_get()?MSG_DONTWAIT:0));
#else
        ssize_t n = send(fd, p, size, scope_get()?MSG_DONTWAIT:0);
#endif

        if(n<0&&scope_get()&&(errno==EAGAIN||errno==EWOULDBLOCK)){if(tcp_wait(fd, POLLOUT,deadline)<0)return false;continue;}
        if (n < 0 && errno == EINTR)
            continue;

        if (n <= 0)
            return false;

        p += n;
        size -= (size_t)n;
        if(scope_get())deadline=tcp_now()+15.0;
    }

    return true;
}

bool tg_tcp_recv(
    int fd, void *data, size_t size
)
{
    uint8_t *p = data;

    double deadline=scope_get()?tcp_now()+15.0:0;
    while (size) {
        if(scope_get()&&!tcp_continue())return false;
        ssize_t n = recv(fd, p, size, scope_get()?MSG_DONTWAIT:0);

        if(n<0&&scope_get()&&(errno==EAGAIN||errno==EWOULDBLOCK)){if(tcp_wait(fd,POLLIN,deadline)<0)return false;continue;}
        if (n < 0 && errno == EINTR)
            continue;

        if (n <= 0) {
            if (n == 0)
                errno = ECONNRESET;
            return false;
        }

        p += n;
        size -= (size_t)n;
        if(scope_get())deadline=tcp_now()+15.0;
    }

    return true;
}

bool tg_abridged_start(int fd)
{
    uint8_t marker = 0xef;

    return tg_tcp_send(fd, &marker, 1);
}

bool tg_abridged_send(
    int fd, const void *data, size_t size
)
{
    if (!size || (size & 3) ||
        size / 4 > 0xffffff) {
        errno = EINVAL;
        return false;
    }

    uint32_t words = (uint32_t)(size / 4);

    uint8_t header[4];
    size_t header_size;

    if (words < 127) {
        header[0] = (uint8_t)words;
        header_size = 1;
    } else {
        header[0] = 127;
        header[1] = (uint8_t)words;
        header[2] = (uint8_t)(words >> 8);
        header[3] = (uint8_t)(words >> 16);
        header_size = 4;
    }

    // Send small RPCs as one write, so the header does not create a separate tiny TCP segment.
    uint8_t small[4096];
    if(size<=sizeof(small)-header_size){memcpy(small,header,header_size);memcpy(small+header_size,data,size);return tg_tcp_send(fd,small,header_size+size);}
    return tg_tcp_send(fd, header, header_size)
        && tg_tcp_send(fd, data, size);
}

bool tg_abridged_recv(
    int fd,
    void *data,
    size_t capacity,
    size_t *size
)
{
    uint8_t first;

    if (!data || !size) {
        errno = EINVAL;
        return false;
    }

    if (!tg_tcp_recv(fd, &first, 1))
        return false;

    uint32_t words;

    if (first == 127) {
        uint8_t ext[3];

        if (!tg_tcp_recv(fd, ext, 3))
            return false;

        words = (uint32_t)ext[0] |
                ((uint32_t)ext[1] << 8) |
                ((uint32_t)ext[2] << 16);

        if (words < 127) {
            errno = EPROTO;
            return false;
        }

    } else if (first > 0 && first < 127) {
        words = first;

    } else {
        errno = EPROTO;
        return false;
    }

    size_t bytes = (size_t)words * 4;

    if (bytes > capacity) {
        errno = EMSGSIZE;
        return false;
    }

    if (!tg_tcp_recv(fd, data, bytes))
        return false;

    *size = bytes;
    return true;
}

// Non-consuming check for idle monitoring. A partial frame is not a ready RPC.
int tg_abridged_ready(int fd,size_t capacity){
    uint8_t h[4];ssize_t n=recv(fd,h,sizeof(h),MSG_PEEK|MSG_DONTWAIT);
    if(n<0)return (errno==EAGAIN||errno==EWOULDBLOCK||errno==EINTR)?0:-1;
    if(!n)return -1;
    size_t header=1,words=h[0];
    if(words==127){if(n<4)return 0;header=4;words=(size_t)h[1]|((size_t)h[2]<<8)|((size_t)h[3]<<16);if(words<127)return -1;}
    else if(!words||words>126)return -1;
    if(words>capacity/4)return -1;
    int available=0;if(ioctl(fd,FIONREAD,&available)<0)return -1;
    return available>=0&&(size_t)available>=header+4*words?1:0;
}
