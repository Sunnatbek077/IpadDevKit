#ifndef TG_DOWNLOAD_LEDGER_H
#define TG_DOWNLOAD_LEDGER_H
/* Private POSIX download ledger. No network or Telegram keys. */
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#include <string.h>
#include <errno.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdio.h>
#include <sys/stat.h>
#include <limits.h>
#define TGDL_CHUNK (512u*1024u)
#define TGDL_SLOTS 32u
#define TGDL_WINDOW ((uint64_t)TGDL_CHUNK*TGDL_SLOTS)
typedef char TGDLRequires64BitOffT[(sizeof(off_t)>=8)?1:-1];
typedef struct { uint64_t prefix, expected; uint32_t slots[TGDL_SLOTS]; unsigned ready; } TGDLWindow;
static inline void tgdl_init(TGDLWindow *w,uint64_t prefix,uint64_t expected){memset(w,0,sizeof(*w));w->prefix=prefix;w->expected=expected;}
static inline bool tgdl_valid(const TGDLWindow *w,uint64_t at,size_t len){
    if(at<w->prefix||at>=w->expected||at%TGDL_CHUNK||at-w->prefix>=TGDL_WINDOW)return false;
    uint64_t left=w->expected-at;size_t need=left<TGDL_CHUNK?(size_t)left:TGDL_CHUNK;
    return len==need && w->slots[(at/TGDL_CHUNK)%TGDL_SLOTS]==0;
}
static inline bool tgdl_mark(TGDLWindow *w,uint64_t at,size_t len){
    if(!tgdl_valid(w,at,len))return false;
    w->slots[(at/TGDL_CHUNK)%TGDL_SLOTS]=(uint32_t)len;w->ready++;
    while(w->prefix<w->expected){size_t i=(size_t)((w->prefix/TGDL_CHUNK)%TGDL_SLOTS);uint32_t n=w->slots[i];if(!n)break;w->slots[i]=0;w->ready--;w->prefix+=n;}
    return true;
}
static inline bool tgdl_pwrite(int fd,const void *data,size_t len,uint64_t at){
    if(at>(uint64_t)INT64_MAX||len>(uint64_t)INT64_MAX-at)return false;
    const unsigned char *p=(const unsigned char *)data;
    while(len){ssize_t n=pwrite(fd,p,len,(off_t)at);if(n<0&&errno==EINTR)continue;if(n<=0)return false;p+=n;at+=(uint64_t)n;len-=(size_t)n;}return true;
}
static inline bool tgdl_sync(int fd){int rc;do{rc=fsync(fd);}while(rc<0&&errno==EINTR);return rc==0;}
static inline void tgdl_pack64(unsigned char *p,uint64_t v){for(unsigned i=0;i<8;i++)p[i]=(unsigned char)(v>>(8u*i));}
static inline uint64_t tgdl_unpack64(const unsigned char *p){uint64_t v=0;for(unsigned i=0;i<8;i++)v|=(uint64_t)p[i]<<(8u*i);return v;}
/* Before any out-of-order write, publish a conservative contiguous prefix.
 * fsync data before checkpoint publication. Atomic rename protects process-death
 * recovery; this is not a claim of full hardware power-loss durability. */
static inline bool tgdl_checkpoint(int fd,const char *path,const char *tmp,uint64_t prefix,uint64_t expected){
    if(prefix>expected||!tgdl_sync(fd))return false;
    unsigned char rec[24];memcpy(rec,"TGDL0001",8);tgdl_pack64(rec+8,prefix);tgdl_pack64(rec+16,expected);
    int j=open(tmp,O_WRONLY|O_CREAT|O_TRUNC,0600);if(j<0)return false;
    bool ok=tgdl_pwrite(j,rec,sizeof(rec),0)&&tgdl_sync(j);if(close(j)<0)ok=false;
    if(ok)ok=rename(tmp,path)==0;
    if(!ok)unlink(tmp);
    return ok;
}
/* Missing ledger means old contiguous-only file. Invalid/unreadable ledger
 * means do not trust the speculative file length. */
static inline uint64_t tgdl_resume(const char *path,uint64_t actual,uint64_t expected){
    int fd=open(path,O_RDONLY);if(fd<0)return errno==ENOENT?(actual<=expected?actual:0):0;
    unsigned char rec[25];size_t n=0;while(n<sizeof(rec)){ssize_t r=read(fd,rec+n,sizeof(rec)-n);if(r<0&&errno==EINTR)continue;if(r<0){n=0;break;}if(!r)break;n+=(size_t)r;}close(fd);
    if(n!=24||memcmp(rec,"TGDL0001",8)||tgdl_unpack64(rec+16)!=expected)return 0;
    uint64_t prefix=tgdl_unpack64(rec+8);return prefix<=actual&&prefix<=expected?prefix:0;
}
/* Revert speculative tail before removing journal. File position is restored
 * for the proven sequential fallback. A failure leaves the journal in place. */
static inline bool tgdl_seal(int fd,const char *path,uint64_t prefix){
    if(prefix>(uint64_t)INT64_MAX||ftruncate(fd,(off_t)prefix)<0||lseek(fd,(off_t)prefix,SEEK_SET)<0||!tgdl_sync(fd))return false;
    if(unlink(path)<0&&errno!=ENOENT)return false;
    return true;
}
#endif
