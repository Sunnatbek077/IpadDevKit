#include "TGPhotoWire.h"
#include "tl.h"
#include "photo_generated.h"
#include <string.h>
bool tg_photo_request(void *buffer,size_t capacity,size_t *used,uint64_t id,uint64_t hash,const void *reference,size_t reference_len,const char *size,uint64_t offset){
    if(!used)return false;*used=0;
    if(!buffer||!id||!reference||!reference_len||reference_len>4096||!size||!size[0]||strlen(size)>8||offset%TG_PHOTO_CHUNK)return false;
    TLWriter w;tl_writer_init(&w,buffer,capacity);
    if(!tl_write_u32(&w,TG_PHOTO_GET_FILE)||!tl_write_u32(&w,0)||!tl_write_u32(&w,TG_PHOTO_LOCATION)||!tl_write_u64(&w,id)||!tl_write_u64(&w,hash)||!tl_write_bytes(&w,reference,reference_len)||!tl_write_string(&w,size)||!tl_write_u64(&w,offset)||!tl_write_u32(&w,TG_PHOTO_CHUNK))return false;
    *used=w.offset;return true;
}
/* Full document location: empty thumb_size, unlike a video thumbnail. */
bool tg_sticker_request(void *buffer,size_t capacity,size_t *used,uint64_t id,uint64_t hash,const void *reference,size_t reference_len,uint64_t offset){
    if(!used)return false;*used=0;if(!buffer||!id||!reference||!reference_len||reference_len>4096||offset%TG_PHOTO_CHUNK)return false;
    TLWriter w;tl_writer_init(&w,buffer,capacity);
    if(!tl_write_u32(&w,TG_PHOTO_GET_FILE)||!tl_write_u32(&w,0)||!tl_write_u32(&w,0xbad07584u)||!tl_write_u64(&w,id)||!tl_write_u64(&w,hash)||!tl_write_bytes(&w,reference,reference_len)||!tl_write_string(&w,"")||!tl_write_u64(&w,offset)||!tl_write_u32(&w,TG_PHOTO_CHUNK))return false;
    *used=w.offset;return true;
}
bool tg_photo_reply(const void *data,size_t len,const uint8_t **bytes,size_t *count){
    if(!data||!bytes||!count)return false;*bytes=NULL;*count=0;
    TLReader r;tl_reader_init(&r,data,len);uint32_t kind,type,mtime;const uint8_t *p;size_t n;
    if(!tl_read_u32(&r,&kind)||kind!=TG_PHOTO_FILE||!tl_read_u32(&r,&type)||!tl_read_u32(&r,&mtime)||!tl_read_bytes(&r,&p,&n)||n>TG_PHOTO_CHUNK||tl_reader_remaining(&r))return false;
    /* storage.FileType describes the payload, not the image codec.
       Validate the TL constructor; ImageIO validates the actual image. */
    switch(type){
        case TG_PHOTO_JPEG: case TG_PHOTO_UNKNOWN:
        case 0x40bc6f52u: /* partial */
        case 0xcae1aadfu: /* gif */
        case 0x0a4f63c0u: /* png */
        case 0x1081464cu: /* webp */
        case 0xae1e508du: /* pdf */
        case 0x528a0677u: /* mp3 */
        case 0x4b09ebbcu: /* mov */
        case 0xb3cea0e4u: /* mp4 */
            break;
        default: return false;
    }
    *bytes=p;*count=n;return true;
}
