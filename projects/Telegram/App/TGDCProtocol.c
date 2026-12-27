#include "TGDCProtocol.h"
#include "tg_dc_generated.h"
#include "tl.h"
#include <string.h>

/* Authorization tokens are short-lived secrets, never logged or persisted. */
void tg_dc_clear_export(TGDCExportedAuth *a) {
    if (!a) return;
    volatile uint8_t *p=(volatile uint8_t *)a;
    for(size_t i=0;i<sizeof(*a);++i) p[i]=0;
}
static bool start(TLWriter *w,void *buf,size_t cap,size_t *len) {
    if(!len) return false;
    *len=0;
    if(!buf || cap<4) return false;
    tl_writer_init(w,buf,cap);return true;
}
bool tg_dc_write_config(void *buf,size_t cap,size_t *len) {
    TLWriter w;
    if(!start(&w,buf,cap,len)||!tl_write_u32(&w,TG_DC_CONFIG))return false;
    *len=w.offset;return true;
}
bool tg_dc_write_export(uint32_t dc,void *buf,size_t cap,size_t *len) {
    TLWriter w;
    if(!start(&w,buf,cap,len)||dc==0||dc>TG_DC_MAX_ID||!tl_write_u32(&w,TG_DC_EXPORT)||!tl_write_u32(&w,dc))return false;
    *len=w.offset;return true;
}
bool tg_dc_decode_export(const void *data,size_t size,TGDCExportedAuth *out) {
    if(!out)return false;
    tg_dc_clear_export(out);
    if(!data||size<16||size>TG_DC_MAX_TOKEN+20)return false;
    TLReader r;uint32_t kind;uint64_t id;const uint8_t *bytes;size_t n;
    tl_reader_init(&r,data,size);
    if(!tl_read_u32(&r,&kind)||kind!=TG_DC_EXPORTED||!tl_read_u64(&r,&id)||!id||!tl_read_bytes(&r,&bytes,&n)||!n||n>TG_DC_MAX_TOKEN||tl_reader_remaining(&r))return false;
    out->id=id;out->length=n;memcpy(out->bytes,bytes,n);return true;
}
bool tg_dc_write_import(const TGDCExportedAuth *a,void *buf,size_t cap,size_t *len) {
    TLWriter w;
    if(!start(&w,buf,cap,len)||!a||!a->id||!a->length||a->length>TG_DC_MAX_TOKEN||!tl_write_u32(&w,TG_DC_IMPORT)||!tl_write_u64(&w,a->id)||!tl_write_bytes(&w,a->bytes,a->length))return false;
    *len=w.offset;return true;
}
bool tg_dc_parse_file_migrate(const char *error,uint32_t *dc) {
    static const char prefix[]="FILE_MIGRATE_";
    if(!dc)return false;
    *dc=0;
    if(!error||strncmp(error,prefix,sizeof(prefix)-1)!=0)return false;
    const char *p=error+sizeof(prefix)-1;
    uint32_t v=0;
    if(*p<'1'||*p>'9')return false;
    while(*p){
        if(*p<'0'||*p>'9')return false;
        unsigned d=(unsigned)(*p-'0');
        if(v>(TG_DC_MAX_ID-d)/10)return false;
        v=v*10+d;++p;
    }
    if(!v||v>TG_DC_MAX_ID)return false;
    *dc=v;return true;
}

#include <arpa/inet.h>
bool tg_dc_decode_config_prefix(const void *data,size_t size,TGDCConfig *out) {
    if(!out)return false;
    memset(out,0,sizeof(*out));
    if(!data||size<28)return false;
    TGDCConfig temp={0};TLReader r;uint32_t kind,flags,count;bool test;
    tl_reader_init(&r,data,size);
    if(!tl_read_u32(&r,&kind)||kind!=TG_DC_CONFIG_RESULT||!tl_read_u32(&r,&flags)||!tl_read_u32(&r,&temp.date)||!tl_read_u32(&r,&temp.expires)||temp.expires<=temp.date||!tl_read_bool(&r,&test)||test||!tl_read_u32(&r,&temp.this_dc)||!temp.this_dc||temp.this_dc>TG_DC_MAX_ID||!tl_read_vector(&r,&count)||count>TG_DC_MAX_OPTIONS)return false;
    for(uint32_t i=0;i<count;++i){
        uint32_t f,dc,port;const uint8_t *ip,*secret;size_t len,secret_len;
        if(!tl_read_u32(&r,&kind)||kind!=TG_DC_OPTION||!tl_read_u32(&r,&f)||!tl_read_u32(&r,&dc)||!tl_read_bytes(&r,&ip,&len)||!tl_read_u32(&r,&port))return false;
        if((f&(1u<<10))&&!tl_read_bytes(&r,&secret,&secret_len))return false;
        /* Only plain IPv4 transport is supported by the existing client. */
        if((f&~((1u<<1)|(1u<<4)|(1u<<5)))||!dc||dc>TG_DC_MAX_ID||!port||port>65535||!len||len>=16||memchr(ip,0,len))continue;
        TGDCEndpoint candidate={0};candidate.dc=dc;candidate.port=port;candidate.flags=f;memcpy(candidate.ip,ip,len);
        struct in_addr addr;if(inet_pton(AF_INET,candidate.ip,&addr)!=1)continue;
        uint32_t host=ntohl(addr.s_addr);
        if(!host||(host>>24)==127||(host>>24)==10||(host>>24)>=224||(host&0xffff0000u)==0xc0a80000u||(host&0xfff00000u)==0xac100000u||(host&0xffff0000u)==0xa9fe0000u)continue;
        temp.endpoints[temp.count++]=candidate;
    }
    if(!temp.count)return false;
    *out=temp;return true;
}
const TGDCEndpoint *tg_dc_select_endpoint(const TGDCConfig *config,uint32_t dc,bool media) {
    if(!config||config->count>TG_DC_MAX_OPTIONS)return NULL;
    const TGDCEndpoint *fallback=NULL;
    for(size_t i=0;i<config->count;++i){
        const TGDCEndpoint *e=&config->endpoints[i];
        if(e->dc!=dc)continue;
        bool only=(e->flags&(1u<<1))!=0;
        if(only==media)return e;
        if(media&&!only&&!fallback)fallback=e;
    }
    return fallback;
}
