#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include <stdbool.h>
#include <inttypes.h>
#include <unistd.h>
#include <time.h>

#include <openssl/aes.h>
#include <openssl/rand.h>
#include <openssl/sha.h>
#include <openssl/bn.h>
#include <openssl/crypto.h>

#include "tl.h"
#include "tcp.h"
#include "plain.h"
#include "pq.h"
#include "rsa_pad.h"
#include "trusted_keys.h"
#include "dh.h"
#include "client_dh.h"
#include "config_probe.h"
#include "auth_store.h"

#define REQ_PQ_MULTI       0xbe7e8ef1u
#define RES_PQ             0x05162463u
#define PQ_INNER_DATA_DC   0xa9f55f95u
#define REQ_DH_PARAMS      0xd712e4beu
#define SERVER_DH_OK       0xd0e8075cu
#define SERVER_DH_INNER    0xb5890dbau

#define CHECK(name, condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "[FAIL] %s\n", name); \
        goto cleanup; \
    } \
    printf("[PASS] %s\n", name); \
} while (0)

static size_t uint64_be(
    uint64_t value,
    uint8_t output[8]
)
{
    size_t n = 0;

    do {
        output[7 - n] = (uint8_t)value;
        value >>= 8;
        n++;
    } while (value);

    memmove(output, output + 8 - n, n);
    return n;
}

static bool send_plain(
    int fd,
    const uint8_t *body,
    size_t body_size
)
{
    uint8_t packet[2048];
    size_t packet_size;

    return tg_plain_encode(
        tg_message_id(),
        body,
        body_size,
        packet,
        sizeof(packet),
        &packet_size
    ) && tg_abridged_send(
        fd, packet, packet_size
    );
}

