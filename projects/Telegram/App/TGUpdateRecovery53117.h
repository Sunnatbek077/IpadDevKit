#ifndef TG_UPDATE_RECOVERY_53117_H
#define TG_UPDATE_RECOVERY_53117_H
#include "tl.h"
#include "TGUpdateStore53117.h"
#define TG_SYNC_GET_DIFFERENCE UINT32_C(0x19c2f763)
static inline bool TGSyncDifferenceWrite(TLWriter *w,TGSyncCursor state,uint32_t limit){
    if(!TGSyncCursorValid(state,false)||!limit||limit>100)return false;
    /* flags.1 pts_limit (slice), NOT flags.0 pts_total_limit (discard backlog). */
    return tl_write_u32(w,TG_SYNC_GET_DIFFERENCE)&&tl_write_u32(w,2)&&tl_write_u32(w,state.pts)&&
        tl_write_u32(w,limit)&&tl_write_u32(w,state.date)&&tl_write_u32(w,state.qts);
}
/* Strictly sequenced events from the already applied starting cursor are duplicates.
   Zero-count events are not necessarily duplicates and stay eligible. */
static inline bool TGSyncOldEvent(uint32_t local,uint32_t remote,uint32_t count){
    return count>0&&remote<=local;
}
#endif
