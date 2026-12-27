#include "client_dh.h"

#include <string.h>

#include <openssl/rand.h>
#include <openssl/sha.h>
#include <openssl/crypto.h>

bool tg_client_dh_generate(
    const BIGNUM *prime,
    uint32_t generator,
    const BIGNUM *ga,
    uint8_t gb_bytes[256],
    size_t *gb_size,
    TGAuthKey *output
)
{
    if (!prime || !ga ||
        !gb_bytes || !gb_size || !output ||
        BN_num_bits(prime) != 2048 ||
        generator < 2 || generator > 7)
        return false;

    bool ok = false;

    uint8_t random[256] = {0};
    uint8_t digest[20] = {0};

    BN_CTX *ctx = BN_CTX_secure_new();

    BIGNUM *b = BN_secure_new();
    BIGNUM *g = BN_new();
    BIGNUM *gb = BN_new();
    BIGNUM *shared = BN_secure_new();

    BIGNUM *lower = BN_new();
    BIGNUM *upper = BN_new();

    memset(output, 0, sizeof(*output));
    *gb_size = 0;

    if (!ctx || !b || !g || !gb ||
        !shared || !lower || !upper)
        goto cleanup;

    if (!BN_set_word(g, generator) ||
        !BN_one(lower) ||
        !BN_lshift(lower, lower, 1984) ||
        !BN_sub(upper, prime, lower))
        goto cleanup;

    if (BN_cmp(ga, lower) <= 0 ||
        BN_cmp(ga, upper) >= 0)
        goto cleanup;

    for (unsigned attempt = 0;
         attempt < 64;
         attempt++) {

        if (RAND_priv_bytes(
            random, sizeof(random)
        ) != 1)
            goto cleanup;

        if (!BN_bin2bn(
            random, sizeof(random), b
        ))
            goto cleanup;

        if (BN_is_zero(b) || BN_is_one(b))
            continue;

        BN_set_flags(b, BN_FLG_CONSTTIME);

        if (!BN_mod_exp_mont_consttime(
            gb, g, b, prime, ctx, NULL
        ))
            goto cleanup;

        if (BN_cmp(gb, lower) <= 0 ||
            BN_cmp(gb, upper) >= 0)
            continue;

        if (!BN_mod_exp_mont_consttime(
            shared, ga, b, prime, ctx, NULL
        ))
            goto cleanup;

        if (BN_is_zero(shared) ||
            BN_is_one(shared))
            continue;

        if (BN_bn2binpad(
            shared, output->auth_key, 256
        ) != 256)
            goto cleanup;

        int n = BN_num_bytes(gb);

        if (n <= 0 || n > 256)
            goto cleanup;

        if (BN_bn2bin(gb, gb_bytes) != n)
            goto cleanup;

        *gb_size = (size_t)n;

        if (!SHA1(
            output->auth_key,
            sizeof(output->auth_key),
            digest
        ))
            goto cleanup;

        memcpy(output->aux_hash, digest, 8);
        memcpy(output->auth_key_id, digest + 12, 8);

        ok = true;
        break;
    }

cleanup:

    OPENSSL_cleanse(random, sizeof(random));
    OPENSSL_cleanse(digest, sizeof(digest));

    BN_clear_free(b);
    BN_free(g);
    BN_free(gb);
    BN_clear_free(shared);
    BN_free(lower);
    BN_free(upper);
    BN_CTX_free(ctx);

    if (!ok) {
        tg_auth_clear(output);
        OPENSSL_cleanse(gb_bytes, 256);
        *gb_size = 0;
    }

    return ok;
}

bool tg_auth_nonce_hash(
    const uint8_t new_nonce[32],
    const TGAuthKey *auth,
    uint8_t type,
    uint8_t output[16]
)
{
    if (!new_nonce || !auth ||
        !output || type < 1 || type > 3)
        return false;

    uint8_t input[41];
    uint8_t digest[20];

    memcpy(input, new_nonce, 32);

    input[32] = type;

    memcpy(input + 33, auth->aux_hash, 8);

    bool ok = SHA1(
        input, sizeof(input), digest
    ) != NULL;

    if (ok)
        memcpy(output, digest + 4, 16);

    OPENSSL_cleanse(input, sizeof(input));
    OPENSSL_cleanse(digest, sizeof(digest));

    return ok;
}

void tg_auth_server_salt(
    TGAuthKey *auth,
    const uint8_t new_nonce[32],
    const uint8_t server_nonce[16]
)
{
    for (size_t i = 0; i < 8; i++)
        auth->server_salt[i] =
            new_nonce[i] ^ server_nonce[i];
}

void tg_auth_clear(TGAuthKey *auth)
{
    if (auth)
        OPENSSL_cleanse(auth, sizeof(*auth));
}
