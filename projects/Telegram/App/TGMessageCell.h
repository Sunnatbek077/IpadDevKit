#import <UIKit/UIKit.h>

extern NSString *const TGRoundPlaybackChanged;
// Main-thread snapshot; counters do not change the FPS display.
NSDictionary *TGRenderCounters(void);

@interface TGMessageCell : UITableViewCell

+ (CGFloat)heightForMessage:
    (NSDictionary *)message
    width:(CGFloat)width;

- (void)configureMessage:
    (NSDictionary *)message;

@property(nonatomic,copy) void (^tgBotAction)(NSDictionary *,uint32_t);
- (BOOL)tgBotHit:(CGPoint)p;
- (void)tgBotSetBusy:(BOOL)busy;
@property(nonatomic,copy) void (^tgUploadAction)(NSDictionary *);
@property(nonatomic,copy) void (^tgOpenPhoto)(NSDictionary *);
@property(nonatomic,copy) void (^tgPollVoters)(NSDictionary *);
@property(nonatomic,copy) void (^tgPollAction)(NSDictionary *, NSArray *);
- (BOOL)tgPollHit:(CGPoint)p;
- (BOOL)tg76ReactionHit:(CGPoint)p;
@property(nonatomic,copy) void (^tgToggleReaction)(NSDictionary *, id);
- (void)tgSetReactionPeerAvatar:(UIImage *)avatar;
@property(nonatomic,copy) void (^tgOpenSender)(NSDictionary *);
@property(nonatomic,copy) void (^tgOpenForwardOrigin)(NSDictionary *);
@property(nonatomic,copy) void (^tgOpenMention)(NSString *);
@property(nonatomic,copy) void (^tg93OpenComments)(NSDictionary *);
- (BOOL)tg93CommentsHit:(CGPoint)p;
- (NSString *)tg92URLAtPoint:(CGPoint)p;
- (BOOL)tg115TextAreaContainsPoint:(CGPoint)p;
- (void)tg115ActivateTextAtPoint:(CGPoint)p;
@property(nonatomic,copy) void (^tgQuickForward)(NSDictionary *);
@property(nonatomic,copy) void (^tgOpenReply)(NSDictionary *);
- (void)tgSetSearchQuery:(NSString *)query;
- (void)tgSetReplyJumpHighlighted:(BOOL)highlighted;
- (void)tgShowReplyJumpHighlightRemaining:(NSTimeInterval)remaining;
- (void)tgLoadPhoto;
- (NSDictionary *)tgAlbumMessageAtPoint:(CGPoint)point;
- (UIView *)tgRoundContextSnapshotInView:(UIView *)view rect:(CGRect *)rect;
- (BOOL)tgTimelineHit:(CGPoint)p;
- (void)tgSetGroupAvatar:(UIImage *)image key:(NSString *)key;
- (void)tgRoundContextAttachToView:(UIView *)view;
- (CGRect)tgRoundContextRectInView:(UIView *)view;
- (CGRect)tgContextRectInView:(UIView *)view;
- (void)tgContextSetBubbleHidden:(BOOL)hidden;
- (UIView *)tgContextSnapshotInView:(UIView *)view rect:(CGRect *)rect;
- (BOOL)tgReplyHit:(CGPoint)point;
- (uint32_t)tgReplyMessageID;
- (void)tgReplyDrag:(CGFloat)distance armed:(BOOL)armed;
- (void)tgReplyReset:(BOOL)animated;
@property(nonatomic,copy) void (^tgOpenDocument)(NSDictionary *);
- (void)tgUpdateDocument;
- (void)tgPlayRoundPath:(NSString *)path document:(NSDictionary *)doc;
- (void)tgPlayRoundPath:(NSString *)path document:(NSDictionary *)doc automatic:(BOOL)automatic;
+ (NSDictionary *)tgRoundState;
+ (BOOL)tgRoundMatchesRow:(NSDictionary *)row peer:(NSString *)peer slot:(NSString *)slot;
+ (BOOL)tgRoundStarting;
+ (void)tgToggleActiveRound;
- (void)tgDetachRound;
- (void)tgSyncRound;
- (void)tgSetRoundGeometry:(BOOL)expanded active:(BOOL)active duration:(NSTimeInterval)duration;
+ (void)tgStopActiveRound;
- (void)tgAudioPlaybackChanged;
- (void)tgUpdateVoiceReceipt:(BOOL)unread;
- (void)tgUpdateReceipt:(NSDictionary *)row;
- (NSUInteger)tg73ApplyReactionRow:(NSDictionary *)row;
- (void)tg73StartPendingReaction;
@end

// Actual Telegram reaction artwork for menus, static until a user selects a reaction.
UIImageView *TG69NewReactionPreview(id emoji);
void TG69RequestReactionTap(UITableView *table,uint32_t mid,id emoji);
// Prepare independent of the visible capsule; commit model presentation only at readiness.
void TG74PrepareReactionTap(UITableView *table,uint32_t mid,id emoji,void (^commit)(void));
BOOL TG74ReactionPreparing(UITableView *table);

void TG71WarmReactionMenu(UITableView *table,NSArray *symbols);
BOOL TG71ReactionPlaying(UITableView *table);

BOOL TG72ReactionVisualBusy(UITableView *table);
void TG72CancelReactionVisual(UITableView *table);
