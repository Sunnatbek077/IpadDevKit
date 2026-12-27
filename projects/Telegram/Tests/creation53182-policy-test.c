#include "TG82CreationPolicy.h"
#include "TG82PhotoWire.h"
#include <assert.h>
#include <string.h>
#include <stdio.h>
int main(void){
    assert(TG82UsernameValid("Test_123",8));
    assert(TG82UsernameValid("Abcde",5));
    assert(!TG82UsernameValid("abc",3));
    assert(!TG82UsernameValid("0abcde",6));
    assert(!TG82UsernameValid("abc d",5));
    assert(!TG82UsernameValid("abcde_",6));
    assert(!TG82UsernameValid(NULL,5));
    assert(!TG82UsernameValid("abcdefghijklmnopqrstuvwxyz1234567",33));
    unsigned char bytes[128],part[]={1,2,3,4};TLWriter w;tl_writer_init(&w,bytes,sizeof(bytes));
    assert(TG82WritePhotoPart(&w,0xfedcba9876543210ULL,3,part,sizeof(part)));
    TLReader r;tl_reader_init(&r,bytes,w.offset);uint32_t method=0,index=0;uint64_t id=0;const uint8_t *payload=NULL;size_t len=0;
    assert(tl_read_u32(&r,&method)&&method==0xb304a621u);
    assert(tl_read_u64(&r,&id)&&id==0xfedcba9876543210ULL);
    assert(tl_read_u32(&r,&index)&&index==3);
    assert(tl_read_bytes(&r,&payload,&len)&&len==sizeof(part)&&memcmp(payload,part,len)==0);
    assert(!tl_reader_remaining(&r));
    tl_writer_init(&w,bytes,sizeof(bytes));assert(!TG82WritePhotoPart(&w,1,TG82_PHOTO_MAX_PARTS,part,sizeof(part)));
    assert(!TG82WritePhotoPart(&w,0,0,part,sizeof(part)));
    puts("creation53182-policy-test PASS (username policy, exact upload.saveFilePart wire, part bounds)");
    return 0;
}
