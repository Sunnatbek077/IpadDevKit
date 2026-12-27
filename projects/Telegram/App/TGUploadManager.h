#ifndef TG_UPLOAD_MANAGER_H
#define TG_UPLOAD_MANAGER_H
#import <UIKit/UIKit.h>
#import <dispatch/dispatch.h>
#include <stdint.h>
// Main-queue job state; serial disk I/O. UI compatibility API.
extern NSString * const TGInlineUploadChanged;
BOOL TGForwardWritable(NSDictionary *row, NSSet *kinds);
dispatch_queue_t TGOutboxIO(void);
NSString *TGOutboxPath(NSDictionary *job);
NSString *TGOutboxCommitPath(NSDictionary *job);
NSMutableArray *TGInlineJobs(void);
void TGOutboxRemove(NSDictionary *job);
void TGInlineNotify(void);
UIImage *TGInlineThumbnail(UIImage *source);
NSMutableDictionary *TGInlineBeginScoped(NSString *slot,NSString *peer,NSString *title,NSString *caption,NSProgress *progress,BOOL album,UIImage *thumb,CGSize dimensions,NSUInteger total,BOOL round,double duration,uint32_t root);
NSMutableDictionary *TGInlineBeginTyped(NSString *slot,NSString *peer,NSString *title,NSString *caption,NSProgress *progress,BOOL album,UIImage *thumb,CGSize dimensions,NSUInteger total,BOOL round,double duration);
NSMutableDictionary *TGInlineBegin(NSString *slot,NSString *peer,NSString *title,NSString *caption,NSProgress *progress,BOOL album,UIImage *thumb,CGSize dimensions,NSUInteger total);
void TGOutboxRun(NSMutableDictionary *job,void (^finished)(void));
void TGOutboxPrepare(NSMutableDictionary *job,NSDictionary *target,NSArray *sources,NSData *jpeg,void (^ready)(BOOL));
#endif
