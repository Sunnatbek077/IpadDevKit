#include "TGPickerGIFPolicy53141.h"
#include "TGStickerPackWire.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
int main(void){
 assert(!TG41SizeOK(0)&&TG41SizeOK(1)&&TG41SizeOK(TG41_MAX_FILE)&&!TG41SizeOK(TG41_MAX_FILE+1));
 assert(TG41FrameCount(0)==0&&TG41FrameCount(NAN)==0&&TG41FrameCount(.1)==2&&TG41FrameCount(1)==8&&TG41FrameCount(10)==16);
 assert(TG41PreviewDuration(10)==4&&TG41SampleTime(4,16,15)==3.75&&TG41SampleTime(4,16,16)==0);
 uint8_t buf[128];TLWriter w;TLReader r;uint32_t id;uint64_t a,b;
 tl_writer_init(&w,buf,sizeof(buf));assert(TGSPManageHead(&w,true)&&TGSPSetID(&w,42,99)&&TGSPManageTail(&w,true));
 tl_reader_init(&r,buf,w.offset);assert(tl_read_u32(&r,&id)&&id==0xc78fe460u);assert(tl_read_u32(&r,&id)&&id==0x9de7a269u);assert(tl_read_u64(&r,&a)&&a==42&&tl_read_u64(&r,&b)&&b==99);assert(tl_read_u32(&r,&id)&&id==0xbc799737u&&tl_reader_remaining(&r)==0);
 tl_writer_init(&w,buf,sizeof(buf));assert(TGSPGetHead(&w)&&TGSPSetName(&w,"ExamplePack")&&TGSPGetTail(&w));
 tl_reader_init(&r,buf,w.offset);assert(tl_read_u32(&r,&id)&&id==0xc8a0ec74u&&tl_read_u32(&r,&id)&&id==0x861cc8a0u);
 const uint8_t *p;size_t n;assert(tl_read_bytes(&r,&p,&n)&&n==11&&!memcmp(p,"ExamplePack",11));assert(tl_read_u32(&r,&id)&&id==0&&tl_reader_remaining(&r)==0);
 puts("picker53141-test PASS (GIF sizing/sampling, install and resolve wire bytes)");return 0;
}
