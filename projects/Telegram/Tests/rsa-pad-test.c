#include <stdio.h>
#include <string.h>
#include <inttypes.h>

#include <openssl/rsa.h>
#include <openssl/pem.h>
#include <openssl/aes.h>
#include <openssl/sha.h>
#include <openssl/crypto.h>

#include "rsa_pad.h"

#define CHECK(name, condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "[FAIL] %s\n", name); \
        return 1; \
    } \
    printf("[PASS] %s\n", name); \
} while (0)

static bool verify_padding(
    RSA *rsa,
    const uint8_t ciphertext[256],
    const uint8_t *expected,
    size_t length
)
{
    uint8_t raw[256];
    uint8_t hash[32];
    uint8_t key[32];
    uint8_t iv[32] = {0};
    uint8_t reversed[224];
    uint8_t padded[192];
    uint8_t hash_input[224];
    uint8_t expected_hash[32];

    AES_KEY aes;

    if (RSA_private_decrypt(
        256, ciphertext, raw,
        rsa, RSA_NO_PADDING
    ) != 256)
        return false;

    if (!SHA256(raw + 32, 224, hash))
        return false;

    for (unsigned i = 0; i < 32; i++)
        key[i] = raw[i] ^ hash[i];

    if (AES_set_decrypt_key(key, 256, &aes))
        return false;

    AES_ige_encrypt(
        raw + 32, reversed, 224,
        &aes, iv, AES_DECRYPT
    );

    for (unsigned i = 0; i < 192; i++)
        padded[i] = reversed[191 - i];

    memcpy(hash_input, key, 32);
    memcpy(hash_input + 32, padded, 192);

    if (!SHA256(hash_input, 224, expected_hash))
        return false;

    return CRYPTO_memcmp(
        expected_hash, reversed + 192, 32
    ) == 0 &&
        memcmp(expected, padded, length) == 0;
}

int main(int argc, char **argv)
{
    if (argc != 2)
        return 1;

    printf("===== RSA_PAD TEST =====\n");
    printf("Architecture: %zu-bit\n",
           sizeof(void *) * 8);

    FILE *file = fopen(argv[1], "r");

    CHECK("Test fixture opened", file != NULL);

    RSA *rsa = PEM_read_RSAPrivateKey(
        file, NULL, NULL, NULL
    );

    fclose(file);

    CHECK("RSA fixture loaded", rsa != NULL);

    const BIGNUM *n;
    const BIGNUM *e;

    RSA_get0_key(rsa, &n, &e, NULL);

    CHECK("RSA modulus 2048-bit",
          BN_num_bits(n) == 2048);

    uint64_t fingerprint;

    CHECK("RSA fingerprint",
          tg_rsa_fingerprint(
              n, e, &fingerprint
          ));

    printf("Fixture fingerprint: 0x%016" PRIx64 "\n",
           fingerprint);

    uint8_t data[145];
    uint8_t first[256];
    uint8_t second[256];

    for (size_t i = 0; i < sizeof(data); i++)
        data[i] = (uint8_t)i;

    CHECK("RSA_PAD encryption",
          tg_rsa_pad_encrypt(
              n, e, data, 96, first
          ));

    CHECK("RSA_PAD independent verification",
          verify_padding(
              rsa, first, data, 96
          ));

    CHECK("Repeated encryption",
          tg_rsa_pad_encrypt(
              n, e, data, 96, second
          ));

    CHECK("Randomized ciphertext",
          memcmp(first, second, 256) != 0);

    CHECK("144-byte boundary",
          tg_rsa_pad_encrypt(
              n, e, data, 144, first
          ) &&
          verify_padding(
              rsa, first, data, 144
          ));

    CHECK("145-byte input rejected",
          !tg_rsa_pad_encrypt(
              n, e, data, 145, first
          ));

    CHECK("Empty input rejected",
          !tg_rsa_pad_encrypt(
              n, e, data, 0, first
          ));

    CHECK("Null RSA key rejected",
          !tg_rsa_pad_encrypt(
              NULL, e, data, 96, first
          ));

    RSA_free(rsa);

    printf("===== ALL RSA_PAD TESTS PASSED =====\n");
    return 0;
}
