#include "encrypted.h"
#include "tl.h"
#include "plain.h"

#include <string.h>
#include <stdlib.h>
#include <time.h>

#include <openssl/aes.h>
#include <openssl/sha.h>
#include <openssl/rand.h>
#include <openssl/crypto.h>

static bool message_key(
    const uint8_t auth[256],
    const uint8_t *plain,
    size_t size,
    unsigned x,
    uint8_t output[16]
)
{
    SHA256_CTX ctx;
    uint8_t hash[32];

    bool ok =
        SHA256_Init(&ctx) == 1 &&
        SHA256_Update(
            &ctx, auth + 88 + x, 32
        ) == 1 &&
        SHA256_Update(
            &ctx, plain, size
        ) == 1 &&
        SHA256_Final(hash, &ctx) == 1;

    if (ok)
        memcpy(output, hash + 8, 16);

    OPENSSL_cleanse(hash, sizeof(hash));
    OPENSSL_cleanse(&ctx, sizeof(ctx));

    return ok;
}

static bool derive_aes(
    const uint8_t auth[256],
    const uint8_t msg_key[16],
    unsigned x,
    uint8_t key[32],
    uint8_t iv[32]
)
{
    uint8_t input[52];
    uint8_t a[32], b[32];
    bool ok = false;

    memcpy(input, msg_key, 16);
    memcpy(input + 16, auth + x, 36);

    if (!SHA256(input, 52, a))
        goto cleanup;

    memcpy(input, auth + 40 + x, 36);
    memcpy(input + 36, msg_key, 16);

    if (!SHA256(input, 52, b))
        goto cleanup;

    memcpy(key, a, 8);
    memcpy(key + 8, b + 8, 16);
    memcpy(key + 24, a + 24, 8);

    memcpy(iv, b, 8);
    memcpy(iv + 8, a + 8, 16);
    memcpy(iv + 24, b + 24, 8);

    ok = true;

cleanup:
    OPENSSL_cleanse(input, sizeof(input));
    OPENSSL_cleanse(a, sizeof(a));
    OPENSSL_cleanse(b, sizeof(b));

    return ok;
}

bool tg_session_init(
    TGSession *s,
    const TGAuthKey *auth,
    int64_t offset
)
{
    if (!s || !auth)
        return false;

    memset(s, 0, sizeof(*s));

    s->auth = *auth;
    s->time_offset = offset;

    if (RAND_bytes(s->session_id, 8) != 1) {
        tg_session_clear(s);
        return false;
    }

    return true;
}

void tg_session_clear(TGSession *s)
{
    if (s)
        OPENSSL_cleanse(s, sizeof(*s));
}

static uint64_t next_message_id(TGSession *s)
{
    uint64_t base = tg_message_id();

    if (!base)
        return 0;

    int64_t seconds =
        (int64_t)(base >> 32) + s->time_offset;

    if (seconds <= 0 ||
        seconds > UINT32_MAX)
        return 0;

    uint64_t id =
        ((uint64_t)seconds << 32) |
        (base & UINT64_C(0xffffffff));

    id &= ~UINT64_C(3);

    if (id <= s->last_message_id)
        id = s->last_message_id + 4;

    s->last_message_id = id;

    return id;
}

bool tg_session_accept_id(
    TGSession *s,
    uint64_t id
)
{
    if (!s || !(id & 1))
        return false;

    int64_t now =
        (int64_t)time(NULL) + s->time_offset;

    int64_t stamp = (int64_t)(id >> 32);

    if (stamp < now - 300 ||
        stamp > now + 30)
        return false;

    for (size_t i = 0;
         i < s->received_count;
         i++) {
        if (s->received_ids[i] == id)
            return false;
    }

    if (s->received_count >= 2048)
        return false;

    s->received_ids[
        s->received_count++
    ] = id;

    return true;
}

