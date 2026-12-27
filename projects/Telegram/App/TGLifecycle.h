#import <Foundation/Foundation.h>
typedef void (^TGLifecycleCompletion)(NSString *error);
void TGLifecycleChange(NSDictionary *dialog, uint32_t mid, NSString *text, BOOL revoke, TGLifecycleCompletion done);

void TGLifecycleDeleteBatch(NSDictionary *dialog, NSArray *ids, BOOL revoke, TGLifecycleCompletion done);
