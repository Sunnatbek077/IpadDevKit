#ifndef TG_LOGIN_LOAD_H
#define TG_LOGIN_LOAD_H

#include <stdbool.h>

typedef struct {
    char phone[32];
    char code_hash[512];
} TGPendingLogin;

bool tg_pending_login_load(TGPendingLogin *);
bool tg_pending_login_delete(void);

#endif
