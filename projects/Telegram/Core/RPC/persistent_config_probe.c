#include "config_probe.h"
#include "auth_store.h"
#include "api_generated.h"
#include "encrypted.h"
#include "tcp.h"
#include "tl.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <inttypes.h>
#include <sys/time.h>
#include <zlib.h>

#include <openssl/crypto.h>

#define RPC_RESULT       0xf35c6d01u
#define RPC_ERROR        0x2144ca19u
#define GZIP_PACKED      0x3072cfa1u
#define MSG_CONTAINER    0x73f1f8dcu
#define NEW_SESSION      0x9ec20908u
#define MSGS_ACK         0x62d6b459u
#define BAD_SALT         0xedab447bu
#define BAD_MESSAGE      0xa7eff811u

#define MAX_UNPACKED (2u * 1024u * 1024u)
#define MAX_ACKS 1024

typedef struct {
    TGSession *session;
    uint64_t request_id;
    uint64_t first_request_id;
    uint32_t request_seqno;

    uint64_t ack_ids[MAX_ACKS];
    size_t ack_count;

    bool config_received;
    bool retry;
} RPCContext;

static bool process_result(
    RPCContext *ctx,
    const uint8_t *data,
    size_t size,
    unsigned depth
)
{
    if (depth > 2 || size < 4)
        return false;

    TLReader r;
    tl_reader_init(&r, data, size);

    uint32_t kind;

    if (!tl_read_u32(&r, &kind))
        return false;

    printf("RPC result constructor: 0x%08"
           PRIx32 "\n", kind);

    if (kind == RPC_ERROR) {
        uint32_t code;
        const uint8_t *message;
        size_t length;

        if (!tl_read_u32(&r, &code) ||
            !tl_read_bytes(
                &r, &message, &length
            ) ||
            tl_reader_remaining(&r) != 0)
            return false;

        fprintf(stderr,
                "RPC ERROR: %" PRId32 " ",
                (int32_t)code);

        size_t limit = length < 256 ?
                       length : 256;

        for (size_t i = 0; i < limit; i++) {
            unsigned char c = message[i];
            fputc(c >= 32 && c <= 126 ?
                  c : '?', stderr);
        }

        fputc('\n', stderr);
        return false;
    }

    if (kind == GZIP_PACKED) {

        const uint8_t *compressed;
        size_t compressed_size;

        if (!tl_read_bytes(
            &r, &compressed, &compressed_size
        ) ||
            compressed_size == 0 ||
            compressed_size > TG_MAX_PACKET ||
            tl_reader_remaining(&r) != 0)
            return false;

        uint8_t *output = malloc(MAX_UNPACKED);

        if (!output)
            return false;

        z_stream stream;
        memset(&stream, 0, sizeof(stream));

        stream.next_in = (Bytef *)compressed;
        stream.avail_in = (uInt)compressed_size;
        stream.next_out = output;
        stream.avail_out = MAX_UNPACKED;

        bool ok = false;

        if (inflateInit2(
            &stream, 16 + MAX_WBITS
        ) == Z_OK) {

            int status = inflate(
                &stream, Z_FINISH
            );

            if (status == Z_STREAM_END &&
                stream.avail_in == 0) {

                size_t unpacked =
                    (size_t)stream.total_out;

                printf(
                    "[PASS] GZIP: %zu -> %zu bytes\n",
                    compressed_size, unpacked
                );

                ok = process_result(
                    ctx, output,
                    unpacked, depth + 1
                );
            }

            inflateEnd(&stream);
        }

        OPENSSL_cleanse(output, MAX_UNPACKED);
        free(output);

        return ok;
    }

    if (kind != TG_CONFIG) {
        fprintf(stderr,
                "Unexpected API result\n");
        return false;
    }

    uint32_t flags;
    uint32_t date;
    uint32_t expires;
    bool test_mode;
    uint32_t dc;

    if (!tl_read_u32(&r, &flags) ||
        !tl_read_u32(&r, &date) ||
        !tl_read_u32(&r, &expires) ||
        !tl_read_bool(&r, &test_mode) ||
        !tl_read_u32(&r, &dc))
        return false;

    if (expires < date ||
        dc == 0 || dc > INT32_MAX)
        return false;

    uint32_t dc_count;

    if (!tl_read_vector(&r, &dc_count) ||
        dc_count == 0 || dc_count > 1024 ||
        dc_count > tl_reader_remaining(&r) / 4)
        return false;

    printf("\n===== TELEGRAM API CONFIG =====\n");

    printf("API layer: %d\n", TG_API_LAYER);
    printf("Config constructor: 0x%08"
           PRIx32 "\n", kind);

    printf("Flags: 0x%08" PRIx32 "\n", flags);
    printf("Server date: %u\n", date);
    printf("Config expires: %u\n", expires);

    printf("Test mode: %s\n",
           test_mode ? "YES" : "NO");

    printf("Current DC: %u\n", dc);
    printf("DC options count: %u\n", dc_count);
    printf("Config object size: %zu bytes\n", size);

    printf("[PASS] Expected Config constructor\n");
    printf("[PASS] Config prefix decoded\n");

    ctx->config_received = true;

    return true;
}

