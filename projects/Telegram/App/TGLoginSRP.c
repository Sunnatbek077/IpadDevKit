#include "TGLoginSRP.h"
#include "dh.h"
#include <openssl/bn.h>
#include <openssl/sha.h>
#include <openssl/evp.h>
#include <openssl/rand.h>
#include <openssl/crypto.h>
#include <string.h>
static void hash3(const void *a,size_t an,const void *b,size_t bn,const void *c,size_t cn,uint8_t out[32]){
 SHA256_CTX h; SHA256_Init(&h);SHA256_Update(&h,a,an);SHA256_Update(&h,b,bn);SHA256_Update(&h,c,cn);SHA256_Final(out,&h);OPENSSL_cleanse(&h,sizeof(h));
}
static bool good(const BIGNUM *x,const BIGNUM *p,BN_CTX *ctx){
 BN_CTX_start(ctx);BIGNUM *lo=BN_CTX_get(ctx),*hi=BN_CTX_get(ctx);bool ok=hi&&BN_one(lo)&&BN_lshift(lo,lo,1984)&&BN_sub(hi,p,lo)&&BN_cmp(x,lo)>0&&BN_cmp(x,hi)<0;BN_CTX_end(ctx);return ok;
}
#define REQUIRE(x) do{if(!(x))goto end;}while(0)
bool TGLoginSRP(const uint8_t *pw,size_t pn,const uint8_t *s1,size_t n1,const uint8_t *s2,size_t n2,uint32_t generator,const uint8_t *prime,size_t np,const uint8_t *server,size_t nb,uint8_t Aout[256],uint8_t M[32]){
 if(!pw||!s1||!s2||!prime||!server||!Aout||!M||pn>4096||!n1||n1>1024||!n2||n2>1024||np!=256||!nb||nb>256)return false;
 bool ok=false;uint8_t h1[32],h2[32],pb[64],xh[32],ab[256],bb[256],gb[256],tmp[256],khash[32],uh[32],K[32],ph[32],gh[32],sh1[32],sh2[32];
 BN_CTX *ctx=BN_CTX_new();if(!ctx)return false;BN_CTX_start(ctx);
 BIGNUM *p=BN_CTX_get(ctx),*g=BN_CTX_get(ctx),*B=BN_CTX_get(ctx),*a=BN_CTX_get(ctx),*A=BN_CTX_get(ctx),*x=BN_CTX_get(ctx),*v=BN_CTX_get(ctx),*k=BN_CTX_get(ctx),*u=BN_CTX_get(ctx),*base=BN_CTX_get(ctx),*exp=BN_CTX_get(ctx),*S=BN_CTX_get(ctx);
 REQUIRE(S&&BN_bin2bn(prime,(int)np,p)&&BN_bin2bn(server,(int)nb,B)&&BN_set_word(g,generator)&&tg_dh_validate(p,generator,B));
 REQUIRE(BN_bn2binpad(B,bb,256)==256&&BN_bn2binpad(g,gb,256)==256);
 hash3(s1,n1,pw,pn,s1,n1,h1);hash3(s2,n2,h1,32,s2,n2,h2);
 REQUIRE(PKCS5_PBKDF2_HMAC((const char *)h2,32,s1,(int)n1,100000,EVP_sha512(),64,pb)==1);
 hash3(s2,n2,pb,64,s2,n2,xh);REQUIRE(BN_bin2bn(xh,32,x));
 hash3(prime,256,gb,256,"",0,khash);REQUIRE(BN_bin2bn(khash,32,k));
 for(int i=0;i<16;i++){REQUIRE(RAND_priv_bytes(ab,256)==1&&BN_bin2bn(ab,256,a)&&BN_mod_exp_mont_consttime(A,g,a,p,ctx,NULL));if(good(A,p,ctx))break;}
 REQUIRE(good(A,p,ctx)&&BN_bn2binpad(A,Aout,256)==256);
 hash3(Aout,256,bb,256,"",0,uh);REQUIRE(BN_bin2bn(uh,32,u)&&!BN_is_zero(u));
 REQUIRE(BN_mod_exp_mont_consttime(v,g,x,p,ctx,NULL)&&BN_mod_mul(base,k,v,p,ctx)&&BN_mod_sub(base,B,base,p,ctx)&&good(base,p,ctx));
 REQUIRE(BN_mul(exp,u,x,ctx)&&BN_add(exp,exp,a)&&BN_mod_exp_mont_consttime(S,base,exp,p,ctx,NULL)&&BN_bn2binpad(S,tmp,256)==256);
 SHA256(tmp,256,K);SHA256(prime,256,ph);SHA256(gb,256,gh);SHA256(s1,n1,sh1);SHA256(s2,n2,sh2);for(int i=0;i<32;i++)ph[i]^=gh[i];
 SHA256_CTX h;SHA256_Init(&h);SHA256_Update(&h,ph,32);SHA256_Update(&h,sh1,32);SHA256_Update(&h,sh2,32);SHA256_Update(&h,Aout,256);SHA256_Update(&h,bb,256);SHA256_Update(&h,K,32);SHA256_Final(M,&h);OPENSSL_cleanse(&h,sizeof(h));ok=true;
end:
 if(a)BN_clear(a);if(x)BN_clear(x);if(v)BN_clear(v);if(exp)BN_clear(exp);if(S)BN_clear(S);if(base)BN_clear(base);BN_CTX_end(ctx);BN_CTX_free(ctx);
 OPENSSL_cleanse(h1,sizeof(h1));OPENSSL_cleanse(h2,sizeof(h2));OPENSSL_cleanse(pb,sizeof(pb));OPENSSL_cleanse(xh,sizeof(xh));OPENSSL_cleanse(ab,sizeof(ab));OPENSSL_cleanse(tmp,sizeof(tmp));OPENSSL_cleanse(K,sizeof(K));if(!ok){OPENSSL_cleanse(Aout,256);OPENSSL_cleanse(M,32);}return ok;
}

