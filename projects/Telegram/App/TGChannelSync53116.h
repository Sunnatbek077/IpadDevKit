#ifndef TG_CHANNEL_SYNC_53116_H
#define TG_CHANNEL_SYNC_53116_H
#include "tl.h"
#include <stdint.h>
#define TG_CHANNEL_DIFF_REQUEST UINT32_C(0x03173d78)
#define TG_CHANNEL_DIFF_INPUT ((uint32_t)-212145112)
#define TG_CHANNEL_DIFF_FILTER ((uint32_t)-1798033689)
static inline bool TGChannelDifferenceWrite(TLWriter *w,uint64_t channel,uint64_t hash,uint32_t pts,uint32_t limit) {
    if(!w||!channel||!hash||!pts||pts>INT32_MAX||!limit||limit>100)return false;
    return tl_write_u32(w,TG_CHANNEL_DIFF_REQUEST)&&tl_write_u32(w,0)&&
        tl_write_u32(w,TG_CHANNEL_DIFF_INPUT)&&tl_write_u64(w,channel)&&tl_write_u64(w,hash)&&
        tl_write_u32(w,TG_CHANNEL_DIFF_FILTER)&&tl_write_u32(w,pts)&&tl_write_u32(w,limit);
}
static inline bool TGChannelPTSValid(uint32_t previous,uint32_t next,bool final) {
    return previous>0&&next>=previous&&next<=INT32_MAX&&(final||next>previous);
}
static inline unsigned TGChannelDelay(bool final,unsigned timeout) {
    return final?(timeout?(timeout>3600?3600:timeout):1):0;
}
#endif
