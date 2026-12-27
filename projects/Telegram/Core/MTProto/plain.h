#ifndef TG_PLAIN_H
#define TG_PLAIN_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

uint64_t tg_message_id(void);

bool tg_plain_encode(
    uint64_t,
    const void *,
    size_t,
    void *,
    size_t,
    size_t *
);

bool tg_plain_decode(
    const void *,
    size_t,
    uint64_t *,
    const uint8_t **,
    size_t *
);

#endif
