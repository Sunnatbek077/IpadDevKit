#ifndef TG_UPLOAD_WIRE_H
#define TG_UPLOAD_WIRE_H
#include "tl.h"
#include <string.h>
// Layer 225: fetch one original message to renew its media reference.
static inline bool TGUReferenceFetchWire(TLWriter *w,bool channel,uint64_t peer,uint64_t hash,uint32_t mid){
    return peer&&mid&&(!channel||hash)&&tl_write_u32(w,channel?(uint32_t)-1383294429:1673946374u)&&(!channel||(tl_write_u32(w,(uint32_t)-212145112)&&tl_write_u64(w,peer)&&tl_write_u64(w,hash)))&&tl_write_vector(w,1)&&tl_write_u32(w,(uint32_t)-1502174430)&&tl_write_u32(w,mid);
}
#define TGU_PART_SIZE (512u*1024u)
#define TGU_MAX_PHOTO (2u*1024u*1024u)
// Telegram appConfig defaults; local ceiling keeps the existing ARM32 UI ABI safe.
#define TGU_DEFAULT_PARTS 4000u
#define TGU_PREMIUM_PARTS 8000u
#define TGU_MAX_PARTS TGU_PREMIUM_PARTS
#define TGU_MAX_FILE ((uint64_t)TGU_MAX_PARTS*TGU_PART_SIZE)
#define TGU_MAX_NATIVE_FILE (512ULL*1024*1024)
#define TGU_MAX_JOB TGU_MAX_NATIVE_FILE
#define TGU_MAX_OUTBOX (2ULL*TGU_MAX_FILE+64ULL*1024*1024)
static inline uint32_t TGUValidatedPartLimit(double value,uint32_t fallback){
    // NaN, infinities, negative, zero and fractional values are not valid config.
    if(!(value>=1.0&&value<=4294967295.0))return fallback;
    uint32_t n=(uint32_t)value;if((double)n!=value)return fallback;
    return n>TGU_MAX_PARTS?TGU_MAX_PARTS:n;
}
static inline uint32_t TGUAccountPartLimit(uint32_t normal,uint32_t premium,bool verifiedPremium){
    uint32_t n=verifiedPremium?premium:normal;
    return n>TGU_MAX_PARTS?TGU_MAX_PARTS:n;
}
static inline uint32_t TGUFilePartCount(uint64_t total){
    return total&&total<=TGU_MAX_FILE?(uint32_t)(1+(total-1)/TGU_PART_SIZE):0;
}
static inline bool TGUFileFitsParts(uint64_t total,uint32_t limit){
    uint32_t parts=TGUFilePartCount(total);return parts&&parts<=limit;
}
// 64-bit intermediate arithmetic for 32-bit ARM.
static inline bool TGUFitsQuota(uint64_t used,uint64_t incoming,uint64_t limit){return used<=limit&&incoming<=limit-used;}
static inline uint64_t TGUAlbumProgress(uint64_t prefix,uint64_t itemBytes,uint64_t sent,uint64_t total){return prefix+(total?((sent<total?sent:total)*itemBytes/total):0);}
static inline bool TGUPart(TLWriter *w,uint64_t file,uint32_t index,uint32_t total,bool big,const void *bytes,size_t n){return file&&total&&total<=TGU_MAX_PARTS&&index<total&&bytes&&n&&n<=TGU_PART_SIZE&&(index+1==total||n==TGU_PART_SIZE)&&tl_write_u32(w,big?(uint32_t)-562337987:(uint32_t)-1291540959)&&tl_write_u64(w,file)&&tl_write_u32(w,index)&&(!big||tl_write_u32(w,total))&&tl_write_bytes(w,bytes,n);}
static inline bool TGUReply(TLWriter *w,uint32_t reply,uint32_t top){return (!top||reply)&&(!reply||(tl_write_u32(w,1003796418u)&&tl_write_u32(w,top?1u:0u)&&tl_write_u32(w,reply)&&(!top||tl_write_u32(w,top))));}
static inline bool TGUSendHead(TLWriter *w,uint32_t reply){return tl_write_u32(w,53536639u)&&tl_write_u32(w,reply?1u:0u);}
static inline bool TGUSendTailThread(TLWriter *w,uint32_t reply,uint32_t top,uint64_t file,uint32_t parts,bool doc,bool big,const char *name,const char *md5,const void *caption,size_t n,uint64_t random){return file&&parts&&parts<=TGU_MAX_PARTS&&name&&name[0]&&(big||md5)&&n<=4096&&random&&(!big||doc)&&TGUReply(w,reply,top)&&tl_write_u32(w,doc?58495792u:2105767386u)&&tl_write_u32(w,doc?16u:0u)&&tl_write_u32(w,big?(uint32_t)-95482955:(uint32_t)-181407105)&&tl_write_u64(w,file)&&tl_write_u32(w,parts)&&tl_write_string(w,name)&&(big||tl_write_string(w,md5))&&(!doc||(tl_write_string(w,"application/octet-stream")&&tl_write_u32(w,0x1cb5c415)&&tl_write_u32(w,1)&&tl_write_u32(w,358154344u)&&tl_write_string(w,name)))&&tl_write_bytes(w,caption,n)&&tl_write_u64(w,random);}
static inline bool TGUSendTail(TLWriter *w,uint32_t reply,uint64_t file,uint32_t parts,bool doc,bool big,const char *name,const char *md5,const void *caption,size_t n,uint64_t random){return TGUSendTailThread(w,reply,0,file,parts,doc,big,name,md5,caption,n,random);}
// Voice note: native audio attribute, waveform packed at 5 bits per sample.
static inline bool TGUSendVoiceTailThread(TLWriter *w,uint32_t reply,uint32_t top,uint64_t file,uint32_t parts,const char *name,const char *md5,uint64_t random,uint32_t duration,const void *wave,size_t len){return file&&parts&&parts<=TGU_MAX_PARTS&&name&&md5&&random&&duration&&duration<=600&&wave&&len==63&&TGUReply(w,reply,top)&&tl_write_u32(w,58495792u)&&tl_write_u32(w,0)&&tl_write_u32(w,(uint32_t)-181407105)&&tl_write_u64(w,file)&&tl_write_u32(w,parts)&&tl_write_string(w,name)&&tl_write_string(w,md5)&&tl_write_string(w,"audio/ogg")&&tl_write_u32(w,0x1cb5c415)&&tl_write_u32(w,1)&&tl_write_u32(w,(uint32_t)-1739392570)&&tl_write_u32(w,1028)&&tl_write_u32(w,duration)&&tl_write_bytes(w,wave,len)&&tl_write_bytes(w,"",0)&&tl_write_u64(w,random);}
static inline bool TGUSendVoiceTail(TLWriter *w,uint32_t reply,uint64_t file,uint32_t parts,const char *name,const char *md5,uint64_t random,uint32_t duration,const void *wave,size_t len){return TGUSendVoiceTailThread(w,reply,0,file,parts,name,md5,random,duration,wave,len);}
// Native MP4 document: no force_file bit, video + filename attributes.
static inline bool TGUSendVideoTailModeThread(TLWriter *w,uint32_t reply,uint32_t top,uint64_t file,uint32_t parts,bool big,const char *name,const char *md5,const void *caption,size_t n,uint64_t random,double duration,uint32_t width,uint32_t height,bool roundNote){
    uint64_t bits=0; if(!(duration>0&&duration<=86400)||!width||!height||width>8192||height>8192)return false;
    if(roundNote&&(duration>60.0||width!=height||width>640||n))return false;
    memcpy(&bits,&duration,sizeof(bits));
    return file&&parts&&parts<=TGU_MAX_PARTS&&name&&name[0]&&(big||md5)&&n<=4096&&random&&TGUReply(w,reply,top)&&tl_write_u32(w,58495792u)&&tl_write_u32(w,0)&&tl_write_u32(w,big?(uint32_t)-95482955:(uint32_t)-181407105)&&tl_write_u64(w,file)&&tl_write_u32(w,parts)&&tl_write_string(w,name)&&(big||tl_write_string(w,md5))&&tl_write_string(w,"video/mp4")&&tl_write_u32(w,0x1cb5c415)&&tl_write_u32(w,2)&&tl_write_u32(w,1137015880u)&&tl_write_u32(w,roundNote?3u:2u)&&tl_write_u64(w,bits)&&tl_write_u32(w,width)&&tl_write_u32(w,height)&&tl_write_u32(w,358154344u)&&tl_write_string(w,name)&&tl_write_bytes(w,caption,n)&&tl_write_u64(w,random);
}
static inline bool TGUSendVideoTailMode(TLWriter *w,uint32_t reply,uint64_t file,uint32_t parts,bool big,const char *name,const char *md5,const void *caption,size_t n,uint64_t random,double duration,uint32_t width,uint32_t height,bool roundNote){return TGUSendVideoTailModeThread(w,reply,0,file,parts,big,name,md5,caption,n,random,duration,width,height,roundNote);}
static inline bool TGUSendVideoTail(TLWriter *w,uint32_t reply,uint64_t file,uint32_t parts,bool big,const char *name,const char *md5,const void *caption,size_t n,uint64_t random,double duration,uint32_t width,uint32_t height){return TGUSendVideoTailMode(w,reply,file,parts,big,name,md5,caption,n,random,duration,width,height,false);}
// Layer 225 album methods and referenced media. No uploaded media in final album vector.
static inline bool TGUAlbumUploadPhoto(TLWriter *w,uint64_t file,uint32_t parts,const char *md5){return file&&parts&&parts<=TGU_MAX_PARTS&&md5&&tl_write_u32(w,2105767386u)&&tl_write_u32(w,0)&&tl_write_u32(w,(uint32_t)-181407105)&&tl_write_u64(w,file)&&tl_write_u32(w,parts)&&tl_write_string(w,"photo.jpg")&&tl_write_string(w,md5);}
static inline bool TGUAlbumUploadVideo(TLWriter *w,uint64_t file,uint32_t parts,bool big,const char *name,const char *md5,double duration,uint32_t width,uint32_t height){uint64_t bits=0;if(!(duration>0&&duration<=86400)||!width||!height||width>8192||height>8192||!file||!parts||parts>TGU_MAX_PARTS||!name||(!big&&!md5))return false;memcpy(&bits,&duration,8);return tl_write_u32(w,58495792u)&&tl_write_u32(w,0)&&tl_write_u32(w,big?(uint32_t)-95482955:(uint32_t)-181407105)&&tl_write_u64(w,file)&&tl_write_u32(w,parts)&&tl_write_string(w,name)&&(big||tl_write_string(w,md5))&&tl_write_string(w,"video/mp4")&&tl_write_u32(w,0x1cb5c415)&&tl_write_u32(w,2)&&tl_write_u32(w,1137015880u)&&tl_write_u32(w,2)&&tl_write_u64(w,bits)&&tl_write_u32(w,width)&&tl_write_u32(w,height)&&tl_write_u32(w,358154344u)&&tl_write_string(w,name);}
static inline bool TGUAlbumVectorThread(TLWriter *w,uint32_t reply,uint32_t top,uint32_t count){return count>=2&&count<=10&&TGUReply(w,reply,top)&&tl_write_u32(w,0x1cb5c415)&&tl_write_u32(w,count);}
static inline bool TGUAlbumVector(TLWriter *w,uint32_t reply,uint32_t count){return TGUAlbumVectorThread(w,reply,0,count);}
// Existing cloud media, not uploaded InputFile. Caption/reply remain message-specific.
static inline bool TGUReferencedTail(TLWriter *w,uint32_t reply,uint32_t top,bool doc,uint64_t id,uint64_t hash,const void *ref,size_t refLen,const void *caption,size_t captionLen,uint64_t random){return id&&hash&&ref&&refLen&&refLen<=2048&&random&&captionLen<=4096&&TGUReply(w,reply,top)&&tl_write_u32(w,doc?(uint32_t)-1468646731:(uint32_t)-475053004)&&tl_write_u32(w,0)&&tl_write_u32(w,doc?448771445u:1001634122u)&&tl_write_u64(w,id)&&tl_write_u64(w,hash)&&tl_write_bytes(w,ref,refLen)&&tl_write_bytes(w,caption,captionLen)&&tl_write_u64(w,random);}
static inline bool TGUAlbumItem(TLWriter *w,bool video,uint64_t id,uint64_t hash,const void *ref,size_t refLen,uint64_t random,const void *caption,size_t captionLen){return id&&hash&&ref&&refLen&&refLen<=2048&&random&&captionLen<=4096&&tl_write_u32(w,482797855u)&&tl_write_u32(w,0)&&tl_write_u32(w,video?(uint32_t)-1468646731:(uint32_t)-475053004)&&tl_write_u32(w,0)&&tl_write_u32(w,video?448771445u:1001634122u)&&tl_write_u64(w,id)&&tl_write_u64(w,hash)&&tl_write_bytes(w,ref,refLen)&&tl_write_u64(w,random)&&tl_write_bytes(w,caption,captionLen);}
static inline bool TGUAlbumItemFlags(TLWriter *w,bool video,uint64_t id,uint64_t hash,const void *ref,size_t refLen,uint64_t random,const void *caption,size_t captionLen,uint32_t flags){return id&&hash&&ref&&refLen&&refLen<=2048&&random&&captionLen<=4096&&tl_write_u32(w,482797855u)&&tl_write_u32(w,flags)&&tl_write_u32(w,video?(uint32_t)-1468646731:(uint32_t)-475053004)&&tl_write_u32(w,0)&&tl_write_u32(w,video?448771445u:1001634122u)&&tl_write_u64(w,id)&&tl_write_u64(w,hash)&&tl_write_bytes(w,ref,refLen)&&tl_write_u64(w,random)&&tl_write_bytes(w,caption,captionLen);}
#endif
