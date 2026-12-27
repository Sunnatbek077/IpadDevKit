#ifndef TG_AUTH_STORE_H
#define TG_AUTH_STORE_H

#include <stdint.h>
#include <stdbool.h>
#include "client_dh.h"

typedef enum {
    TG_STORE_ERROR = -1,
    TG_STORE_NOT_FOUND = 0,
    TG_STORE_OK = 1
} TGStoreResult;

TGStoreResult tg_auth_store_load(
    TGAuthKey *,
    int64_t *
);

bool tg_auth_store_save(
    const TGAuthKey *,
    int64_t
);

/* Set once, before any network or cache work. Legacy slot retains its keychain name. */
void tg_auth_store_select(const char *slot);
const char *tg_auth_store_slot(void);
/* Only after revocation; stays disabled until a confirmed login commits. */
bool tg_auth_store_prepare_login(const char *slot);
bool tg_auth_store_save_login(const char *slot,const TGAuthKey *auth,int64_t offset,uint32_t dc);
bool tg_auth_store_matches(const char *slot);
uint32_t tg_auth_home_dc(void);
void tg_auth_set_home_dc(uint32_t dc);
const char *tg_auth_dc_host(uint32_t dc);
bool tg_auth_store_delete(void);
bool tg_auth_store_disabled(void);
uint32_t tg_auth_migration_dc(const char *error);
#endif
