#ifndef TG_PRIVACY_CACHE_H
#define TG_PRIVACY_CACHE_H
#import <Foundation/Foundation.h>
#include "auth_store.h"
/* Main-thread-only, process lifetime snapshots. Never write security data to disk. */
static inline NSString *TGPrivacyCacheOwner(void) {
    if(tg_auth_store_disabled())return nil;
    const char *slot=tg_auth_store_slot();return slot?[NSString stringWithUTF8String:slot]:nil;
}
static inline NSMutableDictionary *TGPrivacyCacheEntries(void) {
    static NSMutableDictionary *entries; static NSString *owner;
    NSString *current=TGPrivacyCacheOwner();
    if(!current||![owner isEqual:current]){entries=[NSMutableDictionary dictionary];owner=[current copy];}
    if(!entries)entries=[NSMutableDictionary dictionary];return entries;
}
static inline NSDictionary *TGPrivacyCacheRead(NSString *key) {NSMutableDictionary *entries=TGPrivacyCacheEntries();return TGPrivacyCacheOwner()?entries[key]:nil;}
static inline void TGPrivacyCacheWrite(NSString *key,NSDictionary *value) {
    if(!TGPrivacyCacheOwner())return;
    if(value)TGPrivacyCacheEntries()[key]=@{@"data":[value copy],@"time":@([[NSDate date] timeIntervalSince1970])};
    else [TGPrivacyCacheEntries() removeObjectForKey:key];
}
static inline BOOL TGPrivacyCacheFresh(NSDictionary *entry) {
    double age=[[NSDate date] timeIntervalSince1970]-[entry[@"time"] doubleValue];return entry&&age>=0&&age<60;
}
#endif
