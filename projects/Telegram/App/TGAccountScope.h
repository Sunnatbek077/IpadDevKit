#ifndef TG_ACCOUNT_SCOPE_H
#define TG_ACCOUNT_SCOPE_H
#import <Foundation/Foundation.h>
#include "auth_store.h"
static inline NSString *TGAccountTempDirectory(void){
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    NSString *dir=[[NSTemporaryDirectory() stringByAppendingPathComponent:@"TelegramLegacyAccounts"] stringByAppendingPathComponent:slot];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:NULL];
    return dir;
}
#endif
