#import <Foundation/Foundation.h>
extern NSString * const TGReadStateNotification;
void TGReadVisible(NSDictionary *dialog, uint32_t mid);
void TGTypingSend(NSDictionary *dialog, BOOL typing);
void TGReadEvents(NSArray *events);
BOOL TGVoiceUnread(NSDictionary *row, NSDictionary *dialog);
void TGVoicePlaybackStarted(NSDictionary *doc);
extern NSString * const TGVoiceReceiptNotification;
void TGReadSeed(NSDictionary *row);
uint32_t TGReadOutbox(NSDictionary *dialog);
NSString *TGTypingText(NSString *key);
NSDictionary *TGReadDecorate(NSDictionary *row);
NSDictionary *TGReadMerge(NSDictionary *row);

void TG29ReadBegin(NSDictionary *row);
void TG29ReadFinish(NSDictionary *row,BOOL historyOK,BOOL markOK);
void TG29UnreadReset(NSDictionary *row);
