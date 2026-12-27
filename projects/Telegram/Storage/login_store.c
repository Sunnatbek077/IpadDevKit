#include "login_store.h"

#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>

#include <openssl/crypto.h>

#include <stdio.h>
#include <string.h>

#include "tl.h"

bool tg_login_store_save(
    const char *phone,
    const char *code_hash
)
{
    uint8_t buffer[1024] = {0};

    bool ok = false;

    CFMutableDictionaryRef q = NULL;
    CFMutableDictionaryRef attrs = NULL;
    CFDataRef data = NULL;

    TLWriter w;

    tl_writer_init(
        &w, buffer, sizeof(buffer)
    );

    if (!tl_write_u32(&w, 1) ||
        !tl_write_u32(&w, 2) ||
        !tl_write_string(&w, phone) ||
        !tl_write_string(&w, code_hash))
        goto cleanup;

    q = CFDictionaryCreateMutable(
        kCFAllocatorDefault, 0,
        &kCFTypeDictionaryKeyCallBacks,
        &kCFTypeDictionaryValueCallBacks
    );

    if (!q)
        goto cleanup;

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

    data = CFDataCreateWithBytesNoCopy(
        kCFAllocatorDefault,
        buffer,
        w.offset,
        kCFAllocatorNull
    );

    if (!data)
        goto cleanup;

    attrs = CFDictionaryCreateMutable(
        kCFAllocatorDefault, 0,
        &kCFTypeDictionaryKeyCallBacks,
        &kCFTypeDictionaryValueCallBacks
    );

    if (!attrs)
        goto cleanup;

    CFDictionarySetValue(
        attrs, kSecValueData, data
    );

    CFDictionarySetValue(
        attrs,
        kSecAttrAccessible,
        kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    );

    OSStatus status = SecItemUpdate(
        q, attrs
    );

    if (status == errSecItemNotFound) {

        CFDictionarySetValue(
            q, kSecValueData, data
        );

        CFDictionarySetValue(
            q, kSecAttrAccessible,
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        );

        status = SecItemAdd(q, NULL);
    }

    printf("Login state OSStatus: %ld\n",
           (long)status);

    ok = status == errSecSuccess;

cleanup:

    if (attrs)
        CFRelease(attrs);

    if (q)
        CFRelease(q);

    if (data)
        CFRelease(data);

    OPENSSL_cleanse(
        buffer, sizeof(buffer)
    );

    return ok;
}
