#include "media_api.h"
#include "file_generated.h"
#include "tl.h"

#include <stdio.h>
#include <string.h>
#include <inttypes.h>

static bool decode_file(
    const uint8_t *data,
    size_t size,
    void *output
)
{
    TGFileChunk *chunk = output;

    TLReader r;
    tl_reader_init(&r, data, size);

    uint32_t constructor;

    if (!tl_read_u32(&r, &constructor))
        return false;

    if (constructor == TG_UPLOAD_FILE_CDN_REDIRECT) {

        fprintf(stderr,
            "[FAIL] CDN redirect requires CDN engine\n");

        return false;
    }

    if (constructor != TG_UPLOAD_FILE) {

        fprintf(stderr,
            "[FAIL] Unknown file constructor: "
            "0x%08" PRIx32 "\n",
            constructor);

        return false;
    }

    const uint8_t *bytes;
    size_t length;

    if (!tl_read_u32(
            &r, &chunk->file_type
        ) ||
        !tl_read_u32(
            &r, &chunk->modification_time
        ) ||
        !tl_read_bytes(
            &r, &bytes, &length
        ) ||
        length > sizeof(chunk->data) ||
        tl_reader_remaining(&r) != 0)
        return false;

    if (chunk->file_type != TG_STORAGE_FILE_JPEG &&
        chunk->file_type != TG_STORAGE_FILE_UNKNOWN)
        return false;

    memcpy(chunk->data, bytes, length);

    chunk->size = length;

    printf("[PASS] upload.file decoded\n");
    printf("Chunk size: %zu bytes\n", length);

    return true;
}

bool tg_api_get_profile_photo_chunk(
    TGRPCClient *client,
    uint64_t photo_id,
    uint64_t offset,
    bool big,
    TGFileChunk *output
)
{
    if (!client || !output ||
        photo_id == 0 ||
        offset >= TG_MEDIA_MAX_SIZE ||
        offset % TG_MEDIA_CHUNK != 0)
        return false;

    memset(output, 0, sizeof(*output));

    uint8_t body[64];

    TLWriter w;
    tl_writer_init(&w, body, sizeof(body));

    if (!tl_write_u32(
            &w, TG_UPLOAD_GET_FILE
        ) ||
        !tl_write_u32(&w, 0) ||
        !tl_write_u32(
            &w, TG_INPUT_PEER_PHOTO_FILE_LOCATION
        ) ||
        !tl_write_u32(&w, big ? 1u : 0u) ||
        !tl_write_u32(
            &w, TG_INPUT_PEER_SELF
        ) ||
        !tl_write_u64(&w, photo_id) ||
        !tl_write_u64(&w, offset) ||
        !tl_write_u32(&w, TG_MEDIA_CHUNK))
        return false;

    printf(
        "Requesting photo offset: %" PRIu64 "\n",
        offset
    );

    return tg_rpc_call(
        client,
        body,
        w.offset,
        decode_file,
        output
    );
}
