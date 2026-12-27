#include "TGAdvancedMessagingWire.h"
#include "TGBotUX.h"
#include <assert.h>
#include <stdio.h>
static void u32(TLReader *r,uint32_t want){uint32_t got=0;assert(tl_read_u32(r,&got)&&got==want);}
static void u64(TLReader *r,uint64_t want){uint64_t got=0;assert(tl_read_u64(r,&got)&&got==want);}
static void vec(TLReader *r,uint32_t want){uint32_t got=0;assert(tl_read_vector(r,&got)&&got==want);}
static void blob(TLReader *r,const void *want,size_t count){const uint8_t *got=NULL;size_t n=0;assert(tl_read_bytes(r,&got,&n)&&n==count&&!memcmp(got,want,n));}
static void text(TLReader *r,const char *s){u32(r,1964978502u);blob(r,s,strlen(s));vec(r,0);}
int main(void){
    uint8_t buf[8192];TLWriter w;TLReader r;const char *options[]={"Alpha","Beta","Gamma"};
    for(uint32_t flags=0;flags<=8;flags+=2){if(flags==6||flags==8||flags<=4){int correct=flags&8?1:-1;tl_writer_init(&w,buf,sizeof(buf));assert(TGAMPoll(&w,"Which?",options,3,flags,correct));tl_reader_init(&r,buf,w.offset);u32(&r,(uint32_t)-2009448184);u32(&r,flags&8?1:0);u32(&r,(uint32_t)-1771164225);u64(&r,0);u32(&r,flags);text(&r,"Which?");vec(&r,3);for(unsigned i=0;i<3;i++){u32(&r,429911446u);u32(&r,0);text(&r,options[i]);}u64(&r,0);if(flags&8){vec(&r,1);u32(&r,1);}assert(!tl_reader_remaining(&r));}}
    tl_writer_init(&w,buf,sizeof(buf));assert(!TGAMPoll(&w,"",options,3,0,-1));assert(!TGAMPoll(&w,"Q",options,1,0,-1));assert(!TGAMPoll(&w,"Q",options,3,8,3));assert(!TGAMPoll(&w,"Q",options,3,12,0));assert(!TGAMPoll(&w,"Q",options,3,0,0));const char *duplicates[]={"A","A"};assert(!TGAMPoll(&w,"Q",duplicates,2,0,-1));assert(w.offset==0);
    tl_writer_init(&w,buf,3);assert(!TGAMPoll(&w,"Q",options,3,0,-1));
    uint64_t now=1797260000ull;assert(TGAMDateValid(now,now+60));assert(!TGAMDateValid(now,now+59));assert(!TGAMDateValid(now,now));assert(!TGAMDateValid(now,now-1));assert(!TGAMDateValid(now,now+367ull*86400));assert(!TGAMDateValid(0x7ffffff0u,0x80000000ull));
    tl_writer_init(&w,buf,sizeof(buf));assert(TGAMScheduleTail(&w,"hello",0x1122334455667788ull,now,now+120));tl_reader_init(&r,buf,w.offset);blob(&r,"hello",5);u64(&r,0x1122334455667788ull);u32(&r,(uint32_t)(now+120));assert(!tl_reader_remaining(&r));
    tl_writer_init(&w,buf,sizeof(buf));assert(!TGAMScheduleTail(&w,"hello",0,now,now+120));assert(!TGAMScheduleTail(&w,"hello",1,now,now+9));assert(w.offset==0);
    tl_writer_init(&w,buf,sizeof(buf));assert(TGAMRescheduleTail(&w,123,now,now+180));tl_reader_init(&r,buf,w.offset);u32(&r,123);u32(&r,(uint32_t)(now+180));assert(!tl_reader_remaining(&r));
    const uint8_t a[]={0,0xff,0x41},b[]={0x42,0};const void *payload[]={a,b};size_t sizes[]={sizeof(a),sizeof(b)};
    tl_writer_init(&w,buf,sizeof(buf));assert(TGAMVoteOptions(&w,77,payload,sizes,2));tl_reader_init(&r,buf,w.offset);u32(&r,77);vec(&r,2);blob(&r,a,sizeof(a));blob(&r,b,sizeof(b));assert(!tl_reader_remaining(&r));
    const void *dup[]={a,a};size_t dupsize[]={sizeof(a),sizeof(a)};tl_writer_init(&w,buf,sizeof(buf));assert(!TGAMVoteOptions(&w,77,dup,dupsize,2));assert(!TGAMVoteOptions(&w,0,payload,sizes,2));assert(w.offset==0);assert(TGAMVoteOptions(&w,77,NULL,NULL,0));tl_reader_init(&r,buf,w.offset);u32(&r,77);vec(&r,0);assert(!tl_reader_remaining(&r));
    tl_writer_init(&w,buf,sizeof(buf));assert(TGAMScheduledID(&w,19));tl_reader_init(&r,buf,w.offset);vec(&r,1);u32(&r,19);assert(!tl_reader_remaining(&r));
    const char *commands[]={"newbot","mybots","myapps","newapp","listapps","mygames","newgame","help"};unsigned all=0,my=0;for(unsigned i=0;i<sizeof(commands)/sizeof(commands[0]);i++){if(TGBotCommandMatches(commands[i],"/"))all++;if(TGBotCommandMatches(commands[i],"/MY"))my++;}assert(all==8&&my==3);assert(TGBotCommandMatches("help","/help"));assert(!TGBotCommandMatches("help","/help "));assert(!TGBotCommandMatches("help","/helper"));
    puts("advanced-messaging-wire-test: PASS (poll/quiz, opaque multi-vote, schedule/reschedule, all command matches)");return 0;
}
