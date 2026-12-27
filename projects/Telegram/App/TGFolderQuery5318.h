#ifndef TG_FOLDER_QUERY_5318_H
#define TG_FOLDER_QUERY_5318_H
#import <Foundation/Foundation.h>
#include "TGOrganizationWire.h"

/* Shared Foundation-only filter engine. No UIKit or account/network access. */
static inline NSArray *TGFolderArray(id obj){return [obj isKindOfClass:[NSArray class]]?obj:@[];}
static inline NSString *TGFolderInputKey(NSDictionary *p,NSDictionary *selfPeer){NSString *t=p[@"_"];if([t isEqual:@"inputPeerSelf"])return selfPeer? [NSString stringWithFormat:@"user:%@",selfPeer[@"id"]]:nil;if([t isEqual:@"inputPeerUser"])return [NSString stringWithFormat:@"user:%@",p[@"user_id"]];if([t isEqual:@"inputPeerChat"])return [NSString stringWithFormat:@"chat:%@",p[@"chat_id"]];if([t isEqual:@"inputPeerChannel"])return [NSString stringWithFormat:@"channel:%@",p[@"channel_id"]];return nil;}
static inline uint32_t TGFolderFlags(NSDictionary *f){uint32_t v=0;NSArray *names=@[@"contacts",@"non_contacts",@"groups",@"broadcasts",@"bots"];for(NSUInteger i=0;i<names.count;i++)if([f[names[i]] boolValue])v|=1u<<i;if([f[@"exclude_muted"] boolValue])v|=1u<<11;if([f[@"exclude_read"] boolValue])v|=1u<<12;if([f[@"exclude_archived"] boolValue])v|=1u<<13;return v;}
static inline BOOL TGFolderMatchFields(NSDictionary *row,BOOL excluded,BOOL included,uint32_t flags,NSTimeInterval now){NSString *key=row[@"peerKey"];NSDictionary *p=row[@"peer"];uint32_t cat=0;if([key hasPrefix:@"user:"]&&p[@"id"]&&![p[@"min"] boolValue])cat=[p[@"bot"] boolValue]?16:[p[@"contact"] boolValue]?1:2;else if([key hasPrefix:@"chat:"])cat=4;else if([key hasPrefix:@"channel:"]&&p[@"id"])cat=[p[@"megagroup"] boolValue]?4:8;NSDictionary *notify=row[@"tgFolderNotify"];NSNumber *mute=notify[@"mute_until"];BOOL known=mute!=nil;BOOL muted=[mute doubleValue]>now;return TGOFolderMatches(excluded,included,cat,flags,[row[@"tgFolderArchive"] boolValue],[row[@"unread"] unsignedIntegerValue]>0||[row[@"tgFolderUnreadMark"] boolValue],muted,known);}
/* Only for unique peer-key snapshots (tgKnownRows.allValues). Keep the
 * first self row even if read, for inputPeerSelf resolution. A read row
 * cannot contribute to unread counts; generic duplicate semantics stay intact. */
static inline NSArray *TG19BadgeCandidateRows(NSArray *rows){
    NSMutableArray *result=[NSMutableArray arrayWithCapacity:rows.count];BOOL foundSelf=NO;
    for(NSDictionary *r in rows){BOOL firstSelf=!foundSelf&&[r[@"peer"][@"self"] boolValue];if(firstSelf)foundSelf=YES;
        if(firstSelf||[r[@"unread"] unsignedLongLongValue]>0||[r[@"tgFolderUnreadMark"] boolValue])[result addObject:r];}
    return [result copy];
}
static inline NSArray *TGFolderFilterRows(NSDictionary *filter,NSArray *rows,NSUInteger *unreadCount){
    NSDictionary *selfPeer=nil;for(NSDictionary *r in rows)if([r[@"peer"][@"self"] boolValue]){selfPeer=r[@"peer"];break;}
    NSMutableDictionary *rank=[NSMutableDictionary new];NSUInteger i=0;for(NSDictionary *peer in TGFolderArray(filter[@"pinned_peers"])){NSString *key=TGFolderInputKey(peer,selfPeer);if(key&&!rank[key])rank[key]=@(i++);}
    NSMutableSet *included=[NSMutableSet setWithArray:rank.allKeys],*excluded=[NSMutableSet new];
    for(NSDictionary *peer in TGFolderArray(filter[@"include_peers"])){NSString *key=TGFolderInputKey(peer,selfPeer);if(key)[included addObject:key];}
    for(NSDictionary *peer in TGFolderArray(filter[@"exclude_peers"])){NSString *key=TGFolderInputKey(peer,selfPeer);if(key)[excluded addObject:key];}
    uint32_t flags=TGFolderFlags(filter);NSTimeInterval now=[[NSDate date] timeIntervalSince1970];
    NSMutableArray *matched=unreadCount?nil:[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];
    for(NSDictionary *r in rows){NSString *key=r[@"peerKey"];if(key.length&&![seen containsObject:key]&&TGFolderMatchFields(r,[excluded containsObject:key],[included containsObject:key],flags,now)){if(unreadCount){if([r[@"unread"] unsignedLongLongValue]>0||[r[@"tgFolderUnreadMark"] boolValue])(*unreadCount)++;}else [matched addObject:r];[seen addObject:key];}}
    if(unreadCount)return nil;
    [matched sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){NSNumber *pa=rank[a[@"peerKey"]],*pb=rank[b[@"peerKey"]];int order=TGOFolderOrder(pa?pa.longLongValue:-1,pb?pb.longLongValue:-1,[a[@"date"] unsignedLongLongValue],[b[@"date"] unsignedLongLongValue]);return order<0?NSOrderedAscending:order>0?NSOrderedDescending:[a[@"peerKey"] compare:b[@"peerKey"]];}];return [matched copy];
}

#endif
