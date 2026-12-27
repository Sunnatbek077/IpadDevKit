#import <UIKit/UIKit.h>
/* Main-thread, reusable anchored menu. Rows: key, title, group (optional), destructive (optional).
 * Selection runs only after the menu has been removed. No RPC or chat dependencies. */
@interface TGContextMenu : UIView
+ (instancetype)showInView:(UIView *)host anchor:(UIView *)anchor rows:(NSArray *)rows selection:(void (^)(NSString *key))selection;
// Compact themed management variant. Optional header/message; rows may specify icon, disabled, loading.
+ (instancetype)showInView:(UIView *)host anchor:(UIView *)anchor title:(NSString *)title message:(NSString *)message rows:(NSArray *)rows selection:(void (^)(NSString *key))selection;
- (void)dismiss;
@end
