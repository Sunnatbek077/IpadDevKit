#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#define TG_PHOTO_CHUNK (512u*1024u)
bool tg_photo_request(void *buffer,size_t capacity,size_t *used,uint64_t id,uint64_t hash,const void *reference,size_t reference_len,const char *size,uint64_t offset);
bool tg_photo_reply(const void *data,size_t len,const uint8_t **bytes,size_t *count);

bool tg_sticker_request(void *buffer,size_t capacity,size_t *used,uint64_t id,uint64_t hash,const void *reference,size_t reference_len,uint64_t offset);
