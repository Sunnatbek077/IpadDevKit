#include "ping_probe.h"
#include "encrypted.h"
#include "tcp.h"
#include "tl.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <inttypes.h>
#include <sys/time.h>

#include <openssl/rand.h>
#include <openssl/crypto.h>

#define TG_PING              0x7abe77ecu
#define TG_PONG              0x347773c5u
#define TG_MSG_CONTAINER     0x73f1f8dcu
#define TG_NEW_SESSION       0x9ec20908u
#define TG_MSGS_ACK          0x62d6b459u
#define TG_BAD_SALT          0xedab447bu
#define TG_BAD_MESSAGE       0xa7eff811u

typedef struct {
    TGSession *session;
    uint64_t ping_id;
    uint64_t request_id;
    uint64_t ack_ids[1024];
    size_t ack_count;
    bool pong_received;
    bool retry;
} PingContext;

static bool queue_ack(
    PingContext *ctx,
    uint64_t id
)
{
    if (ctx->ack_count >= 1024)
        return false;

    ctx->ack_ids[ctx->ack_count++] = id;
    return true;
}

static bool process_body(
    PingContext *ctx,
    const uint8_t *body,
    size_t size,
    uint64_t id,
    uint32_t seqno,
    unsigned depth
)
{
    if (depth > 1 || size < 4)
        return false;

    TLReader r;
    tl_reader_init(&r, body, size);

    uint32_t constructor;

    if (!tl_read_u32(&r, &constructor))
        return false;

    printf("Incoming constructor: 0x%08"
           PRIx32 "\n", constructor);

    if (seqno & 1) {
        if (!queue_ack(ctx, id))
            return false;
    }

    switch (constructor) {

        case TG_PONG: {
            uint64_t request_id;
            uint64_t ping_id;

            if (!tl_read_u64(&r, &request_id) ||
                !tl_read_u64(&r, &ping_id) ||
                tl_reader_remaining(&r) != 0)
                return false;

            if (request_id != ctx->request_id ||
                ping_id != ctx->ping_id)
                return false;

            ctx->pong_received = true;

            printf("[PASS] pong request ID verified\n");
            printf("[PASS] pong ping ID verified\n");

            return true;
        }

        case TG_NEW_SESSION: {
            uint64_t first_id;
            uint64_t unique_id;
            uint8_t salt[8];

            if (!tl_read_u64(&r, &first_id) ||
                !tl_read_u64(&r, &unique_id) ||
                !tl_read_raw(&r, salt, 8) ||
                tl_reader_remaining(&r) != 0)
                return false;

            (void)unique_id;

            if (first_id != ctx->request_id)
                return false;

            memcpy(
                ctx->session->auth.server_salt,
                salt, 8
            );

            printf("[PASS] New session confirmed\n");
            printf("[PASS] Server salt updated\n");

            return true;
        }

        case TG_MSG_CONTAINER: {
            uint32_t count;

            if (depth != 0 ||
                !tl_read_u32(&r, &count) ||
                count > 1024)
                return false;

            for (uint32_t i = 0;
                 i < count; i++) {

                uint64_t child_id;
                uint32_t child_seq;
                uint32_t child_size;

                if (!tl_read_u64(
                        &r, &child_id
                    ) ||
                    !tl_read_u32(
                        &r, &child_seq
                    ) ||
                    !tl_read_u32(
                        &r, &child_size
                    ))
                    return false;

                if (child_size < 4 ||
                    (child_size & 3) ||
                    child_seq > INT32_MAX ||
                    child_size >
                    tl_reader_remaining(&r) ||
                    child_id >= id)
                    return false;

                if (!tg_session_accept_id(
                    ctx->session, child_id
                ))
                    return false;

                if (!process_body(
                    ctx,
                    r.data + r.offset,
                    child_size,
                    child_id,
                    child_seq,
                    depth + 1
                ))
                    return false;

                r.offset += child_size;
            }

            return tl_reader_remaining(&r) == 0;
        }

        case TG_MSGS_ACK: {
            uint32_t count;

            if (!tl_read_vector(&r, &count) ||
                count >
                tl_reader_remaining(&r) / 8)
                return false;

            for (uint32_t i = 0;
                 i < count; i++) {
                uint64_t acknowledged;

                if (!tl_read_u64(
                    &r, &acknowledged
                ))
                    return false;
            }

            printf("[PASS] Server ACK decoded\n");

            return tl_reader_remaining(&r) == 0;
        }

        case TG_BAD_SALT: {
            uint64_t bad_id;
            uint32_t bad_seq;
            uint32_t error;
            uint8_t salt[8];

            if (!tl_read_u64(&r, &bad_id) ||
                !tl_read_u32(&r, &bad_seq) ||
                !tl_read_u32(&r, &error) ||
                !tl_read_raw(&r, salt, 8) ||
                tl_reader_remaining(&r) != 0)
                return false;

            if (bad_id != ctx->request_id ||
                bad_seq != 0 ||
                error != 48)
                return false;

            memcpy(
                ctx->session->auth.server_salt,
                salt, 8
            );

            ctx->retry = true;

            printf("[PASS] Bad salt corrected\n");

            return true;
        }

        case TG_BAD_MESSAGE: {
            uint64_t bad_id;
            uint32_t bad_seq;
            uint32_t error;

            if (!tl_read_u64(&r, &bad_id) ||
                !tl_read_u32(&r, &bad_seq) ||
                !tl_read_u32(&r, &error))
                return false;

            fprintf(stderr,
                "Bad message error: %u\n",
                error);

            return false;
        }

        default:
            fprintf(stderr,
                "Unsupported service object: "
                "0x%08" PRIx32 "\n",
                constructor);

            return false;
    }
}

