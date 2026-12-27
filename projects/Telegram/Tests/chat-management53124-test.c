#include <assert.h>
#include <stdio.h>
#include "TGChatManagementWire53119.h"
static uint32_t u32(TLReader *r){uint32_t v=0;assert(tl_read_u32(r,&v));return v;}
static uint64_t u64(TLReader *r){uint64_t v=0;assert(tl_read_u64(r,&v));return v;}
int main(void){
    uint8_t b[128];TLWriter w;TLReader r;
    for(unsigned revoke=0;revoke<2;revoke++){
        tl_writer_init(&w,b,sizeof b);assert(TG24DeleteHead(&w,revoke));
        tl_reader_init(&r,b,w.offset);assert(u32(&r)==0xb08f922a&&u32(&r)==(revoke?2u:0u)&&!tl_reader_remaining(&r));
    }
    tl_writer_init(&w,b,sizeof b);assert(TGCMClearHead(&w,false));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0xb08f922a&&u32(&r)==1);
    tl_writer_init(&w,b,sizeof b);assert(TG24BasicLeave(&w,0x123456789ULL));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0xa2185cab&&u32(&r)==0&&u64(&r)==0x123456789ULL&&u32(&r)==0xf7c1b13f&&!tl_reader_remaining(&r));
    tl_writer_init(&w,b,sizeof b);assert(TG24BasicDelete(&w,77));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0x5bd0ee50&&u64(&r)==77&&!tl_reader_remaining(&r));
    for(unsigned destroy=0;destroy<2;destroy++){
        tl_writer_init(&w,b,sizeof b);assert(TG24ChannelAction(&w,destroy,55,0x123456789ULL));tl_reader_init(&r,b,w.offset);
        assert(u32(&r)==(destroy?0xc0111fe3u:0xf836aa95u)&&u32(&r)==0xf35aec28&&u64(&r)==55&&u64(&r)==0x123456789ULL&&!tl_reader_remaining(&r));
    }
    tl_writer_init(&w,b,sizeof b);assert(TG24RemoveBasicHead(&w,123)&&TGCMInputUser(&w,456,789));tl_reader_init(&r,b,w.offset);
    assert(u32(&r)==0xa2185cab&&u32(&r)==0&&u64(&r)==123&&u32(&r)==0xf21158c6&&u64(&r)==456&&u64(&r)==789&&!tl_reader_remaining(&r));
    tl_writer_init(&w,b,sizeof b);assert(TG24BanRights(&w));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0x9f120418&&u32(&r)==1&&u32(&r)==0&&!tl_reader_remaining(&r));
    assert(TG24GroupAllowed(false,true,false,false,false));assert(TG24GroupAllowed(false,true,true,false,true));
    assert(!TG24GroupAllowed(false,true,true,false,false));assert(!TG24GroupAllowed(false,true,false,false,true));assert(!TG24GroupAllowed(true,true,true,false,true));
    assert(!TG24GroupAllowed(false,false,true,false,true));assert(!TG24GroupAllowed(false,true,true,true,true));
    tl_writer_init(&w,b,sizeof b);assert(!TG24BasicLeave(&w,0)&&!TG24BasicDelete(&w,0));tl_writer_init(&w,b,3);assert(!TG24DeleteHead(&w,true));
    puts("chat-management53124-test PASS (delete flags, group leave/delete, member removal, ownership gate)");return 0;
}
