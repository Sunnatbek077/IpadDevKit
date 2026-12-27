#ifndef TG_MEDIA_API_H
#define TG_MEDIA_API_H

#include "rpc.h"
#include "profile_api.h"

#define TG_MEDIA_CHUNK 32768u
#define TG_MEDIA_MAX_SIZE (8u * 1024u * 1024u)

typedef struct {
    uint8_t data[TG_MEDIA_CHUNK];
    size_t size;
    uint32_t file_type;
    uint32_t modification_time;
} TGFileChunk;

bool tg_api_get_profile_photo_chunk(
    TGRPCClient *,
    uint64_t,
    uint64_t,
    bool,
    TGFileChunk *
);

#endif
