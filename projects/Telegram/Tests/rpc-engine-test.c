#include <stdio.h>
#include <stdint.h>
#include <stdbool.h>
#include <unistd.h>
#include <string.h>

#include "auth_store.h"
#include "rpc.h"
#include "api_methods.h"
#include "tcp.h"

#define CHECK(name, condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "[FAIL] %s\n", name); \
        goto cleanup; \
    } \
    printf("[PASS] %s\n", name); \
} while (0)

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);

    int result = 1;
    int fd = -1;

    TGAuthKey auth = {0};
    TGRPCClient client = {0};

    int64_t offset = 0;

    TGConfigInfo config = {0};
    TGNearestDC nearest = {0};

    printf("===== TELEGRAM GENERIC RPC TEST =====\n");
    printf("Architecture: %zu-bit\n",
           sizeof(void *) * 8);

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

    CHECK("Reusable RPC initialized",
          tg_rpc_init(
              &client, fd, &auth, offset
          ));

    tg_auth_clear(&auth);

    uint8_t initial_session[8];

    memcpy(
        initial_session,
        client.session->session_id,
        sizeof(initial_session)
    );

    printf("\n===== RPC 1: help.getConfig =====\n");

    CHECK("help.getConfig",
          tg_api_get_config(
              &client, &config
          ));

    printf("Current DC: %u\n", config.dc);
    printf("DC options: %u\n", config.dc_count);

    printf("Test mode: %s\n",
           config.test_mode ? "YES" : "NO");

    CHECK("Production environment",
          !config.test_mode && config.dc == 2);

    printf("\n===== RPC 2: help.getNearestDc =====\n");

    CHECK("help.getNearestDc",
          tg_api_get_nearest_dc(
              &client, &nearest
          ));

    printf("Country: %s\n", nearest.country);
    printf("Connected DC: %u\n",
           nearest.this_dc);

    printf("Nearest DC: %u\n",
           nearest.nearest_dc);

    CHECK("Data Center consistency",
          config.dc == nearest.this_dc);

    CHECK("Same MTProto session reused",
          memcmp(
              initial_session,
              client.session->session_id,
              sizeof(initial_session)
          ) == 0);

    CHECK("Content sequence advanced",
          client.session->content_count == 2);

    printf("\n===== RPC 3: REPEATED GETCONFIG =====\n");

    CHECK("Repeated RPC",
          tg_api_get_config(
              &client, &config
          ));

    CHECK("Three content requests completed",
          client.session->content_count == 3);

    CHECK("Updated salt persisted",
          tg_rpc_persist(&client));

    printf("\n===== ALL GENERIC RPC TESTS PASSED =====\n");

    result = 0;

cleanup:

    tg_rpc_clear(&client);
    tg_auth_clear(&auth);

    if (fd >= 0)
        close(fd);

    return result;
}
