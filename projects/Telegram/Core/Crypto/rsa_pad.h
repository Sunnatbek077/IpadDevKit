#ifndef TG_RSA_PAD_H
#define TG_RSA_PAD_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#include <openssl/bn.h>

#define TG_RSA_SIZE 256
#define TG_RSA_MAX_DATA 144

bool tg_rsa_fingerprint(
    const BIGNUM *modulus,
    const BIGNUM *exponent,
    uint64_t *fingerprint
);

bool tg_rsa_pad_encrypt(
    const BIGNUM *modulus,
    const BIGNUM *exponent,
    const uint8_t *data,
    size_t length,
    uint8_t output[TG_RSA_SIZE]
);

#endif
