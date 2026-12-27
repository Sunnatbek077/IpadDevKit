#import <Foundation/Foundation.h>
// Bounded, property-list-compatible copy of incoming markup.
NSDictionary *TGBotMarkup(id raw);
void TGBotCallback(NSDictionary *dialog,NSString *slot,uint32_t mid,NSData *data,void (^done)(NSDictionary *,NSString *));

// Main queue completion; results are not inserted into the persistent dialog index.
void TGDiscoverySearch(NSString *query,NSString *slot,void (^done)(NSArray *,NSString *));