// Telegram's password verifier, using the server's new KDF with a client-extended salt.
bool TG36PasswordVerifier(const uint8_t *pw,size_t pn,const uint8_t *s1,size_t n1,const uint8_t *s2,size_t n2,uint32_t generator,const uint8_t *prime,size_t np,uint8_t out[256]){
 if(!out)return false;
 memset(out,0,256);
 if(!pw||!pn||pn>4096||!s1||!n1||n1>1024||!s2||!n2||n2>1024||!prime||np!=256||generator<2||generator>7)return false;
 bool ok=false;uint8_t h1[32],h2[32],pb[64],xh[32];BN_CTX *ctx=BN_CTX_new();if(!ctx)return false;BN_CTX_start(ctx);
 BIGNUM *p=BN_CTX_get(ctx),*g=BN_CTX_get(ctx),*x=BN_CTX_get(ctx),*v=BN_CTX_get(ctx);
 REQUIRE(v&&BN_bin2bn(prime,256,p)&&BN_num_bits(p)==2048&&BN_is_odd(p)&&BN_set_word(g,generator));
 hash3(s1,n1,pw,pn,s1,n1,h1);hash3(s2,n2,h1,32,s2,n2,h2);
 REQUIRE(PKCS5_PBKDF2_HMAC((const char *)h2,32,s1,(int)n1,100000,EVP_sha512(),64,pb)==1);
 hash3(s2,n2,pb,64,s2,n2,xh);REQUIRE(BN_bin2bn(xh,32,x)&&BN_mod_exp_mont_consttime(v,g,x,p,ctx,NULL));
 REQUIRE(tg_dh_validate(p,generator,v)&&BN_bn2binpad(v,out,256)==256);ok=true;
end:
 if(x)BN_clear(x);
 if(v)BN_clear(v);
 BN_CTX_end(ctx);BN_CTX_free(ctx);OPENSSL_cleanse(h1,sizeof(h1));OPENSSL_cleanse(h2,sizeof(h2));OPENSSL_cleanse(pb,sizeof(pb));OPENSSL_cleanse(xh,sizeof(xh));if(!ok)OPENSSL_cleanse(out,256);return ok;
}
