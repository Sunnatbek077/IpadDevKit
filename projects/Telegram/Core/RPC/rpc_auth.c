#include "rpc.h"
#include "auth_store.h"
#include "api_generated.h"
#include "encrypted.h"
#include "tcp.h"
#include "tl.h"

#include <stdio.h>
#include <syslog.h>
#include <errno.h>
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

#define MAX_UNPACKED (8u * 1024u * 1024u)
#define MAX_ACKS 1024

typedef struct {
    TGSession *session;
    uint64_t request_id;
    uint64_t first_request_id;
    uint32_t request_seqno;

    uint64_t ack_ids[MAX_ACKS];
    size_t ack_count;

    TGRPCClient *client;
    bool rpc_error;
    TGRPCDecoder decoder;
    void *decoder_context;
    bool result_received;
    bool large_media;
    bool retry;
    size_t group_count,group_completed;
    uint64_t group_ids[8];
    void *group_contexts[8];
    bool group_done[8];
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
            tl_reader_remaining(&r) != 0 ||
            length == 0 ||
            length >= sizeof(ctx->client->last_error) ||
            memchr(message, 0, length))
            return false;

        for (size_t i = 0; i < length; i++) {
            if (message[i] < 32 || message[i] > 126)
                return false;
        }

        ctx->client->last_error_code =
            (int32_t)code;

        memcpy(
            ctx->client->last_error,
            message, length
        );

        ctx->client->last_error[length] = 0;

        ctx->rpc_error = true;
        ctx->result_received = true;

        return true;
    }

    if (kind == GZIP_PACKED) {

        const uint8_t *compressed;
        size_t compressed_size;

        if (!tl_read_bytes(
            &r, &compressed, &compressed_size
        ) ||
            compressed_size == 0 ||
            compressed_size > (ctx->large_media ? TG_MAX_RPC_PACKET : TG_MAX_PACKET) ||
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

        OPENSSL_cleanse(output, (size_t)stream.total_out);
        free(output);

        return ok;
    }

    if (!ctx->decoder(
        data, size, ctx->decoder_context
    ))
        return false;

    ctx->result_received = true;
    return true;
}

static bool update_kind(uint32_t kind)
{
    switch(kind) {
        case 0xe317af7eu: case 0x313bc7f8u: case 0x4d6deea5u:
        case 0x78d4dec1u: case 0x725b04c3u: case 0x74ae4240u:
        case 0x9015e101u: return true;
        default: return false;
    }
}

static bool unsolicited_update(const uint8_t *data, size_t size, unsigned depth)
{
    TLReader r; uint32_t kind;
    if(depth>2 || size<4)return false;
    tl_reader_init(&r,data,size);
    if(!tl_read_u32(&r,&kind))return false;
    /* Standalone QR login update has no payload and is handled by the private login transport. */
    if(kind==0x564fe691u)return size==4;
    if(update_kind(kind)){extern void TGReadRawUpdate(const uint8_t *,size_t);TGReadRawUpdate(data,size);return true;}
    if(kind!=GZIP_PACKED)return false;
    const uint8_t *compressed;size_t length;
    if(!tl_read_bytes(&r,&compressed,&length)||!length||length>TG_MAX_RPC_PACKET||tl_reader_remaining(&r))return false;
    uint8_t *output=malloc(MAX_UNPACKED);if(!output)return false;
    z_stream stream;memset(&stream,0,sizeof(stream));
    stream.next_in=(Bytef *)compressed;stream.avail_in=(uInt)length;
    stream.next_out=output;stream.avail_out=MAX_UNPACKED;
    bool ok=false;
    if(inflateInit2(&stream,16+MAX_WBITS)==Z_OK){
        if(inflate(&stream,Z_FINISH)==Z_STREAM_END&&!stream.avail_in)
            ok=unsolicited_update(output,(size_t)stream.total_out,depth+1);
        inflateEnd(&stream);
    }
    OPENSSL_cleanse(output,(size_t)stream.total_out);free(output);return ok;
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

            if (!tl_read_u64(&r, &request_id) || !ctx->decoder) return false;
            if(ctx->group_count){
                size_t slot=0;while(slot<ctx->group_count&&ctx->group_ids[slot]!=request_id)slot++;
                if(slot==ctx->group_count||ctx->group_done[slot])return false;
                ctx->decoder_context=ctx->group_contexts[slot];
                ctx->result_received=false;
                if(!process_result(ctx,r.data+r.offset,tl_reader_remaining(&r),0)||ctx->rpc_error||!ctx->result_received)return false;
                ctx->group_done[slot]=true;ctx->group_completed++;return true;
            }
            if(request_id!=ctx->request_id)return false;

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
                (first_id != ctx->first_request_id &&
                 (!ctx->request_id || first_id != ctx->request_id)))
                return false;

            (void)unique_id;
            ctx->first_request_id = first_id;
            ctx->client->first_request_id = first_id;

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

            syslog(LOG_NOTICE, "TG RPC: authenticated server salt corrected");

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

            snprintf(ctx->client->last_error, sizeof(ctx->client->last_error), "MTProto bad message code %u", code);
            syslog(LOG_ERR, "TG RPC bad message: code=%u seq=%u", code, bad_seq);

            return false;
        }

        default:

            if (unsolicited_update(data,size,0)) {
                ctx->client->update_pending=true;
                return true;
            }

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


