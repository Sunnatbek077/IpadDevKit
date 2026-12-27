#ifndef TG_DC_PROTOCOL_H
#define TG_DC_PROTOCOL_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#define TG_DC_MAX_TOKEN 16384u
#define TG_DC_MAX_ID 1000u
#define TG_DC_MAX_OPTIONS 128u
typedef struct { uint32_t dc, port, flags; char ip[16]; } TGDCEndpoint;
typedef struct { uint32_t this_dc, date, expires; size_t count; TGDCEndpoint endpoints[TG_DC_MAX_OPTIONS]; } TGDCConfig;
/* Reads the authenticated config prefix; later Config fields are not decoded here. */
bool tg_dc_decode_config_prefix(const void *,size_t,TGDCConfig *);
const TGDCEndpoint *tg_dc_select_endpoint(const TGDCConfig *,uint32_t,bool);

typedef struct {
    uint64_t id;
    size_t length;
    uint8_t bytes[TG_DC_MAX_TOKEN];
} TGDCExportedAuth;

bool tg_dc_write_config(void *,size_t,size_t *);
bool tg_dc_write_export(uint32_t,void *,size_t,size_t *);
bool tg_dc_decode_export(const void *,size_t,TGDCExportedAuth *);
bool tg_dc_write_import(const TGDCExportedAuth *,void *,size_t,size_t *);
bool tg_dc_parse_file_migrate(const char *,uint32_t *);
void tg_dc_clear_export(TGDCExportedAuth *);
#endif
