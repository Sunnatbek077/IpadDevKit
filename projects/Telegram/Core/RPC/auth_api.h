#ifndef TG_AUTH_API_H
#define TG_AUTH_API_H

#include "rpc.h"

typedef struct {
    uint32_t delivery_type;
    uint32_t code_length;
    uint32_t timeout;
    uint32_t next_type;

    char phone_code_hash[512];

    bool code_sent;
    bool already_authorized;
} TGCodeInfo;

bool tg_auth_send_code(
    TGRPCClient *,
    const char *,
    const char *,
    TGCodeInfo *
);

#endif