bool tg_rpc_init(
    TGRPCClient *client,
    int fd,
    const TGAuthKey *auth,
    int64_t offset
)
{
    if (!client || !auth || fd < 0)
        return false;

    memset(client, 0, sizeof(*client));

    client->fd = fd;

    client->session = calloc(
        1, sizeof(TGSession)
    );

    if (!client->session)
        return false;

    if (!tg_session_init(
        client->session, auth, offset
    )) {
        tg_rpc_clear(client);
        return false;
    }

    client->usable = true;

    return true;
}

void tg_rpc_clear(TGRPCClient *client)
{
    if (!client)
        return;

    if (client->session) {
        tg_session_clear(client->session);
        free(client->session);
    }

    memset(client, 0, sizeof(*client));
    client->fd = -1;
}

bool tg_rpc_persist(TGRPCClient *client)
{
    if (!client || !client->session ||
        !client->usable)
        return false;

    return tg_auth_store_save(
        &client->session->auth,
        client->session->time_offset
    );
}

static bool rpc_call_capacity(
    TGRPCClient *client,
    const void *method,
    size_t method_size,
    TGRPCDecoder decoder,
    void *decoder_context, size_t capacity
)
{
    if (!client || !client->usable ||
        !client->session ||
        !method || !decoder ||
        method_size < 4 ||
        (method_size & 3) ||
        method_size > (capacity == TG_MAX_MEDIA_PACKET ? 524288u + 64u : 32768u))
        return false;

    bool ok = false;
    const char *stage = "allocation";
    int fd = client->fd;

    TGSession *session = client->session;

    uint8_t *packet = malloc(capacity);
    uint8_t *plain = malloc(capacity);
    uint8_t *request = malloc(method_size + 1024);

    RPCContext ctx;
    memset(&ctx, 0, sizeof(ctx));

    if (!packet || !plain || !request)
        goto cleanup;

    ctx.session = session;
    ctx.client = client;
    ctx.large_media = capacity > TG_MAX_PACKET;

    client->last_error_code = 0;
    memset(
        client->last_error,
        0,
        sizeof(client->last_error)
    );

    ctx.decoder = decoder;
    ctx.decoder_context = decoder_context;
    ctx.first_request_id = client->first_request_id;

    TLWriter w;
    stage = "request encoding";

    tl_writer_init(
        &w, request, method_size + 1024
    );

    if (!client->initialized) {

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
            !tl_write_string(&w, "0.0.11") ||
            !tl_write_string(&w, "en") ||
            !tl_write_string(&w, "") ||
            !tl_write_string(&w, "en"))
            goto cleanup;

        printf("[PASS] API connection wrapper\n");
    }

    if (!tl_write_raw(
        &w, method, method_size
    ))
        goto cleanup;

    for (unsigned attempt = 0;
         attempt < 3;
         attempt++) {

        ctx.retry = false;

        size_t packet_size;

        uint32_t previous_count =
            session->content_count;

        ctx.request_seqno =
            previous_count * 2 + 1;

        stage = "encryption";
        if (!tg_encrypted_encode(
            session,
            request, w.offset, true,
            packet, capacity,
            &packet_size,
            &ctx.request_id
        ))
            goto cleanup;

        if (!ctx.first_request_id) {

            ctx.first_request_id = ctx.request_id;

            client->first_request_id =
                ctx.request_id;
        }

        struct timeval start, end;
        gettimeofday(&start, NULL);

        stage = "TCP send";
        if (!tg_abridged_send(
            fd, packet, packet_size
        ))
            goto cleanup;

        printf("[PASS] RPC request sent\n");

        for (unsigned i = 0; i < 32; i++) {

            size_t received;
            struct timeval media_start, media_received, media_decoded;
            if (capacity == TG_MAX_MEDIA_PACKET) gettimeofday(&media_start, NULL);

            stage = "TCP receive";
            if (!tg_abridged_recv(
                fd, packet,
                capacity, &received
            )) {
                snprintf(client->last_error, sizeof(client->last_error), "TCP receive errno %d", errno);
                syslog(LOG_ERR, "TG RPC receive errno=%d", errno);
                goto cleanup;
            }

            if (capacity == TG_MAX_MEDIA_PACKET) gettimeofday(&media_received, NULL);
            if (received == 4) {
                TLReader er;
                uint32_t code;

                tl_reader_init(
                    &er, packet, received
                );

                if (tl_read_u32(&er, &code)) {
                    snprintf(client->last_error, sizeof(client->last_error), "MTProto transport error %" PRId32, (int32_t)code);
                    syslog(LOG_ERR, "TG RPC transport error %" PRId32, (int32_t)code);
                }

                goto cleanup;
            }

            TGMessage message;

            stage = "encrypted response validation";
            if (!tg_encrypted_decode(
                session,
                packet,
                received,
                plain,
                capacity,
                &message
            )) {
                fprintf(stderr,
                    "[FAIL] RPC integrity\n");
                goto cleanup;
            }

            if (capacity == TG_MAX_MEDIA_PACKET) {
                gettimeofday(&media_decoded, NULL);
                double receive_ms = (media_received.tv_sec-media_start.tv_sec)*1000.0+(media_received.tv_usec-media_start.tv_usec)/1000.0;
                double decode_ms = (media_decoded.tv_sec-media_received.tv_sec)*1000.0+(media_decoded.tv_usec-media_received.tv_usec)/1000.0;
                syslog(LOG_NOTICE,"TG media packet bytes=%zu receive_ms=%.2f decrypt_verify_ms=%.2f",received,receive_ms,decode_ms);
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

            stage = "server salt validation";
            if (CRYPTO_memcmp(
                message.salt,
                session->auth.server_salt, 8
            ) != 0 &&
                kind != NEW_SESSION &&
                kind != BAD_SALT &&
                kind != MSG_CONTAINER)
                goto cleanup;

            stage = "RPC response dispatch";
            if (!process_message(
                &ctx,
                message.body,
                message.body_size,
                message.message_id,
                message.seqno,
                0
            ))
                goto cleanup;

            stage = "server salt validation";
            if (CRYPTO_memcmp(
                message.salt,
                session->auth.server_salt, 8
            ) != 0 && !ctx.retry)
                goto cleanup;

            if (ctx.retry) {

                session->content_count =
                    previous_count;

                ctx.ack_count = 0;
                /* A rejected first request did not establish the server session.
                   Preserve its ID for an in-flight notification; the current retry
                   ID is also accepted by NEW_SESSION above. */
                break;
            }

            stage = "ACK send";
            if (!send_acks(fd, &ctx, packet))
                goto cleanup;

            if (ctx.result_received) {

                gettimeofday(&end, NULL);

                double ms =
                    (end.tv_sec - start.tv_sec)
                    * 1000.0 +
                    (end.tv_usec - start.tv_usec)
                    / 1000.0;

                printf("RPC RTT: %.3f ms\n", ms);
                syslog(LOG_NOTICE,"[RPC53] wire_ms=%.0f attempts=%u capacity=%zu",ms,attempt+1,capacity);

                client->initialized = true;

                ok = !ctx.rpc_error;
                goto cleanup;
            }
        }

        if (!ctx.retry)
            break;
    }

cleanup:

    if (plain) {
        OPENSSL_cleanse(plain, capacity);
        free(plain);
    }

    if (packet) {
        OPENSSL_cleanse(packet, capacity);
        free(packet);
    }

    if (request) {
        OPENSSL_cleanse(
            request, method_size + 1024
        );
        free(request);
    }

    if (!ok && !ctx.rpc_error) {
        if (!client->last_error[0])
            snprintf(client->last_error, sizeof(client->last_error), "RPC failed: %s", stage);
        syslog(LOG_ERR, "TG RPC failed stage=%s", stage);
    } else if (ctx.rpc_error) {
        syslog(LOG_ERR, "TG RPC server error code=%d", (int)client->last_error_code);
    }

    bool completed_rpc_error =
        ctx.rpc_error && ctx.result_received &&
        client->initialized;

    OPENSSL_cleanse(&ctx, sizeof(ctx));

    if (!ok && !completed_rpc_error)
        client->usable = false;

    return ok;
}


