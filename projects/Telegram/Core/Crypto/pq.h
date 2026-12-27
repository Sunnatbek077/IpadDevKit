#ifndef TG_PQ_H
#define TG_PQ_H

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

bool tg_pq_factor(
    uint64_t pq,
    uint64_t *p,
    uint64_t *q
);

bool tg_pq_decode(
    const uint8_t *data,
    size_t size,
    uint64_t *out
);

#endif
