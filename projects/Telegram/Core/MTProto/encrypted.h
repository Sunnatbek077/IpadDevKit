#ifndef TG_ENCRYPTED_H
#define TG_ENCRYPTED_H

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#include "client_dh.h"

#define TG_MAX_PACKET 65536
#define TG_MAX_RPC_PACKET (2u * 1024u * 1024u)
#define TG_MAX_MEDIA_PACKET (1024u * 1024u)
#define TG_MAX_ROLLING_PACKET (5u * 1024u * 1024u)

typedef struct {
    TGAuthKey auth;
    uint8_t session_id[8];
    uint64_t last_message_id;
    uint32_t content_count;
    int64_t time_offset;

    uint64_t received_ids[2048];
    size_t received_count;
} TGSession;

typedef struct {
    uint64_t message_id;
    uint32_t seqno;
    uint8_t salt[8];
    const uint8_t *body;
    size_t body_size;
} TGMessage;

bool tg_session_init(
    TGSession *,
    const TGAuthKey *,
    int64_t
);

void tg_session_clear(TGSession *);

bool tg_encrypted_encode(
    TGSession *,
    const void *,
    size_t,
    bool,
    void *,
    size_t,
    size_t *,
    uint64_t *
);

bool tg_encrypted_decode(
    TGSession *,
    const void *,
    size_t,
    void *,
    size_t,
    TGMessage *
);

bool tg_session_accept_id(
    TGSession *, uint64_t
);

#endif
