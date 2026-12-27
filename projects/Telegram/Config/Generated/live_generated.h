#ifndef TG_LIVE_GENERATED_H
#define TG_LIVE_GENERATED_H
#include <stdint.h>
#include <stdbool.h>
#define TG_GET_STATE 0xedd4882au
#define TG_UPDATE_STATE 0xa56c2a3eu
static inline bool tg_is_update(uint32_t kind)
{
    switch (kind) {
        case 0xe317af7eu:
        case 0x313bc7f8u:
        case 0x4d6deea5u:
        case 0x78d4dec1u:
        case 0x725b04c3u:
        case 0x74ae4240u:
        case 0x9015e101u:
            return true;
        default:
            return false;
    }
}
#endif
