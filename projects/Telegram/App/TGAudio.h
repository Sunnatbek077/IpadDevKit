#import <UIKit/UIKit.h>
void TGAudioMetadata(NSDictionary *media, NSMutableDictionary *doc);
BOOL TGAudioIsAudio(NSDictionary *doc);
void TGAudioPlay(NSString *path, NSDictionary *doc, UIViewController *controller);

extern NSString *const TGAudioChanged;
NSDictionary *TGAudioState(void);
BOOL TGAudioMatches(NSDictionary *doc);
void TGAudioToggle(void);
void TGAudioSeek(double fraction);
void TGAudioRate(void);
void TGAudioStop(void);
NSDictionary *TGAudioSelect(NSDictionary *doc, NSArray *next, UIViewController *controller);
void TGAudioFileReady(NSString *path, NSDictionary *doc, UIViewController *controller);
void TGAudioFileFailed(NSDictionary *doc);
UIImage *TGAudioControlIcon(BOOL playing, UIColor *color);
@interface TGAudioWave : UIControl
@property(nonatomic,strong) NSData *samples;
@property(nonatomic,strong) UIColor *accent;
@property(nonatomic) double progress;
@end
