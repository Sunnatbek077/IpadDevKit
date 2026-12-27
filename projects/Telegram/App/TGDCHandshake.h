#ifndef TG_DC_HANDSHAKE_H
#define TG_DC_HANDSHAKE_H
#include "client_dh.h"
/* fd already uses abridged transport. No storage side effects. */
bool tg_dc_handshake(int fd,int32_t dc,TGAuthKey *out,int64_t *offset);
#endif
