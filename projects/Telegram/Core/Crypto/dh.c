#include "dh.h"

#include <string.h>
#include <openssl/sha.h>
#include <openssl/crypto.h>

bool tg_dh_derive_tmp_aes(
    const uint8_t new_nonce[32],
    const uint8_t server_nonce[16],
    uint8_t key[32],
    uint8_t iv[32]
)
{
    uint8_t buffer[64];
    uint8_t a[20], b[20], c[20];
    bool ok = false;

    memcpy(buffer, new_nonce, 32);
    memcpy(buffer + 32, server_nonce, 16);

    if (!SHA1(buffer, 48, a))
        goto cleanup;

    memcpy(buffer, server_nonce, 16);
    memcpy(buffer + 16, new_nonce, 32);

    if (!SHA1(buffer, 48, b))
        goto cleanup;

    memcpy(buffer, new_nonce, 32);
    memcpy(buffer + 32, new_nonce, 32);

    if (!SHA1(buffer, 64, c))
        goto cleanup;

    memcpy(key, a, 20);
    memcpy(key + 20, b, 12);

    memcpy(iv, b + 12, 8);
    memcpy(iv + 8, c, 20);
    memcpy(iv + 28, new_nonce, 4);

    ok = true;

cleanup:
    OPENSSL_cleanse(buffer, sizeof(buffer));
    OPENSSL_cleanse(a, sizeof(a));
    OPENSSL_cleanse(b, sizeof(b));
    OPENSSL_cleanse(c, sizeof(c));

    return ok;
}

bool tg_dh_validate(
    const BIGNUM *prime,
    uint32_t g,
    const BIGNUM *ga
)
{
    if (!prime || !ga ||
        BN_is_negative(prime) ||
        BN_is_negative(ga) ||
        BN_num_bits(prime) != 2048 ||
        !BN_is_odd(prime) ||
        g < 2 || g > 7)
        return false;

    BN_ULONG residue;

    switch (g) {
        case 2:
            if (BN_mod_word(prime, 8) != 7)
                return false;
            break;

        case 3:
            if (BN_mod_word(prime, 3) != 2)
                return false;
            break;

        case 4:
            break;

        case 5:
            residue = BN_mod_word(prime, 5);
            if (residue != 1 && residue != 4)
                return false;
            break;

        case 6:
            residue = BN_mod_word(prime, 24);
            if (residue != 19 && residue != 23)
                return false;
            break;

        case 7:
            residue = BN_mod_word(prime, 7);
            if (residue != 3 &&
                residue != 5 &&
                residue != 6)
                return false;
            break;
    }

    bool ok = false;

    BN_CTX *ctx = BN_CTX_new();
    BIGNUM *half = BN_dup(prime);
    BIGNUM *lower = BN_new();
    BIGNUM *upper = BN_new();

    if (!ctx || !half || !lower || !upper)
        goto cleanup;

    if (!BN_one(lower) ||
        !BN_lshift(lower, lower, 1984) ||
        !BN_sub(upper, prime, lower))
        goto cleanup;

    if (BN_cmp(ga, lower) <= 0 ||
        BN_cmp(ga, upper) >= 0)
        goto cleanup;

    if (BN_check_prime(prime, ctx, NULL) != 1)
        goto cleanup;

    if (!BN_sub_word(half, 1) ||
        !BN_rshift1(half, half))
        goto cleanup;

    if (BN_check_prime(half, ctx, NULL) != 1)
        goto cleanup;

    ok = true;

cleanup:
    BN_free(half);
    BN_free(lower);
    BN_free(upper);
    BN_CTX_free(ctx);

    return ok;
}
