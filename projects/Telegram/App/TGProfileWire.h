#ifndef TG_PROFILE_WIRE_H
#define TG_PROFILE_WIRE_H
#include "tl.h"
/* field: first name=0, last name=1, bio=2, username=3. */
static inline bool TGProfileWriteField(TLWriter *w,unsigned field,const void *bytes,size_t size) {
    if(field>3 || size>4096 || (!bytes && size)) return false;
    if(!tl_write_u32(w,field==3?0x3e0bdd7cu:0x78515775u))return false;
    if(field!=3 && !tl_write_u32(w,1u<<field))return false;
    return tl_write_bytes(w,bytes,size);
}
static inline bool TGProfileWriteGet(TLWriter *w){return tl_write_u32(w,0xb60f5918u)&&tl_write_u32(w,0xf7c1b13fu);}
#endif
