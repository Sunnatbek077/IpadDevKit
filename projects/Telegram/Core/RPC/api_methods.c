#include "api_methods.h"
#include "api_generated.h"
#include "rpc_generated.h"
#include "tl.h"

#include <stdio.h>
#include <string.h>

static bool decode_config(
    const uint8_t *data,
    size_t size,
    void *output
)
{
    TGConfigInfo result = {0};

    TLReader r;
    tl_reader_init(&r, data, size);

    uint32_t kind;
    uint32_t flags;

    if (!tl_read_u32(&r, &kind) ||
        kind != TG_CONFIG ||
        !tl_read_u32(&r, &flags) ||
        !tl_read_u32(&r, &result.date) ||
        !tl_read_u32(&r, &result.expires) ||
        !tl_read_bool(&r, &result.test_mode) ||
        !tl_read_u32(&r, &result.dc) ||
        !tl_read_vector(&r, &result.dc_count))
        return false;

    if (result.expires < result.date ||
        result.dc == 0 ||
        result.dc > INT32_MAX ||
        result.dc_count == 0 ||
        result.dc_count > 1024 ||
        result.dc_count >
        tl_reader_remaining(&r) / 4)
        return false;

    *(TGConfigInfo *)output = result;

    return true;
}

static bool decode_nearest_dc(
    const uint8_t *data,
    size_t size,
    void *output
)
{
    TGNearestDC result = {0};

    TLReader r;
    tl_reader_init(&r, data, size);

    uint32_t kind;

    const uint8_t *country;
    size_t country_size;

    if (!tl_read_u32(&r, &kind) ||
        kind != TG_NEAREST_DC ||
        !tl_read_bytes(
            &r, &country, &country_size
        ) ||
        country_size != 2 ||
        !tl_read_u32(&r, &result.this_dc) ||
        !tl_read_u32(&r, &result.nearest_dc) ||
        tl_reader_remaining(&r) != 0)
        return false;

    if (country[0] < 'A' || country[0] > 'Z' ||
        country[1] < 'A' || country[1] > 'Z' ||
        result.this_dc == 0 ||
        result.nearest_dc == 0 ||
        result.this_dc > INT32_MAX ||
        result.nearest_dc > INT32_MAX)
        return false;

    memcpy(result.country, country, 2);
    result.country[2] = '\0';

    *(TGNearestDC *)output = result;

    return true;
}

bool tg_api_get_config(
    TGRPCClient *client,
    TGConfigInfo *output
)
{
    if (!output)
        return false;

    uint8_t body[4];

    TLWriter w;
    tl_writer_init(&w, body, sizeof(body));

    return tl_write_u32(
        &w, TG_HELP_GET_CONFIG
    ) && tg_rpc_call(
        client,
        body, w.offset,
        decode_config,
        output
    );
}

bool tg_api_get_nearest_dc(
    TGRPCClient *client,
    TGNearestDC *output
)
{
    if (!output)
        return false;

    uint8_t body[4];

    TLWriter w;
    tl_writer_init(&w, body, sizeof(body));

    return tl_write_u32(
        &w, TG_HELP_GET_NEAREST_DC
    ) && tg_rpc_call(
        client,
        body, w.offset,
        decode_nearest_dc,
        output
    );
}
