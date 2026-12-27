#include <assert.h>
#include <stdio.h>
#include "TGCallHistoryWire53122.h"
static uint32_t u32(TLReader *r){uint32_t x=0;assert(tl_read_u32(r,&x));return x;}
static void request(bool missed,uint32_t offset){
    uint8_t b[80];TLWriter w;TLReader r;tl_writer_init(&w,b,sizeof b);
    assert(TGCallHistoryRequest(&w,missed,offset));tl_reader_init(&r,b,w.offset);
    assert(u32(&r)==0x29ee847a&&u32(&r)==0&&u32(&r)==0x7f3b18ea);
    const uint8_t *q;size_t len;assert(tl_read_bytes(&r,&q,&len)&&!len);
    assert(u32(&r)==0x80c99768&&u32(&r)==(missed?1:0));
    assert(u32(&r)==0&&u32(&r)==0&&u32(&r)==offset&&u32(&r)==0);
    assert(u32(&r)==50&&u32(&r)==0&&u32(&r)==0);
    uint64_t hash=1;assert(tl_read_u64(&r,&hash)&&hash==0&&!tl_reader_remaining(&r));
}
int main(void){
    request(false,0);request(true,12345);
    uint8_t b[4];TLWriter w;tl_writer_init(&w,b,sizeof b);assert(!TGCallHistoryRequest(&w,false,0));
    tl_writer_init(&w,b,sizeof b);assert(!TGCallHistoryRequest(&w,false,UINT32_MAX)&&w.offset==0);
    assert(TGCallHistoryNext(0,500,50,150,50,true));
    assert(TGCallHistoryNext(500,450,10,150,60,true));
    assert(!TGCallHistoryNext(500,500,50,150,100,true));
    assert(!TGCallHistoryNext(500,501,50,150,100,true));
    assert(!TGCallHistoryNext(500,0,0,150,100,true));
    assert(!TGCallHistoryNext(500,450,10,110,110,true));
    assert(!TGCallHistoryNext(500,450,50,1000,500,true));
    puts("call-history53122-test PASS (wire order, missed flag, paging and bounds)");return 0;
}
