#ifndef TG_API_METHODS_H
#define TG_API_METHODS_H

#include "rpc.h"

typedef struct {
    uint32_t date;
    uint32_t expires;
    uint32_t dc;
    uint32_t dc_count;
    bool test_mode;
} TGConfigInfo;

typedef struct {
    char country[3];
    uint32_t this_dc;
    uint32_t nearest_dc;
} TGNearestDC;

bool tg_api_get_config(
    TGRPCClient *,
    TGConfigInfo *
);

bool tg_api_get_nearest_dc(
    TGRPCClient *,
    TGNearestDC *
);

#endif
