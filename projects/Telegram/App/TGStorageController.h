#import <UIKit/UIKit.h>
@interface TGStorageController : UITableViewController
@end
// Invoke once after account selection, before creating authenticated UI.
void TGStorageApplyPending(void (^completion)(void));
BOOL TGStorageAutoPreviewEnabled(BOOL video);
