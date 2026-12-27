#ifndef TG_BOT_WIRE_H
#define TG_BOT_WIRE_H
#include "tl.h"
#include <string.h>
#define TGBOT_CALLBACK_ID 0x9342ca07u
#define TGBOT_MAX_DATA 64u
static inline bool TGBotCallbackHead(TLWriter *w){return tl_write_u32(w,TGBOT_CALLBACK_ID)&&tl_write_u32(w,1u);}
static inline bool TGBotCallbackTail(TLWriter *w,uint32_t mid,const void *data,size_t n){return mid&&mid<=0x7fffffffu&&data&&n<=TGBOT_MAX_DATA&&tl_write_u32(w,mid)&&tl_write_bytes(w,data,n);}
#define TGBOT_SEARCH_ID 0x11f812d8u
static inline bool TGBotSearchWire(TLWriter *w,const char *query,uint32_t limit){return query&&query[0]&&strlen(query)<=256&&limit&&limit<=50&&tl_write_u32(w,TGBOT_SEARCH_ID)&&tl_write_string(w,query)&&tl_write_u32(w,limit);}
#endif
