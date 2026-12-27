#ifndef TG80_MEDIA_BUDGET_H
#define TG80_MEDIA_BUDGET_H
#include <stddef.h>
typedef enum { TG80Photo=0,TG80Avatar,TG80VideoFrames,TG80TGSFrames,TG80ReactionPoster,TG80CacheCount } TG80CacheKind;
static inline size_t TG80MediaLimit(TG80CacheKind kind,int pressure){
    const unsigned normal[]={12,8,8,32,4},low[]={8,6,6,20,4};
    if((unsigned)kind>=TG80CacheCount)return 0;
    return (size_t)(pressure?low[kind]:normal[kind])*1024*1024;
}
static inline size_t TG80MediaCount(TG80CacheKind kind){
    const unsigned counts[]={80,256,22,12,256};
    return (unsigned)kind<TG80CacheCount?counts[kind]:0;
}
#endif