static bool receive_plain(
    int fd,
    uint8_t *packet,
    size_t capacity,
    const uint8_t **body,
    size_t *body_size
)
{
    size_t size;
    uint64_t id;

    if (!tg_abridged_recv(
        fd, packet, capacity, &size
    )) {
        perror("Transport receive");
        return false;
    }

    if (size == 4) {
        TLReader r;
        uint32_t error;

        tl_reader_init(&r, packet, size);

        if (tl_read_u32(&r, &error))
            fprintf(stderr,
                "Transport error: %" PRId32 "\n",
                (int32_t)error);

        return false;
    }

    return tg_plain_decode(
        packet, size, &id,
        body, body_size
    );
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);

    int result = 1;

    TGAuthKey auth = {0};

    uint8_t gb[256] = {0};
    uint8_t client_inner[512] = {0};
    uint8_t client_plain[544] = {0};
    uint8_t client_encrypted[544] = {0};

    uint8_t client_hash[20] = {0};
    uint8_t expected_nonce_hash[16] = {0};
    uint8_t received_nonce_hash[16] = {0};


    int fd = -1;

    BIGNUM *rsa_n = NULL;
    BIGNUM *rsa_e = NULL;
    BIGNUM *dh_prime = NULL;
    BIGNUM *dh_ga = NULL;

    uint8_t nonce[16];
    uint8_t server_nonce[16];
    uint8_t new_nonce[32];
    uint8_t check_nonce[16];

    uint8_t aes_key[32] = {0};
    uint8_t aes_iv[32] = {0};

    uint8_t request[2048];
    uint8_t response[8192];
    uint8_t decrypted[4096] = {0};
    uint8_t inner[144] = {0};
    uint8_t rsa_encrypted[256] = {0};

    AES_KEY aes;
    memset(&aes, 0, sizeof(aes));

    TLWriter w;
    TLReader r;

    const uint8_t *body;
    size_t body_size;

    uint32_t constructor;

    printf("===== TELEGRAM PERSISTENT AUTH PROBE =====\n");
    printf("Architecture: %zu-bit\n",
           sizeof(void *) * 8);

    printf("\n===== KEYCHAIN AUTH LOOKUP =====\n");

    int64_t cached_offset = 0;

    TGStoreResult stored =
        tg_auth_store_load(
            &auth,
            &cached_offset
        );

    if (stored == TG_STORE_ERROR) {
        fprintf(stderr,
            "[FAIL] Keychain unavailable or invalid record\n");
        goto cleanup;
    }

    if (stored == TG_STORE_OK) {

        printf("[PASS] Stored authorization key loaded\n");
        printf("[PASS] Auth key integrity verified\n");
        printf("[PASS] Diffie-Hellman handshake skipped\n");

        printf("Restored key ID: 0x");

        for (int i = 7; i >= 0; i--)
            printf("%02x", auth.auth_key_id[i]);

        printf("\n");

        fd = tg_tcp_connect(
            "149.154.167.51", 443, 15
        );

        CHECK("Persistent TCP connected",
              fd >= 0);

        CHECK("Persistent abridged transport",
              tg_abridged_start(fd));

        CHECK("RPC with restored authorization key",
              tg_config_probe(
                  fd,
                  &auth,
                  cached_offset
              ));

        printf("===== PERSISTENT AUTH RECONNECT PASSED =====\n");

        result = 0;
        goto cleanup;
    }

    printf("No stored key. Creating fresh authorization key.\n");



    CHECK("Secure nonce generation",
          RAND_bytes(nonce, 16) == 1 &&
          RAND_bytes(new_nonce, 32) == 1);

    fd = tg_tcp_connect(
        "149.154.167.51", 443, 15
    );

    CHECK("TCP connected", fd >= 0);

    CHECK("Abridged transport",
          tg_abridged_start(fd));

    tl_writer_init(&w, request,
                   sizeof(request));

    CHECK("req_pq_multi serialization",
          tl_write_u32(&w, REQ_PQ_MULTI) &&
          tl_write_raw(&w, nonce, 16));

    CHECK("req_pq_multi sent",
          send_plain(fd, request, w.offset));

    CHECK("resPQ received",
          receive_plain(
              fd, response, sizeof(response),
              &body, &body_size
          ));

    tl_reader_init(&r, body, body_size);

    CHECK("resPQ constructor",
          tl_read_u32(&r, &constructor) &&
          constructor == RES_PQ);

    CHECK("Client nonce verified",
          tl_read_raw(&r, check_nonce, 16) &&
          CRYPTO_memcmp(
              nonce, check_nonce, 16
          ) == 0);

    CHECK("Server nonce received",
          tl_read_raw(&r, server_nonce, 16));

    const uint8_t *pq;
    size_t pq_size;

    CHECK("PQ decoded",
          tl_read_bytes(&r, &pq, &pq_size) &&
          pq_size > 0 && pq_size <= 8);

    uint8_t pq_copy[8];
    memcpy(pq_copy, pq, pq_size);

    uint64_t pq_number;
    uint64_t p, q;

    CHECK("PQ factorization",
          tg_pq_decode(
              pq_copy, pq_size, &pq_number
          ) &&
          tg_pq_factor(pq_number, &p, &q));

    printf("Factor P: %" PRIu64 "\n", p);
    printf("Factor Q: %" PRIu64 "\n", q);

    uint32_t count;

    CHECK("RSA fingerprint vector",
          tl_read_vector(&r, &count) &&
          count > 0 && count <= 64 &&
          count <= tl_reader_remaining(&r) / 8);

    const TGTrustedRSAKey *trusted = NULL;

    for (uint32_t i = 0; i < count; i++) {
        uint64_t fingerprint;

        CHECK("Fingerprint read",
              tl_read_u64(&r, &fingerprint));

        for (size_t k = 0;
             k < TG_TRUSTED_KEY_COUNT;
             k++) {

            if (tg_trusted_keys[k].fingerprint
                == fingerprint) {
                trusted = &tg_trusted_keys[k];
            }
        }
    }

    CHECK("Complete resPQ parsing",
          tl_reader_remaining(&r) == 0);

    CHECK("Trusted RSA key selected",
          trusted != NULL);

    CHECK("RSA modulus loaded",
          BN_hex2bn(
              &rsa_n, trusted->modulus_hex
          ) > 0);

    CHECK("RSA exponent loaded",
          BN_hex2bn(
              &rsa_e, trusted->exponent_hex
          ) > 0);

    uint64_t verified_fp;

    CHECK("Trusted fingerprint recomputed",
          tg_rsa_fingerprint(
              rsa_n, rsa_e, &verified_fp
          ) &&
          verified_fp == trusted->fingerprint);

    printf("Trusted RSA: 0x%016" PRIx64 "\n",
           verified_fp);

    uint8_t p_bytes[8], q_bytes[8];

    size_t p_size = uint64_be(p, p_bytes);
    size_t q_size = uint64_be(q, q_bytes);

    tl_writer_init(&w, inner, sizeof(inner));

    CHECK("p_q_inner_data_dc serialization",
          tl_write_u32(&w, PQ_INNER_DATA_DC) &&
          tl_write_bytes(
              &w, pq_copy, pq_size
          ) &&
          tl_write_bytes(
              &w, p_bytes, p_size
          ) &&
          tl_write_bytes(
              &w, q_bytes, q_size
          ) &&
          tl_write_raw(&w, nonce, 16) &&
          tl_write_raw(&w, server_nonce, 16) &&
          tl_write_raw(&w, new_nonce, 32) &&
          tl_write_u32(&w, 2));

    CHECK("RSA_PAD encryption",
          tg_rsa_pad_encrypt(
              rsa_n, rsa_e,
              inner, w.offset,
              rsa_encrypted
          ));

    tl_writer_init(&w, request,
                   sizeof(request));

    CHECK("req_DH_params serialization",
          tl_write_u32(&w, REQ_DH_PARAMS) &&
          tl_write_raw(&w, nonce, 16) &&
          tl_write_raw(&w, server_nonce, 16) &&
          tl_write_bytes(
              &w, p_bytes, p_size
          ) &&
          tl_write_bytes(
              &w, q_bytes, q_size
          ) &&
          tl_write_u64(&w, verified_fp) &&
          tl_write_bytes(
              &w, rsa_encrypted, 256
          ));

    CHECK("req_DH_params sent",
          send_plain(fd, request, w.offset));

    CHECK("Server DH response received",
          receive_plain(
              fd, response, sizeof(response),
              &body, &body_size
          ));

    tl_reader_init(&r, body, body_size);

    CHECK("server_DH_params_ok",
          tl_read_u32(&r, &constructor) &&
          constructor == SERVER_DH_OK);

    CHECK("Outer client nonce verified",
          tl_read_raw(&r, check_nonce, 16) &&
          CRYPTO_memcmp(
              nonce, check_nonce, 16
          ) == 0);

    CHECK("Outer server nonce verified",
          tl_read_raw(&r, check_nonce, 16) &&
          CRYPTO_memcmp(
              server_nonce, check_nonce, 16
          ) == 0);

    const uint8_t *encrypted_answer;
    size_t encrypted_size;

    CHECK("Encrypted DH payload",
          tl_read_bytes(
              &r, &encrypted_answer,
              &encrypted_size
          ) &&
          encrypted_size >= 64 &&
          encrypted_size <= sizeof(decrypted) &&
          encrypted_size % 16 == 0 &&
          tl_reader_remaining(&r) == 0);

    CHECK("Temporary AES derivation",
          tg_dh_derive_tmp_aes(
              new_nonce, server_nonce,
              aes_key, aes_iv
          ));

    CHECK("AES-256 key initialized",
          AES_set_decrypt_key(
              aes_key, 256, &aes
          ) == 0);

    AES_ige_encrypt(
        encrypted_answer,
        decrypted,
        encrypted_size,
        &aes,
        aes_iv,
        AES_DECRYPT
    );

    printf("[PASS] Server DH AES decrypted\n");

    tl_reader_init(
        &r,
        decrypted + 20,
        encrypted_size - 20
    );

    CHECK("server_DH_inner_data constructor",
          tl_read_u32(&r, &constructor) &&
          constructor == SERVER_DH_INNER);

    CHECK("Inner client nonce verified",
          tl_read_raw(&r, check_nonce, 16) &&
          CRYPTO_memcmp(
              nonce, check_nonce, 16
          ) == 0);

    CHECK("Inner server nonce verified",
          tl_read_raw(&r, check_nonce, 16) &&
          CRYPTO_memcmp(
              server_nonce, check_nonce, 16
          ) == 0);

    uint32_t g;
    uint32_t server_time;

    const uint8_t *prime_bytes;
    const uint8_t *ga_bytes;

    size_t prime_size;
    size_t ga_size;

    CHECK("DH generator decoded",
          tl_read_u32(&r, &g) &&
          g >= 2 && g <= 7);

    CHECK("DH prime decoded",
          tl_read_bytes(
              &r, &prime_bytes, &prime_size
          ) &&
          prime_size == 256);

    CHECK("Server DH public value decoded",
          tl_read_bytes(
              &r, &ga_bytes, &ga_size
          ) &&
          ga_size > 0 && ga_size <= 256);

    CHECK("Server time decoded",
          tl_read_u32(&r, &server_time));

    CHECK("DH padding length",
          tl_reader_remaining(&r) <= 15);

    uint8_t hash[20];

    CHECK("Server DH SHA-1 integrity",
          SHA1(decrypted + 20, r.offset, hash) &&
          CRYPTO_memcmp(
              hash, decrypted, 20
          ) == 0);

    dh_prime = BN_bin2bn(
        prime_bytes, (int)prime_size, NULL
    );

    dh_ga = BN_bin2bn(
        ga_bytes, (int)ga_size, NULL
    );

    CHECK("DH BigNum conversion",
          dh_prime != NULL && dh_ga != NULL);

    printf("DH generator: %u\n", g);
    printf("DH prime bits: %d\n",
           BN_num_bits(dh_prime));

    printf("DH public value bits: %d\n",
           BN_num_bits(dh_ga));

    printf("Server time: %u\n", server_time);

    printf("Clock offset: %" PRId64 " seconds\n",
           (int64_t)server_time -
           (int64_t)time(NULL));

    int64_t session_time_offset = (int64_t)server_time - (int64_t)time(NULL);

    printf("Validating 2048-bit safe prime...\n");

    clock_t start = clock();

    CHECK("Safe prime, generator and g_a validation",
          tg_dh_validate(dh_prime, g, dh_ga));

    printf("DH validation CPU time: %.3f ms\n",
           1000.0 * (clock() - start) /
           CLOCKS_PER_SEC);

    printf("===== SERVER DH VERIFIED =====\n");
    printf("===== SERVER AUTHENTICATION PASSED =====\n");


    printf("\n===== CLIENT DH KEY EXCHANGE =====\n");

    uint64_t retry_id = 0;
    bool accepted = false;

    for (unsigned attempt = 0;
         attempt < 3;
         attempt++) {

        size_t gb_size = 0;

        tg_auth_clear(&auth);

        clock_t dh_start = clock();

        CHECK("Secure client DH generation",
              tg_client_dh_generate(
                  dh_prime,
                  g,
                  dh_ga,
                  gb,
                  &gb_size,
                  &auth
              ));

        printf("Client DH CPU time: %.3f ms\n",
               1000.0 * (clock() - dh_start) /
               CLOCKS_PER_SEC);

        printf("g_b length: %zu bytes\n", gb_size);

        tl_writer_init(
            &w,
            client_inner,
            sizeof(client_inner)
        );

        CHECK("client_DH_inner_data serialization",
              tl_write_u32(&w, 0x6643b654u) &&
              tl_write_raw(&w, nonce, 16) &&
              tl_write_raw(&w, server_nonce, 16) &&
              tl_write_u64(&w, retry_id) &&
              tl_write_bytes(&w, gb, gb_size));

        size_t inner_size = w.offset;

        CHECK("Client inner SHA-1",
              SHA1(
                  client_inner,
                  inner_size,
                  client_hash
              ) != NULL);

        size_t plain_size = 20 + inner_size;

        size_t padding =
            (16 - (plain_size % 16)) % 16;

        CHECK("Client DH buffer bounds",
              plain_size + padding <=
              sizeof(client_plain));

        memcpy(client_plain, client_hash, 20);

        memcpy(
            client_plain + 20,
            client_inner,
            inner_size
        );

        if (padding) {
            CHECK("Client DH random padding",
                  RAND_bytes(
                      client_plain + plain_size,
                      (int)padding
                  ) == 1);
        }

        plain_size += padding;

        CHECK("Temporary AES re-derived",
              tg_dh_derive_tmp_aes(
                  new_nonce,
                  server_nonce,
                  aes_key,
                  aes_iv
              ));

        CHECK("Client AES key initialized",
              AES_set_encrypt_key(
                  aes_key, 256, &aes
              ) == 0);

        AES_ige_encrypt(
            client_plain,
            client_encrypted,
            plain_size,
            &aes,
            aes_iv,
            AES_ENCRYPT
        );

        printf("[PASS] Client DH AES encrypted\n");

        tl_writer_init(
            &w, request, sizeof(request)
        );

        CHECK("set_client_DH_params serialization",
              tl_write_u32(&w, 0xf5045f1fu) &&
              tl_write_raw(&w, nonce, 16) &&
              tl_write_raw(&w, server_nonce, 16) &&
              tl_write_bytes(
                  &w,
                  client_encrypted,
                  plain_size
              ));

        CHECK("set_client_DH_params sent",
              send_plain(
                  fd, request, w.offset
              ));

        CHECK("DH generation response received",
              receive_plain(
                  fd,
                  response,
                  sizeof(response),
                  &body,
                  &body_size
              ));

        tl_reader_init(&r, body, body_size);

        CHECK("DH response constructor decoded",
              tl_read_u32(&r, &constructor));

        uint8_t response_type;

        switch (constructor) {

            case 0x3bcbf734u:
                response_type = 1;
                printf("Response: dh_gen_ok\n");
                break;

            case 0x46dc1fb9u:
                response_type = 2;
                printf("Response: dh_gen_retry\n");
                break;

            case 0xa69dae02u:
                response_type = 3;
                printf("Response: dh_gen_fail\n");
                break;

            default:
                fprintf(
                    stderr,
                    "Unexpected constructor: "
                    "0x%08" PRIx32 "\n",
                    constructor
                );
                goto cleanup;
        }

        CHECK("DH response client nonce",
              tl_read_raw(
                  &r, check_nonce, 16
              ) &&
              CRYPTO_memcmp(
                  nonce, check_nonce, 16
              ) == 0);

        CHECK("DH response server nonce",
              tl_read_raw(
                  &r, check_nonce, 16
              ) &&
              CRYPTO_memcmp(
                  server_nonce,
                  check_nonce,
                  16
              ) == 0);

        CHECK("DH response hash decoded",
              tl_read_raw(
                  &r, received_nonce_hash, 16
              ) &&
              tl_reader_remaining(&r) == 0);

        CHECK("Expected new_nonce_hash generated",
              tg_auth_nonce_hash(
                  new_nonce,
                  &auth,
                  response_type,
                  expected_nonce_hash
              ));

        CHECK("Server shared-key confirmation",
              CRYPTO_memcmp(
                  expected_nonce_hash,
                  received_nonce_hash,
                  16
              ) == 0);

        if (response_type == 3) {
            fprintf(
                stderr,
                "Server rejected DH key\n"
            );
            goto cleanup;
        }

        if (response_type == 2) {

            retry_id = 0;

            for (unsigned i = 0; i < 8; i++)
                retry_id |=
                    (uint64_t)auth.aux_hash[i]
                    << (8 * i);

            printf("Generating fresh DH exponent\n");
            continue;
        }

        accepted = true;
        break;
    }

    CHECK("Server accepted authorization key",
          accepted);

    tg_auth_server_salt(
        &auth, new_nonce, server_nonce
    );

    printf("[PASS] Initial server salt derived\n");

    printf("Authorization key length: %zu bytes\n",
           sizeof(auth.auth_key));

    printf("Authorization key ID: 0x");

    for (int i = 7; i >= 0; i--)
        printf("%02x", auth.auth_key_id[i]);

    printf("\n");

    printf("Initial server salt: 0x");

    for (int i = 7; i >= 0; i--)
        printf("%02x", auth.server_salt[i]);

    printf("\n");

    printf("===== AUTHORIZATION KEY ESTABLISHED =====\n");
    printf("===== SERVER SHARED SECRET VERIFIED =====\n");



    printf("\n===== TELEGRAM API RPC TEST =====\n");

    CHECK("Real Telegram help.getConfig",
          tg_config_probe(
              fd,
              &auth,
              session_time_offset
          ));

    printf("===== REAL API RESPONSE RECEIVED =====\n");
    printf("===== FIRST API RPC PASSED =====\n");


    result = 0;