static bool send_acks(
    int fd,
    PingContext *ctx,
    uint8_t *packet
)
{
    if (!ctx->ack_count)
        return true;

    uint8_t body[8200];

    TLWriter w;
    tl_writer_init(&w, body, sizeof(body));

    if (!tl_write_u32(&w, TG_MSGS_ACK) ||
        !tl_write_vector(
            &w, (uint32_t)ctx->ack_count
        ))
        return false;

    for (size_t i = 0;
         i < ctx->ack_count; i++) {

        if (!tl_write_u64(
            &w, ctx->ack_ids[i]
        ))
            return false;
    }

    size_t size;
    uint64_t id;

    if (!tg_encrypted_encode(
        ctx->session,
        body, w.offset,
        false,
        packet, TG_MAX_PACKET,
        &size, &id
    ))
        return false;

    if (!tg_abridged_send(fd, packet, size))
        return false;

    printf("[PASS] %zu message ACKs sent\n",
           ctx->ack_count);

    ctx->ack_count = 0;

    return true;
}

bool tg_ping_probe(
    int fd,
    const TGAuthKey *auth,
    int64_t offset
)
{
    bool ok = false;

    TGSession *session = calloc(
        1, sizeof(TGSession)
    );

    uint8_t *packet = malloc(TG_MAX_PACKET);
    uint8_t *plain = malloc(TG_MAX_PACKET);

    PingContext ctx;
    memset(&ctx, 0, sizeof(ctx));

    if (!session || !packet || !plain)
        goto cleanup;

    if (!tg_session_init(
        session, auth, offset
    ))
        goto cleanup;

    ctx.session = session;

    printf("[PASS] Random session initialized\n");

    for (unsigned attempt = 0;
         attempt < 3; attempt++) {

        uint8_t body[12];

        TLWriter w;
        tl_writer_init(&w, body, sizeof(body));

        ctx.retry = false;

        if (RAND_bytes(
            (uint8_t *)&ctx.ping_id, 8
        ) != 1)
            goto cleanup;

        if (!tl_write_u32(&w, TG_PING) ||
            !tl_write_u64(&w, ctx.ping_id))
            goto cleanup;

        printf("[PASS] Ping serialized\n");

        size_t packet_size;

        if (!tg_encrypted_encode(
            session,
            body,
            w.offset,
            false,
            packet,
            TG_MAX_PACKET,
            &packet_size,
            &ctx.request_id
        ))
            goto cleanup;

        printf("[PASS] MTProto 2.0 encrypted\n");

        struct timeval start, end;
        gettimeofday(&start, NULL);

        if (!tg_abridged_send(
            fd, packet, packet_size
        ))
            goto cleanup;

        printf("[PASS] Encrypted ping sent\n");

        for (unsigned i = 0; i < 16; i++) {

            size_t received;

            if (!tg_abridged_recv(
                fd, packet,
                TG_MAX_PACKET, &received
            )) {
                perror("Encrypted receive");
                goto cleanup;
            }

            if (received == 4) {
                TLReader er;
                uint32_t error;

                tl_reader_init(
                    &er, packet, received
                );

                if (tl_read_u32(&er, &error))
                    fprintf(stderr,
                        "Transport error: "
                        "%" PRId32 "\n",
                        (int32_t)error);

                goto cleanup;
            }

            printf(
                "Encrypted response: %zu bytes\n",
                received
            );

            TGMessage message;

            if (!tg_encrypted_decode(
                session,
                packet,
                received,
                plain,
                TG_MAX_PACKET,
                &message
            )) {
                fprintf(stderr,
                    "[FAIL] Encrypted validation\n");
                goto cleanup;
            }

            printf("[PASS] AES-IGE decrypted\n");
            printf("[PASS] Message key verified\n");
            printf("[PASS] Session ID verified\n");
            printf("[PASS] Message ID verified\n");
            printf("[PASS] Padding validated\n");

            uint32_t kind =
                (uint32_t)message.body[0] |
                ((uint32_t)message.body[1] << 8) |
                ((uint32_t)message.body[2] << 16) |
                ((uint32_t)message.body[3] << 24);

            if (CRYPTO_memcmp(
                message.salt,
                session->auth.server_salt, 8
            ) != 0 &&
                kind != TG_NEW_SESSION &&
                kind != TG_BAD_SALT &&
                kind != TG_MSG_CONTAINER) {

                fprintf(stderr,
                    "[FAIL] Unexpected server salt\n");
                goto cleanup;
            }

            if (!process_body(
                &ctx,
                message.body,
                message.body_size,
                message.message_id,
                message.seqno,
                0
            ))
                goto cleanup;

            if (CRYPTO_memcmp(
                message.salt,
                session->auth.server_salt, 8
            ) != 0 &&
                !ctx.retry) {

                fprintf(stderr,
                    "[FAIL] Server salt mismatch\n");
                goto cleanup;
            }

            if (!send_acks(fd, &ctx, packet))
                goto cleanup;

            if (ctx.pong_received) {

                gettimeofday(&end, NULL);

                double elapsed =
                    (end.tv_sec - start.tv_sec)
                    * 1000.0 +
                    (end.tv_usec - start.tv_usec)
                    / 1000.0;

                printf(
                    "Encrypted ping RTT: %.3f ms\n",
                    elapsed
                );

                ok = true;
                goto cleanup;
            }

            if (ctx.retry)
                break;
        }

        if (!ctx.retry)
            break;
    }

cleanup:

    if (session) {
        tg_session_clear(session);
        free(session);
    }

    if (plain) {
        OPENSSL_cleanse(plain, TG_MAX_PACKET);
        free(plain);
    }

    if (packet) {
        OPENSSL_cleanse(packet, TG_MAX_PACKET);
        free(packet);
    }

    OPENSSL_cleanse(&ctx, sizeof(ctx));

    return ok;
}
