#import <Foundation/Foundation.h>
NSArray *TGAdvancedReactionRows(NSDictionary *raw);
NSString *TGAdvancedPeerKey(NSDictionary *peer);
BOOL TGAdvancedCanPin(NSDictionary *dialog);
BOOL TGAdvancedLayerSupported(void);
typedef void (^TGAdvancedCompletion)(NSArray *events,NSString *error);
void TGAdvancedSetReaction(NSDictionary *dialog,uint32_t mid,id emoji,TGAdvancedCompletion done);
void TGAdvancedSetPin(NSDictionary *dialog,uint32_t mid,BOOL unpin,BOOL local,TGAdvancedCompletion done);
