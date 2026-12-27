#import <UIKit/UIKit.h>
void TGOpenOrganization(UIViewController *owner);
// Main-thread completions; nil filters indicate failure, empty array is valid.
void TGOFetchServerFolders(NSString *slot, void (^completion)(NSArray *, NSString *));
NSString *TGOFolderTitle(NSDictionary *filter);
NSArray *TGOFilterIndexedRows(NSDictionary *filter, NSArray *rows);
NSUInteger TGOCountUnreadIndexedRows(NSDictionary *filter, NSArray *rows);
void TGOpenOrganizationWithSelection(UIViewController *owner, void (^selection)(NSDictionary *), void (^closed)(void));

void TG27OpenFolderManager(UIViewController *owner);
void TG27OpenNewFolder(UIViewController *owner);
void TG27OpenFolderDetail(UIViewController *owner, NSDictionary *folder);
void TG27OpenSavedSources(UIViewController *owner);
extern NSString *const TG27FoldersChanged;
