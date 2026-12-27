#include "TG86CDNWire.h"
#include "tl.h"
#include <openssl/aes.h>
#include <openssl/sha.h>
#include <openssl/crypto.h>
#include <string.h>
#define REDIRECT ((uint32_t)-242427324)
#define FILE_HASH ((uint32_t)-207944868)
#define GET_CDN_FILE 962554330u
#define GET_CDN_HASHES ((uint32_t)-1847836879)
#define REUPLOAD ((uint32_t)-1691921240)
#define GET_FILE_HASHES ((uint32_t)-1856595926)
#define MAX_OFFSET (UINT64_C(1)<<36)
void tg86_clear_redirect(TG86Redirect *r){if(r)OPENSSL_cleanse(r,sizeof(*r));}
static bool hashes(TLReader *r,TG86FileHash *out,size_t *count){
 uint32_t n,k,len;uint64_t off;const uint8_t *p;size_t size;
 if(!tl_read_vector(r,&n)||n>TG86_MAX_HASHES)return false;
 for(uint32_t i=0;i<n;i++){
  if(!tl_read_u32(r,&k)||k!=FILE_HASH||!tl_read_u64(r,&off)||off>=MAX_OFFSET||!tl_read_u32(r,&len)||!len||len>TG86_MAX_BLOCK||len>MAX_OFFSET-off||!tl_read_bytes(r,&p,&size)||size!=32)return false;
  for(uint32_t j=0;j<i;j++)if(off<out[j].offset+out[j].limit&&out[j].offset<off+len)return false;
  out[i].offset=off;out[i].limit=len;memcpy(out[i].sha,p,32);
 }
 *count=n;return true;
}
bool tg86_decode_hashes(const void *data,size_t size,TG86FileHash *out,size_t *count){
 if(!out||!count)return false;
 *count=0;memset(out,0,sizeof(*out)*TG86_MAX_HASHES);
 if(!data||size<8||size>16384)return false;
 TLReader r;tl_reader_init(&r,data,size);if(!hashes(&r,out,count)||tl_reader_remaining(&r)){*count=0;memset(out,0,sizeof(*out)*TG86_MAX_HASHES);return false;}return true;
}
bool tg86_decode_redirect(const void *data,size_t size,TG86Redirect *out){
 if(!out)return false;
 tg86_clear_redirect(out);if(!data||size<64||size>32768)return false;
 TLReader r;uint32_t k;const uint8_t *p;size_t n;tl_reader_init(&r,data,size);
 if(!tl_read_u32(&r,&k)||k!=REDIRECT||!tl_read_u32(&r,&out->dc)||!out->dc||out->dc>100||!tl_read_bytes(&r,&p,&n)||!n||n>TG86_MAX_TOKEN)goto fail;
 memcpy(out->token,p,n);out->token_len=n;
 if(!tl_read_bytes(&r,&p,&n)||n!=32)goto fail;
 memcpy(out->key,p,32);
 if(!tl_read_bytes(&r,&p,&n)||n!=16)goto fail;
 memcpy(out->iv,p,16);
 if(!hashes(&r,out->hashes,&out->count)||tl_reader_remaining(&r))goto fail;
 return true;
 fail:tg86_clear_redirect(out);return false;
}
static bool begin(TLWriter *w,void *buf,size_t cap,size_t *len,uint32_t method){
 if(!len)return false;
 *len=0;if(!buf||cap<4)return false;tl_writer_init(w,buf,cap);return tl_write_u32(w,method);
}
static bool token(TLWriter *w,const TG86Redirect *r){return r&&r->dc&&r->token_len&&r->token_len<=TG86_MAX_TOKEN&&tl_write_bytes(w,r->token,r->token_len);}
bool tg86_write_cdn_file(const TG86Redirect *r,uint64_t off,uint32_t limit,void *buf,size_t cap,size_t *len){
 TLWriter w;if(!begin(&w,buf,cap,len,GET_CDN_FILE)||off>=MAX_OFFSET||off%4096||!limit||limit%4096||limit>TG86_MAX_BLOCK||limit>MAX_OFFSET-off||!token(&w,r)||!tl_write_u64(&w,off)||!tl_write_u32(&w,limit))return false;*len=w.offset;return true;
}
bool tg86_write_cdn_hashes(const TG86Redirect *r,uint64_t off,void *buf,size_t cap,size_t *len){
 TLWriter w;if(!begin(&w,buf,cap,len,GET_CDN_HASHES)||off>=MAX_OFFSET||!token(&w,r)||!tl_write_u64(&w,off))return false;*len=w.offset;return true;
}
bool tg86_write_reupload(const TG86Redirect *r,const void *req,size_t n,void *buf,size_t cap,size_t *len){
 TLWriter w;if(!begin(&w,buf,cap,len,REUPLOAD)||!req||!n||n>TG86_MAX_TOKEN||!token(&w,r)||!tl_write_bytes(&w,req,n))return false;*len=w.offset;return true;
}
bool tg86_write_file_hashes(const void *loc,size_t n,uint64_t off,void *buf,size_t cap,size_t *len){
 TLWriter w;if(!begin(&w,buf,cap,len,GET_FILE_HASHES)||!loc||n<4||n>8192||n%4||off>=MAX_OFFSET||!tl_write_raw(&w,loc,n)||!tl_write_u64(&w,off))return false;*len=w.offset;return true;
}
bool tg86_decrypt_verified(const TG86Redirect *r,const TG86FileHash *h,const uint8_t *cipher,size_t n,uint8_t *out){
 if(!out||!n||n>TG86_MAX_BLOCK)return false;
 if(!r||!h||!cipher||n!=h->limit||h->offset>=MAX_OFFSET||n>MAX_OFFSET-h->offset){OPENSSL_cleanse(out,n);return false;}
 AES_KEY aes;uint8_t counter[16],stream[16],digest[32];bool ok=false;
 if(AES_set_encrypt_key(r->key,256,&aes)!=0)goto done;
 memcpy(counter,r->iv,16);
 size_t i=0;while(i<n){uint64_t absolute=h->offset+i;uint32_t block=(uint32_t)(absolute/16);counter[12]=block>>24;counter[13]=block>>16;counter[14]=block>>8;counter[15]=block;
  AES_encrypt(counter,stream,&aes);size_t skip=absolute%16;for(size_t j=skip;j<16&&i<n;j++,i++)out[i]=cipher[i]^stream[j];}
 SHA256(out,n,digest);ok=CRYPTO_memcmp(digest,h->sha,32)==0;
 done:if(!ok)OPENSSL_cleanse(out,n);OPENSSL_cleanse(&aes,sizeof(aes));OPENSSL_cleanse(counter,sizeof(counter));OPENSSL_cleanse(stream,sizeof(stream));OPENSSL_cleanse(digest,sizeof(digest));return ok;
}
