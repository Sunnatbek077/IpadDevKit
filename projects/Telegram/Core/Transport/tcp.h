#ifndef TG_TCP_H
#define TG_TCP_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

/* Optional thread-scoped cancellation; install and clear on the socket owner thread. */
typedef bool (*TGTCPContinue)(void *);
void tg_tcp_set_continue(TGTCPContinue, void *);
int tg_tcp_connect(const char *, uint16_t, int);

bool tg_tcp_send(int, const void *, size_t);
bool tg_tcp_recv(int, void *, size_t);

bool tg_abridged_start(int);

bool tg_abridged_send(
    int, const void *, size_t
);

bool tg_abridged_recv(
    int, void *, size_t, size_t *
);

// 1 complete frame, 0 incomplete/no data, -1 error/EOF. Does not consume bytes.
int tg_abridged_ready(int fd,size_t capacity);
#endif
