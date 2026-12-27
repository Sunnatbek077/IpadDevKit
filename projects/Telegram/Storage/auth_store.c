#include "auth_store.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <limits.h>
#include <inttypes.h>

#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>

#include <openssl/sha.h>
#include <openssl/crypto.h>

#include "tl.h"

#define RECORD_MAGIC 0x5447414bu
#define RECORD_VERSION 1u
#include <pthread.h>
// Published slot strings remain immutable for the lifetime of the process.
static const char *slot_name = "production.dc2.v1";
static pthread_mutex_t store_lock = PTHREAD_MUTEX_INITIALIZER;
static bool disabled = false;

static uint32_t home_dc = 2;
static bool valid_slot(const char *slot){
    if(!slot)return false;
    if(!strcmp(slot,"production.dc2.v1"))return true;
    if(strlen(slot)!=44||strncmp(slot,"account.",8))return false;
    for(unsigned i=8;i<44;i++){
        char c=slot[i];unsigned pos=i-8;
        if(pos==8||pos==13||pos==18||pos==23){if(c!='-')return false;}
        else if(!((c>='0'&&c<='9')||(c>='a'&&c<='f')||(c>='A'&&c<='F')))return false;
    }
    return true;
}
const char *tg_auth_store_slot(void){return __atomic_load_n(&slot_name,__ATOMIC_ACQUIRE);}
static bool select_unlocked(const char *slot){
    if(!valid_slot(slot))return false;
    if(!strcmp(slot,tg_auth_store_slot()))return true;
    char *copy=strdup(slot);if(!copy)return false;
    __atomic_store_n(&slot_name,copy,__ATOMIC_RELEASE);return true;
}
void tg_auth_store_select(const char *slot){
    pthread_mutex_lock(&store_lock);if(!tg_auth_store_disabled())select_unlocked(slot);pthread_mutex_unlock(&store_lock);
}
bool tg_auth_store_prepare_login(const char *slot){
    pthread_mutex_lock(&store_lock);
    bool ok=tg_auth_store_disabled()&&valid_slot(slot)&&strncmp(slot,"account.",8)==0&&strcmp(slot,tg_auth_store_slot())!=0&&select_unlocked(slot);
    if(ok)tg_auth_set_home_dc(2);
    pthread_mutex_unlock(&store_lock);return ok;
}
bool tg_auth_store_matches(const char *slot){return slot&&!tg_auth_store_disabled()&&!strcmp(tg_auth_store_slot(),slot);}
uint32_t tg_auth_home_dc(void){return __atomic_load_n(&home_dc,__ATOMIC_ACQUIRE);}
void tg_auth_set_home_dc(uint32_t dc){if(dc>=1 && dc<=5)__atomic_store_n(&home_dc,dc,__ATOMIC_RELEASE);}
const char *tg_auth_dc_host(uint32_t dc){
    static const char *hosts[]={NULL,"149.154.175.50","149.154.167.51","149.154.175.100","149.154.167.91","91.108.56.130"};
    return dc>=1&&dc<=5?hosts[dc]:NULL;
}
bool tg_auth_store_disabled(void){return __atomic_load_n(&disabled,__ATOMIC_ACQUIRE);}
uint32_t tg_auth_migration_dc(const char *error){
    if(!error)return 0;
    const char *prefixes[]={"PHONE_MIGRATE_","NETWORK_MIGRATE_","USER_MIGRATE_"};
    for(unsigned i=0;i<3;i++) {size_t n=strlen(prefixes[i]);if(!strncmp(error,prefixes[i],n)&&error[n]>='1'&&error[n]<='5'&&!error[n+1])return (uint32_t)(error[n]-'0');}
    return 0;
}
#define RECORD_SIZE 292u

static CFMutableDictionaryRef make_query(void)
{
    CFMutableDictionaryRef q =
        CFDictionaryCreateMutable(
            kCFAllocatorDefault,
            0,
            &kCFTypeDictionaryKeyCallBacks,
            &kCFTypeDictionaryValueCallBacks
        );

    if (!q)
        return NULL;

    CFDictionarySetValue(
        q, kSecClass,
        kSecClassGenericPassword
    );

    CFDictionarySetValue(
        q, kSecAttrService,
        CFSTR("com.telegramlegacy.mtproto")
    );

    CFStringRef account=CFStringCreateWithCString(kCFAllocatorDefault,tg_auth_store_slot(),kCFStringEncodingUTF8);
    if(!account){CFRelease(q);return NULL;}
    CFDictionarySetValue(q,kSecAttrAccount,account);CFRelease(account);

    CFDictionarySetValue(
        q, kSecAttrAccessGroup,
        CFSTR("com.telegramlegacy")
    );

    return q;
}

