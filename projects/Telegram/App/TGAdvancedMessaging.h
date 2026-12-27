#import <Foundation/Foundation.h>
// Account-scoped operations; callbacks are delivered on the main queue.
void TGAMRequest(NSDictionary *dialog,NSString *slot,NSString *operation,NSDictionary *parameters,void (^done)(NSDictionary *,NSString *));
NSDictionary *TGAMPollMetadata(id media);
NSString *TGAMPollSummary(NSDictionary *poll);
NSDictionary *TGAMPollApplyEvent(NSDictionary *old,NSDictionary *event);
