#ifndef TG_TRUSTED_KEYS_H
#define TG_TRUSTED_KEYS_H

#include <stdint.h>
#include <stddef.h>

typedef struct {
    uint64_t fingerprint;
    const char *modulus_hex;
    const char *exponent_hex;
} TGTrustedRSAKey;

static const TGTrustedRSAKey tg_trusted_keys[] = {
    {
        UINT64_C(0xd09d1d85de64fd85),
        "e8bb3305c0b52c6cf2afdf7637313489e63e05268e5badb601af417786472e5f93b85438968e20e6729a301c0afc121bf7151f834436f7fda680847a66bf64accec78ee21c0b316f0edafe2f41908da7bd1f4a5107638eeb67040ace472a14f90d9f7c2b7def99688ba3073adb5750bb02964902a359fe745d8170e36876d4fd8a5d41b2a76cbff9a13267eb9580b2d06d10357448d20d9da2191cb5d8c93982961cdfdeda629e37f1fb09a0722027696032fe61ed663db7a37f6f263d370f69db53a0dc0a1748bdaaff6209d5645485e6e001d1953255757e4b8e42813347b11da6ab500fd0ace7e6dfa3736199ccaf9397ed0745a427dcfa6cd67bcb1acff3",
        "010001"
    },
};

#define TG_TRUSTED_KEY_COUNT \
    (sizeof(tg_trusted_keys) / sizeof(tg_trusted_keys[0]))

#endif
