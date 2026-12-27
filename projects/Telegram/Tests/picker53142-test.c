#include "TGPickerGIFPolicy53141.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 assert(TG41SizeOK(4u*1024*1024+1)&&TG41SizeOK(16u*1024*1024)&&!TG41SizeOK(16u*1024*1024+1));
 assert(TG41_MAX_PENDING==6&&TG42_WORKERS==2);
 assert(TG42WorkerIndex(0,0)==0&&TG42WorkerIndex(1,0)==1&&TG42WorkerIndex(1,2)==0);
 assert(TG42ResumeOffset(TG42_CHUNK+123,3*TG42_CHUNK)==TG42_CHUNK);
 assert(TG42ResumeOffset(3*TG42_CHUNK,3*TG42_CHUNK)==3*TG42_CHUNK);
 assert(TG42ResumeOffset(3*TG42_CHUNK+1,3*TG42_CHUNK)==0);
 assert(TG42ResumeOffset(123,0)==0&&TG42ResumeOffset(123,99)==0);
 assert(TG42ChunkOK(0,TG42_CHUNK+15,TG42_CHUNK)&&TG42ChunkOK(TG42_CHUNK,TG42_CHUNK+15,15));
 assert(!TG42ChunkOK(0,TG42_CHUNK+15,15)&&!TG42ChunkOK(TG42_CHUNK,TG42_CHUNK,0));
 puts("picker53142-test PASS (16 MiB eligibility, worker balance, resumable chunk boundaries)");return 0;
}
