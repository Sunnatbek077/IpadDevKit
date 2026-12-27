#ifndef TG_SEARCH_53123_WIRE_H
#define TG_SEARCH_53123_WIRE_H
#include "tl.h"
#include <string.h>
#define TG23_SEARCH_GLOBAL 0x4bc6589au
#define TG23_GET_PREVIEW 0x570d6f6fu
#define TG23_FILTER_ALL 0x57e2f66cu
#define TG23_FILTER_LINKS 0x7ef0dd87u
#define TG23_PAGE_LIMIT 30u
#define TG23_ROW_LIMIT 300u
#define TG23_PAGE_CAP 15u
static inline bool TG23SearchHead(TLWriter *w,const char *query,bool links,uint32_t rate){
    if(!query||!query[0]||strlen(query)>512)return false;
    return tl_write_u32(w,TG23_SEARCH_GLOBAL)&&tl_write_u32(w,0)&&tl_write_string(w,query)&&
        tl_write_u32(w,links?TG23_FILTER_LINKS:TG23_FILTER_ALL)&&tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u32(w,rate);
}
/* Write offset_peer (InputPeer) using the existing account-scoped peer encoder between head and tail. */
static inline bool TG23SearchTail(TLWriter *w,uint32_t offsetID){
    return offsetID<=INT32_MAX&&tl_write_u32(w,offsetID)&&tl_write_u32(w,TG23_PAGE_LIMIT);
}
static inline bool TG23PreviewWire(TLWriter *w,const char *url){
    return url&&url[0]&&strlen(url)<=2048&&tl_write_u32(w,TG23_GET_PREVIEW)&&tl_write_u32(w,0)&&tl_write_string(w,url);
}
static inline bool TG23CursorProgress(uint32_t oldRate,uint32_t oldID,bool samePeer,uint32_t rate,uint32_t mid){
    return mid&&mid<=INT32_MAX&&(oldRate!=rate||oldID!=mid||!samePeer);
}
static inline uint32_t TG23SendFlags(bool reply,bool entities,bool noWebpage){
    return (reply?1u:0u)|(noWebpage?2u:0u)|(entities?8u:0u);
}
static inline uint32_t TG33SendFlags(bool reply,bool entities,bool noWebpage,bool silent){
    return TG23SendFlags(reply,entities,noWebpage)|(silent?(1u<<5):0u);
}
#endif
