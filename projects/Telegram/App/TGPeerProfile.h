#import <UIKit/UIKit.h>
@interface TGPeerProfile : UIViewController
@property(nonatomic,copy) void (^search)(void);
- (instancetype)initWithDialog:(NSDictionary *)dialog jump:(void (^)(uint32_t))jump;
@end

// Account-scoped full chat reaction policy and notification settings.
void TGFetchChatPolicy(NSDictionary *dialog, NSString *slot, void (^done)(NSDictionary *, NSString *));
void TGSetPeerBlocked(NSDictionary *dialog, NSString *slot, BOOL blocked, void (^done)(NSString *));
void TGSetChatMute(NSDictionary *dialog, NSString *slot, BOOL mute, void (^done)(NSString *));
// Full peer details without the reaction catalog request.
void TGFetchPeerDetails(NSDictionary *dialog,NSString *slot,void (^done)(NSDictionary *,NSString *));
