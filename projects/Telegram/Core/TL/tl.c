#include "tl.h"
#include <string.h>

void tl_writer_init(TLWriter *w, void *data, size_t capacity)
{
    w->data = data;
    w->capacity = capacity;
    w->offset = 0;
    w->error = !data && capacity != 0;
}

void tl_reader_init(TLReader *r, const void *data, size_t size)
{
    r->data = data;
    r->size = size;
    r->offset = 0;
    r->error = !data && size != 0;
}

static bool wcheck(TLWriter *w, size_t n)
{
    if (w->error || w->offset > w->capacity ||
        n > w->capacity - w->offset) {
        w->error = true;
        return false;
    }
    return true;
}

static bool rcheck(TLReader *r, size_t n)
{
    if (r->error || r->offset > r->size ||
        n > r->size - r->offset) {
        r->error = true;
        return false;
    }
    return true;
}

bool tl_write_raw(TLWriter *w, const void *data, size_t n)
{
    if ((!data && n) || !wcheck(w, n)) {
        w->error = true;
        return false;
    }

    if (n) {
        memcpy(w->data + w->offset, data, n);
        w->offset += n;
    }
    return true;
}

bool tl_write_u32(TLWriter *w, uint32_t v)
{
    uint8_t b[4];

    for (unsigned i = 0; i < 4; i++)
        b[i] = (uint8_t)(v >> (i * 8));

    return tl_write_raw(w, b, 4);
}

bool tl_write_u64(TLWriter *w, uint64_t v)
{
    uint8_t b[8];

    for (unsigned i = 0; i < 8; i++)
        b[i] = (uint8_t)(v >> (i * 8));

    return tl_write_raw(w, b, 8);
}

bool tl_write_bytes(TLWriter *w, const void *data, size_t n)
{
    if (n > TL_MAX_BYTES || (!data && n)) {
        w->error = true;
        return false;
    }

    size_t header = n < 254 ? 1 : 4;
    size_t padding = (4 - ((header + n) & 3)) & 3;

    if (!wcheck(w, header + n + padding))
        return false;

    uint8_t b[4];

    if (header == 1) {
        b[0] = (uint8_t)n;
    } else {
        b[0] = 254;
        b[1] = (uint8_t)n;
        b[2] = (uint8_t)(n >> 8);
        b[3] = (uint8_t)(n >> 16);
    }

    static const uint8_t zeros[3] = {0};

    return tl_write_raw(w, b, header) &&
           tl_write_raw(w, data, n) &&
           tl_write_raw(w, zeros, padding);
}

bool tl_write_string(TLWriter *w, const char *s)
{
    if (!s) {
        w->error = true;
        return false;
    }

    return tl_write_bytes(w, s, strlen(s));
}

bool tl_write_bool(TLWriter *w, bool value)
{
    return tl_write_u32(
        w, value ? TL_BOOL_TRUE : TL_BOOL_FALSE
    );
}

bool tl_write_vector(TLWriter *w, uint32_t count)
{
    if (count > INT32_MAX || !wcheck(w, 8)) {
        w->error = true;
        return false;
    }

    return tl_write_u32(w, TL_VECTOR_ID) &&
           tl_write_u32(w, count);
}

bool tl_read_raw(TLReader *r, void *out, size_t n)
{
    if ((!out && n) || !rcheck(r, n)) {
        r->error = true;
        return false;
    }

    if (n) {
        memcpy(out, r->data + r->offset, n);
        r->offset += n;
    }
    return true;
}

bool tl_read_u32(TLReader *r, uint32_t *out)
{
    uint8_t b[4];

    if (!out) {
        r->error = true;
        return false;
    }

    if (!tl_read_raw(r, b, 4))
        return false;

    *out = 0;

    for (unsigned i = 0; i < 4; i++)
        *out |= (uint32_t)b[i] << (i * 8);

    return true;
}

bool tl_read_u64(TLReader *r, uint64_t *out)
{
    uint8_t b[8];

    if (!out) {
        r->error = true;
        return false;
    }

    if (!tl_read_raw(r, b, 8))
        return false;

    *out = 0;

    for (unsigned i = 0; i < 8; i++)
        *out |= (uint64_t)b[i] << (i * 8);

    return true;
}

bool tl_read_bytes(TLReader *r,
                   const uint8_t **out,
                   size_t *length)
{
    if (!out || !length || !rcheck(r, 1)) {
        r->error = true;
        return false;
    }

    const uint8_t *p = r->data + r->offset;
    size_t header;
    size_t n;

    if (p[0] < 254) {
        header = 1;
        n = p[0];
    } else if (p[0] == 254) {
        if (!rcheck(r, 4))
            return false;

        header = 4;
        n = (size_t)p[1] |
            ((size_t)p[2] << 8) |
            ((size_t)p[3] << 16);

        if (n < 254) {
            r->error = true;
            return false;
        }
    } else {
        r->error = true;
        return false;
    }

    size_t padding = (4 - ((header + n) & 3)) & 3;

    if (!rcheck(r, header + n + padding))
        return false;

    for (size_t i = 0; i < padding; i++) {
        if (p[header + n + i] != 0) {
            r->error = true;
            return false;
        }
    }

    *out = p + header;
    *length = n;
    r->offset += header + n + padding;

    return true;
}

bool tl_read_bool(TLReader *r, bool *out)
{
    uint32_t id;

    if (!out || !tl_read_u32(r, &id)) {
        r->error = true;
        return false;
    }

    if (id == TL_BOOL_TRUE) {
        *out = true;
        return true;
    }

    if (id == TL_BOOL_FALSE) {
        *out = false;
        return true;
    }

    r->error = true;
    return false;
}

bool tl_read_vector(TLReader *r, uint32_t *count)
{
    uint32_t id;
    uint32_t n;

    if (!count ||
        !tl_read_u32(r, &id) ||
        id != TL_VECTOR_ID ||
        !tl_read_u32(r, &n) ||
        n > INT32_MAX) {
        r->error = true;
        return false;
    }

    *count = n;
    return true;
}

size_t tl_reader_remaining(const TLReader *r)
{
    if (r->error || r->offset > r->size)
        return 0;

    return r->size - r->offset;
}
