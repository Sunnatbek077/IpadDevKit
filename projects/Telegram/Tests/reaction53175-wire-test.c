#include "TGAdvancedWire.h"
#include <assert.h>
#include <stdio.h>
static void u32(TLReader *r,uint32_t want){uint32_t got=0;assert(tl_read_u32(r,&got)&&got==want);}
int main(void){
    uint8_t buf[64];TLWriter w;TLReader r;uint64_t result=0;
    const uint64_t id=UINT64_C(0xFEDCBA9876543210);
    tl_writer_init(&w,buf,sizeof(buf));assert(TGAReactionHead(&w));assert(TGACustomReactionTail(&w,123,id));
    tl_reader_init(&r,buf,w.offset);u32(&r,0xd30d78d4u);u32(&r,1);u32(&r,123);u32(&r,0x1cb5c415u);u32(&r,1);u32(&r,0x8935fc73u);assert(tl_read_u64(&r,&result)&&result==id);assert(!tl_reader_remaining(&r));
    tl_writer_init(&w,buf,sizeof(buf));assert(!TGACustomReactionTail(&w,123,0)&&w.offset==0);assert(!TGACustomReactionTail(&w,0,id)&&w.offset==0);
    assert(TGAReactionTail(&w,123,NULL,0));tl_reader_init(&r,buf,w.offset);u32(&r,123);u32(&r,0x1cb5c415u);u32(&r,0);assert(!tl_reader_remaining(&r));
    tl_writer_init(&w,buf,sizeof(buf));assert(TGAReactionTail(&w,123,"x",1));tl_reader_init(&r,buf,w.offset);u32(&r,123);u32(&r,0x1cb5c415u);u32(&r,1);u32(&r,0x1b2286b8u);const uint8_t *b=NULL;size_t n=0;assert(tl_read_bytes(&r,&b,&n)&&n==1&&b[0]=='x');assert(!tl_reader_remaining(&r));
    puts("reaction53175-wire-test PASS (exact 64-bit custom ID, standard, empty removal, zero rejection)");
}
