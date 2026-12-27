#include "rsa_pad.h"
#include "tl.h"

#include <string.h>

#include <openssl/aes.h>
#include <openssl/sha.h>
#include <openssl/rand.h>
#include <openssl/crypto.h>

static bool valid_public_key(
    const BIGNUM *n,
    const BIGNUM *e
)
{
    return n && e &&
           !BN_is_negative(n) &&
           !BN_is_negative(e) &&
           BN_num_bits(n) == 2048 &&
           BN_is_odd(n) &&
           BN_is_odd(e) &&
           BN_cmp(e, BN_value_one()) > 0 &&
           BN_cmp(e, n) < 0;
}

bool tg_rsa_fingerprint(
    const BIGNUM *n,
    const BIGNUM *e,
    uint64_t *fingerprint
)
{
    if (!fingerprint || !valid_public_key(n, e))
        return false;

    uint8_t modulus[256];
    uint8_t exponent[256];
    uint8_t serialized[528];
    uint8_t digest[SHA_DIGEST_LENGTH];

    int nsize = BN_bn2bin(n, modulus);
    int esize = BN_bn2bin(e, exponent);

    if (nsize != 256 || esize <= 0 ||
        esize > 256)
        return false;

    TLWriter w;
    tl_writer_init(&w, serialized,
                   sizeof(serialized));

    if (!tl_write_bytes(&w, modulus, nsize) ||
        !tl_write_bytes(&w, exponent, esize) ||
        !SHA1(serialized, w.offset, digest))
        return false;

    uint64_t fp = 0;

    for (unsigned i = 0; i < 8; i++)
        fp |= (uint64_t)digest[12 + i] << (8 * i);

    *fingerprint = fp;
    return true;
}

bool tg_rsa_pad_encrypt(
    const BIGNUM *n,
    const BIGNUM *e,
    const uint8_t *data,
    size_t length,
    uint8_t output[256]
)
{
    if (!output || !data ||
        length == 0 ||
        length > TG_RSA_MAX_DATA ||
        !valid_public_key(n, e))
        return false;

    bool success = false;

    uint8_t padded[192];
    uint8_t temp_key[32];
    uint8_t hash_input[224];
    uint8_t data_hash[32];
    uint8_t reversed[224];
    uint8_t encrypted[224];
    uint8_t encrypted_hash[32];
    uint8_t candidate[256];
    uint8_t iv[32];

    AES_KEY aes;
    memset(&aes, 0, sizeof(aes));

    BN_CTX *ctx = BN_CTX_new();
    BIGNUM *message = BN_new();
    BIGNUM *ciphertext = BN_new();

    if (!ctx || !message || !ciphertext)
        goto cleanup;

    memcpy(padded, data, length);

    if (RAND_bytes(
        padded + length,
        (int)(sizeof(padded) - length)
    ) != 1)
        goto cleanup;

    for (unsigned attempt = 0;
         attempt < 128;
         attempt++) {

        if (RAND_bytes(temp_key, 32) != 1)
            goto cleanup;

        memcpy(hash_input, temp_key, 32);
        memcpy(hash_input + 32, padded, 192);

        if (!SHA256(
            hash_input,
            sizeof(hash_input),
            data_hash
        ))
            goto cleanup;

        for (size_t i = 0; i < 192; i++)
            reversed[i] = padded[191 - i];

        memcpy(reversed + 192, data_hash, 32);

        memset(iv, 0, sizeof(iv));

        if (AES_set_encrypt_key(
            temp_key, 256, &aes
        ) != 0)
            goto cleanup;

        AES_ige_encrypt(
            reversed,
            encrypted,
            sizeof(reversed),
            &aes,
            iv,
            AES_ENCRYPT
        );

        if (!SHA256(
            encrypted,
            sizeof(encrypted),
            encrypted_hash
        ))
            goto cleanup;

        for (unsigned i = 0; i < 32; i++)
            candidate[i] =
                temp_key[i] ^ encrypted_hash[i];

        memcpy(candidate + 32, encrypted, 224);

        if (!BN_bin2bn(
            candidate, 256, message
        ))
            goto cleanup;

        if (BN_cmp(message, n) >= 0)
            continue;

        if (!BN_mod_exp(
            ciphertext, message, e, n, ctx
        ))
            goto cleanup;

        if (BN_bn2binpad(
            ciphertext, output, 256
        ) != 256)
            goto cleanup;

        success = true;
        break;
    }

cleanup:

    OPENSSL_cleanse(padded, sizeof(padded));
    OPENSSL_cleanse(temp_key, sizeof(temp_key));
    OPENSSL_cleanse(hash_input, sizeof(hash_input));
    OPENSSL_cleanse(data_hash, sizeof(data_hash));
    OPENSSL_cleanse(reversed, sizeof(reversed));
    OPENSSL_cleanse(encrypted, sizeof(encrypted));
    OPENSSL_cleanse(encrypted_hash, sizeof(encrypted_hash));
    OPENSSL_cleanse(candidate, sizeof(candidate));
    OPENSSL_cleanse(iv, sizeof(iv));
    OPENSSL_cleanse(&aes, sizeof(aes));

    BN_clear_free(message);
    BN_clear_free(ciphertext);
    BN_CTX_free(ctx);

    if (!success)
        OPENSSL_cleanse(output, 256);

    return success;
}
