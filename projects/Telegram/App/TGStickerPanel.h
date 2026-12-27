#import <UIKit/UIKit.h>
@interface TGStickerPanel : UIViewController
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,copy) NSDictionary *dialog;
@property(nonatomic) BOOL canGIFs,canStickers;
@property(nonatomic,copy) void (^closed)(void);
- (void)stop;
@property(nonatomic,copy) void (^selected)(NSDictionary *document);
@end
void TGStickerSend(NSDictionary *document,NSDictionary *dialog,uint32_t reply,NSString *slot,void (^completion)(NSString *error));

void TGStickerWarmLibrary(NSString *slot);

// Verifies server installation by refetching the authoritative installed list.
void TGStickerInstallVerified(NSDictionary *pack,NSString *slot,void (^done)(NSDictionary *installed,NSString *error));

NSDictionary *TG92StickerPreviewPhoto(NSDictionary *,NSDictionary *);
NSDictionary *TG92StickerPackPreviewPhoto(NSDictionary *);
