#include <assert.h>
#include <stdio.h>
#include "TGUploadWire.h"
static void check(bool doc, uint32_t reply, uint32_t top) {
 uint8_t buf[256], ref[]={1,2,3}; TLWriter w; TLReader r; uint32_t n; uint64_t v; const void *unused=0; (void)unused;
 const uint8_t *bytes; size_t len;
 tl_writer_init(&w,buf,sizeof(buf));
 assert(TGUReferencedTail(&w,reply,top,doc,11,22,ref,sizeof(ref),"abc",3,33));
 tl_reader_init(&r,buf,w.offset);
 if(reply){assert(tl_read_u32(&r,&n)&&n==1003796418u);assert(tl_read_u32(&r,&n)&&n==(top?1u:0u));assert(tl_read_u32(&r,&n)&&n==reply);if(top)assert(tl_read_u32(&r,&n)&&n==top);}
 assert(tl_read_u32(&r,&n)&&n==(doc?(uint32_t)-1468646731:(uint32_t)-475053004));
 assert(tl_read_u32(&r,&n)&&n==0);assert(tl_read_u32(&r,&n)&&n==(doc?448771445u:1001634122u));
 assert(tl_read_u64(&r,&v)&&v==11);assert(tl_read_u64(&r,&v)&&v==22);
 assert(tl_read_bytes(&r,&bytes,&len)&&len==3&&!memcmp(bytes,ref,3));
 assert(tl_read_bytes(&r,&bytes,&len)&&len==3&&!memcmp(bytes,"abc",3));
 assert(tl_read_u64(&r,&v)&&v==33&&!tl_reader_remaining(&r));
}
static void fetch(bool channel){
 uint8_t b[64]; TLWriter w; TLReader r; uint32_t n; uint64_t v;
 tl_writer_init(&w,b,sizeof(b)); assert(TGUReferenceFetchWire(&w,channel,123,456,789));
 tl_reader_init(&r,b,w.offset); assert(tl_read_u32(&r,&n)&&n==(channel?(uint32_t)-1383294429:1673946374u));
 if(channel){assert(tl_read_u32(&r,&n)&&n==(uint32_t)-212145112);assert(tl_read_u64(&r,&v)&&v==123);assert(tl_read_u64(&r,&v)&&v==456);}
 assert(tl_read_u32(&r,&n)&&n==0x1cb5c415);assert(tl_read_u32(&r,&n)&&n==1);assert(tl_read_u32(&r,&n)&&n==(uint32_t)-1502174430);assert(tl_read_u32(&r,&n)&&n==789&&!tl_reader_remaining(&r));
 tl_writer_init(&w,b,sizeof(b));assert(!TGUReferenceFetchWire(&w,true,123,0,789));assert(!TGUReferenceFetchWire(&w,false,123,0,0));assert(!TGUReferenceFetchWire(&w,false,0,0,789));
 tl_writer_init(&w,b,3);assert(!TGUReferenceFetchWire(&w,channel,123,456,789));
}
int main(void){fetch(false);fetch(true);check(false,0,0);check(true,0,0);check(true,123,456);uint8_t b[64],ref[]={1};TLWriter w;tl_writer_init(&w,b,sizeof(b));assert(!TGUReferencedTail(&w,0,0,true,0,2,ref,1,"",0,3));tl_writer_init(&w,b,sizeof(b));assert(!TGUReferencedTail(&w,0,1,true,1,2,ref,1,"",0,3));tl_writer_init(&w,b,sizeof(b));assert(!TGUReferencedTail(&w,0,0,true,1,2,ref,0,"",0,3));puts("media-reference-wire: PASS");return 0;}
