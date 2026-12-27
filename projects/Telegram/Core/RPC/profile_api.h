#ifndef TG_PROFILE_API_H
#define TG_PROFILE_API_H

#include <stdint.h>
#include <stdbool.h>

#include "rpc.h"

typedef struct {
    uint64_t id;

    char first_name[1024];
    char last_name[1024];
    char username[256];

    bool is_self;
    bool premium;
    bool verified;

    bool has_photo;
    uint64_t photo_id;
    uint32_t photo_dc;

    bool photo_has_video;

} TGUserProfile;

bool tg_api_get_self(
    TGRPCClient *,
    TGUserProfile *
);

#endif