bool tg_rpc_call(TGRPCClient *client,const void *method,size_t size,TGRPCDecoder decoder,void *ctx){
    return rpc_call_capacity(client,method,size,decoder,ctx,TG_MAX_RPC_PACKET);
}
bool tg_rpc_call_media(TGRPCClient *client,const void *method,size_t size,TGRPCDecoder decoder,void *ctx){
    return rpc_call_capacity(client,method,size,decoder,ctx,TG_MAX_MEDIA_PACKET);
}

bool tg_rpc_receive_idle(TGRPCClient *client)
{
    if(!client||!client->usable||!client->initialized||!client->session)return false;
    bool ok=false;size_t received=0;
    uint8_t *packet=malloc(TG_MAX_RPC_PACKET),*plain=malloc(TG_MAX_RPC_PACKET);
    RPCContext ctx;memset(&ctx,0,sizeof(ctx));
    ctx.session=client->session;ctx.client=client;ctx.first_request_id=client->first_request_id;
    if(!packet||!plain)goto cleanup;
    if(!tg_abridged_recv(client->fd,packet,TG_MAX_RPC_PACKET,&received)||received<=4)goto cleanup;
    TGMessage message;
    if(!tg_encrypted_decode(client->session,packet,received,plain,TG_MAX_RPC_PACKET,&message))goto cleanup;
    TLReader r;uint32_t kind;tl_reader_init(&r,message.body,message.body_size);
    if(!tl_read_u32(&r,&kind))goto cleanup;
    if(CRYPTO_memcmp(message.salt,client->session->auth.server_salt,8)!=0&&kind!=NEW_SESSION&&kind!=MSG_CONTAINER)goto cleanup;
    if(!process_message(&ctx,message.body,message.body_size,message.message_id,message.seqno,0)||ctx.retry)goto cleanup;
    if(CRYPTO_memcmp(message.salt,client->session->auth.server_salt,8)!=0)goto cleanup;
    if(!send_acks(client->fd,&ctx,packet))goto cleanup;
    ok=true;
cleanup:
    if(packet){OPENSSL_cleanse(packet,TG_MAX_RPC_PACKET);free(packet);}
    if(plain){OPENSSL_cleanse(plain,TG_MAX_RPC_PACKET);free(plain);}
    OPENSSL_cleanse(&ctx,sizeof(ctx));if(!ok)client->usable=false;return ok;
}

