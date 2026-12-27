#ifndef TG_HISTORY_WINDOW_WIRE_H
#define TG_HISTORY_WINDOW_WIRE_H
#include "tl.h"
/* messages.getHistory tail after InputPeer; int32 add_offset is serialized as its TL bit pattern. */
static inline bool TGHistoryWindowTail(TLWriter *w,uint32_t id,int32_t addOffset,uint32_t limit,uint32_t minID) {
    if(!w||!limit||limit>100)return false;
    return tl_write_u32(w,id)&&tl_write_u32(w,0)&&tl_write_u32(w,(uint32_t)addOffset)&&
           tl_write_u32(w,limit)&&tl_write_u32(w,0)&&tl_write_u32(w,minID)&&tl_write_u64(w,0);
}
#endif
