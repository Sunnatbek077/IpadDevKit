#import <Foundation/Foundation.h>
void TGForwardMessage(NSDictionary *from,NSDictionary *to,uint32_t mid,void (^completion)(NSString *));

void TGForwardBatch(NSDictionary *from,NSDictionary *to,NSArray *ids,void (^completion)(NSString *));
