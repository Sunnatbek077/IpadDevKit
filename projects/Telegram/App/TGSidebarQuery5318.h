#ifndef TG_SIDEBAR_QUERY_5318_H
#define TG_SIDEBAR_QUERY_5318_H
#import <Foundation/Foundation.h>

/* Freeze only dictionaries read by background query workers; the published
 * top-level row remains immutable. Other payload fields are not touched by
 * the workers. All source dictionaries are captured on the main queue. */
static inline NSDictionary *TG18ImmutableDialogRow(NSDictionary *row){
    NSMutableDictionary *snapshot=[row mutableCopy];
    for(NSString *key in @[@"peer",@"tgFolderNotify"]){
        id value=row[key];if([value isKindOfClass:[NSDictionary class]])snapshot[key]=[value copy];
    }
    return [snapshot copy];
}
static inline NSDictionary *TG18ImmutableFolder(NSDictionary *filter){
    if(!filter)return nil;
    NSMutableDictionary *snapshot=[filter mutableCopy];
    for(NSString *key in @[@"pinned_peers",@"include_peers",@"exclude_peers"]){
        id value=filter[key];if(![value isKindOfClass:[NSArray class]])continue;
        NSMutableArray *peers=[NSMutableArray arrayWithCapacity:[value count]];
        for(id peer in value)[peers addObject:[peer isKindOfClass:[NSDictionary class]]?[peer copy]:peer];
        snapshot[key]=[peers copy];
    }
    return [snapshot copy];
}
static inline NSString *TG18SearchTrim(NSString *query){
    return [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}
static inline NSString *TG18SearchTerm(NSString *query){
    NSString *trimmed=TG18SearchTrim(query);
    return [trimmed hasPrefix:@"@"]&&trimmed.length>1?[trimmed substringFromIndex:1]:trimmed;
}
static inline NSMutableArray *TG18SearchRows(NSArray *rows,NSString *query,NSArray *global){
    NSMutableArray *found=[NSMutableArray array];
    for(NSDictionary *r in rows){
        NSString *name=r[@"name"]?:@"",*username=r[@"peer"][@"username"]?:@"";
        NSString *hay=[NSString stringWithFormat:@"%@ %@",name,username];
        if([hay rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound)[found addObject:r];
    }
    [found sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [(b[@"date"]?:@0) compare:(a[@"date"]?:@0)];}];
    NSMutableSet *seen=[NSMutableSet new];for(NSDictionary *r in found)if(r[@"peerKey"])[seen addObject:r[@"peerKey"]];
    for(NSDictionary *r in global)if(r[@"peerKey"]&&![seen containsObject:r[@"peerKey"]]){[found addObject:r];[seen addObject:r[@"peerKey"]];}
    return found;
}
#endif
