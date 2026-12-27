#include <stdio.h>
#include <string.h>
#include <openssl/crypto.h>
#include <openssl/sha.h>
#include <openssl/aes.h>
#include <openssl/rand.h>
#include <openssl/bn.h>
#include <openssl/evp.h>

#define CHECK(name, condition) do { \
    if (!(condition)) { \
        printf("[FAIL] %s\n", name); \
        return 1; \
    } \
    printf("[PASS] %s\n", name); \
} while (0)

int main(void) {
    printf("===== TELEGRAM CRYPTO SMOKE TEST =====\n");
    printf("OpenSSL: %s\n", OpenSSL_version(0));
    printf("Pointer size: %zu bits\n", sizeof(void *) * 8);

    unsigned char hash[SHA256_DIGEST_LENGTH];

    static const unsigned char expected[32] = {
        0xba,0x78,0x16,0xbf,0x8f,0x01,0xcf,0xea,
        0x41,0x41,0x40,0xde,0x5d,0xae,0x22,0x23,
        0xb0,0x03,0x61,0xa3,0x96,0x17,0x7a,0x9c,
        0xb4,0x10,0xff,0x61,0xf2,0x00,0x15,0xad
    };

    CHECK("SHA-256",
        SHA256((const unsigned char *)"abc", 3, hash)
        && memcmp(hash, expected, 32) == 0);

    unsigned char random[32];
    CHECK("Secure RNG", RAND_bytes(random, 32) == 1);

    unsigned char key[32] = {0};
    unsigned char iv1[32] = {0};
    unsigned char iv2[32] = {0};
    unsigned char plain[32] = "Telegram ARMv7s crypto test";
    unsigned char encrypted[32];
    unsigned char decrypted[32];

    AES_KEY enc, dec;

    CHECK("AES encryption key",
        AES_set_encrypt_key(key, 256, &enc) == 0);

    CHECK("AES decryption key",
        AES_set_decrypt_key(key, 256, &dec) == 0);

    AES_ige_encrypt(plain, encrypted, 32,
                    &enc, iv1, AES_ENCRYPT);

    AES_ige_encrypt(encrypted, decrypted, 32,
                    &dec, iv2, AES_DECRYPT);

    CHECK("AES-256-IGE roundtrip",
        memcmp(plain, decrypted, 32) == 0);

    BN_CTX *ctx = BN_CTX_new();
    BIGNUM *a = BN_new();
    BIGNUM *b = BN_new();
    BIGNUM *m = BN_new();
    BIGNUM *r = BN_new();

    CHECK("BigNum allocation", ctx && a && b && m && r);

    CHECK("BigNum setup",
        BN_set_word(a, 4) &&
        BN_set_word(b, 13) &&
        BN_set_word(m, 497));

    CHECK("Modular exponentiation",
        BN_mod_exp(r, a, b, m, ctx)
        && BN_get_word(r) == 445);

    BN_free(a);
    BN_free(b);
    BN_free(m);
    BN_free(r);
    BN_CTX_free(ctx);

    unsigned char derived[64];

    CHECK("PBKDF2-HMAC-SHA512",
        PKCS5_PBKDF2_HMAC(
            "test", 4,
            (const unsigned char *)"salt", 4,
            100000, EVP_sha512(),
            sizeof(derived), derived
        ) == 1);

    printf("===== ALL SMOKE TESTS PASSED =====\n");
    return 0;
}
