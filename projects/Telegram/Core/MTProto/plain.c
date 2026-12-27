#include "plain.h"
#include "tl.h"
#include <sys/time.h>

uint64_t tg_message_id(void)
{
    struct timeval tv;

    if (gettimeofday(&tv, 0) < 0)
        return 0;

    uint64_t seconds = (uint64_t)tv.tv_sec;

    uint64_t fraction =
        ((uint64_t)tv.tv_usec << 32)
        / UINT64_C(1000000);

    return ((seconds << 32) | fraction)
           & ~UINT64_C(3);
}

bool tg_plain_encode(
    uint64_t msg_id,
    const void *body,
    size_t body_size,
    void *out,
    size_t capacity,
    size_t *out_size
)
{
    if (!msg_id || (msg_id & 3) ||
        !body_size || (body_size & 3) ||
        body_size > INT32_MAX || !out_size)
        return false;

    TLWriter w;
    tl_writer_init(&w, out, capacity);

    if (!tl_write_u64(&w, 0) ||
        !tl_write_u64(&w, msg_id) ||
        !tl_write_u32(&w, (uint32_t)body_size) ||
        !tl_write_raw(&w, body, body_size))
        return false;

    *out_size = w.offset;
    return true;
}

bool tg_plain_decode(
    const void *data,
    size_t size,
    uint64_t *msg_id,
    const uint8_t **body,
    size_t *body_size
)
{
    if (!msg_id || !body || !body_size)
        return false;

    TLReader r;
    tl_reader_init(&r, data, size);

    uint64_t auth_key_id;
    uint32_t length;

    if (!tl_read_u64(&r, &auth_key_id) ||
        auth_key_id != 0 ||
        !tl_read_u64(&r, msg_id) ||
        !tl_read_u32(&r, &length))
        return false;

    if (!(*msg_id & 1) ||
        !length ||
        (length & 3) ||
        length > INT32_MAX ||
        length != tl_reader_remaining(&r))
        return false;

    *body = r.data + r.offset;
    *body_size = length;

    return true;
}
