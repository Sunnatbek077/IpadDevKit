#ifndef TG_ORGANIZATION_WIRE_H
#define TG_ORGANIZATION_WIRE_H
#include "tl.h"
#define TGO_CATEGORIES 31u
static inline bool TGOFetchFolders(TLWriter *w){return tl_write_u32(w,0xefd48c89u);}
static inline bool TGOCreateFolder(TLWriter *w,uint32_t id,uint32_t flags,const void *name,size_t len){return id>=2&&id<=255&&(flags&TGO_CATEGORIES)&&!(flags&~TGO_CATEGORIES)&&name&&len&&len<=12&&tl_write_u32(w,0x1ad4a04au)&&tl_write_u32(w,1)&&tl_write_u32(w,id)&&tl_write_u32(w,0xaa472651u)&&tl_write_u32(w,flags)&&tl_write_u32(w,id)&&tl_write_u32(w,0x751f3146u)&&tl_write_bytes(w,name,len)&&tl_write_vector(w,0)&&tl_write_vector(w,0)&&tl_write_vector(w,0)&&tl_write_vector(w,0);}
static inline bool TGOSavedDialogs(TLWriter *w){return tl_write_u32(w,0x1e91fc99u)&&tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u32(w,0x7f3b18eau)&&tl_write_u32(w,50)&&tl_write_u64(w,0);}
static inline bool TGOSavedHistoryHead(TLWriter *w){return tl_write_u32(w,0x998ab009u)&&tl_write_u32(w,0);}
static inline bool TGOSavedHistoryTail(TLWriter *w,uint32_t offset){return tl_write_u32(w,offset)&&tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u32(w,50)&&tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u64(w,0);}
/* Explicit exclusions beat inclusions; pinned and included peers bypass category and state filters. */
static inline bool TGOFolderMatches(bool excluded,bool included,uint32_t category,uint32_t flags,bool archived,bool unread,bool muted,bool mutedKnown){if(excluded)return false;if(included)return true;if(!(category&flags&TGO_CATEGORIES))return false;if((flags&(1u<<13))&&archived)return false;if((flags&(1u<<12))&&!unread)return false;if((flags&(1u<<11))&&(!mutedKnown||muted))return false;return true;}
/* Negative ranks mean unpinned. The caller resolves exact ties by peer key. */
static inline int TGOFolderOrder(int64_t pinA,int64_t pinB,uint64_t dateA,uint64_t dateB){
    if(pinA>=0&&pinB>=0)return pinA<pinB?-1:pinA>pinB?1:0;
    if(pinA>=0||pinB>=0)return pinA>=0?-1:1;
    return dateA>dateB?-1:dateA<dateB?1:0;
}
#endif
