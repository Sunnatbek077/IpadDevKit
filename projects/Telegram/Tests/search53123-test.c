#include <assert.h>
#include <stdio.h>
#include "TGSearch53123Wire.h"
static uint32_t u32(TLReader *r){uint32_t v=0;assert(tl_read_u32(r,&v));return v;}
static void str(TLReader *r,const char *expected){const uint8_t *s;size_t n;assert(tl_read_bytes(r,&s,&n)&&n==strlen(expected)&&!memcmp(s,expected,n));}
static void request(bool links,uint32_t rate,uint32_t offset){
    uint8_t b[768];TLWriter w;TLReader r;tl_writer_init(&w,b,sizeof b);
    assert(TG23SearchHead(&w,"hello",links,rate));
    if(offset){assert(tl_write_u32(&w,0xdde8a54cu)&&tl_write_u64(&w,123)&&tl_write_u64(&w,456));}
    else assert(tl_write_u32(&w,0x7f3b18eau));
    assert(TG23SearchTail(&w,offset));tl_reader_init(&r,b,w.offset);
    assert(u32(&r)==0x4bc6589a&&u32(&r)==0);str(&r,"hello");
    assert(u32(&r)==(links?0x7ef0dd87u:0x57e2f66cu));
    assert(u32(&r)==0&&u32(&r)==0&&u32(&r)==rate);
    if(offset){uint64_t a=0,h=0;assert(u32(&r)==0xdde8a54cu&&tl_read_u64(&r,&a)&&tl_read_u64(&r,&h)&&a==123&&h==456);}
    else assert(u32(&r)==0x7f3b18ea);
    assert(u32(&r)==offset&&u32(&r)==30&&!tl_reader_remaining(&r));
}
int main(void){
    request(false,0,0);request(true,1720000000,654);
    uint8_t b[2080];TLWriter w;TLReader r;tl_writer_init(&w,b,sizeof b);
    assert(TG23PreviewWire(&w,"https://example.com"));tl_reader_init(&r,b,w.offset);
    assert(u32(&r)==0x570d6f6f&&u32(&r)==0);str(&r,"https://example.com");assert(!tl_reader_remaining(&r));
    tl_writer_init(&w,b,sizeof b);assert(!TG23SearchHead(&w,"",false,0)&&!w.offset);assert(!TG23SearchTail(&w,UINT32_MAX)&&!w.offset);
    char large[514];memset(large,'a',sizeof large);large[513]=0;assert(!TG23SearchHead(&w,large,false,0));
    tl_writer_init(&w,b,4);assert(!TG23PreviewWire(&w,"https://example.com"));
    assert(!TG23CursorProgress(1,2,true,1,2)&&TG23CursorProgress(1,2,false,1,2)&&TG23CursorProgress(1,2,true,2,2)&&!TG23CursorProgress(1,2,false,2,0));
    for(int i=0;i<16;i++)assert(TG33SendFlags(i&1,i&2,i&4,i&8)==(TG23SendFlags(i&1,i&2,i&4)|(i&8?32u:0u)));
    for(int i=0;i<8;i++)assert(TG23SendFlags(i&1,i&2,i&4)==((i&1?1u:0u)|(i&2?8u:0u)|(i&4?2u:0u)));
    puts("search53123-test PASS (global search cursor, links filter, preview request, no_webpage bit)");return 0;
}
