#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

typedef void (^TGProfileCompletion)(
    NSDictionary *profile,
    UIImage *avatar,
    NSString *error
);

@interface TGProfileService : NSObject

+ (void)fetchProfile:
    (TGProfileCompletion)completion;

@end
