#import <UIKit/UIKit.h>
#import "TGPhotoService.h"
void TGVideoMetadata(NSDictionary *media,NSMutableDictionary *metadata);
void TG43RememberGIFDocuments(NSArray *docs);
BOOL TGVideoIsGIF(NSDictionary *doc);
BOOL TGVideoIsVideo(NSDictionary *doc);
BOOL TGVideoCanStream(NSDictionary *doc);
CGFloat TGVideoHeight(NSDictionary *doc);
NSString *TGVideoDuration(NSDictionary *doc);
NSDictionary *TGVideoThumb(NSDictionary *doc);
void TGVideoPlay(NSString *path,UIViewController *controller,NSDictionary *doc);

@class AVPlayerViewController;
void TGInstallVideoExportControls(AVPlayerViewController *controller,NSDictionary *doc);
