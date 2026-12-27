#ifndef TG_PING_PROBE_H
#define TG_PING_PROBE_H

#include "client_dh.h"
#include <stdbool.h>
#include <stdint.h>

bool tg_ping_probe(
    int,
    const TGAuthKey *,
    int64_t
);

#endif
