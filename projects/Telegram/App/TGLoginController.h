#import <UIKit/UIKit.h>
@interface TGLoginController : UIViewController
@property(nonatomic,copy) void (^authorized)(void);
@property(nonatomic,copy) NSString *accountLabel;
@property(nonatomic,copy) NSArray *excludedUserIDs;
@property(nonatomic,strong) NSNumber *authorizedUserID;
@property(nonatomic,copy) NSDictionary *authorizedProfile;
@end
