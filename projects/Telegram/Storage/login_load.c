#include "login_load.h"
#include "tl.h"

#include <stdio.h>
#include <string.h>

#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>
#include <openssl/crypto.h>

static CFMutableDictionaryRef login_query(void)
{
    CFMutableDictionaryRef q =
        CFDictionaryCreateMutable(
            kCFAllocatorDefault, 0,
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
        CFSTR("com.telegramlegacy.login")
    );

    CFDictionarySetValue(
        q, kSecAttrAccount,
        CFSTR("production.dc2.pending.v1")
    );

    CFDictionarySetValue(
        q, kSecAttrAccessGroup,
        CFSTR("com.telegramlegacy")
    );

    return q;
}

bool tg_pending_login_load(
    TGPendingLogin *output
)
{
    if (!output)
        return false;

    memset(output, 0, sizeof(*output));

    CFMutableDictionaryRef q = login_query();

    if (!q)
        return false;

    CFDictionarySetValue(
        q, kSecReturnData,
        kCFBooleanTrue
    );

    CFDictionarySetValue(
        q, kSecMatchLimit,
        kSecMatchLimitOne
    );

    CFTypeRef result = NULL;

    OSStatus status =
        SecItemCopyMatching(q, &result);

    CFRelease(q);

    printf("Pending login load OSStatus: %ld\n",
           (long)status);

    bool ok = false;

    if (status != errSecSuccess ||
        !result ||
        CFGetTypeID(result) != CFDataGetTypeID())
        goto cleanup;

    CFDataRef data = (CFDataRef)result;

    CFIndex length = CFDataGetLength(data);

    if (length <= 0 || length > 1024)
        goto cleanup;

    TLReader r;

    tl_reader_init(
        &r,
        CFDataGetBytePtr(data),
        (size_t)length
    );

    uint32_t version;
    uint32_t dc;

    const uint8_t *phone;
    const uint8_t *hash;

    size_t phone_size;
    size_t hash_size;

    if (!tl_read_u32(&r, &version) ||
        version != 1 ||
        !tl_read_u32(&r, &dc) ||
        dc != 2 ||
        !tl_read_bytes(
            &r, &phone, &phone_size
        ) ||
        phone_size < 3 ||
        phone_size >= sizeof(output->phone) ||
        phone[0] != '+' ||
        memchr(phone, 0, phone_size) ||
        !tl_read_bytes(
            &r, &hash, &hash_size
        ) ||
        hash_size == 0 ||
        hash_size >= sizeof(output->code_hash) ||
        memchr(hash, 0, hash_size) ||
        tl_reader_remaining(&r) != 0)
        goto cleanup;

    memcpy(output->phone, phone, phone_size);
    memcpy(output->code_hash, hash, hash_size);

    ok = true;

cleanup:

    if (result)
        CFRelease(result);

    if (!ok)
        OPENSSL_cleanse(
            output, sizeof(*output)
        );

    return ok;
}

bool tg_pending_login_delete(void)
{
    CFMutableDictionaryRef q = login_query();

    if (!q)
        return false;

    OSStatus status = SecItemDelete(q);

    CFRelease(q);

    return status == errSecSuccess ||
           status == errSecItemNotFound;
}
