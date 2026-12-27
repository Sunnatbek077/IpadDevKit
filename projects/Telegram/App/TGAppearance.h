#import <UIKit/UIKit.h>
UIColor *TGThemeColor(NSString *role);
CGFloat TGThemeFontSize(void);
CGFloat TGThemeRadius(void);
void TGThemeApply(void);
void TGThemeApplyChrome(UIViewController *controller);
void TGThemeSearch(UISearchBar *search);
void TGThemeField(UITextField *field);
void TGThemeTable(UITableView *table);
void TGThemeCell(UITableViewCell *cell);
void TGThemeHeader(UIView *view);
BOOL TGThemeIsDark(void);
@interface TGAppearanceController : UITableViewController
@end
CGFloat TGThemeSpacing(void);
CGFloat TGThemeDensity(void);
CGFloat TGThemeInterfaceScale(void);
BOOL TGThemeSquareAvatar(void);
BOOL TGThemeFPS(void);
BOOL TGThemeMotion(void);
void TGThemeWallpaper(UITableView *table, NSString *peer);
void TGThemeConversationCanvas(UIView *view, UITableView *table, NSString *peer);
void TGThemeChooseChatWallpaper(UIViewController *owner, NSString *peer);

// Main-thread appearance generation; changes only when preferences are reloaded.
NSUInteger TGThemeRevision(void);
