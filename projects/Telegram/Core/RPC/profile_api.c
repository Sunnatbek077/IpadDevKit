#include "profile_api.h"
#include "profile_generated.h"
#include "tl.h"

#include <stdio.h>
#include <string.h>

#include <openssl/crypto.h>

static bool read_string(
    TLReader *r,
    char *output,
    size_t capacity
)
{
    const uint8_t *data;
    size_t length;

    if (!tl_read_bytes(
        r, &data, &length
    ) ||
        length >= capacity ||
        memchr(data, 0, length))
        return false;

    memcpy(output, data, length);

    output[length] = '\0';

    return true;
}

static bool decode_photo(
    TLReader *r,
    TGUserProfile *profile
)
{
    uint32_t kind;

    if (!tl_read_u32(r, &kind))
        return false;

    if (kind == TG_USER_PROFILE_PHOTO_EMPTY) {
        profile->has_photo = false;
        return true;
    }

    if (kind != TG_USER_PROFILE_PHOTO)
        return false;

    uint32_t flags;

    if (!tl_read_u32(r, &flags) ||
        !tl_read_u64(
            r, &profile->photo_id
        ))
        return false;

    profile->photo_has_video =
        (flags & 1u) != 0;

    if (flags & 2u) {

        const uint8_t *thumbnail;
        size_t thumbnail_size;

        if (!tl_read_bytes(
            r,
            &thumbnail,
            &thumbnail_size
        ))
            return false;

        if (thumbnail_size > 4096)
            return false;
    }

    if (!tl_read_u32(
        r, &profile->photo_dc
    ) ||
        profile->photo_dc == 0 ||
        profile->photo_dc > INT32_MAX)
        return false;

    profile->has_photo = true;

    return true;
}

static bool decode_self(
    const uint8_t *data,
    size_t size,
    void *output
)
{
    TGUserProfile profile = {0};

    TLReader r;

    tl_reader_init(&r, data, size);

    uint32_t count;
    uint32_t kind;

    if (!tl_read_vector(&r, &count) ||
        count != 1 ||
        !tl_read_u32(&r, &kind) ||
        kind != TG_USER)
        return false;

    uint32_t flags;
    uint32_t flags2;

    if (!tl_read_u32(&r, &flags) ||
        !tl_read_u32(&r, &flags2) ||
        !tl_read_u64(&r, &profile.id))
        return false;

    (void)flags2;

    profile.is_self =
        (flags & (1u << 10)) != 0;

    profile.verified =
        (flags & (1u << 17)) != 0;

    profile.premium =
        (flags & (1u << 28)) != 0;

    if (!profile.is_self ||
        profile.id == 0)
        return false;

    if (flags & 1u) {

        uint64_t access_hash;

        if (!tl_read_u64(
            &r, &access_hash
        ))
            return false;
    }

    if (flags & (1u << 1)) {

        if (!read_string(
            &r,
            profile.first_name,
            sizeof(profile.first_name)
        ))
            return false;
    }

    if (flags & (1u << 2)) {

        if (!read_string(
            &r,
            profile.last_name,
            sizeof(profile.last_name)
        ))
            return false;
    }

    if (flags & (1u << 3)) {

        if (!read_string(
            &r,
            profile.username,
            sizeof(profile.username)
        ))
            return false;
    }

    if (flags & (1u << 4)) {

        const uint8_t *phone;
        size_t phone_size;

        if (!tl_read_bytes(
            &r, &phone, &phone_size
        ))
            return false;

        /* Do not log or store the phone number. */
    }

    if (flags & (1u << 5)) {

        if (!decode_photo(
            &r, &profile
        ))
            return false;
    }

    printf("[PASS] User vector decoded\n");
    printf("[PASS] Self flag verified\n");
    printf("[PASS] Profile prefix decoded\n");

    printf(
        "Remaining optional user fields: %zu bytes\n",
        tl_reader_remaining(&r)
    );

    *(TGUserProfile *)output = profile;

    OPENSSL_cleanse(
        &profile, sizeof(profile)
    );

    return true;
}

bool tg_api_get_self(
    TGRPCClient *client,
    TGUserProfile *output
)
{
    if (!client || !output)
        return false;

    memset(output, 0, sizeof(*output));

    uint8_t body[16];

    TLWriter w;

    tl_writer_init(
        &w, body, sizeof(body)
    );

    if (!tl_write_u32(
        &w, TG_USERS_GET_USERS
    ) ||
        !tl_write_vector(&w, 1) ||
        !tl_write_u32(
            &w, TG_INPUT_USER_SELF
        ))
        return false;

    printf("[PASS] users.getUsers serialized\n");
    printf("[PASS] inputUserSelf serialized\n");

    return tg_rpc_call(
        client,
        body,
        w.offset,
        decode_self,
        output
    );
}
