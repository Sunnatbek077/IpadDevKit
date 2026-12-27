#import <UIKit/UIKit.h>

@interface TGChatCell : UITableViewCell

- (void)configure:
    (NSDictionary *)row;

- (void)applyRealAvatar:(UIImage *)image forKey:(NSString *)key;
- (void)tgSetPersistentSelected:(BOOL)selected;
@end
