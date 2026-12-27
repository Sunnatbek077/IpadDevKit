#include <assert.h>
#include <stdio.h>
#include "TGChatManagementWire53119.h"
static uint32_t u32(TLReader *r){uint32_t x=0;assert(tl_read_u32(r,&x));return x;}
static uint64_t u64(TLReader *r){uint64_t x=0;assert(tl_read_u64(r,&x));return x;}
int main(void){
 uint8_t b[512];TLWriter w;TLReader r;
 tl_writer_init(&w,b,sizeof b);assert(TGCMFolderHead(&w));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0x6847d0ab&&u32(&r)==TL_VECTOR_ID&&u32(&r)==1&&u32(&r)==0xfbd2c296&&!tl_reader_remaining(&r));
 tl_writer_init(&w,b,sizeof b);assert(TGCMDialogHead(&w,TGCM_PIN,1));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0xa731e257&&u32(&r)==1&&u32(&r)==0xfcaafeb7);
 tl_writer_init(&w,b,sizeof b);assert(TGCMDialogHead(&w,TGCM_UNREAD,0));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0x8c5006f8&&u32(&r)==0&&u32(&r)==0xfcaafeb7);
 tl_writer_init(&w,b,sizeof b);assert(TGCMClearHead(&w,0));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0xb08f922a&&u32(&r)==1);
 tl_writer_init(&w,b,sizeof b);assert(TGCMClearHead(&w,1));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0x9baa9647&&u32(&r)==0);
 tl_writer_init(&w,b,sizeof b);assert(TGCMReorderHead(&w,1,2));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0x3b1adf37&&u32(&r)==0&&u32(&r)==1&&u32(&r)==TL_VECTOR_ID&&u32(&r)==2);
 tl_writer_init(&w,b,sizeof b);assert(!TGCMReorderHead(&w,2,1)&&!TGCMReorderHead(&w,0,0)&&!TGCMReorderHead(&w,0,257));assert(!w.offset);
 tl_writer_init(&w,b,sizeof b);assert(TGCMInputUser(&w,0x1122334455667788ULL,0x8877665544332211ULL));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0xf21158c6&&u64(&r)==0x1122334455667788ULL&&u64(&r)==0x8877665544332211ULL);
 tl_writer_init(&w,b,sizeof b);assert(TGCMInputChannel(&w,1,2));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0xf35aec28&&u64(&r)==1&&u64(&r)==2);
 tl_writer_init(&w,b,sizeof b);assert(TGCMImport(&w,"+998123456789","Test","User"));tl_reader_init(&r,b,w.offset);assert(u32(&r)==0x2c800be5&&u32(&r)==TL_VECTOR_ID&&u32(&r)==1&&u32(&r)==0x6a1dc4be&&u32(&r)==0&&u64(&r)==1);const uint8_t *s;size_t n;assert(tl_read_bytes(&r,&s,&n)&&n==13);assert(tl_read_bytes(&r,&s,&n)&&n==4);assert(tl_read_bytes(&r,&s,&n)&&n==4&&!tl_reader_remaining(&r));
 tl_writer_init(&w,b,3);assert(!TGCMClearHead(&w,0));puts("chat-management53119-test PASS");return 0;
}
