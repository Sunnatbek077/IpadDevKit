#import <UIKit/UIKit.h>
typedef void (^TGCMCompletion)(NSString *error);
typedef void (^TGCMRoute)(NSDictionary *row);
typedef NS_ENUM(NSUInteger,TGCMAction){TGCMArchive,TGCMUnarchive,TGCMPin,TGCMUnpin,TGCMUnread,TGCMRead,TGCMClear,TGCMTop,TGCMDeleteChat,TGCMDeleteBoth,TGCMRemoveContact,TGCMBlock,TGCMUnblock,TGCMMute,TGCMUnmute,TGCMLeave,TGCMDeleteGroup,TGCMReportSpam};
NSString *TGCMCurrentSlot(void);
BOOL TGCMSlotValid(NSString *slot);
void TGCMPerform(TGCMAction action, NSDictionary *row, NSString *slot, TGCMCompletion done);
BOOL TG49CanReadFolderRow(NSDictionary *row);
void TG46ReadFolderRows(NSArray *rows,NSString *slot,void (^done)(NSUInteger,NSUInteger,NSString *));
UIViewController *TGCMCallsTabRoot(NSString *slot, TGCMRoute route);
UIViewController *TGCMContactsTabRoot(NSString *slot, TGCMRoute route);
void TGCMOpenContacts(UIViewController *owner, NSString *slot, TGCMRoute route);
void TGCMShowError(UIViewController *owner, NSString *error);
extern NSString *const TGCMHistoryCleared;
extern NSString *const TGCMContactsChanged;

// Shared iOS 8 management entry point, independently validates the server dialog.
void TG24PresentManagement(UIViewController *owner, NSDictionary *row, NSString *slot);
extern NSString *const TG24DialogChanged;
void TG24CancelPendingManagement(UIViewController *owner);
void TG24QuickManagement(UIViewController *owner,NSDictionary *row,NSString *slot,TGCMAction action);

// Immediate, locally rendered theme menu; validation happens after selection.
void TG25PresentAnchoredManagement(UIViewController *owner,NSDictionary *row,NSString *slot,UIView *anchor,NSArray *extras,void (^extraPick)(NSString *));
void TG25QuickAnchoredManagement(UIViewController *owner,NSDictionary *row,NSString *slot,UIView *anchor,TGCMAction action);
