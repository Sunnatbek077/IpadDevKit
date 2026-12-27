#include <stdio.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <unistd.h>
#include <inttypes.h>

#include <openssl/crypto.h>

#include "auth_store.h"
#include "rpc.h"
#include "profile_api.h"
#include "tcp.h"

#define CHECK(name, condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "[FAIL] %s\n", name); \
        goto cleanup; \
    } \
    printf("[PASS] %s\n", name); \
} while (0)

/* Prevent ASCII terminal control sequences. */
static void print_safe(const char *text)
{
    const unsigned char *p =
        (const unsigned char *)text;

    while (*p) {
        if (*p < 32 || *p == 127)
            putchar('?');
        else
            putchar(*p);

        p++;
    }
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);

    int result = 1;
    int fd = -1;

    TGAuthKey auth = {0};
    TGRPCClient client = {0};
    TGUserProfile profile = {0};

    int64_t offset = 0;

    printf("===== TELEGRAM REAL PROFILE PROBE =====\n");

    CHECK("Authorized key restored",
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
              &client,
              fd,
              &auth,
              offset
          ));

    tg_auth_clear(&auth);

    printf("\n===== REQUESTING SELF PROFILE =====\n");

    if (!tg_api_get_self(
        &client, &profile
    )) {

        if (client.last_error[0]) {

            fprintf(stderr,
                "Telegram error: %" PRId32 " %s\n",
                client.last_error_code,
                client.last_error);
        }

        goto cleanup;
    }

    CHECK("Authenticated self profile",
          profile.is_self);

    printf("\n");
    printf("======================================\n");
    printf("          MY TELEGRAM PROFILE\n");
    printf("======================================\n");

    printf("User ID: %" PRIu64 "\n",
           profile.id);

    printf("First name: ");
    print_safe(profile.first_name);
    printf("\n");

    printf("Last name: ");
    print_safe(profile.last_name);
    printf("\n");

    printf("Username: ");

    if (profile.username[0]) {
        printf("@");
        print_safe(profile.username);
    } else {
        printf("(not set)");
    }

    printf("\n");

    printf("Premium: %s\n",
           profile.premium ? "YES" : "NO");

    printf("Verified: %s\n",
           profile.verified ? "YES" : "NO");

    printf("Profile photo: %s\n",
           profile.has_photo ?
           "AVAILABLE" : "NOT SET");

    if (profile.has_photo) {

        printf("Photo ID: %" PRIu64 "\n",
               profile.photo_id);

        printf("Photo DC: %u\n",
               profile.photo_dc);

        printf("Video avatar: %s\n",
               profile.photo_has_video ?
               "YES" : "NO");
    }

    printf("======================================\n");

    CHECK("Updated authorization state persisted",
          tg_rpc_persist(&client));

    printf("\n===== REAL USER PROFILE RECEIVED =====\n");
    printf("===== AUTHENTICATED API SESSION VERIFIED =====\n");

    result = 0;

cleanup:

    tg_rpc_clear(&client);
    tg_auth_clear(&auth);

    OPENSSL_cleanse(
        &profile, sizeof(profile)
    );

    if (fd >= 0)
        close(fd);

    return result;
}
