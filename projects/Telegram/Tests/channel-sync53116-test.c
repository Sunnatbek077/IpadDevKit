#include "TGChannelSync53116.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
int main(void){
    uint8_t bytes[40];TLWriter w;tl_writer_init(&w,bytes,sizeof(bytes));
    assert(TGChannelDifferenceWrite(&w,UINT64_C(0x0102030405060708),UINT64_C(0xfedcba9876543210),123,50));
    const uint8_t expected[]={0x78,0x3d,0x17,0x03,0,0,0,0,0x28,0xec,0x5a,0xf3,8,7,6,5,4,3,2,1,0x10,0x32,0x54,0x76,0x98,0xba,0xdc,0xfe,0xe7,0x2e,0xd4,0x94,123,0,0,0,50,0,0,0};
    // IDs also checked against the pinned schema by the Python test.
    assert(w.offset==sizeof(expected));
    assert(memcmp(bytes,expected,sizeof(expected))==0);
    tl_writer_init(&w,bytes,39);assert(!TGChannelDifferenceWrite(&w,1,2,3,50));
    tl_writer_init(&w,bytes,sizeof(bytes));
    assert(!TGChannelDifferenceWrite(&w,0,2,3,50));
    assert(!TGChannelDifferenceWrite(&w,1,0,3,50));
    assert(!TGChannelDifferenceWrite(&w,1,2,0,50));
    assert(!TGChannelDifferenceWrite(&w,1,2,3,101));
    assert(TGChannelPTSValid(10,10,true));
    assert(!TGChannelPTSValid(10,10,false));
    assert(TGChannelPTSValid(10,11,false));
    assert(!TGChannelPTSValid(10,9,true));
    assert(!TGChannelPTSValid(10,UINT32_MAX,true));
    assert(TGChannelDelay(false,100)==0);
    assert(TGChannelDelay(true,0)==1);
    assert(TGChannelDelay(true,31)==31);
    assert(TGChannelDelay(true,UINT32_MAX)==3600);
    puts("channel-sync53116-test PASS (wire, cursor progress, timeout, bounds)");
}
