#ifndef TG86_CDN_WIRE_H
#define TG86_CDN_WIRE_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#define TG86_MAX_TOKEN 4096u
#define TG86_MAX_HASHES 128u
#define TG86_MAX_BLOCK (1024u*1024u)
typedef struct {uint64_t offset;uint32_t limit;uint8_t sha[32];} TG86FileHash;
typedef struct {uint32_t dc;size_t token_len;uint8_t token[TG86_MAX_TOKEN],key[32],iv[16];size_t count;TG86FileHash hashes[TG86_MAX_HASHES];} TG86Redirect;
bool tg86_decode_redirect(const void *,size_t,TG86Redirect *);
bool tg86_decode_hashes(const void *,size_t,TG86FileHash *,size_t *);
bool tg86_write_cdn_file(const TG86Redirect *,uint64_t,uint32_t,void *,size_t,size_t *);
bool tg86_write_cdn_hashes(const TG86Redirect *,uint64_t,void *,size_t,size_t *);
bool tg86_write_reupload(const TG86Redirect *,const void *,size_t,void *,size_t,size_t *);
bool tg86_write_file_hashes(const void *,size_t,uint64_t,void *,size_t,size_t *);
bool tg86_decrypt_verified(const TG86Redirect *,const TG86FileHash *,const uint8_t *,size_t,uint8_t *);
void tg86_clear_redirect(TG86Redirect *);
#endif
