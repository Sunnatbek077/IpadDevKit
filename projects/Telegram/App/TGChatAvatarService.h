#import <UIKit/UIKit.h>
@interface TGChatAvatarService : NSObject
+ (NSString *)keyForRow:(NSDictionary *)row;
+ (UIImage *)cachedAvatarForRow:(NSDictionary *)row;
+ (void)readCachedAvatarForRow:(NSDictionary *)row completion:(void (^)(UIImage *))completion;
+ (void)fetchAvatarForRow:(NSDictionary *)row completion:(void (^)(UIImage *))completion;
@end
