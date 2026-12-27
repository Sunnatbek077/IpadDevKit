#include <assert.h>
#include <string.h>
#include <stdio.h>
#include "TGBotWire.h"
int main(void){
 uint8_t bytes[256],data[65]={0,255,128,42};TLWriter w;TLReader r;uint32_t v;const uint8_t *p;size_t n;
 tl_writer_init(&w,bytes,sizeof bytes);assert(TGBotCallbackHead(&w));
 /* inputPeerSelf fixture, only for byte-layout testing */
 assert(tl_write_u32(&w,0x7da07ec9u));assert(TGBotCallbackTail(&w,42,data,4));
 tl_reader_init(&r,bytes,w.offset);assert(tl_read_u32(&r,&v)&&v==0x9342ca07u);assert(tl_read_u32(&r,&v)&&v==1);assert(tl_read_u32(&r,&v)&&v==0x7da07ec9u);assert(tl_read_u32(&r,&v)&&v==42);assert(tl_read_bytes(&r,&p,&n)&&n==4&&!memcmp(p,data,4));assert(!tl_reader_remaining(&r));
 tl_writer_init(&w,bytes,sizeof bytes);assert(TGBotCallbackTail(&w,1,data,64));
 tl_writer_init(&w,bytes,sizeof bytes);assert(!TGBotCallbackTail(&w,1,data,65));assert(!TGBotCallbackTail(&w,0,data,1));assert(!TGBotCallbackTail(&w,0x80000000u,data,1));assert(!TGBotCallbackTail(&w,1,NULL,0));assert(TGBotCallbackTail(&w,1,data,0));
 tl_writer_init(&w,bytes,3);assert(!TGBotCallbackHead(&w));
 tl_writer_init(&w,bytes,sizeof bytes);assert(TGBotSearchWire(&w,"BotFather",40));
 tl_reader_init(&r,bytes,w.offset);assert(tl_read_u32(&r,&v)&&v==0x11f812d8u);assert(tl_read_bytes(&r,&p,&n)&&n==9&&!memcmp(p,"BotFather",9));assert(tl_read_u32(&r,&v)&&v==40);assert(!tl_reader_remaining(&r));
 tl_writer_init(&w,bytes,sizeof bytes);assert(!TGBotSearchWire(&w,"",40));assert(!TGBotSearchWire(&w,NULL,40));assert(!TGBotSearchWire(&w,"bot",51));assert(!TGBotSearchWire(&w,"bot",0));
 char tooLong[258];memset(tooLong,'a',257);tooLong[257]=0;assert(!TGBotSearchWire(&w,tooLong,40));
 tl_writer_init(&w,bytes,3);assert(!TGBotSearchWire(&w,"bot",40));puts("bot-wire-test: PASS (callback and discovery)");return 0;
}
