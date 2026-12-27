#ifndef TG_CALL_HISTORY_WIRE_53122
#define TG_CALL_HISTORY_WIRE_53122
#include "tl.h"
#define TGCALL_SEARCH 0x29ee847au
#define TGCALL_EMPTY_PEER 0x7f3b18eau
#define TGCALL_FILTER 0x80c99768u
#define TGCALL_PAGE 50u
#define TGCALL_MAX_ROWS 500u
/* Layer 225 messages.search, all private dialogs, phone-call service messages only. */
static inline bool TGCallHistoryRequest(TLWriter *w,bool missed,uint32_t offset){
    return offset<=INT32_MAX&&tl_write_u32(w,TGCALL_SEARCH)&&tl_write_u32(w,0)&&
        tl_write_u32(w,TGCALL_EMPTY_PEER)&&tl_write_string(w,"")&&
        tl_write_u32(w,TGCALL_FILTER)&&tl_write_u32(w,missed?1:0)&&
        tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u32(w,offset)&&
        tl_write_u32(w,0)&&tl_write_u32(w,TGCALL_PAGE)&&
        tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u64(w,0);
}
static inline bool TGCallHistoryNext(uint32_t current,uint32_t next,uint32_t received,uint32_t total,uint32_t loaded,bool slice){
    return next&&(!current||next<current)&&received&&loaded<TGCALL_MAX_ROWS&&
        (received>=TGCALL_PAGE||(slice&&total>loaded));
}
#endif
