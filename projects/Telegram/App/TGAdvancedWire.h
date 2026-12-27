#ifndef TG_ADVANCED_WIRE_H
#define TG_ADVANCED_WIRE_H
#include "tl.h"
/* Telegram API layer 225, core.telegram.org/method/messages.* */
static inline bool TGAPinHead(TLWriter *w,bool unpin,bool local){return tl_write_u32(w,0xd2aaf7ecu)&&tl_write_u32(w,1u|(unpin?2u:0u)|(local?4u:0u));}
static inline bool TGAReactionHead(TLWriter *w){return tl_write_u32(w,0xd30d78d4u)&&tl_write_u32(w,1u);}
static inline bool TGAReactionTail(TLWriter *w,uint32_t mid,const void *utf8,size_t n){return mid&&n<=64&&(!n||utf8)&&tl_write_u32(w,mid)&&tl_write_vector(w,n?1:0)&&(!n||(tl_write_u32(w,0x1b2286b8u)&&tl_write_bytes(w,utf8,n)));}
static inline bool TGACustomReactionTail(TLWriter *w,uint32_t mid,uint64_t documentID){return mid&&documentID&&tl_write_u32(w,mid)&&tl_write_vector(w,1)&&tl_write_u32(w,0x8935fc73u)&&tl_write_u64(w,documentID);}
static inline bool TGAPinnedSearchHead(TLWriter *w){return tl_write_u32(w,0x29ee847au)&&tl_write_u32(w,0);}
static inline bool TGAPinnedSearchTail(TLWriter *w,uint32_t before,uint32_t limit){return limit&&limit<=100&&tl_write_bytes(w,"",0)&&tl_write_u32(w,0x1bb00451u)&&tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u32(w,before)&&tl_write_u32(w,0)&&tl_write_u32(w,limit)&&tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u64(w,0);}
/* Fixed integer threshold, independent of message pixel heights. */
static inline bool TGAShowLatest(size_t count,size_t lastVisible){return lastVisible<count&&count-lastVisible-1>=3;}
#endif
