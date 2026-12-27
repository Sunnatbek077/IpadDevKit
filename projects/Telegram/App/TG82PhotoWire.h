#ifndef TG82_PHOTO_WIRE_H
#define TG82_PHOTO_WIRE_H
#include "tl.h"
#define TG82_PHOTO_PART (128u*1024u)
#define TG82_PHOTO_MAX (512u*1024u)
#define TG82_PHOTO_MAX_PARTS (TG82_PHOTO_MAX/TG82_PHOTO_PART)
static inline bool TG82WritePhotoPart(TLWriter *w,uint64_t id,uint32_t part,const void *p,size_t n){
    return id&&part<TG82_PHOTO_MAX_PARTS&&p&&n&&n<=TG82_PHOTO_PART&&tl_write_u32(w,0xb304a621u)&&tl_write_u64(w,id)&&tl_write_u32(w,part)&&tl_write_bytes(w,p,n);
}
#endif
