#include "TG86CDNWire.h"
#include "tl.h"
#include <openssl/sha.h>
#include <openssl/evp.h>
#include <assert.h>
#include <stdio.h>
#include <string.h>
int main(void){
 uint8_t key[32]={0},iv[16]={0},plain[64],cipher[64],out[64],sha[32],buf[512],token[]={1,2,3};
 for(size_t i=0;i<64;i++)plain[i]=(uint8_t)(i+17);
 SHA256(plain,sizeof plain,sha);
 // Independent OpenSSL EVP CTR fixture, offset=32 => counter=2.
 iv[15]=2;EVP_CIPHER_CTX *c=EVP_CIPHER_CTX_new();assert(c);
 int n=0,m=0;assert(EVP_EncryptInit_ex(c,EVP_aes_256_ctr(),NULL,key,iv)&&EVP_EncryptUpdate(c,cipher,&n,plain,64)&&EVP_EncryptFinal_ex(c,cipher+n,&m)&&n+m==64);EVP_CIPHER_CTX_free(c);iv[15]=0;
 TLWriter w;tl_writer_init(&w,buf,sizeof buf);assert(tl_write_u32(&w,(uint32_t)-242427324)&&tl_write_u32(&w,5)&&tl_write_bytes(&w,token,sizeof token)&&tl_write_bytes(&w,key,32)&&tl_write_bytes(&w,iv,16)&&tl_write_vector(&w,1)&&tl_write_u32(&w,(uint32_t)-207944868)&&tl_write_u64(&w,32)&&tl_write_u32(&w,64)&&tl_write_bytes(&w,sha,32));
 TG86Redirect r;assert(tg86_decode_redirect(buf,w.offset,&r)&&r.count==1&&r.dc==5);
 assert(tg86_decrypt_verified(&r,&r.hashes[0],cipher,64,out)&&memcmp(out,plain,64)==0);
 cipher[17]^=1;assert(!tg86_decrypt_verified(&r,&r.hashes[0],cipher,64,out));for(size_t i=0;i<64;i++)assert(out[i]==0);
 size_t len=0;uint8_t req[512];assert(tg86_write_cdn_file(&r,0,4096,req,sizeof req,&len)&&len>0);TLReader rd;tl_reader_init(&rd,req,len);uint32_t k;assert(tl_read_u32(&rd,&k)&&k==962554330u);
 assert(!tg86_write_cdn_file(&r,1,4096,req,sizeof req,&len)&&len==0);
 assert(!tg86_decode_redirect(buf,w.offset-1,&r)&&r.token_len==0);
 puts("cdn53186-wire-test PASS (CTR offset, independent cipher, SHA mismatch, zeroing, TL bounds)");return 0;
}
