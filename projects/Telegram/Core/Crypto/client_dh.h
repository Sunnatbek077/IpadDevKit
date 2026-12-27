#ifndef TG_CLIENT_DH_H
#define TG_CLIENT_DH_H

#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <openssl/bn.h>

typedef struct {
    uint8_t auth_key[256];
    uint8_t auth_key_id[8];
    uint8_t aux_hash[8];
    uint8_t server_salt[8];
} TGAuthKey;

bool tg_client_dh_generate(
    const BIGNUM *prime,
    uint32_t generator,
    const BIGNUM *ga,
    uint8_t gb[256],
    size_t *gb_size,
    TGAuthKey *output
);

bool tg_auth_nonce_hash(
    const uint8_t new_nonce[32],
    const TGAuthKey *auth,
    uint8_t type,
    uint8_t output[16]
);

void tg_auth_server_salt(
    TGAuthKey *auth,
    const uint8_t new_nonce[32],
    const uint8_t server_nonce[16]
);

void tg_auth_clear(TGAuthKey *auth);

#endif