static bool verify_auth(
    const TGAuthKey *auth
)
{
    uint8_t digest[20];

    bool ok =
        SHA1(
            auth->auth_key,
            sizeof(auth->auth_key),
            digest
        ) != NULL &&
        CRYPTO_memcmp(
            digest + 12,
            auth->auth_key_id,
            8
        ) == 0 &&
        CRYPTO_memcmp(
            digest,
            auth->aux_hash,
            8
        ) == 0;

    OPENSSL_cleanse(
        digest, sizeof(digest)
    );

    return ok;
}

static bool save_unlocked(
    const TGAuthKey *auth,
    int64_t offset
)
{
    if (!auth || !verify_auth(auth) ||
        offset < -86400 || offset > 86400)
        return false;

    bool ok = false;

    uint8_t record[RECORD_SIZE] = {0};

    CFMutableDictionaryRef query = NULL;
    CFMutableDictionaryRef attributes = NULL;
    CFDataRef data = NULL;

    TLWriter w;
    tl_writer_init(
        &w, record, sizeof(record)
    );

    if (!tl_write_u32(&w, RECORD_MAGIC) ||
        !tl_write_u32(&w, RECORD_VERSION) ||
        !tl_write_u32(&w, tg_auth_home_dc()) ||
        !tl_write_raw(
            &w, auth->auth_key, 256
        ) ||
        !tl_write_raw(
            &w, auth->auth_key_id, 8
        ) ||
        !tl_write_raw(
            &w, auth->aux_hash, 8
        ) ||
        !tl_write_raw(
            &w, auth->server_salt, 8
        ) ||
        w.offset != RECORD_SIZE)
        goto cleanup;

    query = make_query();

    if (!query)
        goto cleanup;

    data = CFDataCreateWithBytesNoCopy(
        kCFAllocatorDefault,
        record,
        sizeof(record),
        kCFAllocatorNull
    );

    if (!data)
        goto cleanup;

    attributes = CFDictionaryCreateMutable(
        kCFAllocatorDefault,
        0,
        &kCFTypeDictionaryKeyCallBacks,
        &kCFTypeDictionaryValueCallBacks
    );

    if (!attributes)
        goto cleanup;

    CFDictionarySetValue(
        attributes, kSecValueData, data
    );

    CFDictionarySetValue(
        attributes,
        kSecAttrAccessible,
        kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    );

    OSStatus status = SecItemUpdate(
        query, attributes
    );

    if (status == errSecItemNotFound) {

        CFDictionarySetValue(
            query, kSecValueData, data
        );

        CFDictionarySetValue(
            query, kSecAttrAccessible,
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        );

        status = SecItemAdd(query, NULL);
    }

    printf(
        "Keychain save OSStatus: %ld\n",
        (long)status
    );

    ok = status == errSecSuccess;

cleanup:

    if (attributes)
        CFRelease(attributes);

    if (query)
        CFRelease(query);

    if (data)
        CFRelease(data);

    OPENSSL_cleanse(
        record, sizeof(record)
    );

    return ok;
}

