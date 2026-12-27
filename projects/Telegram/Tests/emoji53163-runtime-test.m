#import <Foundation/Foundation.h>
#import <dispatch/dispatch.h>
#include <stdlib.h>
#include <stdio.h>
#include <stdbool.h>
#include <stdint.h>
#define TG_DC_MAX_ID 5
// macOS host fixture doesn't set iOS file protection flags.
#define NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication 0
static NSString *testSlot;
static BOOL tg_auth_store_disabled(void){return NO;}
static BOOL tg_auth_store_matches(const char *slot){return [testSlot isEqual:[NSString stringWithUTF8String:slot]];}
static const char *tg_auth_store_slot(void){return testSlot.UTF8String;}
static void TGPerfMetric(NSString *key,double value){(void)key;(void)value;}
static NSDictionary *TGDocumentMetadata(NSDictionary *media){return media[@"document"];}
static BOOL TG45AnimatedSticker(NSDictionary *doc){return [doc[@"tg45StickerKind"] length]!=0;}
typedef void (^RPCCompletion)(id,NSString *);
static NSMutableArray *requests,*completions,*standardRPC;
static void TG26RPC(NSString *method,NSDictionary *args,NSString *slot,BOOL mutation,RPCCompletion done){
    (void)slot;(void)mutation;
    if([method isEqual:@"messages.getStickerSet"]){[standardRPC addObject:[done copy]];return;}
    if(![method isEqual:@"messages.getCustomEmojiDocuments"])abort();
    [requests addObject:args[@"document_id"]];[completions addObject:[done copy]];
}
#import "TG84Emoji.h"
#include "TG63EmojiService.inc"
static NSMutableArray *reactionRPC;
static void TG26RawRPC(NSData *body,NSString *type,NSString *slot,BOOL mutation,RPCCompletion done){
    (void)slot;(void)mutation;
    const uint8_t expected[]={0xac,0xa0,0xde,0x18,0,0,0,0};
    if(![type isEqual:@"messages.AvailableReactions"]||![body isEqual:[NSData dataWithBytes:expected length:sizeof(expected)]])abort();
    [reactionRPC addObject:[done copy]];
}
#include "TG64ReactionCatalog.inc"
#define CHECK(x) do {if(!(x)){fprintf(stderr,"FAIL line %d: %s\n",__LINE__,#x);exit(1);}}while(0)
static void Spin(BOOL (^ready)(void)){
    NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:5];
    while(!ready()&&[deadline timeIntervalSinceNow]>0)[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.01]];
    CHECK(ready());
}
static NSDictionary *Raw(NSNumber *key,NSUInteger reference){
    uint8_t byte=(uint8_t)reference;
    return @{@"id":key,@"access_hash":@555,@"size":@1234,@"dc_id":@2,@"file_reference":[NSData dataWithBytes:&byte length:1],@"mime_type":@"application/x-tgsticker",@"attributes":@[@{@"_":@"documentAttributeCustomEmoji",@"alt":@"👍",@"text_color":@YES,@"free":@YES}]};
}
static void Reply(NSUInteger i,NSArray *docs,NSString *error){RPCCompletion cb=completions[i];cb(docs,error);}
static NSArray *Documents(NSArray *ids){NSMutableArray *res=[NSMutableArray new];for(NSNumber *key in ids)[res addObject:Raw(key,1)];return res;}
int main(void){@autoreleasepool{
    testSlot=[@"emoji63-test-" stringByAppendingString:NSUUID.UUID.UUIDString];NSString *firstSlot=testSlot;
    requests=[NSMutableArray new];completions=[NSMutableArray new];
    __block NSUInteger hits=0;
    for(NSUInteger i=1;i<=48;i++)TG51ResolveCustomEmoji(@(i),testSlot,^(NSDictionary *d){CHECK(d!=nil);hits++;});
    TG51ResolveCustomEmoji(@1,testSlot,^(NSDictionary *d){CHECK(d!=nil);hits++;});
    Spin(^BOOL{return requests.count==1;});CHECK([requests[0] count]==32);
    Reply(0,Documents(requests[0]),nil);
    Spin(^BOOL{return requests.count==2;});CHECK([requests[1] count]==16);
    Reply(1,Documents(requests[1]),nil);
    CHECK(hits==49);CHECK(TG63State.docs.count==48);
    TG51ResolveCustomEmoji(@1,testSlot,^(NSDictionary *d){CHECK([d[@"tg63TextColor"] boolValue]);hits++;});CHECK(hits==50);
    CHECK(requests.count==2);
    // Negative cache for omitted document; unrelated server document never enters cache.
    __block BOOL missing=NO;TG51ResolveCustomEmoji(@999,testSlot,^(NSDictionary *d){CHECK(!d);missing=YES;});
    Spin(^BOOL{return requests.count==3;});Reply(2,@[Raw(@998,1)],nil);CHECK(missing);CHECK(!TG63State.docs[@998]);
    missing=NO;TG51ResolveCustomEmoji(@999,testSlot,^(NSDictionary *d){CHECK(!d);missing=YES;});CHECK(missing&&requests.count==3);
    // Invalidation refreshes the reference and does not invalidate the actual media cache.
    TG51InvalidateCustomEmoji(@1,testSlot);
    __block BOOL fresh=NO;TG51ResolveCustomEmoji(@1,testSlot,^(NSDictionary *d){uint8_t v=0;[d[@"file_reference"] getBytes:&v length:1];CHECK(v==2);fresh=YES;});
    Spin(^BOOL{return requests.count==4;});Reply(3,@[Raw(@1,2)],nil);CHECK(fresh);
    // Wait for real, asynchronous persistence and simulate a service restart.
    Spin(^BOOL{return !TG63State.saveScheduled;});dispatch_sync(TG63IO(),^{});
    CHECK([[NSFileManager defaultManager] fileExistsAtPath:TG63DiskPath(testSlot)]);
    TG63State=nil;__block BOOL restored=NO;
    TG51ResolveCustomEmoji(@1,testSlot,^(NSDictionary *d){CHECK(d!=nil);uint8_t v=0;[d[@"file_reference"] getBytes:&v length:1];CHECK(v==2);restored=YES;});
    Spin(^BOOL{return restored;});CHECK(requests.count==4);
    // An account switch discards callbacks and old responses.
    TG51ResolveCustomEmoji(@500,testSlot,^(NSDictionary *d){(void)d;abort();});
    Spin(^BOOL{return requests.count==5;});testSlot=[@"emoji63-test-" stringByAppendingString:NSUUID.UUID.UUIDString];
    TG51ResolveCustomEmoji(@500,testSlot,^(NSDictionary *d){CHECK(d!=nil);hits++;});
    Reply(4,@[Raw(@500,1)],nil);Spin(^BOOL{return requests.count==6;});Reply(5,@[Raw(@500,2)],nil);CHECK(hits==51);
    Spin(^BOOL{return !TG63State.saveScheduled;});dispatch_sync(TG63IO(),^{});
    [[NSFileManager defaultManager] removeItemAtPath:TG63DiskPath(firstSlot).stringByDeletingLastPathComponent error:nil];
    [[NSFileManager defaultManager] removeItemAtPath:TG63DiskPath(testSlot).stringByDeletingLastPathComponent error:nil];
    // First standard lookup waits for bounded disk read. Reopening reuses the
    // persisted catalog without another messages.getStickerSet request.
    standardRPC=[NSMutableArray new];testSlot=[@"emoji87-test-" stringByAppendingString:NSUUID.UUID.UUIDString];
    __block NSUInteger standardHits=0;
    TG51ResolveEmoji(nil,@"👍🏾",testSlot,^(NSDictionary *d){CHECK([d[@"id"] isEqual:@700]);CHECK([d[@"tg84Tone"] intValue]==4);standardHits++;});
    Spin(^BOOL{return standardRPC.count==1;});
    NSMutableDictionary *base=[Raw(@700,1) mutableCopy];base[@"attributes"]=@[@{@"_":@"documentAttributeSticker",@"alt":@"👍"}];
    RPCCompletion stdReply=standardRPC[0];stdReply(@{@"_":@"messages.stickerSet",@"documents":@[base],@"packs":@[]},nil);
    CHECK(standardHits==1);dispatch_sync(TG63IO(),^{});CHECK([[NSFileManager defaultManager] fileExistsAtPath:TG87StandardPath(testSlot)]);
    TG63State=nil;TG51ResolveEmoji(nil,@"👍🏾",testSlot,^(NSDictionary *d){CHECK([d[@"id"] isEqual:@700]);CHECK([d[@"tg84Tone"] intValue]==4);standardHits++;});
    Spin(^BOOL{return standardHits==2;});CHECK(standardRPC.count==1);
    // Invalidation removes the persisted reference and allows a fresh lookup.
    TG53InvalidateTextEmoji(@{@"text":@"👍🏾"},testSlot);dispatch_sync(TG63IO(),^{});CHECK(![[NSFileManager defaultManager] fileExistsAtPath:TG87StandardPath(testSlot)]);
    TG51ResolveEmoji(nil,@"👍🏾",testSlot,^(NSDictionary *d){CHECK(d==nil);standardHits++;});
    Spin(^BOOL{return standardRPC.count==2;});RPCCompletion stdFail=standardRPC[1];stdFail(nil,@"offline");CHECK(standardHits==3);
    [[NSFileManager defaultManager] removeItemAtPath:TG63DiskPath(testSlot).stringByDeletingLastPathComponent error:nil];
    puts("emoji53187-runtime-test PASS (standard metadata disk catalog, reuse, invalidation)");
    // Standard reaction catalog: two symbols, one RPC, real static document without a sticker attribute.
    reactionRPC=[NSMutableArray new];testSlot=[@"reaction64-test-" stringByAppendingString:NSUUID.UUID.UUIDString];
    __block NSUInteger reactionHits=0;
    TG64ResolveStandardReaction(@"❤️",testSlot,^(NSDictionary *d){CHECK([d[@"id"] isEqual:@101]);CHECK([d[@"tgStaticSticker"] boolValue]);reactionHits++;});
    TG64ResolveStandardReaction(@"👍",testSlot,^(NSDictionary *d){CHECK([d[@"id"] isEqual:@102]);reactionHits++;});
    CHECK(reactionRPC.count==1);
    NSMutableDictionary *heart=[Raw(@101,1) mutableCopy],*thumb=[Raw(@102,1) mutableCopy];
    for(NSMutableDictionary *doc in @[heart,thumb]){doc[@"name"]=@"reaction.webp";doc[@"mime_type"]=@"image/webp";doc[@"attributes"]=@[@{@"_":@"documentAttributeImageSize",@"w":@64,@"h":@64}];}
    NSMutableDictionary *around=[Raw(@103,1) mutableCopy];around[@"name"]=@"around.tgs";
    RPCCompletion reactionReply=reactionRPC[0];reactionReply(@{@"reactions":@[@{@"reaction":@"❤",@"static_icon":heart,@"around_animation":around},@{@"reaction":@"👍",@"static_icon":thumb}]},nil);
    CHECK(reactionHits==2);
    CHECK([TG70ReactionAround(@"❤️",testSlot)[@"id"] isEqual:@103]);CHECK(!TG70ReactionAround(@"👍",testSlot));
    TG64CatalogSlot=nil;CHECK([TG70ReactionAround(@"❤",testSlot)[@"id"] isEqual:@103]);
    TG64ResolveStandardReaction(@"❤",testSlot,^(NSDictionary *d){CHECK([d[@"id"] isEqual:@101]);reactionHits++;});
    CHECK(reactionHits==3&&reactionRPC.count==1);
    TG64InvalidateStandardReaction(testSlot);CHECK(!TG70ReactionAround(@"❤",testSlot));
    TG64ResolveStandardReaction(@"❤",testSlot,^(NSDictionary *d){CHECK(d==nil);reactionHits++;});
    CHECK(reactionRPC.count==2);RPCCompletion missingReaction=reactionRPC[1];missingReaction(nil,@"network");
    CHECK(reactionHits==4);
    TG66RememberReactionCatalog(@[@{@"reaction":@"👍",@"static_icon":thumb}],testSlot);
    TG64ResolveStandardReaction(@"👍",testSlot,^(NSDictionary *d){CHECK([d[@"id"] isEqual:@102]);reactionHits++;});
    CHECK(reactionHits==5&&reactionRPC.count==2);

    [[NSUserDefaults standardUserDefaults] removeObjectForKey:[@"TG66.Reactions." stringByAppendingString:testSlot]];
    puts("reaction53164-runtime-test PASS (catalog coalescing, variation selector, official static icon, stale reference)");
    puts("emoji53163-runtime-test PASS (48 IDs, coalescing, negative cache, reference refresh, persistence, account isolation)");
    return 0;
}}
