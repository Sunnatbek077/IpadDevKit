#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
extern NSString * const TGUpdateNotification;
void TGUpdatesStart(void);

void TGUpdatesPause(void);
// Main-thread, account-scoped channel state. Snapshots seed only; never skip a gap.
void TGUpdatesObserveDialogs(NSArray *rows);
void TGUpdatesObserveChannel(NSDictionary *dialog, NSNumber *pts);
void TGUpdatesWatchChannel(NSDictionary *dialog, BOOL visible);
void TGUpdatesChannelHints(NSArray *events);
void TGUpdatesChannelPeers(NSArray *peers);

BOOL TG100BackgroundEnabled(NSString *slot);
void TG100SetBackgroundEnabled(NSString *slot,BOOL enabled);
void TG100ConfigureBackground(void);
void TG100PerformBackgroundFetch(void (^done)(UIBackgroundFetchResult));
