#include <stdio.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <unistd.h>
#include <inttypes.h>

#include <openssl/crypto.h>

#include "auth_store.h"
#include "login_load.h"
#include "rpc.h"
#include "tcp.h"
#include "tl.h"
#include "auth_generated.h"

typedef struct {
    bool authorized;
    bool signup_required;
    bool setup_password_required;
} SignInResult;

#define CHECK(name, condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "[FAIL] %s\n", name); \
        goto cleanup; \
    } \
    printf("[PASS] %s\n", name); \
} while (0)

static bool decode_authorization(
    const uint8_t *data,
    size_t size,
    void *output
)
{
    SignInResult *result = output;

    TLReader r;
    tl_reader_init(&r, data, size);

    uint32_t kind;

    if (!tl_read_u32(&r, &kind))
        return false;

    if (kind == 0x44747e9au) {
        result->signup_required = true;
        return true;
    }

    if (kind != TG_AUTHORIZATION) {

        fprintf(stderr,
            "Unexpected authorization constructor: "
            "0x%08" PRIx32 "\n",
            kind);

        return false;
    }

    uint32_t flags;
    uint32_t ignored;

    if (!tl_read_u32(&r, &flags) ||
        (flags & ~7u))
        return false;

    if (flags & 2u) {

        if (!tl_read_u32(&r, &ignored))
            return false;

        result->setup_password_required = true;
    }

    if (flags & 1u) {

        if (!tl_read_u32(&r, &ignored))
            return false;
    }

    if (flags & 4u) {

        const uint8_t *token;
        size_t token_size;

        if (!tl_read_bytes(
            &r, &token, &token_size
        ))
            return false;

        printf("[INFO] Future auth token received\n");
    }

    if (tl_reader_remaining(&r) < 4)
        return false;

    uint32_t user_constructor;

    if (!tl_read_u32(
        &r, &user_constructor
    ))
        return false;

    printf("User constructor: 0x%08" PRIx32 "\n",
           user_constructor);

    printf("[PASS] auth.authorization received\n");

    result->authorized = true;

    return true;
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);

    int result = 1;
    int fd = -1;

    TGAuthKey auth = {0};
    TGRPCClient client = {0};
    TGPendingLogin pending = {0};
    SignInResult response = {0};

    int64_t offset = 0;

    char code[32] = {0};
    uint8_t request[1024] = {0};

    printf("===== TELEGRAM SIGN IN PROBE =====\n");

    CHECK("Verification code received",
          fgets(code, sizeof(code), stdin) != NULL);

    code[strcspn(code, "\r\n")] = '\0';

    CHECK("Verification code length",
          strlen(code) == 5);

    for (size_t i = 0; i < 5; i++) {

        if (code[i] < '0' || code[i] > '9') {

            fprintf(stderr, "Invalid code format\n");
            goto cleanup;
        }
    }

    CHECK("Pending login state restored",
          tg_pending_login_load(&pending));

    CHECK("Authorization key restored",
          tg_auth_store_load(
              &auth, &offset
          ) == TG_STORE_OK);

    fd = tg_tcp_connect(
        "149.154.167.51", 443, 15
    );

    CHECK("TCP connected", fd >= 0);

    CHECK("Abridged transport",
          tg_abridged_start(fd));

    CHECK("RPC initialized",
          tg_rpc_init(
              &client, fd, &auth, offset
          ));

    tg_auth_clear(&auth);

    TLWriter w;

    tl_writer_init(
        &w, request, sizeof(request)
    );

    CHECK("auth.signIn serialized",
          tl_write_u32(
              &w, TG_AUTH_SIGN_IN
          ) &&
          tl_write_u32(&w, 1) &&
          tl_write_string(
              &w, pending.phone
          ) &&
          tl_write_string(
              &w, pending.code_hash
          ) &&
          tl_write_string(&w, code));

    printf("\n===== VALIDATING TELEGRAM CODE =====\n");

    bool called = tg_rpc_call(
        &client,
        request,
        w.offset,
        decode_authorization,
        &response
    );

    OPENSSL_cleanse(
        request, sizeof(request)
    );

    OPENSSL_cleanse(code, sizeof(code));

    if (!called) {

        if (strcmp(
            client.last_error,
            "SESSION_PASSWORD_NEEDED"
        ) == 0 && client.usable) {

            CHECK("2FA session state persisted",
                  tg_rpc_persist(&client));

            printf("[PASS] Verification code accepted\n");
            printf("===== TWO FACTOR AUTH REQUIRED =====\n");
            printf("===== SESSION_PASSWORD_NEEDED =====\n");

            result = 0;
            goto cleanup;
        }

        if (client.last_error[0]) {

            fprintf(stderr,
                "Telegram RPC error: %" PRId32 " %s\n",
                client.last_error_code,
                client.last_error);
        }

        goto cleanup;
    }

    if (response.signup_required) {

        fprintf(stderr,
            "Account registration required. "
            "No account created.\n");

        goto cleanup;
    }

    CHECK("Telegram account authorized",
          response.authorized);

    CHECK("Authorized session persisted",
          tg_rpc_persist(&client));

    CHECK("Pending login state removed",
          tg_pending_login_delete());

    if (response.setup_password_required)
        printf("[INFO] Telegram recommends 2FA setup\n");

    printf("\n");
    printf("===== TELEGRAM ACCOUNT AUTHORIZED =====\n");
    printf("===== AUTH.SIGNIN PASSED =====\n");

    result = 0;

cleanup:

    tg_rpc_clear(&client);
    tg_auth_clear(&auth);

    OPENSSL_cleanse(
        &pending, sizeof(pending)
    );

    OPENSSL_cleanse(
        code, sizeof(code)
    );

    OPENSSL_cleanse(
        request, sizeof(request)
    );

    if (fd >= 0)
        close(fd);

    return result;
}
