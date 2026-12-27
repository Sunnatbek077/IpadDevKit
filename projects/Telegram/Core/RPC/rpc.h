#ifndef TG_RPC_H
#define TG_RPC_H

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

#include "encrypted.h"

typedef bool (*TGRPCDecoder)(
    const uint8_t *,
    size_t,
    void *
);

typedef struct {
    int fd;
    TGSession *session;
    uint64_t first_request_id;
    bool initialized;
    bool usable;
    bool update_pending;
    int32_t last_error_code;
    char last_error[256];
} TGRPCClient;

bool tg_rpc_init(
    TGRPCClient *,
    int,
    const TGAuthKey *,
    int64_t
);

bool tg_rpc_call(
    TGRPCClient *,
    const void *,
    size_t,
    TGRPCDecoder,
    void *
);

bool tg_rpc_call_media(TGRPCClient *, const void *, size_t, TGRPCDecoder, void *);

bool tg_rpc_media_group(TGRPCClient *, const void *const [], const size_t [], TGRPCDecoder, void *const [], size_t);
bool tg_rpc_media_rolling(TGRPCClient *,const void *const [],const size_t [],TGRPCDecoder,void *const [],size_t,size_t);
bool tg_rpc_persist(TGRPCClient *);

void tg_rpc_clear(TGRPCClient *);

bool tg_rpc_receive_idle(TGRPCClient *);

#endif
