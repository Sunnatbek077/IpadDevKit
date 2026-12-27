#import <UIKit/UIKit.h>
@interface TGProfileEditController : UITableViewController
- (void)tg105SeedProfile:(NSDictionary *)profile avatar:(UIImage *)avatar;
- (instancetype)initWithUserID:(NSNumber *)uid onChange:(void (^)(void))onChange;
@end
