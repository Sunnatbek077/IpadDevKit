#import <UIKit/UIKit.h>
// Reuse Contacts' existing authenticated, serialized RPC; no webpage requests to external hosts.
void TG23OpenSearch(UIViewController *owner, NSString *slot, NSString *query);
void TG23FetchPreview(NSString *url, NSString *slot, void (^done)(NSDictionary *preview, NSString *error));