/* Bounded media-only request group on an already initialized session.
 * At most three 256 KiB responses fit even inside one 1 MiB container.
 * No other caller may access this client's socket during the group. */
bool tg_rpc_media_group(TGRPCClient *client,const void *const methods[],const size_t sizes[],TGRPCDecoder decoder,void *const contexts[],size_t count){
    if(!client||!client->usable||!client->initialized||!client->session||!methods||!sizes||!decoder||!contexts||count<2||count>3)return false;
    for(size_t i=0;i<count;i++)if(!methods[i]||sizes[i]<4||sizes[i]>32768||(sizes[i]&3))return false;
    RPCContext ctx;memset(&ctx,0,sizeof(ctx));ctx.client=client;ctx.session=client->session;ctx.first_request_id=client->first_request_id;ctx.large_media=true;ctx.group_count=count;ctx.decoder=decoder;
    client->last_error_code=0;client->last_error[0]=0;
    uint8_t *packet=malloc(TG_MAX_MEDIA_PACKET),*plain=malloc(TG_MAX_MEDIA_PACKET);bool ok=false;
    if(!packet||!plain)goto done;
    for(size_t i=0;i<count;i++){
        size_t n=0;ctx.group_contexts[i]=contexts[i];
        if(!tg_encrypted_encode(client->session,methods[i],sizes[i],true,packet,TG_MAX_PACKET,&n,&ctx.group_ids[i])||!tg_abridged_send(client->fd,packet,n))goto done;
    }
    for(unsigned i=0;i<96;i++){
        size_t n=0;TGMessage msg;TLReader r;uint32_t kind;
        if(!tg_abridged_recv(client->fd,packet,TG_MAX_MEDIA_PACKET,&n)||n<=4||!tg_encrypted_decode(client->session,packet,n,plain,TG_MAX_MEDIA_PACKET,&msg))goto done;
        tl_reader_init(&r,msg.body,msg.body_size);if(!tl_read_u32(&r,&kind))goto done;
        if(CRYPTO_memcmp(msg.salt,client->session->auth.server_salt,8)&&kind!=NEW_SESSION&&kind!=MSG_CONTAINER&&kind!=BAD_SALT)goto done;
        if(!process_message(&ctx,msg.body,msg.body_size,msg.message_id,msg.seqno,0)||ctx.retry||ctx.rpc_error||CRYPTO_memcmp(msg.salt,client->session->auth.server_salt,8)||!send_acks(client->fd,&ctx,packet))goto done;
        if(ctx.group_completed==count){ok=true;break;}
    }
done:
    if(packet){OPENSSL_cleanse(packet,TG_MAX_MEDIA_PACKET);free(packet);}if(plain){OPENSSL_cleanse(plain,TG_MAX_MEDIA_PACKET);free(plain);}
    if(!ok){client->usable=false;if(!client->last_error[0])snprintf(client->last_error,sizeof(client->last_error),"Media group interrupted");}
    OPENSSL_cleanse(&ctx,sizeof(ctx));return ok;
}

