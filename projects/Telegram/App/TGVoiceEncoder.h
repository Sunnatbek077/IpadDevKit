#import <Foundation/Foundation.h>
// Reads a local PCM recording in bounded blocks; returns Telegram voice metadata.
NSDictionary *TGVoiceEncode(NSURL *input, NSURL *output);
