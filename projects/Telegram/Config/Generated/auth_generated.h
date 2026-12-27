#ifndef TG_AUTH_GENERATED_H
#define TG_AUTH_GENERATED_H

#define TG_AUTH_SEND_CODE 0xa677244fu
#define TG_AUTH_SIGN_IN 0x8d52a951u
#define TG_CODE_SETTINGS 0xad253d78u
#define TG_AUTH_SENT_CODE 0x5e002502u
#define TG_AUTH_SENT_CODE_SUCCESS 0x2390fe44u
#define TG_AUTHORIZATION 0x2ea2c0d4u

static const struct {
    uint32_t id;
    const char *name;
} tg_code_types[] = {
    {0x3dbb5986u, "auth.sentCodeTypeApp"},
    {0xc000bba2u, "auth.sentCodeTypeSms"},
    {0x5353e5a7u, "auth.sentCodeTypeCall"},
};

#endif
