#include <assert.h>
#include <stdio.h>
#include "TGAdvancedMessagingWire.h"
int main(void){
    assert(TG89ScheduleFlags(0,false,false)==1024);
    assert(TG89ScheduleFlags(123,true,true)==1035);
    uint8_t buf[128];TLWriter w;TLReader r;uint32_t u;uint64_t q;const uint8_t *p;size_t n;
    tl_writer_init(&w,buf,sizeof(buf));assert(TG89ScheduleReply(&w,0)&&w.offset==0);
    assert(!TG89ScheduleReply(&w,0x80000000u)&&w.offset==0);
    assert(TG89ScheduleReply(&w,123));assert(TG89ScheduleText(&w,"hello",42));assert(tl_write_u32(&w,1797260300u));
    tl_reader_init(&r,buf,w.offset);
    assert(tl_read_u32(&r,&u)&&u==0x3bd4b7c2u);assert(tl_read_u32(&r,&u)&&u==0);assert(tl_read_u32(&r,&u)&&u==123);
    assert(tl_read_bytes(&r,&p,&n)&&n==5&&!memcmp(p,"hello",5));assert(tl_read_u64(&r,&q)&&q==42);assert(tl_read_u32(&r,&u)&&u==1797260300u);assert(!tl_reader_remaining(&r));
    puts("gui53189-wire-test PASS (schedule flags, exact reply constructor, text, nonce and date order)");
}
