#import <UIKit/UIKit.h>
NSDictionary *TGPhotoMetadata(NSDictionary *media);
NSString *TGPhotoKey(NSDictionary *photo,BOOL large);
UIImage *TGPhotoCached(NSDictionary *photo,BOOL large);
// Main thread only. Returns NO when no download was started (busy or cooldown).
BOOL TGPhotoFetch(NSDictionary *photo,BOOL large,void (^completion)(UIImage *,NSString *));
void TGPhotoClearMemory(void);

NSDictionary *TGStickerPhoto(NSDictionary *doc);

UIImage *TGPhotoPickerPlaceholder(NSDictionary *photo);

// Main thread: prioritize queued picker requests matching the visible viewport.
void TGPhotoPrioritizePickerKeys(NSSet *keys);

// Main thread: clear cooldown for an authenticated refreshed sticker reference.
void TG52PhotoRetry(NSDictionary *photo);
