#ifndef TG_LOGIN_SRP_H
#define TG_LOGIN_SRP_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
bool TGLoginSRP(const uint8_t *,size_t,const uint8_t *,size_t,const uint8_t *,size_t,uint32_t,const uint8_t *,size_t,const uint8_t *,size_t,uint8_t [256],uint8_t [32]);
bool TG36PasswordVerifier(const uint8_t *,size_t,const uint8_t *,size_t,const uint8_t *,size_t,uint32_t,const uint8_t *,size_t,uint8_t [256]);
#endif
