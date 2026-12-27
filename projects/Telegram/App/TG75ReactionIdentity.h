#ifndef TG75_REACTION_IDENTITY_H
#define TG75_REACTION_IDENTITY_H
#import <Foundation/Foundation.h>
#include <stdint.h>
// Cached decimal IDs must remain exact, including values above INT64_MAX.
static inline NSNumber *TG76DocumentID(id value){
    if([value isKindOfClass:[NSNumber class]]){uint64_t n=[value unsignedLongLongValue];return n?@(n):nil;}
    if(![value isKindOfClass:[NSString class]]||![value length])return nil;
    uint64_t n=0;for(NSUInteger i=0;i<[value length];i++){unichar c=[value characterAtIndex:i];if(c<48||c>57||n>(UINT64_MAX-(c-48))/10)return nil;n=n*10+c-48;}
    return n?@(n):nil;
}
// String = ordinary reaction; NSNumber = exact 64-bit custom document ID.
// The presentation label "Custom" is never a protocol identity.
static inline BOOL TG75IsCustom(id reaction){
    return [reaction isKindOfClass:[NSNumber class]]&&[reaction unsignedLongLongValue]!=0;
}
static inline BOOL TG75HasReaction(id reaction){
    return TG75IsCustom(reaction)||([reaction isKindOfClass:[NSString class]]&&[reaction length]>0);
}
static inline id TG75RowReaction(NSDictionary *row){
    if([row[@"kind"] isEqual:@"reactionCustomEmoji"])return TG76DocumentID(row[@"document_id"]);
    if([row[@"kind"] isEqual:@"reactionEmoji"]&&[row[@"emoji"] isKindOfClass:[NSString class]]&&[row[@"emoji"] length])return row[@"emoji"];
    return nil;
}
static inline BOOL TG75CustomPolicyAllows(NSDictionary *policy,NSNumber *documentID){
    if(!TG75IsCustom(documentID)||![policy isKindOfClass:[NSDictionary class]])return NO;
    if([policy[@"_"] isEqual:@"chatReactionsAll"])return [policy[@"allow_custom"] boolValue];
    if([policy[@"_"] isEqual:@"chatReactionsSome"]){
        for(NSDictionary *r in policy[@"reactions"])
            if([r[@"_"] isEqual:@"reactionCustomEmoji"]&&[TG76DocumentID(r[@"document_id"]) isEqual:documentID])return YES;
    }
    return NO;
}
#endif
