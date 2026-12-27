#import <Foundation/Foundation.h>
#import "../App/TGServiceMessage.h"
#include <assert.h>
int main(void) { @autoreleasepool {
    NSDictionary *names=@{@"user:1":@"Doston",@"user:2":@"Ali"};
    NSDictionary *actor=@{@"_":@"peerUser",@"user_id":@1};
    NSDictionary *(^message)(NSDictionary *)=^NSDictionary *(NSDictionary *action){return @{@"from_id":actor,@"action":action};};
    assert([TGServiceText(message(@{@"_":@"messageActionChatAddUser",@"users":@[@1]}),names) isEqual:@"Doston joined the group"]);
    assert([TGServiceText(message(@{@"_":@"messageActionChatAddUser",@"users":@[@2]}),names) isEqual:@"Doston added Ali"]);
    assert([TGServiceText(message(@{@"_":@"messageActionChatDeleteUser",@"user_id":@1}),names) isEqual:@"Doston left the group"]);
    assert([TGServiceText(message(@{@"_":@"messageActionChatDeleteUser",@"user_id":@2}),names) isEqual:@"Doston removed Ali"]);
    assert([TGServiceText(message(@{@"_":@"messageActionPinMessage"}),names) isEqual:@"Doston pinned a message"]);
    assert([TGServiceText(message(@{@"_":@"unknown"}),names) isEqual:@"Chat event"]);
    assert(!TGServiceText(@{},names));
    assert(TGIsServiceRow(@{@"tgService":@YES}));
    assert(!TGIsServiceRow(@{@"tgService":@NO,@"text":@"[Service message]"}));
    NSLog(@"Service message fixtures passed");
} return 0; }
