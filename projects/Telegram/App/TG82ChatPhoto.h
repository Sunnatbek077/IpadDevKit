#import <UIKit/UIKit.h>
// Prepares bounded JPEG off the main thread; caller owns selection.
void TG82PreparePhoto(UIImage *image,void (^completion)(NSData *jpeg,UIImage *preview));
// Uploads parts on one transport; the caller must attach the returned InputChatPhoto to a confirmed chat.
void TG82UploadChatPhoto(NSData *jpeg,NSString *slot,void (^progress)(NSUInteger percent),void (^completion)(NSDictionary *photo,NSString *error));

void TG91UploadStickerBytes(NSData *data,NSString *name,NSString *slot,void (^progress)(NSUInteger),void (^completion)(NSDictionary *,NSString *));
