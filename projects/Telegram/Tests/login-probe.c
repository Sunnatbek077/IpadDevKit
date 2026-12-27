#include <stdio.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <unistd.h>

#include <openssl/crypto.h>

#include "auth_store.h"
#include "login_store.h"
#include "auth_api.h"
#include "rpc.h"
#include "tcp.h"

#define CHECK(name, condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "[FAIL] %s\n", name); \
        goto cleanup; \
    } \
    printf("[PASS] %s\n", name); \
} while (0)

static bool read_line(
    char *output,
    size_t capacity
)
{
    if (!fgets(output, capacity, stdin))
        return false;

    size_t length = strlen(output);

    if (!length ||
        output[length - 1] != '\n')
        return false;

    output[strcspn(output, "\r\n")] = '\0';

    return true;
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);

    int result = 1;
    int fd = -1;

    char phone[32] = {0};
    char api_hash[64] = {0};

    TGAuthKey auth = {0};
    TGRPCClient client = {0};
    TGCodeInfo info = {0};

    int64_t offset = 0;

    printf("===== TELEGRAM LOGIN PROBE =====\n");

    CHECK("Authentication input received",
          read_line(phone, sizeof(phone)) &&
          read_line(api_hash, sizeof(api_hash)));

    CHECK("Stored authorization key loaded",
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

    printf("\n===== REQUESTING LOGIN CODE =====\n");

    CHECK("Telegram auth.sendCode",
          tg_auth_send_code(
              &client,
              phone,
              api_hash,
              &info
          ));

    OPENSSL_cleanse(
        api_hash, sizeof(api_hash)
    );

    CHECK("Verification code requested",
          info.code_sent);

    CHECK("Updated session salt saved",
          tg_rpc_persist(&client));

    CHECK("Pending login state saved",
          tg_login_store_save(
              phone,
              info.phone_code_hash
          ));

    printf("\n");
    printf("===== VERIFICATION CODE REQUESTED =====\n");
    printf("===== LOGIN STATE PERSISTED =====\n");

    result = 0;

cleanup:

    tg_rpc_clear(&client);
    tg_auth_clear(&auth);

    OPENSSL_cleanse(
        &info, sizeof(info)
    );

    OPENSSL_cleanse(
        phone, sizeof(phone)
    );

    OPENSSL_cleanse(
        api_hash, sizeof(api_hash)
    );

    if (fd >= 0)
        close(fd);

    return result;
}