static TGStoreResult load_unlocked(
    TGAuthKey *auth,
    int64_t *offset
)
{
    if (!auth || !offset)
        return TG_STORE_ERROR;

    tg_auth_clear(auth);
    *offset = 0;

    CFMutableDictionaryRef query =
        make_query();

    if (!query)
        return TG_STORE_ERROR;

    CFDictionarySetValue(
        query,
        kSecReturnData,
        kCFBooleanTrue
    );

    CFDictionarySetValue(
        query,
        kSecMatchLimit,
        kSecMatchLimitOne
    );

    CFTypeRef result = NULL;

    OSStatus status =
        SecItemCopyMatching(
            query, &result
        );

    CFRelease(query);

    printf(
        "Keychain load OSStatus: %ld\n",
        (long)status
    );

    if (status != errSecSuccess) {

        if (result)
            CFRelease(result);

        return status == errSecItemNotFound ?
            TG_STORE_NOT_FOUND :
            TG_STORE_ERROR;
    }

    TGStoreResult loaded = TG_STORE_ERROR;

    if (!result ||
        CFGetTypeID(result) != CFDataGetTypeID())
        goto cleanup;

    CFDataRef data = (CFDataRef)result;

    if (CFDataGetLength(data) != RECORD_SIZE)
        goto cleanup;

    TLReader r;

    tl_reader_init(
        &r,
        CFDataGetBytePtr(data),
        RECORD_SIZE
    );

    uint32_t magic;
    uint32_t version;
    uint32_t dc;

    if (!tl_read_u32(&r, &magic) ||
        magic != RECORD_MAGIC ||
        !tl_read_u32(&r, &version) ||
        version != RECORD_VERSION ||
        !tl_read_u32(&r, &dc) ||
        !tg_auth_dc_host(dc) ||
        !tl_read_raw(
            &r, auth->auth_key, 256
        ) ||
        !tl_read_raw(
            &r, auth->auth_key_id, 8
        ) ||
        !tl_read_raw(
            &r, auth->aux_hash, 8
        ) ||
        !tl_read_raw(
            &r, auth->server_salt, 8
        ) ||
        tl_reader_remaining(&r) != 0 ||
        !verify_auth(auth))
        goto cleanup;

    tg_auth_set_home_dc(dc);
    loaded = TG_STORE_OK;

cleanup:

    if (result)
        CFRelease(result);

    if (loaded != TG_STORE_OK)
        tg_auth_clear(auth);

    return loaded;
}

TGStoreResult tg_auth_store_load(TGAuthKey *auth,int64_t *offset){
    pthread_mutex_lock(&store_lock);
    TGStoreResult r=TG_STORE_ERROR;
    if(!tg_auth_store_disabled())r=load_unlocked(auth,offset);
    else {if(auth)tg_auth_clear(auth);if(offset)*offset=0;}
    pthread_mutex_unlock(&store_lock);return r;
}
bool tg_auth_store_save(const TGAuthKey *auth,int64_t offset){
    pthread_mutex_lock(&store_lock);
    bool ok=false;
    if(!tg_auth_store_disabled()){
        TGAuthKey existing={0};int64_t oldOffset=0;
        TGStoreResult r=load_unlocked(&existing,&oldOffset);
        if(r==TG_STORE_OK && auth && !CRYPTO_memcmp(existing.auth_key_id,auth->auth_key_id,8)){
            if(offset>=-86400&&offset<=86400&&!CRYPTO_memcmp(existing.server_salt,auth->server_salt,8)&&verify_auth(auth))ok=true;
            else ok=save_unlocked(auth,offset);
        }
        tg_auth_clear(&existing);
    }
    pthread_mutex_unlock(&store_lock);return ok;
}
// Only a server-authorized login may create a record; old RPC persistence cannot.
bool tg_auth_store_save_login(const char *slot,const TGAuthKey *auth,int64_t offset,uint32_t dc){
    pthread_mutex_lock(&store_lock);bool ok=false;
    if(slot&&strcmp(slot,tg_auth_store_slot())==0&&tg_auth_dc_host(dc)){
        TGAuthKey existing={0};int64_t oldOffset=0;
        if(load_unlocked(&existing,&oldOffset)==TG_STORE_NOT_FOUND){
            tg_auth_set_home_dc(dc);ok=save_unlocked(auth,offset);
            if(ok)__atomic_store_n(&disabled,false,__ATOMIC_RELEASE);
        }
        tg_auth_clear(&existing);
    }
    pthread_mutex_unlock(&store_lock);return ok;
}
bool tg_auth_store_delete(void){
    pthread_mutex_lock(&store_lock);
    __atomic_store_n(&disabled,true,__ATOMIC_RELEASE);
    CFMutableDictionaryRef q=make_query();OSStatus r=q?SecItemDelete(q):errSecParam;if(q)CFRelease(q);
    pthread_mutex_unlock(&store_lock);return r==errSecSuccess||r==errSecItemNotFound;
}
