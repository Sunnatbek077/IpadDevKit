#ifndef TG_CONFIG_PROBE_H
#define TG_CONFIG_PROBE_H

#include <stdbool.h>
#include <stdint.h>
#include "client_dh.h"

bool tg_config_probe(
    int fd,
    const TGAuthKey *auth,
    int64_t offset
);

#endif
