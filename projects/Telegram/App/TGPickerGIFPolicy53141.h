#ifndef TG_PICKER_GIF_POLICY_53141_H
#define TG_PICKER_GIF_POLICY_53141_H
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <math.h>
#define TG41_MAX_FILE (16u*1024u*1024u)
#define TG41_DISK_MAX (64u*1024u*1024u)
#define TG41_MAX_FRAMES 16u
#define TG41_MAX_PIXEL 144u
#define TG41_MAX_PENDING 6u
#define TG42_WORKERS 2u
#define TG42_CHUNK (512u*1024u)
static inline bool TG41SizeOK(uint64_t size){return size>0&&size<=TG41_MAX_FILE;}
static inline double TG41PreviewDuration(double seconds){return isfinite(seconds)&&seconds>0?fmin(seconds,4.0):0;}
static inline unsigned TG41FrameCount(double seconds){double duration=TG41PreviewDuration(seconds);return duration>0?(unsigned)fmin(TG41_MAX_FRAMES,fmax(2,ceil(duration*8))):0;}
static inline double TG41SampleTime(double duration,unsigned count,unsigned index){return count&&index<count?TG41PreviewDuration(duration)*index/count:0;}
static inline uint64_t TG42ResumeOffset(uint64_t length,uint64_t expected){
    if(!TG41SizeOK(expected)||length>expected)return 0;
    return length==expected?length:length-length%TG42_CHUNK;
}
static inline bool TG42ChunkOK(uint64_t offset,uint64_t expected,size_t received){
    if(offset>=expected||!TG41SizeOK(expected))return false;
    uint64_t remain=expected-offset;return received==(remain<TG42_CHUNK?remain:TG42_CHUNK);
}
static inline unsigned TG42WorkerIndex(size_t a,size_t b){return a<=b?0:1;}
#endif
