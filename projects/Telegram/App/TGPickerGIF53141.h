#import <UIKit/UIKit.h>
// Main thread API. Request only visible documents; compressed cache is separate from chat downloads.
NSString *TG41GIFKey(NSDictionary *doc,NSString *slot);
NSDictionary *TG41GIFCached(NSString *key);
void TG41GIFSetWanted(NSSet *keys);
void TG43GIFSetChatWanted(NSSet *keys);
void TG51GIFSetReactionWanted(NSSet *keys);
void TG73GIFSetTapWanted(NSSet *keys);
BOOL TG43GIFAutoplayEnabled(void);
void TG43GIFSetAutoplay(BOOL enabled);
extern NSString * const TG55AnimationReadyNotification;
// TGS callback may deliver progressive poster/loop updates before final output.
void TG41GIFRequest(NSDictionary *doc,NSString *slot,void (^done)(NSDictionary *animation));
void TG41GIFClearMemory(void);

NSString *TG42GIFFailure(NSString *key);
void TG42GIFRetryReference(NSString *key);
BOOL TG42GIFHasWork(void);

// TGS fixed-cadence progressive playback (main thread).
void TG56PresentPlayback(UIImageView *view,NSString *key,NSDictionary *animation,BOOL play);
void TG56StopPlayback(UIImageView *view);
BOOL TG56PlaybackActive(UIImageView *view);

NSString *TG61GIFKey(NSDictionary *doc,NSString *slot,NSUInteger pixels);
void TG61GIFRequest(NSDictionary *doc,NSString *slot,NSUInteger pixels,void (^done)(NSDictionary *animation));

NSString *TG64ReactionPosterKey(NSDictionary *doc,NSString *slot);
void TG64ReactionPosterRequest(NSDictionary *doc,NSString *slot);

BOOL TG64ReactionPosterCanRequest(NSString *key);

void TG68PresentReactionPlayback(UIImageView *view,NSString *key,NSDictionary *animation,BOOL oneShot);

NSString *TG68ReactionAnimationKey(NSDictionary *doc,NSString *slot);
void TG68ReactionAnimationRequest(NSDictionary *doc,NSString *slot);

void TG69GIFSetMenuWanted(NSSet *keys);

void TG70PresentReactionAt(UIImageView *view,NSString *key,NSDictionary *animation,CFTimeInterval epoch);

NSString *TG71EffectKey(NSDictionary *doc,NSString *slot);
void TG71EffectRequest(NSDictionary *doc,NSString *slot);
void TG71GIFSetWarmWanted(NSSet *keys);

UIImage *TG101VisibleReactionImage(UIImage *candidate,UIImage *fallback);
void TG101PresentCenterReactionAt(UIImageView *view,NSString *key,NSDictionary *animation,CFTimeInterval epoch);
