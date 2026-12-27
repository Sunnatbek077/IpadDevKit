#include "TGDCHandshake.h"
#include "tl.h"
#include "tcp.h"
#include "plain.h"
#include "dh.h"
#include "pq.h"
#include "rsa_pad.h"
#include "trusted_keys.h"
#include <openssl/aes.h>
#include <openssl/rand.h>
#include <openssl/sha.h>
#include <openssl/crypto.h>
#include <string.h>
#include <time.h>
#ifndef TG_RECOVERY_CLOCK_OFFSET
#define TG_RECOVERY_CLOCK_OFFSET 0
#endif

static bool exchange(int fd,TLWriter *w,uint8_t *packet,size_t cap,TLReader *r,int64_t clockOffset){
    uint8_t request[2048]; size_t n=0; uint64_t id;
    const uint8_t *body; size_t len;
    uint64_t message=tg_message_id();
    if(!message)return false;
    message+=(uint64_t)clockOffset*UINT64_C(4294967296);
    bool ok=tg_plain_encode(message,w->data,w->offset,request,sizeof(request),&n)&&tg_abridged_send(fd,request,n)&&tg_abridged_recv(fd,packet,cap,&n)&&tg_plain_decode(packet,n,&id,&body,&len);
    OPENSSL_cleanse(request,sizeof(request));
    if(ok)tl_reader_init(r,body,len);
    return ok;
}
static bool match(TLReader *r,const void *expected,size_t n){
    uint8_t buf[32]; if(n>sizeof(buf))return false;
    return tl_read_raw(r,buf,n)&&CRYPTO_memcmp(buf,expected,n)==0;
}
static size_t be64(uint64_t v,uint8_t b[8]){
    size_t n=0; do{b[7-n++]=(uint8_t)v;v>>=8;}while(v);memmove(b,b+8-n,n);return n;
}
#define CHECK(x) do{if(!(x))goto done;}while(0)
bool tg_dc_handshake(int fd,int32_t dc,TGAuthKey *out,int64_t *offset){
    if(!out||!offset||!dc||dc>1000||dc< -1000)return false;
    tg_auth_clear(out);*offset=0;
    bool ok=false; TGAuthKey auth={0};
    uint8_t nonce[16],sn[16],nn[32],key[32],iv[32],aesiv[32],hash[20],gb[256],expected[16];
    uint8_t request[1024],packet[4096],inner[1024],rsa[256],decrypted[2048],encrypted[1024],pb[8],qb[8],pqbytes[8];
    AES_KEY aes; BIGNUM *mod=NULL,*exp=NULL,*prime=NULL,*ga=NULL;
    TLWriter w,i;TLReader r,d;uint32_t kind,count,g,server_time;uint64_t pq,p,q,fp=0,wirefp;size_t n,pn,qn,pqlen,gbn;const uint8_t *bytes;const TGTrustedRSAKey *trusted=NULL;
    CHECK(RAND_bytes(nonce,sizeof(nonce))==1&&RAND_priv_bytes(nn,sizeof(nn))==1);
    tl_writer_init(&w,request,sizeof(request));
    CHECK(tl_write_u32(&w,0xbe7e8ef1u)&&tl_write_raw(&w,nonce,16)&&exchange(fd,&w,packet,sizeof(packet),&r,TG_RECOVERY_CLOCK_OFFSET));
    CHECK(tl_read_u32(&r,&kind)&&kind==0x05162463u&&match(&r,nonce,16)&&tl_read_raw(&r,sn,16)&&tl_read_bytes(&r,&bytes,&pqlen)&&pqlen>0&&pqlen<=8&&tg_pq_decode(bytes,pqlen,&pq));
    memcpy(pqbytes,bytes,pqlen);
    CHECK(tl_read_vector(&r,&count)&&count>0&&count<=64);
    for(uint32_t j=0;j<count;j++){CHECK(tl_read_u64(&r,&wirefp));for(size_t k=0;k<TG_TRUSTED_KEY_COUNT;k++)if(!trusted&&wirefp==tg_trusted_keys[k].fingerprint){trusted=&tg_trusted_keys[k];fp=wirefp;}}
    CHECK(!tl_reader_remaining(&r)&&trusted&&tg_pq_factor(pq,&p,&q)&&p>1&&q>1&&p<=UINT64_MAX/q&&p*q==pq);
    if(p>q){uint64_t t=p;p=q;q=t;}pn=be64(p,pb);qn=be64(q,qb);
    CHECK(BN_hex2bn(&mod,trusted->modulus_hex)&&BN_hex2bn(&exp,trusted->exponent_hex)&&tg_rsa_fingerprint(mod,exp,&wirefp)&&wirefp==fp);
    tl_writer_init(&i,inner,sizeof(inner));
    CHECK(tl_write_u32(&i,0xa9f55f95u)&&tl_write_bytes(&i,pqbytes,pqlen)&&tl_write_bytes(&i,pb,pn)&&tl_write_bytes(&i,qb,qn)&&tl_write_raw(&i,nonce,16)&&tl_write_raw(&i,sn,16)&&tl_write_raw(&i,nn,32)&&tl_write_u32(&i,(uint32_t)dc)&&tg_rsa_pad_encrypt(mod,exp,inner,i.offset,rsa));
    tl_writer_init(&w,request,sizeof(request));
    CHECK(tl_write_u32(&w,0xd712e4beu)&&tl_write_raw(&w,nonce,16)&&tl_write_raw(&w,sn,16)&&tl_write_bytes(&w,pb,pn)&&tl_write_bytes(&w,qb,qn)&&tl_write_u64(&w,fp)&&tl_write_bytes(&w,rsa,256)&&exchange(fd,&w,packet,sizeof(packet),&r,TG_RECOVERY_CLOCK_OFFSET));
    CHECK(tl_read_u32(&r,&kind)&&kind==0xd0e8075cu&&match(&r,nonce,16)&&match(&r,sn,16)&&tl_read_bytes(&r,&bytes,&n)&&!tl_reader_remaining(&r)&&n>=32&&n<=sizeof(decrypted)&&!(n%16));
    CHECK(tg_dh_derive_tmp_aes(nn,sn,key,iv)&&AES_set_decrypt_key(key,256,&aes)==0);memcpy(aesiv,iv,32);AES_ige_encrypt(bytes,decrypted,n,&aes,aesiv,AES_DECRYPT);
    tl_reader_init(&d,decrypted+20,n-20);
    CHECK(tl_read_u32(&d,&kind)&&kind==0xb5890dbau&&match(&d,nonce,16)&&match(&d,sn,16)&&tl_read_u32(&d,&g)&&tl_read_bytes(&d,&bytes,&pn)&&pn==256);
    prime=BN_bin2bn(bytes,(int)pn,NULL);CHECK(prime&&tl_read_bytes(&d,&bytes,&qn)&&qn>0&&qn<=256);ga=BN_bin2bn(bytes,(int)qn,NULL);
    CHECK(ga&&tl_read_u32(&d,&server_time)&&tl_reader_remaining(&d)<16&&SHA1(decrypted+20,d.offset,hash)&&CRYPTO_memcmp(hash,decrypted,20)==0);
    int64_t delta=(int64_t)server_time-(int64_t)time(NULL);CHECK(delta>=-86400&&delta<=86400&&tg_dh_validate(prime,g,ga));
    CHECK(tg_client_dh_generate(prime,g,ga,gb,&gbn,&auth));
    tl_writer_init(&i,inner+20,sizeof(inner)-20);
    CHECK(tl_write_u32(&i,0x6643b654u)&&tl_write_raw(&i,nonce,16)&&tl_write_raw(&i,sn,16)&&tl_write_u64(&i,0)&&tl_write_bytes(&i,gb,gbn)&&SHA1(inner+20,i.offset,inner));
    n=20+i.offset;size_t padding=(16-n%16)%16;CHECK(n+padding<=sizeof(encrypted));if(padding)CHECK(RAND_bytes(inner+n,(int)padding)==1);n+=padding;
    CHECK(AES_set_encrypt_key(key,256,&aes)==0);memcpy(aesiv,iv,32);AES_ige_encrypt(inner,encrypted,n,&aes,aesiv,AES_ENCRYPT);
    tl_writer_init(&w,request,sizeof(request));
    CHECK(tl_write_u32(&w,0xf5045f1fu)&&tl_write_raw(&w,nonce,16)&&tl_write_raw(&w,sn,16)&&tl_write_bytes(&w,encrypted,n)&&exchange(fd,&w,packet,sizeof(packet),&r,delta));
    CHECK(tl_read_u32(&r,&kind)&&kind==0x3bcbf734u&&match(&r,nonce,16)&&match(&r,sn,16)&&tg_auth_nonce_hash(nn,&auth,1,expected)&&match(&r,expected,16)&&!tl_reader_remaining(&r));
    tg_auth_server_salt(&auth,nn,sn);*out=auth;*offset=delta;ok=true;
done:
    BN_free(mod);BN_free(exp);BN_free(prime);BN_free(ga);tg_auth_clear(&auth);
    OPENSSL_cleanse(nn,sizeof(nn));OPENSSL_cleanse(key,sizeof(key));OPENSSL_cleanse(iv,sizeof(iv));OPENSSL_cleanse(aesiv,sizeof(aesiv));OPENSSL_cleanse(&aes,sizeof(aes));OPENSSL_cleanse(inner,sizeof(inner));OPENSSL_cleanse(decrypted,sizeof(decrypted));OPENSSL_cleanse(request,sizeof(request));OPENSSL_cleanse(packet,sizeof(packet));OPENSSL_cleanse(gb,sizeof(gb));OPENSSL_cleanse(expected,sizeof(expected));OPENSSL_cleanse(hash,sizeof(hash));return ok;
}
