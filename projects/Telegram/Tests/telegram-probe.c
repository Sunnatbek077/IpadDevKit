#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <unistd.h>
#include <inttypes.h>

#include <openssl/rand.h>

#include "tl.h"
#include "tcp.h"
#include "plain.h"
#include "pq.h"

#define REQ_PQ_MULTI 0xbe7e8ef1u
#define RES_PQ       0x05162463u

static void print_hex(
    const uint8_t *data, size_t size
)
{
    for (size_t i = 0; i < size; i++)
        printf("%02x", data[i]);

    printf("\n");
}

#define CHECK(label, condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "[FAIL] %s\n", label); \
        goto fail; \
    } \
    printf("[PASS] %s\n", label); \
} while (0)

int main(int argc, char **argv)
{
    setvbuf(stdout, NULL, _IONBF, 0);

    if (argc != 3) {
        fprintf(stderr, "Usage: %s IP PORT\n",
                argv[0]);
        return 1;
    }

    const char *ip = argv[1];

    char *end = NULL;
    long p = strtol(argv[2], &end, 10);

    if (!end || *end || p < 1 || p > 65535)
        return 1;

    uint16_t port = (uint16_t)p;

    int fd = -1;

    uint8_t nonce[16];
    uint8_t response_nonce[16];
    uint8_t server_nonce[16];

    uint8_t body[20];
    uint8_t packet[40];
    uint8_t response[4096];

    size_t packet_size;
    size_t response_size;
    size_t decoded_size;

    const uint8_t *decoded;
    const uint8_t *pq;

    size_t pq_size;

    uint64_t server_msg_id;
    uint32_t constructor;
    uint32_t fingerprints;

    printf("===== TELEGRAM MTPROTO PROBE =====\n");

    printf("Architecture: %zu-bit\n",
           sizeof(void *) * 8);

    printf("Endpoint: %s:%u\n", ip, port);

    CHECK("Secure nonce generation",
          RAND_bytes(nonce, sizeof(nonce)) == 1);

    TLWriter w;
    tl_writer_init(&w, body, sizeof(body));

    CHECK("req_pq_multi serialization",
          tl_write_u32(&w, REQ_PQ_MULTI) &&
          tl_write_raw(&w, nonce, sizeof(nonce)));

    uint64_t msg_id = tg_message_id();

    CHECK("Client message ID",
          msg_id != 0 && (msg_id & 3) == 0);

    CHECK("Plaintext MTProto envelope",
          tg_plain_encode(
              msg_id,
              body,
              w.offset,
              packet,
              sizeof(packet),
              &packet_size
          ));

    fd = tg_tcp_connect(ip, port, 10);

    if (fd < 0) {
        perror("TCP connect");
        goto fail;
    }

    printf("[PASS] TCP connection established\n");

    CHECK("Abridged transport initialized",
          tg_abridged_start(fd));

    CHECK("req_pq_multi transmitted",
          tg_abridged_send(
              fd, packet, packet_size
          ));

    if (!tg_abridged_recv(
        fd, response, sizeof(response),
        &response_size)) {

        perror("Transport receive");
        goto fail;
    }

    printf("[PASS] Received %zu bytes\n",
           response_size);

    if (response_size == 4) {
        TLReader er;
        uint32_t error;

        tl_reader_init(&er, response, 4);

        if (tl_read_u32(&er, &error))
            fprintf(stderr,
                    "Transport error: %" PRId32 "\n",
                    (int32_t)error);

        goto fail;
    }

    CHECK("Plaintext envelope decoded",
          tg_plain_decode(
              response,
              response_size,
              &server_msg_id,
              &decoded,
              &decoded_size
          ));

    TLReader r;
    tl_reader_init(&r, decoded, decoded_size);

    CHECK("resPQ constructor",
          tl_read_u32(&r, &constructor) &&
          constructor == RES_PQ);

    CHECK("Client nonce verified",
          tl_read_raw(
              &r, response_nonce, 16
          ) &&
          memcmp(nonce, response_nonce, 16) == 0);

    CHECK("Server nonce received",
          tl_read_raw(&r, server_nonce, 16));

    CHECK("PQ value received",
          tl_read_bytes(&r, &pq, &pq_size) &&
          pq_size > 0 &&
          pq_size <= 8);

    CHECK("RSA fingerprints vector",
          tl_read_vector(&r, &fingerprints) &&
          fingerprints > 0 &&
          fingerprints <= 64 &&
          fingerprints <= tl_reader_remaining(&r) / 8);


    uint64_t pq_number;
    uint64_t factor_p, factor_q;

    CHECK("PQ big-endian decoding",
          tg_pq_decode(pq, pq_size, &pq_number));

    CHECK("Dynamic PQ factorization",
          tg_pq_factor(
              pq_number,
              &factor_p,
              &factor_q
          ));

    CHECK("PQ factor verification",
          factor_p < factor_q &&
          pq_number % factor_p == 0 &&
          pq_number / factor_p == factor_q);

    printf("Factor P: %" PRIu64 "\n", factor_p);
    printf("Factor Q: %" PRIu64 "\n", factor_q);

    printf("PQ: ");
    print_hex(pq, pq_size);

    printf("RSA fingerprints: %u\n", fingerprints);

    for (uint32_t i = 0; i < fingerprints; i++) {
        uint64_t fingerprint;

        CHECK("RSA fingerprint decoded",
              tl_read_u64(&r, &fingerprint));

        printf("Fingerprint[%u]: 0x%016" PRIx64 "\n",
               i, fingerprint);
    }

    CHECK("Response fully consumed",
          tl_reader_remaining(&r) == 0);

    close(fd);

    printf("===== REAL RESPQ RECEIVED =====\n");
    printf("===== FIRST HANDSHAKE PASSED =====\n");

    return 0;

fail:
    if (fd >= 0)
        close(fd);

    return 1;
}
