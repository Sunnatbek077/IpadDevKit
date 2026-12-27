#import <Foundation/Foundation.h>
#import "TG84Emoji.h"
#include <assert.h>
int main(void){@autoreleasepool{
 NSUInteger tone=0;
 assert([TG84ToneBase(@"🖕🏻",&tone) isEqual:@"🖕"]&&tone==1);
 assert([TG84ToneBase(@"👍🏿",&tone) isEqual:@"👍"]&&tone==5);
 assert(!TG84ToneBase(@"👍🏻🏿",&tone));
 NSDictionary *doc=@{@"id":@42,@"mime_type":@"application/x-tgsticker"};
 NSDictionary *r=TG84ResolveEmoji(@{@"👍":doc,@"👍🏾":doc},@"👍🏾");
 assert([r[@"tg84Tone"] intValue]==4&&!doc[@"tg84Tone"]);
 NSDictionary *distinct=@{@"id":@43,@"mime_type":@"application/x-tgsticker"};
 assert(TG84ResolveEmoji(@{@"👍":doc,@"👍🏾":distinct},@"👍🏾")==distinct);
 NSString *json=@"{\"fitz\":[{\"o\":16711680,\"f12\":65280,\"f3\":255,\"f4\":0,\"f5\":0,\"f6\":0}],\"layers\":[{\"ty\":\"fl\",\"c\":{\"k\":[1,0,0,0.5]},\"position\":[1,0,0]}]}";
 NSMutableDictionary *root=[NSJSONSerialization JSONObjectWithData:[json dataUsingEncoding:NSUTF8StringEncoding] options:NSJSONReadingMutableContainers error:NULL];
 assert(TG84ApplyTone(root,1));
 NSArray *k=root[@"layers"][0][@"c"][@"k"];
 assert([k[0] doubleValue]==0&&[k[1] doubleValue]==1&&[k[3] doubleValue]==0.5);
 assert([root[@"layers"][0][@"position"][0] intValue]==1);
 assert(!TG84ApplyTone([NSMutableDictionary new],2));
 puts("emoji53184-runtime-test PASS");
}return 0;}