/* Four in-flight requests, refill each completed slot immediately. No extra
 * TCP session or main-session changes. Bound total requests per invocation. */
bool tg_rpc_media_rolling(TGRPCClient *client,const void *const methods[],const size_t sizes[],TGRPCDecoder decoder,void *const contexts[],size_t count,size_t window){
    if(!client||!client->usable||!client->initialized||!client->session||!methods||!sizes||!decoder||!contexts||count<2||count>16||window<2||window>8)return false;
    for(size_t i=0;i<count;i++)if(!methods[i]||sizes[i]<4||sizes[i]>32768||(sizes[i]&3))return false;
    RPCContext ctx;memset(&ctx,0,sizeof(ctx));ctx.client=client;ctx.session=client->session;ctx.first_request_id=client->first_request_id;ctx.large_media=true;ctx.group_count=count<window?count:window;ctx.decoder=decoder;
    client->last_error_code=0;client->last_error[0]=0;
    uint8_t *packet=malloc(TG_MAX_ROLLING_PACKET),*plain=malloc(TG_MAX_ROLLING_PACKET);bool ok=false;
    size_t next=0;
    if(!packet||!plain)goto done;
    for(size_t i=0;i<ctx.group_count;i++)ctx.group_done[i]=true;
    for(unsigned cycle=0;cycle<256;cycle++){
        for(size_t i=0;i<ctx.group_count&&next<count;i++){
            if(!ctx.group_done[i])continue;
            size_t n=0;ctx.group_contexts[i]=contexts[next];ctx.group_done[i]=false;
            if(!tg_encrypted_encode(client->session,methods[next],sizes[next],true,packet,TG_MAX_PACKET,&n,&ctx.group_ids[i])||!tg_abridged_send(client->fd,packet,n))goto done;
            next++;
        }
        if(ctx.group_completed==count){ok=true;break;}
        size_t n=0;TGMessage msg;TLReader r;uint32_t kind;
        if(!tg_abridged_recv(client->fd,packet,TG_MAX_ROLLING_PACKET,&n)||n<=4||!tg_encrypted_decode(client->session,packet,n,plain,TG_MAX_ROLLING_PACKET,&msg))goto done;
        tl_reader_init(&r,msg.body,msg.body_size);if(!tl_read_u32(&r,&kind))goto done;
        if(CRYPTO_memcmp(msg.salt,client->session->auth.server_salt,8)&&kind!=NEW_SESSION&&kind!=MSG_CONTAINER&&kind!=BAD_SALT)goto done;
        if(!process_message(&ctx,msg.body,msg.body_size,msg.message_id,msg.seqno,0)||ctx.retry||ctx.rpc_error||CRYPTO_memcmp(msg.salt,client->session->auth.server_salt,8)||!send_acks(client->fd,&ctx,packet))goto done;
        if(ctx.group_completed==count){ok=true;break;}
    }
done:
    if(packet){OPENSSL_cleanse(packet,TG_MAX_ROLLING_PACKET);free(packet);}if(plain){OPENSSL_cleanse(plain,TG_MAX_ROLLING_PACKET);free(plain);}
    if(!ok){client->usable=false;if(!client->last_error[0])snprintf(client->last_error,sizeof(client->last_error),"Rolling media interrupted");}
    OPENSSL_cleanse(&ctx,sizeof(ctx));return ok;
}
