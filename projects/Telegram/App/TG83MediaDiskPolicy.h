#ifndef TG83_MEDIA_DISK_POLICY_H
#define TG83_MEDIA_DISK_POLICY_H
#include <stdint.h>
typedef enum { TG83DiskPhoto, TG83DiskAvatar, TG83DiskAnimation, TG83DiskRaster, TG83DiskCount } TG83DiskKind;
// MiB ceilings: compact 192, balanced 256, original 368.
// The raster pool is device-wide; other pools are account-scoped.
static inline uint64_t TG83DiskLimit(int mode,TG83DiskKind kind) {
    static const unsigned mib[3][4]={{64,48,48,32},{96,64,56,40},{128,128,64,48}};
    if((unsigned)kind>=TG83DiskCount)return 0;
    if(mode<0||mode>2)mode=2;
    return (uint64_t)mib[mode][kind]*1024u*1024u;
}
static inline int TG83DiskFits(uint64_t total,uint64_t incoming,uint64_t cap) {
    return incoming<=cap && total<=cap-incoming;
}
#endif
