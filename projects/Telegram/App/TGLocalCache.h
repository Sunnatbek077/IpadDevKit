#import <Foundation/Foundation.h>
#include <stdint.h>
void TGCacheRead(NSString *key,void (^completion)(NSArray *));
void TGCacheWrite(NSString *key,NSArray *rows);

// v53117: all callbacks on main; owner/slot checked at enqueue, open and completion.
void TGSyncLoad(void (^completion)(NSDictionary *snapshot));
void TGSyncStore(NSString *scope,NSDictionary *old,NSDictionary *next,NSDictionary *delivery,void (^completion)(BOOL,NSNumber *));
void TGSyncAcknowledge(NSNumber *journalID, NSString *slot);
void TGSyncSeedMany(NSDictionary *cursors);
void TGSyncReadCursor(NSString *scope,void (^completion)(BOOL,NSDictionary *));

// Account-scoped clear-through floor prevents late cache writes from restoring cleared history.
void TGCacheClearThrough(NSString *peerKey, uint32_t maxID, NSString *slot, void (^completion)(BOOL));
// Atomically prune the peer from cached dialog lists; optional history eviction on leave.
void TGCacheRemoveDialog(NSString *peerKey,NSString *slot,BOOL purgeHistory,void (^completion)(BOOL));

// Background-only barrier after credentials have been disabled.
void TGCacheDrainForLogout(void);