bool tg_encrypted_encode(
    TGSession *s,
    const void *body,
    size_t body_size,
    bool content_related,
    void *output,
    size_t capacity,
    size_t *output_size,
    uint64_t *sent_id
)
{
    if (!s || !body || !output ||
        !output_size || !sent_id ||
        body_size < 4 ||
        (body_size & 3) ||
        body_size > (capacity >= TG_MAX_MEDIA_PACKET ? TG_MAX_MEDIA_PACKET : TG_MAX_PACKET) - 128 ||
        s->content_count >= INT32_MAX / 2)
        return false;

    bool ok = false;

    uint8_t *plain = malloc(body_size + 64);
    if (!plain) return false;
    uint8_t key[32], iv[32];
    uint8_t msg_key[16];

    AES_KEY aes;

    size_t base_size = 32 + body_size;

    size_t padding =
        12 + ((16 - ((base_size + 12) % 16))
        % 16);

    size_t plain_size = base_size + padding;

    if (capacity < plain_size + 24)
        goto cleanup;

    uint64_t id = next_message_id(s);

    if (!id)
        goto cleanup;

    uint32_t seqno =
        s->content_count * 2 +
        (content_related ? 1 : 0);

    TLWriter w;
    tl_writer_init(&w, plain, body_size + 64);

    if (!tl_write_raw(
            &w, s->auth.server_salt, 8
        ) ||
        !tl_write_raw(
            &w, s->session_id, 8
        ) ||
        !tl_write_u64(&w, id) ||
        !tl_write_u32(&w, seqno) ||
        !tl_write_u32(
            &w, (uint32_t)body_size
        ) ||
        !tl_write_raw(&w, body, body_size))
        goto cleanup;

    if (RAND_bytes(
        plain + w.offset, (int)padding
    ) != 1)
        goto cleanup;

    if (!message_key(
        s->auth.auth_key,
        plain,
        plain_size,
        0,
        msg_key
    ))
        goto cleanup;

    if (!derive_aes(
        s->auth.auth_key,
        msg_key,
        0,
        key,
        iv
    ))
        goto cleanup;

    if (AES_set_encrypt_key(
        key, 256, &aes
    ) != 0)
        goto cleanup;

    uint8_t *out = output;

    memcpy(out, s->auth.auth_key_id, 8);
    memcpy(out + 8, msg_key, 16);

    AES_ige_encrypt(
        plain,
        out + 24,
        plain_size,
        &aes,
        iv,
        AES_ENCRYPT
    );

    if (content_related)
        s->content_count++;

    *output_size = plain_size + 24;
    *sent_id = id;

    ok = true;

cleanup:
    OPENSSL_cleanse(plain, body_size + 64);
    free(plain);
    OPENSSL_cleanse(key, sizeof(key));
    OPENSSL_cleanse(iv, sizeof(iv));
    OPENSSL_cleanse(msg_key, sizeof(msg_key));
    OPENSSL_cleanse(&aes, sizeof(aes));

    return ok;
}

bool tg_encrypted_decode(
    TGSession *s,
    const void *input,
    size_t size,
    void *plain_output,
    size_t capacity,
    TGMessage *message
)
{
    if (!s || !input ||
        !plain_output || !message ||
        size < 24 + 48 ||
        (size - 24) % 16 ||
        size - 24 > capacity ||
        size > TG_MAX_ROLLING_PACKET)
        return false;

    bool ok = false;

    const uint8_t *packet = input;
    uint8_t *plain = plain_output;

    size_t plain_size = size - 24;

    uint8_t key[32], iv[32];
    uint8_t calculated[16];
    uint8_t session_id[8];

    AES_KEY aes;

    memset(message, 0, sizeof(*message));

    if (CRYPTO_memcmp(
        packet, s->auth.auth_key_id, 8
    ) != 0)
        goto cleanup;

    if (!derive_aes(
        s->auth.auth_key,
        packet + 8,
        8,
        key,
        iv
    ))
        goto cleanup;

    if (AES_set_decrypt_key(
        key, 256, &aes
    ) != 0)
        goto cleanup;

    AES_ige_encrypt(
        packet + 24,
        plain,
        plain_size,
        &aes,
        iv,
        AES_DECRYPT
    );

    if (!message_key(
        s->auth.auth_key,
        plain,
        plain_size,
        8,
        calculated
    ))
        goto cleanup;

    if (CRYPTO_memcmp(
        calculated, packet + 8, 16
    ) != 0)
        goto cleanup;

    TLReader r;
    tl_reader_init(&r, plain, plain_size);

    uint32_t body_size;

    if (!tl_read_raw(
            &r, message->salt, 8
        ) ||
        !tl_read_raw(&r, session_id, 8) ||
        !tl_read_u64(
            &r, &message->message_id
        ) ||
        !tl_read_u32(
            &r, &message->seqno
        ) ||
        !tl_read_u32(&r, &body_size))
        goto cleanup;

    if (CRYPTO_memcmp(
        session_id, s->session_id, 8
    ) != 0)
        goto cleanup;

    if (message->seqno > INT32_MAX ||
        body_size < 4 ||
        (body_size & 3) ||
        body_size > tl_reader_remaining(&r))
        goto cleanup;

    size_t padding =
        tl_reader_remaining(&r) - body_size;

    if (padding < 12 || padding > 1024)
        goto cleanup;

    if (!tg_session_accept_id(
        s, message->message_id
    ))
        goto cleanup;

    message->body = plain + r.offset;
    message->body_size = body_size;

    ok = true;

cleanup:
    OPENSSL_cleanse(key, sizeof(key));
    OPENSSL_cleanse(iv, sizeof(iv));
    OPENSSL_cleanse(calculated, sizeof(calculated));
    OPENSSL_cleanse(&aes, sizeof(aes));

    if (!ok) {
        OPENSSL_cleanse(plain, plain_size);
        memset(message, 0, sizeof(*message));
    }

    return ok;
}
