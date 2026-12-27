#include <stdio.h>
#include <string.h>
#include "tl.h"

#define CHECK(name, condition) do { \
    if (!(condition)) { \
        printf("[FAIL] %s\n", name); \
        return 1; \
    } \
    printf("[PASS] %s\n", name); \
} while (0)

int main(void)
{
    uint8_t buffer[4096];
    uint8_t payload[1024];

    TLWriter w;
    TLReader r;

    uint32_t u32;
    uint64_t u64;
    uint32_t count;
    const uint8_t *bytes;
    size_t length;
    bool boolean;

    printf("===== TELEGRAM TL ENGINE =====\n");
    printf("Architecture: %zu-bit\n", sizeof(void *) * 8);

    tl_writer_init(&w, buffer, sizeof(buffer));

    CHECK("UInt32 encode",
          tl_write_u32(&w, 0x12345678));

    CHECK("Little endian layout",
          memcmp(buffer, "\x78\x56\x34\x12", 4) == 0);

    CHECK("UInt64 encode",
          tl_write_u64(&w, UINT64_C(0x123456789ABCDEF0)));

    CHECK("String encode",
          tl_write_string(&w, "Telegram"));

    CHECK("Bool encode",
          tl_write_bool(&w, true));

    CHECK("Vector encode",
          tl_write_vector(&w, 3));

    tl_reader_init(&r, buffer, w.offset);

    CHECK("UInt32 decode",
          tl_read_u32(&r, &u32) &&
          u32 == 0x12345678);

    CHECK("UInt64 decode",
          tl_read_u64(&r, &u64) &&
          u64 == UINT64_C(0x123456789ABCDEF0));

    CHECK("String decode",
          tl_read_bytes(&r, &bytes, &length) &&
          length == 8 &&
          memcmp(bytes, "Telegram", 8) == 0);

    CHECK("Bool decode",
          tl_read_bool(&r, &boolean) && boolean);

    CHECK("Vector decode",
          tl_read_vector(&r, &count) && count == 3);

    CHECK("Reader consumed all bytes",
          tl_reader_remaining(&r) == 0);

    for (size_t i = 0; i < sizeof(payload); i++)
        payload[i] = (uint8_t)i;

    size_t sizes[] = {0, 1, 2, 3, 253, 254, 255, 1024};

    for (size_t i = 0; i < sizeof(sizes)/sizeof(sizes[0]); i++) {
        size_t n = sizes[i];

        tl_writer_init(&w, buffer, sizeof(buffer));

        if (!tl_write_bytes(&w, payload, n))
            return 1;

        tl_reader_init(&r, buffer, w.offset);

        if (!tl_read_bytes(&r, &bytes, &length) ||
            length != n ||
            memcmp(payload, bytes, n) != 0 ||
            (w.offset & 3) != 0 ||
            tl_reader_remaining(&r) != 0) {
            printf("[FAIL] Bytes boundary %zu\n", n);
            return 1;
        }

        printf("[PASS] Bytes boundary %zu\n", n);
    }

    tl_writer_init(&w, buffer, 3);

    CHECK("Writer overflow protection",
          !tl_write_u32(&w, 123) && w.error);

    tl_reader_init(&r, buffer, 3);

    CHECK("Reader truncation protection",
          !tl_read_u32(&r, &u32) && r.error);

    uint8_t invalid[] = {255, 0, 0, 0};
    tl_reader_init(&r, invalid, sizeof(invalid));

    CHECK("Invalid bytes prefix rejected",
          !tl_read_bytes(&r, &bytes, &length));

    uint8_t truncated[] = {254, 255, 0, 0};
    tl_reader_init(&r, truncated, sizeof(truncated));

    CHECK("Truncated long bytes rejected",
          !tl_read_bytes(&r, &bytes, &length));

    uint8_t badpadding[] = {1, 42, 1, 0};
    tl_reader_init(&r, badpadding, sizeof(badpadding));

    CHECK("Invalid padding rejected",
          !tl_read_bytes(&r, &bytes, &length));

    uint8_t badbool[] = {0, 0, 0, 0};
    tl_reader_init(&r, badbool, sizeof(badbool));

    CHECK("Invalid Boolean rejected",
          !tl_read_bool(&r, &boolean));

    printf("===== ALL TL TESTS PASSED =====\n");
    return 0;
}