cleanup:


    tg_auth_clear(&auth);

    OPENSSL_cleanse(gb, sizeof(gb));

    OPENSSL_cleanse(
        client_inner, sizeof(client_inner)
    );

    OPENSSL_cleanse(
        client_plain, sizeof(client_plain)
    );

    OPENSSL_cleanse(
        client_encrypted, sizeof(client_encrypted)
    );

    OPENSSL_cleanse(
        client_hash, sizeof(client_hash)
    );

    OPENSSL_cleanse(
        expected_nonce_hash,
        sizeof(expected_nonce_hash)
    );

    OPENSSL_cleanse(
        received_nonce_hash,
        sizeof(received_nonce_hash)
    );


    if (fd >= 0)
        close(fd);

    BN_free(rsa_n);
    BN_free(rsa_e);
    BN_free(dh_prime);
    BN_free(dh_ga);

    OPENSSL_cleanse(new_nonce, sizeof(new_nonce));
    OPENSSL_cleanse(aes_key, sizeof(aes_key));
    OPENSSL_cleanse(aes_iv, sizeof(aes_iv));
    OPENSSL_cleanse(inner, sizeof(inner));
    OPENSSL_cleanse(request, sizeof(request));
    OPENSSL_cleanse(decrypted, sizeof(decrypted));
    OPENSSL_cleanse(rsa_encrypted,
                    sizeof(rsa_encrypted));
    OPENSSL_cleanse(&aes, sizeof(aes));

    return result;
}
