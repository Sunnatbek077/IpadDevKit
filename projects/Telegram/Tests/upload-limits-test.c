#include <assert.h>
#include <stdio.h>
#include <math.h>
#include "TGUploadWire.h"
#include "TGUploadCheckpoint.h"
static unsigned char chunk[TGU_PART_SIZE], body[TGU_PART_SIZE+64];
int main(void){
 TLWriter w;
 const uint64_t normal=(uint64_t)4000*TGU_PART_SIZE, premium=(uint64_t)8000*TGU_PART_SIZE;
 assert(TGU_MAX_FILE==premium && TGU_MAX_PARTS==8000 && premium<UINT32_MAX);
 assert(TGU_MAX_NATIVE_FILE==512ULL*1024*1024 && TGU_MAX_JOB==TGU_MAX_NATIVE_FILE);
 assert(normal==2097152000ULL && premium==4194304000ULL);
 assert(TGUValidatedPartLimit(3000.0,4000)==3000);
 assert(TGUValidatedPartLimit(9000.0,4000)==8000);
 assert(TGUValidatedPartLimit(-1,4000)==4000 && TGUValidatedPartLimit(0,4000)==4000);
 assert(TGUValidatedPartLimit(NAN,4000)==4000 && TGUValidatedPartLimit(INFINITY,4000)==4000);
 assert(TGUValidatedPartLimit(3000.5,4000)==4000 && TGUValidatedPartLimit(4294967296.0,4000)==4000);
 assert(TGUAccountPartLimit(3500,7500,false)==3500 && TGUAccountPartLimit(3500,7500,true)==7500);
 assert(TGUFilePartCount(0)==0 && TGUFilePartCount(1)==1);
 assert(TGUFilePartCount(512ULL*1024*1024)==1024 && TGUFilePartCount(1024ULL*1024*1024)==2048);
 assert(TGUFilePartCount(normal)==4000 && TGUFilePartCount(normal+1)==4001);
 assert(TGUFilePartCount(premium)==8000 && TGUFilePartCount(premium+1)==0 && TGUFilePartCount(UINT64_MAX)==0);
 assert(TGUFileFitsParts(normal,4000) && !TGUFileFitsParts(normal+1,4000));
 assert(TGUFileFitsParts(premium,8000) && !TGUFileFitsParts(premium,4000));
 assert(TGUCheckpointShapeValid(premium,8000,TGU_PART_SIZE));
 assert(!TGUCheckpointShapeValid(premium,7999,TGU_PART_SIZE));
 assert(TGUCheckpointPartBytes(premium,7999,TGU_PART_SIZE)==TGU_PART_SIZE);
 assert(TGUCheckpointPartBytes(premium,8000,TGU_PART_SIZE)==0);
 assert(TGUCheckpointPartBytes(normal+1,4000,TGU_PART_SIZE)==1);
 uint64_t last=(uint64_t)7999*TGU_PART_SIZE;
 assert(last>INT32_MAX && last+TGU_PART_SIZE==premium && (uint32_t)last==last);
 tl_writer_init(&w,body,sizeof(body));assert(TGUPart(&w,1,7999,8000,true,chunk,sizeof(chunk)));
 TLReader r;tl_reader_init(&r,body,w.offset);uint32_t kind,index,parts;uint64_t id;const uint8_t *data;size_t len;
 assert(tl_read_u32(&r,&kind)&&kind==0xde7b673du&&tl_read_u64(&r,&id)&&id==1&&tl_read_u32(&r,&index)&&index==7999&&tl_read_u32(&r,&parts)&&parts==8000&&tl_read_bytes(&r,&data,&len)&&len==sizeof(chunk)&&!tl_reader_remaining(&r));
 tl_writer_init(&w,body,sizeof(body));assert(!TGUPart(&w,1,8000,8001,true,chunk,sizeof(chunk)));
 tl_writer_init(&w,body,sizeof(body));assert(!TGUPart(&w,1,8000,8000,true,chunk,sizeof(chunk)));
 tl_writer_init(&w,body,sizeof(body));assert(!TGUPart(&w,1,0,8000,true,chunk,1));
 tl_writer_init(&w,body,sizeof(body));assert(TGUPart(&w,1,4000,4001,true,chunk,1));
 assert(TGUFitsQuota(premium,premium,TGU_MAX_OUTBOX));
 assert(TGU_MAX_OUTBOX>UINT32_MAX && !TGUFitsQuota(UINT64_MAX,1,TGU_MAX_OUTBOX));
 assert(!TGUFitsQuota(TGU_MAX_JOB,1,TGU_MAX_JOB));
 assert(TGUAlbumProgress(1048576,99*1048576ULL,99*1048576ULL,99*1048576ULL)==100*1048576ULL);
 assert(TGUAlbumProgress(0,TGU_MAX_JOB,TGU_MAX_JOB,TGU_MAX_JOB)==TGU_MAX_JOB);
 puts("dynamic upload limits, ARM32 boundaries, wire and checkpoint: PASS");return 0;
}
