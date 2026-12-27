#ifndef TG_TRANSFER_POLICY_H
#define TG_TRANSFER_POLICY_H
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
static inline bool TGTransferNativeContainer(const char *ext){return ext&&(!strcmp(ext,"mp4")||!strcmp(ext,"m4v")||!strcmp(ext,"mov"));}
// Lowercase extensions; do not treat audio-only MP4 containers as video by MIME.
static inline bool TGTransferVideoExtension(const char *ext){return TGTransferNativeContainer(ext)||(ext&&(!strcmp(ext,"mkv")||!strcmp(ext,"webm")||!strcmp(ext,"avi")||!strcmp(ext,"mpeg")||!strcmp(ext,"mpg")||!strcmp(ext,"3gp")||!strcmp(ext,"ts")||!strcmp(ext,"m2ts")||!strcmp(ext,"3g2")||!strcmp(ext,"wmv")||!strcmp(ext,"flv")||!strcmp(ext,"mts")||!strcmp(ext,"vob")||!strcmp(ext,"ogv")));}
static inline bool TGTransferLimitError(const char *error){return error&&(!strcmp(error,"LIMIT_INVALID")||!strcmp(error,"OFFSET_INVALID"));}
static inline uint64_t TGTransferResumeOffset(uint64_t resume,uint64_t total,bool parallel){
    if(resume>total)return 0;
    uint64_t chunk=(parallel&&total>=8ull*512*1024)?512ull*1024:32768ull;
    return resume-resume%chunk;
}
#endif
