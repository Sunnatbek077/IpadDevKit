#ifndef TG_STICKER_PACK_WIRE_H
#define TG_STICKER_PACK_WIRE_H
#include "tl.h"
#include "TGUploadWire.h"
static inline bool TGSPAll(TLWriter *w){return tl_write_u32(w,0xb8a0a1a8u)&&tl_write_u64(w,0);}
static inline bool TGSPSetID(TLWriter *w,uint64_t id,uint64_t hash){return id&&tl_write_u32(w,0x9de7a269u)&&tl_write_u64(w,id)&&tl_write_u64(w,hash);}
static inline bool TGSPSetName(TLWriter *w,const char *name){return name&&*name&&tl_write_u32(w,0x861cc8a0u)&&tl_write_string(w,name);}
static inline bool TGSPGetHead(TLWriter *w){return tl_write_u32(w,0xc8a0ec74u);}
static inline bool TGSPGetTail(TLWriter *w){return tl_write_u32(w,0);}
static inline bool TGSPManageHead(TLWriter *w,bool install){return tl_write_u32(w,install?0xc78fe460u:0xf96e55deu);}
static inline bool TGSPManageTail(TLWriter *w,bool install){return !install||tl_write_u32(w,0xbc799737u);}
static inline bool TGSPSendHead(TLWriter *w,uint32_t reply){return tl_write_u32(w,0x0330e77fu)&&tl_write_u32(w,reply?1:0);}
static inline bool TGSPSendTailThread(TLWriter *w,uint32_t reply,uint32_t top,uint64_t id,uint64_t hash,const void *ref,size_t n,uint64_t random){
    if(!id||!ref||!n||n>4096||!random)return false;
    if(!TGUReply(w,reply,top))return false;
    return tl_write_u32(w,0xa8763ab5u)&&tl_write_u32(w,0)&&tl_write_u32(w,0x1abfb575u)&&tl_write_u64(w,id)&&tl_write_u64(w,hash)&&tl_write_bytes(w,ref,n)&&tl_write_string(w,"")&&tl_write_u64(w,random);
}
static inline bool TGSPSendTail(TLWriter *w,uint32_t reply,uint64_t id,uint64_t hash,const void *ref,size_t n,uint64_t random){return TGSPSendTailThread(w,reply,0,id,hash,ref,n,random);}
#endif
