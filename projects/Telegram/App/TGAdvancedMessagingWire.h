#ifndef TG_ADVANCED_MESSAGING_WIRE_H
#define TG_ADVANCED_MESSAGING_WIRE_H
#include "tl.h"
#include <string.h>
#define TGAM_SEND_TEXT 1415369050u
#define TGAM_SEND_MEDIA 53536639u
#define TGAM_SCHEDULE_HISTORY ((uint32_t)-183077365)
#define TGAM_SCHEDULE_DELETE 1504586518u
#define TGAM_SCHEDULE_SEND ((uint32_t)-1120369398)
#define TGAM_VOTE 283795844u
#define TGAM_POLL_RESULTS ((uint32_t)-308026565)
#define TGAM_EDIT_MESSAGE 1374175969u
static inline bool TGAMDateValid(uint64_t now,uint64_t date){return date<=0x7ffffffdu&&date>now&&date-now>=60&&date-now<=366ull*86400;}
static inline bool TGAMTextValid(const char *s,size_t max){return s&&s[0]&&strlen(s)<=max;}
static inline bool TGAMTextEntities(TLWriter *w,const char *s,size_t max){return TGAMTextValid(s,max)&&tl_write_u32(w,1964978502u)&&tl_write_string(w,s)&&tl_write_vector(w,0);}
/* Layer 225 inputPollAnswer, not the server-returned pollAnswer. */
static inline bool TGAMPoll(TLWriter *w,const char *question,const char *const *answers,uint32_t count,uint32_t flags,int correct){
    if(!TGAMTextValid(question,300)||!answers||count<2||count>10||(flags&~14u)||((flags&8u)&&((flags&4u)||correct<0||(uint32_t)correct>=count))||(!(flags&8u)&&correct!=-1))return false;
    for(uint32_t i=0;i<count;i++){if(!TGAMTextValid(answers[i],100))return false;for(uint32_t j=0;j<i;j++)if(!strcmp(answers[i],answers[j]))return false;}
    if(!tl_write_u32(w,(uint32_t)-2009448184)||!tl_write_u32(w,(flags&8u)?1:0)||!tl_write_u32(w,(uint32_t)-1771164225)||!tl_write_u64(w,0)||!tl_write_u32(w,flags)||!TGAMTextEntities(w,question,300)||!tl_write_vector(w,count))return false;
    for(uint32_t i=0;i<count;i++)if(!tl_write_u32(w,429911446u)||!tl_write_u32(w,0)||!TGAMTextEntities(w,answers[i],100))return false;
    return tl_write_u64(w,0)&&(!(flags&8u)||(tl_write_vector(w,1)&&tl_write_u32(w,(uint32_t)correct)));
}
/* Existing messages.sendMessage, scheduled flag plus optional reply, formatting and no-preview. */
#define TG89_REPLY_TO_MESSAGE 0x3bd4b7c2u
static inline uint32_t TG89ScheduleFlags(uint32_t reply,bool noPreview,bool formatted){return (1u<<10)|(reply?1u:0u)|(noPreview?2u:0u)|(formatted?8u:0u);}
static inline bool TG89ScheduleReply(TLWriter *w,uint32_t reply){return !reply||(reply<=0x7fffffffu&&tl_write_u32(w,TG89_REPLY_TO_MESSAGE)&&tl_write_u32(w,0)&&tl_write_u32(w,reply));}
static inline bool TG89ScheduleText(TLWriter *w,const char *text,uint64_t random){return random&&TGAMTextValid(text,4096)&&tl_write_string(w,text)&&tl_write_u64(w,random);}
static inline bool TGAMScheduleTail(TLWriter *w,const char *text,uint64_t random,uint64_t now,uint64_t date){return random&&TGAMTextValid(text,4096)&&TGAMDateValid(now,date)&&tl_write_string(w,text)&&tl_write_u64(w,random)&&tl_write_u32(w,(uint32_t)date);}
static inline bool TGAMVoteOptions(TLWriter *w,uint32_t mid,const void *const *options,const size_t *sizes,uint32_t count){
    if(!mid||mid>0x7fffffffu||(count&&(!options||!sizes))||count>100)return false;
    for(uint32_t i=0;i<count;i++){if(!options[i]||!sizes[i]||sizes[i]>100)return false;for(uint32_t j=0;j<i;j++)if(sizes[i]==sizes[j]&&!memcmp(options[i],options[j],sizes[i]))return false;}
    if(!tl_write_u32(w,mid)||!tl_write_vector(w,count))return false;
    for(uint32_t i=0;i<count;i++)if(!tl_write_bytes(w,options[i],sizes[i]))return false;
    return true;
}
static inline bool TGAMVoteTail(TLWriter *w,uint32_t mid,const void *option,size_t n){return TGAMVoteOptions(w,mid,&option,&n,1);}
static inline bool TGAMRescheduleTail(TLWriter *w,uint32_t mid,uint64_t now,uint64_t date){return mid&&mid<=0x7fffffffu&&TGAMDateValid(now,date)&&tl_write_u32(w,mid)&&tl_write_u32(w,(uint32_t)date);}
static inline bool TGAMScheduledID(TLWriter *w,uint32_t mid){return mid&&mid<=0x7fffffffu&&tl_write_vector(w,1)&&tl_write_u32(w,mid);}
#endif
