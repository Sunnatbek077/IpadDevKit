#import <Foundation/Foundation.h>
#include "TG83MediaDiskPolicy.h"
NSInteger TG83DiskMode(void);
void TG83SetDiskMode(NSInteger mode);
uint64_t TG83CacheLimit(TG83DiskKind kind);
BOOL TG83JPEGWrite(NSString *directory, NSString *path, NSData *data, TG83DiskKind kind);
void TG83Touch(NSString *path);
// Only exact source identities join. Callback is delivered off the registry lock,
// on the completing thread; each consumer dispatches to its own decoder queue.
typedef void (^TG83RawCompletion)(NSData *, NSString *, BOOL);
BOOL TG83RawJoin(NSString *identity,TG83RawCompletion callback);
void TG83RawFinish(NSString *identity,NSData *data,NSString *error);
void TG83RawPromote(NSString *identity);
NSSet *TG83RawPrioritySnapshot(void);

void TG83RetireAccount(NSString *owner, NSString *slot);
