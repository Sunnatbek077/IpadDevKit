#import <UIKit/UIKit.h>
// Only documents with explicit sticker metadata qualify. Unsupported TGS
// features return no animation rather than silently drawing a wrong image.
BOOL TG51StaticSticker(NSDictionary *doc);
BOOL TG45AnimatedSticker(NSDictionary *doc);
NSString *TG46StickerKind(NSDictionary *doc);
void TG46RememberStickerDocuments(NSArray *docs);
BOOL TG45StickerAutoplay(void);
void TG45SetStickerAutoplay(BOOL enabled);
void TG51InvalidateCustomEmoji(NSNumber *documentID,NSString *slot);
void TG51ResolveCustomEmoji(NSNumber *documentID,NSString *slot,void (^done)(NSDictionary *));
BOOL TG46EmojiCandidate(NSDictionary *row);
void TG46ResolveTextEmoji(NSDictionary *row,NSString *slot,void (^done)(NSDictionary *));
NSDictionary *TG45TGSFrames(NSString *path,BOOL (^wanted)(void));
NSDictionary *TG55TGSFrames(NSString *path,BOOL (^wanted)(void),void (^publish)(NSDictionary *));

void TG53InvalidateTextEmoji(NSDictionary *row,NSString *slot);
void TG53WarmEmoji(void);

void TG57TGSAsyncFrames(NSString *path,dispatch_queue_t queue,BOOL (^wanted)(void),void (^publish)(NSDictionary *),void (^done)(NSDictionary *));

void TG61TGSAsyncFrames(NSString *path,NSUInteger pixels,BOOL retry,dispatch_queue_t queue,BOOL (^wanted)(void),void (^publish)(NSDictionary *),void (^done)(NSDictionary *));

void TG64ResolveStandardReaction(NSString *emoji,NSString *slot,void (^done)(NSDictionary *));
void TG64InvalidateStandardReaction(NSString *slot);
void TG64TGSPosterAsync(NSString *path,NSUInteger pixels,dispatch_queue_t queue,BOOL (^wanted)(void),void (^done)(NSDictionary *));

void TG66RememberReactionCatalog(NSArray *rows,NSString *slot);
void TG66WarmReactionCatalog(void);

NSDictionary *TG70ReactionAround(NSString *emoji,NSString *slot);

NSDictionary *TG71CachedStandardReaction(NSString *emoji,NSString *slot);
void TG71TGSAsyncFrames(NSString *path,NSUInteger pixels,BOOL retry,double fpsCap,dispatch_queue_t queue,BOOL (^wanted)(void),void (^publish)(NSDictionary *),void (^done)(NSDictionary *));

void TG84TGSAsyncFrames(NSString *,NSUInteger,BOOL,double,NSUInteger,NSNumber *,dispatch_queue_t,BOOL (^)(void),void (^)(NSDictionary *),void (^)(NSDictionary *));
void TG84TGSPosterAsync(NSString *,NSUInteger,NSUInteger,NSNumber *,dispatch_queue_t,BOOL (^)(void),void (^)(NSDictionary *));
