#import <UIKit/UIKit.h>

@interface TGAppDelegate :
    UIResponder <UIApplicationDelegate>

@property(nonatomic, strong) UIWindow *window;

// Called only after explicit in-app confirmation of irreversible server account deletion.
- (void)tg100DeleteAccountForSlot:(NSString *)slot proof:(NSDictionary *)proof;

@end
