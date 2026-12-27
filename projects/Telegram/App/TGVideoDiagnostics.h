#ifndef TG_VIDEO_DIAGNOSTICS_H
#define TG_VIDEO_DIAGNOSTICS_H
#import <Foundation/Foundation.h>
void TGVideoDiag(NSString *event, NSString *fields);
void TGVideoDiagError(NSString *event, NSError *error);
#endif
