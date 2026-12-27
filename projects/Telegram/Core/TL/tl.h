#ifndef TELEGRAM_TL_H
#define TELEGRAM_TL_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

#define TL_VECTOR_ID  0x1cb5c415u
#define TL_BOOL_TRUE  0x997275b5u
#define TL_BOOL_FALSE 0xbc799737u
#define TL_MAX_BYTES  0xFFFFFFu

typedef struct {
    uint8_t *data;
    size_t capacity;
    size_t offset;
    bool error;
} TLWriter;

typedef struct {
    const uint8_t *data;
    size_t size;
    size_t offset;
    bool error;
} TLReader;

void tl_writer_init(TLWriter *, void *, size_t);
void tl_reader_init(TLReader *, const void *, size_t);

bool tl_write_u32(TLWriter *, uint32_t);
bool tl_write_u64(TLWriter *, uint64_t);
bool tl_write_raw(TLWriter *, const void *, size_t);
bool tl_write_bytes(TLWriter *, const void *, size_t);
bool tl_write_string(TLWriter *, const char *);
bool tl_write_bool(TLWriter *, bool);
bool tl_write_vector(TLWriter *, uint32_t);

bool tl_read_u32(TLReader *, uint32_t *);
bool tl_read_u64(TLReader *, uint64_t *);
bool tl_read_raw(TLReader *, void *, size_t);
bool tl_read_bytes(TLReader *, const uint8_t **, size_t *);
bool tl_read_bool(TLReader *, bool *);
bool tl_read_vector(TLReader *, uint32_t *);

size_t tl_reader_remaining(const TLReader *);

#endif
