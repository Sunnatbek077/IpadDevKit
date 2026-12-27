#ifndef TG28_POLICY_H
#define TG28_POLICY_H
#include <stdbool.h>
#include <stddef.h>
// Do not replace a local draft unless it is empty, previously synced,
// or byte-for-byte equivalent to the new supported server draft.
static inline bool TG28DraftMayApply(bool empty,bool matchesSynced,bool matchesRemote,bool busy){
    return !busy&&(empty||matchesSynced||matchesRemote);
}
static inline bool TG28FolderMayCreate(size_t nameLength,unsigned categories,size_t explicitPeers){
    return nameLength>0&&nameLength<=12&&(categories&~31u)==0u&&(categories||explicitPeers);
}
static inline bool TG28FrameNeedsAttention(double fps,double worstMs){
    return fps<55.0||worstMs>25.0;
}
#endif
