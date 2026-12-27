#ifndef TG_DH_H
#define TG_DH_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

#include <openssl/bn.h>

bool tg_dh_validate(
    const BIGNUM *prime,
    uint32_t generator,
    const BIGNUM *public_value
);

bool tg_dh_derive_tmp_aes(
    const uint8_t new_nonce[32],
    const uint8_t server_nonce[16],
    uint8_t key[32],
    uint8_t iv[32]
);

#endif
