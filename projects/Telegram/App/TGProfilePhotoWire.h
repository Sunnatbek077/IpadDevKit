#ifndef TG_PROFILE_PHOTO_WIRE_H
#define TG_PROFILE_PHOTO_WIRE_H
#include "tl.h"
#define TG_PHOTO_PART 16384u
static inline bool TGPhotoWritePart(TLWriter *w,uint64_t id,uint32_t part,const void *p,size_t n){return id&&part<32&&p&&n&&n<=TG_PHOTO_PART&&tl_write_u32(w,0xb304a621u)&&tl_write_u64(w,id)&&tl_write_u32(w,part)&&tl_write_bytes(w,p,n);}
static inline bool TGPhotoWriteUpload(TLWriter *w,uint64_t id,uint32_t parts,const char *md5){return id&&parts&&parts<=32&&md5&&tl_write_u32(w,0x0388a3b5u)&&tl_write_u32(w,1)&&tl_write_u32(w,0xf52ff27fu)&&tl_write_u64(w,id)&&tl_write_u32(w,parts)&&tl_write_string(w,"profile.jpg")&&tl_write_string(w,md5);}
static inline bool TGPhotoWritePage(TLWriter *w,uint32_t offset,uint32_t limit){return offset<=0x7fffffffu&&limit>0&&limit<=5&& tl_write_u32(w,0x91cd32a8u)&&tl_write_u32(w,0xf7c1b13fu)&&tl_write_u32(w,offset)&&tl_write_u64(w,0)&&tl_write_u32(w,limit);}
static inline bool TGPhotoWriteList(TLWriter *w){return TGPhotoWritePage(w,0,1);}
static inline bool TGPhotoWriteDelete(TLWriter *w,uint64_t id,uint64_t hash,const void *ref,size_t n){return id&&hash&&ref&&n&&n<=4096&&tl_write_u32(w,0x87cf7f2fu)&&tl_write_vector(w,1)&&tl_write_u32(w,0x3bb3b94au)&&tl_write_u64(w,id)&&tl_write_u64(w,hash)&&tl_write_bytes(w,ref,n);}
static inline bool TGPhotoWriteMain(TLWriter *w,uint64_t id,uint64_t hash,const void *ref,size_t n){return id&&hash&&ref&&n&&n<=4096&&tl_write_u32(w,0x09e82039u)&&tl_write_u32(w,0)&&tl_write_u32(w,0x3bb3b94au)&&tl_write_u64(w,id)&&tl_write_u64(w,hash)&&tl_write_bytes(w,ref,n);}
#endif