static bool process_message(
    RPCContext *ctx,
    const uint8_t *data,
    size_t size,
    uint64_t id,
    uint32_t seqno,
    unsigned depth
)
{
    if (depth > 1 || size < 4)
        return false;

    TLReader r;
    tl_reader_init(&r, data, size);

    uint32_t kind;

    if (!tl_read_u32(&r, &kind))
        return false;

    printf("Incoming: 0x%08" PRIx32 "\n",
           kind);

    if (seqno & 1) {
        if (ctx->ack_count >= MAX_ACKS)
            return false;

        ctx->ack_ids[
            ctx->ack_count++
        ] = id;
    }

    switch (kind) {

        case RPC_RESULT: {
            uint64_t request_id;

            if (!tl_read_u64(
                &r, &request_id
            ) ||
                request_id != ctx->request_id)
                return false;

            printf("[PASS] RPC request ID matched\n");

            return process_result(
                ctx,
                r.data + r.offset,
                tl_reader_remaining(&r),
                0
            );
        }

        case NEW_SESSION: {
            uint64_t first_id;
            uint64_t unique_id;
            uint8_t salt[8];

            if (!tl_read_u64(&r, &first_id) ||
                !tl_read_u64(&r, &unique_id) ||
                !tl_read_raw(&r, salt, 8) ||
                tl_reader_remaining(&r) != 0 ||
                first_id != ctx->first_request_id)
                return false;

            (void)unique_id;

            memcpy(
                ctx->session->auth.server_salt,
                salt, 8
            );

            printf("[PASS] Server session confirmed\n");

            return true;
        }

        case MSGS_ACK: {
            uint32_t count;

            if (!tl_read_vector(&r, &count) ||
                count >
                tl_reader_remaining(&r) / 8)
                return false;

            for (uint32_t i = 0; i < count; i++) {
                uint64_t ack;

                if (!tl_read_u64(&r, &ack))
                    return false;
            }

            return tl_reader_remaining(&r) == 0;
        }

        case MSG_CONTAINER: {
            uint32_t count;

            if (depth != 0 ||
                !tl_read_u32(&r, &count) ||
                count == 0 || count > 1024)
                return false;

            for (uint32_t i = 0; i < count; i++) {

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

                if (!process_message(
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

        case BAD_SALT: {
            uint64_t bad_id;
            uint32_t bad_seq;
            uint32_t code;
            uint8_t salt[8];

            if (!tl_read_u64(&r, &bad_id) ||
                !tl_read_u32(&r, &bad_seq) ||
                !tl_read_u32(&r, &code) ||
                !tl_read_raw(&r, salt, 8) ||
                tl_reader_remaining(&r) != 0)
                return false;

            if (bad_id != ctx->request_id ||
                bad_seq != ctx->request_seqno ||
                code != 48)
                return false;

            memcpy(
                ctx->session->auth.server_salt,
                salt, 8
            );

            ctx->retry = true;

            printf("[PASS] Server salt corrected\n");

            return true;
        }

        case BAD_MESSAGE: {
            uint64_t bad_id;
            uint32_t bad_seq;
            uint32_t code;

            if (!tl_read_u64(&r, &bad_id) ||
                !tl_read_u32(&r, &bad_seq) ||
                !tl_read_u32(&r, &code))
                return false;

            fprintf(stderr,
                "Bad message: code=%u seq=%u\n",
                code, bad_seq);

            return false;
        }

        default:

            fprintf(stderr,
                "Unsupported message: 0x%08"
                PRIx32 "\n", kind);

            return false;
    }
}

static bool send_acks(
    int fd,
    RPCContext *ctx,
    uint8_t *packet
)
{
    if (!ctx->ack_count)
        return true;

    uint8_t body[8 + MAX_ACKS * 8];

    TLWriter w;
    tl_writer_init(&w, body, sizeof(body));

    if (!tl_write_u32(&w, MSGS_ACK) ||
        !tl_write_vector(
            &w, (uint32_t)ctx->ack_count
        ))
        return false;

    for (size_t i = 0; i < ctx->ack_count; i++) {
        if (!tl_write_u64(
            &w, ctx->ack_ids[i]
        ))
            return false;
    }

    size_t size;
    uint64_t id;

    if (!tg_encrypted_encode(
        ctx->session,
        body, w.offset, false,
        packet, TG_MAX_PACKET,
        &size, &id
    ))
        return false;

    if (!tg_abridged_send(fd, packet, size))
        return false;

    printf("[PASS] %zu ACKs sent\n",
           ctx->ack_count);

    ctx->ack_count = 0;

    return true;
}

bool tg_config_probe(
    int fd,
    const TGAuthKey *auth,
    int64_t offset
)
{
    bool ok = false;

    TGSession *session =
        calloc(1, sizeof(TGSession));

    uint8_t *packet = malloc(TG_MAX_PACKET);
    uint8_t *plain = malloc(TG_MAX_PACKET);

    RPCContext ctx;
    memset(&ctx, 0, sizeof(ctx));

    if (!session || !packet || !plain)
        goto cleanup;

    if (!tg_session_init(
        session, auth, offset
    ))
        goto cleanup;

    ctx.session = session;

    uint8_t request[1024];

    TLWriter w;
    tl_writer_init(&w, request, sizeof(request));

    if (!tl_write_u32(
            &w, TG_INVOKE_WITH_LAYER
        ) ||
        !tl_write_u32(&w, TG_API_LAYER) ||
        !tl_write_u32(
            &w, TG_INIT_CONNECTION
        ) ||
        !tl_write_u32(&w, 0) ||
        !tl_write_u32(&w, TG_API_ID) ||
        !tl_write_string(&w, "iPad 4") ||
        !tl_write_string(&w, "8.4.1") ||
        !tl_write_string(&w, "0.0.9") ||
        !tl_write_string(&w, "en") ||
        !tl_write_string(&w, "") ||
        !tl_write_string(&w, "en") ||
        !tl_write_u32(
            &w, TG_HELP_GET_CONFIG
        ))
        goto cleanup;

    printf("[PASS] invokeWithLayer serialized\n");
    printf("[PASS] initConnection serialized\n");
    printf("[PASS] help.getConfig serialized\n");

    for (unsigned attempt = 0;
         attempt < 3;
         attempt++) {

        ctx.retry = false;

        size_t packet_size;

        uint32_t previous_count =
            session->content_count;

        ctx.request_seqno =
            previous_count * 2 + 1;

        if (!tg_encrypted_encode(
            session,
            request, w.offset, true,
            packet, TG_MAX_PACKET,
            &packet_size,
            &ctx.request_id
        ))
            goto cleanup;

        if (!ctx.first_request_id)
            ctx.first_request_id = ctx.request_id;

        struct timeval start, end;

        gettimeofday(&start, NULL);

        if (!tg_abridged_send(
            fd, packet, packet_size
        ))
            goto cleanup;

        printf("[PASS] Encrypted API RPC sent\n");

        for (unsigned i = 0; i < 32; i++) {

            size_t received;

            if (!tg_abridged_recv(
                fd, packet,
                TG_MAX_PACKET, &received
            )) {
                perror("RPC receive");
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
                    "[FAIL] RPC encrypted validation\n");
                goto cleanup;
            }

            printf("[PASS] RPC response integrity\n");

            TLReader header;
            uint32_t kind;

            tl_reader_init(
                &header,
                message.body,
                message.body_size
            );

            if (!tl_read_u32(&header, &kind))
                goto cleanup;

            if (CRYPTO_memcmp(
                message.salt,
                session->auth.server_salt, 8
            ) != 0 &&
                kind != NEW_SESSION &&
                kind != BAD_SALT &&
                kind != MSG_CONTAINER) {

                fprintf(stderr,
                    "[FAIL] Unexpected server salt\n");

                goto cleanup;
            }

            if (!process_message(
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
            ) != 0 && !ctx.retry)
                goto cleanup;

            if (ctx.retry) {

                session->content_count =
                    previous_count;

                ctx.ack_count = 0;

                break;
            }

            if (!send_acks(fd, &ctx, packet))
                goto cleanup;

            if (ctx.config_received) {

                gettimeofday(&end, NULL);

                double ms =
                    (end.tv_sec - start.tv_sec)
                    * 1000.0 +
                    (end.tv_usec - start.tv_usec)
                    / 1000.0;

                printf("API RPC RTT: %.3f ms\n", ms);

                if (!(tg_auth_store_save(&session->auth, session->time_offset) ||
                    tg_auth_store_save_login(tg_auth_store_slot(), &session->auth, session->time_offset, tg_auth_home_dc()))) {
                    fprintf(stderr,
                        "[FAIL] Keychain persistence\n");
                    goto cleanup;
                }

                printf(
                    "[PASS] Authorization key persisted\n"
                );

                ok = true;
                goto cleanup;
            }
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
