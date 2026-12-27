#ifndef TG_UPLOAD_CHECKPOINT_H
#define TG_UPLOAD_CHECKPOINT_H
#include <stdint.h>
#include <stdbool.h>
#include <math.h>
static inline bool TGUCheckpointAgeValid(double created,double now){return isfinite(created)&&isfinite(now)&&created>0&&now>=created&&now-created<1800.0;}
static inline uint64_t TGUCheckpointPartBytes(uint64_t total,uint64_t index,uint64_t chunk){if(!chunk||!total||index>(total-1)/chunk)return 0;uint64_t left=total-index*chunk;return left<chunk?left:chunk;}
static inline bool TGUCheckpointShapeValid(uint64_t total,uint64_t parts,uint64_t chunk){return total&&chunk&&parts==1+(total-1)/chunk;}
#endif
