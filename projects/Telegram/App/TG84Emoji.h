#import <Foundation/Foundation.h>
// Return a base for exactly one skin modifier; preserve all other scalars.
NSString *TG84ToneBase(NSString *text,NSUInteger *tone);
NSDictionary *TG84ResolveEmoji(NSDictionary *byText,NSString *text);
// Input is a validated mutable Lottie tree. Never recolor coordinates/opacity.
BOOL TG84ApplyTone(NSMutableDictionary *root,NSUInteger tone);
