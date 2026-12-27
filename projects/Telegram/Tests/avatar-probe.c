#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <unistd.h>
#include <inttypes.h>
#include <sys/stat.h>
#include <sys/time.h>

#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <ImageIO/ImageIO.h>

#include <openssl/crypto.h>
#include <openssl/sha.h>

#include "auth_store.h"
#include "rpc.h"
#include "profile_api.h"
#include "media_api.h"
#include "tcp.h"

#define CHECK(name, condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "[FAIL] %s\n", name); \
        goto cleanup; \
    } \
    printf("[PASS] %s\n", name); \
} while (0)

static bool validate_image(
    const uint8_t *bytes,
    size_t size,
    size_t *width,
    size_t *height
)
{
    if (!bytes || size < 4 ||
        bytes[0] != 0xff ||
        bytes[1] != 0xd8 ||
        bytes[size - 2] != 0xff ||
        bytes[size - 1] != 0xd9)
        return false;

    CFDataRef data =
        CFDataCreateWithBytesNoCopy(
            kCFAllocatorDefault,
            bytes,
            (CFIndex)size,
            kCFAllocatorNull
        );

    if (!data)
        return false;

    CGImageSourceRef source =
        CGImageSourceCreateWithData(
            data, NULL
        );

    bool ok = false;

    if (source) {

        if (CGImageSourceGetCount(source) == 1 &&
            CGImageSourceGetStatus(source) ==
                kCGImageStatusComplete) {

            CGImageRef image =
                CGImageSourceCreateImageAtIndex(
                    source, 0, NULL
                );

            if (image) {

                *width =
                    CGImageGetWidth(image);

                *height =
                    CGImageGetHeight(image);

                ok =
                    *width > 0 &&
                    *height > 0 &&
                    *width <= 4096 &&
                    *height <= 4096;

                CGImageRelease(image);
            }
        }

        CFRelease(source);
    }

    CFRelease(data);

    return ok;
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);

    umask(077);

    int result = 1;
    int fd = -1;

    TGAuthKey auth = {0};
    TGRPCClient client = {0};
    TGUserProfile profile = {0};

    int64_t offset = 0;

    TGFileChunk *chunk = NULL;
    uint8_t *image = NULL;

    size_t image_size = 0;
    size_t chunk_count = 0;
    size_t width = 0;
    size_t height = 0;

    bool complete = false;

    uint8_t digest[32] = {0};

    FILE *file = NULL;

    char temporary[] =
        "/var/mobile/TelegramLegacy/avatar-XXXXXX";

    const char *destination =
        "/var/mobile/TelegramLegacy/avatar.jpg";

    bool temporary_exists = false;

    struct timeval start, end;

    printf("===== TELEGRAM REAL AVATAR PROBE =====\n");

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
              &client, fd, &auth, offset
          ));

    tg_auth_clear(&auth);

    CHECK("Self profile loaded",
          tg_api_get_self(
              &client, &profile
          ));

    CHECK("Profile has photo",
          profile.has_photo);

    CHECK("Photo hosted on current DC",
          profile.photo_dc == 2);

    printf("Photo DC: %u\n",
           profile.photo_dc);

    chunk = calloc(1, sizeof(*chunk));

    image = malloc(TG_MEDIA_MAX_SIZE);

    CHECK("Download buffers allocated",
          chunk && image);

    gettimeofday(&start, NULL);

    printf("\n===== DOWNLOADING REAL PROFILE PHOTO =====\n");

    while (image_size < TG_MEDIA_MAX_SIZE) {

        if (!tg_api_get_profile_photo_chunk(
            &client,
            profile.photo_id,
            (uint64_t)image_size,
            true,
            chunk
        )) {

            if (client.last_error[0]) {
                fprintf(stderr,
                    "Telegram RPC error: %" PRId32 " %s\n",
                    client.last_error_code,
                    client.last_error);
            }

            goto cleanup;
        }

        if (chunk->size >
            TG_MEDIA_MAX_SIZE - image_size)
            goto cleanup;

        memcpy(
            image + image_size,
            chunk->data,
            chunk->size
        );

        image_size += chunk->size;
        chunk_count++;

        printf("Downloaded: %zu bytes\n",
               image_size);

        if (chunk->size < TG_MEDIA_CHUNK) {
            complete = true;
            break;
        }
    }

    CHECK("Complete photo received",
          complete && image_size > 0);

    gettimeofday(&end, NULL);

    double elapsed =
        (end.tv_sec - start.tv_sec) * 1000.0 +
        (end.tv_usec - start.tv_usec) / 1000.0;

    CHECK("JPEG and ImageIO validation",
          validate_image(
              image, image_size,
              &width, &height
          ));

    CHECK("SHA-256 checksum calculated",
          SHA256(
              image, image_size, digest
          ) != NULL);

    printf("\n===== PROFILE PHOTO METADATA =====\n");

    printf("Format: JPEG\n");
    printf("Resolution: %zux%zu\n",
           width, height);

    printf("File size: %zu bytes\n",
           image_size);

    printf("RPC chunks: %zu\n",
           chunk_count);

    printf("Download time: %.3f ms\n",
           elapsed);

    printf("SHA-256: ");

    for (size_t i = 0; i < 32; i++)
        printf("%02x", digest[i]);

    printf("\n");

    int image_fd = mkstemp(temporary);

    CHECK("Private temporary file created",
          image_fd >= 0);

    temporary_exists = true;

    file = fdopen(image_fd, "wb");

    if (!file) {
        close(image_fd);
        goto cleanup;
    }

    CHECK("JPEG written to disk",
          fwrite(
              image, 1,
              image_size, file
          ) == image_size);

    CHECK("File buffer flushed",
          fflush(file) == 0);

    CHECK("File synchronized",
          fsync(fileno(file)) == 0);

    int close_status = fclose(file);
    file = NULL;

    CHECK("File closed",
          close_status == 0);

    CHECK("Atomic avatar replacement",
          rename(
              temporary, destination
          ) == 0);

    temporary_exists = false;

    CHECK("Updated authorization persisted",
          tg_rpc_persist(&client));

    printf("Saved: %s\n", destination);

    printf("\n===== REAL PROFILE PHOTO DOWNLOADED =====\n");
    printf("===== NATIVE IMAGEIO DECODE PASSED =====\n");

    result = 0;

cleanup:

    if (file)
        fclose(file);

    if (temporary_exists)
        unlink(temporary);

    tg_rpc_clear(&client);
    tg_auth_clear(&auth);

    OPENSSL_cleanse(
        &profile, sizeof(profile)
    );

    if (chunk) {
        OPENSSL_cleanse(
            chunk, sizeof(*chunk)
        );
        free(chunk);
    }

    if (image) {
        OPENSSL_cleanse(
            image, TG_MEDIA_MAX_SIZE
        );
        free(image);
    }

    if (fd >= 0)
        close(fd);

    return result;
}
