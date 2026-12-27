#include "auth_api.h"
#include "api_generated.h"
#include "auth_generated.h"
#include "tl.h"

#include <stdio.h>
#include <string.h>
#include <inttypes.h>

#include <openssl/crypto.h>

static bool valid_phone(const char *phone)
{
    if (!phone || phone[0] != '+')
        return false;

    size_t n = strlen(phone);

    if (n < 3 || n > 16 ||
        phone[1] == '0')
        return false;

    for (size_t i = 1; i < n; i++) {
        if (phone[i] < '0' ||
            phone[i] > '9')
            return false;
    }

    return true;
}

static bool valid_hash(const char *hash)
{
    if (!hash || strlen(hash) != 32)
        return false;

    for (size_t i = 0; i < 32; i++) {

        char c = hash[i];

        if (!((c >= '0' && c <= '9') ||
              (c >= 'a' && c <= 'f') ||
              (c >= 'A' && c <= 'F')))
            return false;
    }

    return true;
}

static bool decode_sent_code(
    const uint8_t *data,
    size_t size,
    void *output
)
{
    TGCodeInfo result = {0};

    TLReader r;
    tl_reader_init(&r, data, size);

    uint32_t kind;

    if (!tl_read_u32(&r, &kind))
        return false;

    if (kind == TG_AUTH_SENT_CODE_SUCCESS) {

        fprintf(stderr,
            "[INFO] Direct authorization response. "
            "Full authorization decoder required.\n");

        return false;
    }

    if (kind != TG_AUTH_SENT_CODE) {

        fprintf(stderr,
            "Unsupported authentication result: "
            "0x%08" PRIx32 "\n",
            kind);

        return false;
    }

    uint32_t flags;

    if (!tl_read_u32(&r, &flags) ||
        (flags & ~6u) ||
        !tl_read_u32(
            &r, &result.delivery_type
        ))
        return false;

    const char *delivery_name = NULL;

    for (size_t i = 0;
         i < sizeof(tg_code_types) /
             sizeof(tg_code_types[0]);
         i++) {

        if (tg_code_types[i].id ==
            result.delivery_type) {

            delivery_name =
                tg_code_types[i].name;

            break;
        }
    }

    if (!delivery_name) {

        fprintf(stderr,
            "Unsupported delivery constructor: "
            "0x%08" PRIx32 "\n",
            result.delivery_type);

        return false;
    }

    if (!tl_read_u32(
        &r, &result.code_length
    ) ||
        result.code_length == 0 ||
        result.code_length > 32)
        return false;

    const uint8_t *hash;
    size_t hash_size;

    if (!tl_read_bytes(
        &r, &hash, &hash_size
    ) ||
        hash_size == 0 ||
        hash_size >=
            sizeof(result.phone_code_hash) ||
        memchr(hash, 0, hash_size))
        return false;

    memcpy(
        result.phone_code_hash,
        hash, hash_size
    );

    result.phone_code_hash[hash_size] = '\0';

    if (flags & 2u) {

        if (!tl_read_u32(
            &r, &result.next_type
        ))
            return false;
    }

    if (flags & 4u) {

        if (!tl_read_u32(
            &r, &result.timeout
        ))
            return false;
    }

    if (tl_reader_remaining(&r) != 0)
        return false;

    result.code_sent = true;

    printf("[PASS] auth.sentCode decoded\n");

    printf("Delivery type: %s\n",
           delivery_name);

    printf("Expected code length: %u\n",
           result.code_length);

    printf("Resend timeout: %u seconds\n",
           result.timeout);

    printf("[PASS] Phone code hash received\n");

    *(TGCodeInfo *)output = result;

    OPENSSL_cleanse(
        &result, sizeof(result)
    );

    return true;
}

bool tg_auth_send_code(
    TGRPCClient *client,
    const char *phone,
    const char *api_hash,
    TGCodeInfo *output
)
{
    if (!client || !output ||
        !valid_phone(phone) ||
        !valid_hash(api_hash))
        return false;

    memset(output, 0, sizeof(*output));

    uint8_t request[512] = {0};

    TLWriter w;

    tl_writer_init(
        &w, request, sizeof(request)
    );

    bool ok =
        tl_write_u32(
            &w, TG_AUTH_SEND_CODE
        ) &&
        tl_write_string(&w, phone) &&
        tl_write_u32(&w, TG_API_ID) &&
        tl_write_string(&w, api_hash) &&
        tl_write_u32(
            &w, TG_CODE_SETTINGS
        ) &&
        tl_write_u32(&w, 0);

    if (ok) {

        printf("[PASS] auth.sendCode serialized\n");

        ok = tg_rpc_call(
            client,
            request,
            w.offset,
            decode_sent_code,
            output
        );
    }

    OPENSSL_cleanse(
        request, sizeof(request)
    );

    return ok;
}
