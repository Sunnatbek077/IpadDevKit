#import <UIKit/UIKit.h>
#include <stdint.h>

@interface TGConversationController :
    UIViewController

- (instancetype)initWithDialog:
    (NSDictionary *)dialog;

- (void)tgOpenSearchMessageID:(uint32_t)mid;
- (void)tg107RecoverVisibleHistory;
- (BOOL)tg96MatchesDialog:(NSDictionary *)dialog;
@end

// Shared thread conversation UI (channel discussions and forum topics).
UIViewController *TGSharedOpenForumTopic(NSDictionary *dialog, NSDictionary *topic);

UIViewController *TGSharedOpenForumSearchResult(NSDictionary *dialog, NSDictionary *topic, uint32_t mid);

UIViewController *TG28OpenDiscussionResult(NSDictionary *channel,NSDictionary *group,uint32_t post,uint32_t root,uint32_t comment);
