#import "TG75ReactionIdentity.h"
#include <assert.h>
#include <stdio.h>
int main(void){@autoreleasepool{
    NSNumber *a=@(0xFEDCBA9876543210ULL),*b=@(0xFEDCBA9876543211ULL);
    NSDictionary *row=@{@"kind":@"reactionCustomEmoji",@"emoji":@"Custom",@"document_id":a};
    assert([TG75RowReaction(row) isEqual:a]&&![TG75RowReaction(row) isEqual:b]);
    assert(TG75HasReaction(a)&&!TG75HasReaction(@0)&&!TG75HasReaction(@""));
    assert([TG75RowReaction(@{@"kind":@"reactionEmoji",@"emoji":@"👍"}) isEqual:@"👍"]);
    assert(!TG75RowReaction(@{@"kind":@"reactionPaid",@"emoji":@"★"}));
    assert(TG75CustomPolicyAllows(@{@"_":@"chatReactionsAll",@"allow_custom":@YES},a));
    assert(!TG75CustomPolicyAllows(@{@"_":@"chatReactionsAll"},a));
    NSDictionary *some=@{@"_":@"chatReactionsSome",@"reactions":@[@{@"_":@"reactionCustomEmoji",@"document_id":a}]};
    assert(TG75CustomPolicyAllows(some,a)&&!TG75CustomPolicyAllows(some,b));
    assert(!TG75CustomPolicyAllows(@{@"_":@"chatReactionsNone"},a));
    assert([TG76DocumentID([a stringValue]) isEqual:a]);
    assert([TG76DocumentID(@"18446744073709551615") isEqual:@(UINT64_MAX)]);
    assert(!TG76DocumentID(@"18446744073709551616")&&!TG76DocumentID(@"1x")&&!TG76DocumentID(@"0")&&!TG76DocumentID(@(-0)));
    assert([TG75RowReaction(@{@"kind":@"reactionCustomEmoji",@"document_id":[b stringValue]}) isEqual:b]);
    assert(!TG75RowReaction(@{@"kind":@"reactionCustomEmoji",@"document_id":@"Custom",@"emoji":@"👍"}));
    assert(TG75CustomPolicyAllows(@{@"_":@"chatReactionsSome",@"reactions":@[@{@"_":@"reactionCustomEmoji",@"document_id":[a stringValue]}]},a));
    puts("reaction53175-identity-test PASS (distinct custom IDs, paid isolation, all/some/none policy)");
}return 0;}
