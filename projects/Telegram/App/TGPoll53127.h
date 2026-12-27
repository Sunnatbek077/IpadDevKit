#import <UIKit/UIKit.h>
BOOL TG27PollCanVote(NSDictionary *poll);
BOOL TG27PollOptionsValid(NSDictionary *poll, NSArray *options);
CGFloat TG27PollHeight(NSDictionary *poll, CGFloat width);
@interface TGPoll53127 : UIView
@property(nonatomic,copy) void (^action)(NSArray *options); // nil refresh, empty retract
@property(nonatomic,copy) void (^votersAction)(void);
- (void)configure:(NSDictionary *)poll;
@end
