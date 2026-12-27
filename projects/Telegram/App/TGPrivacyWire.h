#ifndef TG_PRIVACY_WIRE_H
#define TG_PRIVACY_WIRE_H
#include "tl.h"
static const uint32_t TGPrivacyKeys[]={0x0352dafau,0x4f96cb18u,0x5719baccu,0xa4dd4c08u,0xfabadc5fu,0xbdfb0426u,0xd1219bddu};
static const uint32_t TGPrivacyRules[]={0x184b35ceu,0x0d09e07bu,0xd66b66c9u};
static inline size_t TGPrivacyEncode(uint8_t *buf,size_t cap,unsigned key,int rule){
 if(!buf||key>=sizeof(TGPrivacyKeys)/sizeof(*TGPrivacyKeys)||rule < -1||rule>2)return 0;
 TLWriter w;tl_writer_init(&w,buf,cap);
 if(!tl_write_u32(&w,rule<0?0xdadbc950u:0xc9f81ce8u)||!tl_write_u32(&w,TGPrivacyKeys[key]))return 0;
 if(rule>=0&&(!tl_write_vector(&w,1)||!tl_write_u32(&w,TGPrivacyRules[rule])))return 0;
 return w.offset;
}
#endif
