#import <Foundation/Foundation.h>
#import "TGSidebarQuery5318.h"
#import "TGFolderQuery5318.h"
#include <assert.h>
#include <stdio.h>
static NSDictionary *Row(NSString *key,NSString *name,NSString *username,NSNumber *date,BOOL unread,BOOL mark,BOOL contact){
 return @{@"peerKey":key,@"name":name,@"date":date,@"unread":@(unread),@"tgFolderUnreadMark":@(mark),@"peer":@{@"id":@1,@"username":username,@"contact":@(contact)},@"tgFolderNotify":@{@"mute_until":@0}};
}
int main(void){@autoreleasepool{
 NSDictionary *a=Row(@"user:1",@"Sábira",@"first",@10,YES,NO,YES);
 NSDictionary *b=Row(@"user:2",@"Sabina",@"second",@30,NO,YES,YES);
 NSDictionary *c=Row(@"user:3",@"Other",@"other",@20,NO,NO,YES);
 NSDictionary *g=Row(@"user:4",@"Remote",@"remote",@0,YES,NO,NO);
 NSArray *rows=@[a,b,c];
 assert([TG18SearchTerm(@" @SAB ") isEqualToString:@"SAB"]);
 assert([TG18SearchTerm(@" @ ") isEqualToString:@"@"]);
 NSArray *results=TG18SearchRows(rows,TG18SearchTerm(@" @SAB "),@[a,g,g]);
 assert(([results isEqualToArray:@[b,a,g]]));
 assert(([TG18SearchRows(rows,@"SECOND",nil) isEqualToArray:@[b]]));
 assert(TG18SearchRows(rows,@"missing",nil).count==0);
 NSMutableDictionary *peer=[a[@"peer"] mutableCopy];NSMutableDictionary *row=[a mutableCopy];row[@"peer"]=peer;
 NSDictionary *snapshot=TG18ImmutableDialogRow(row);peer[@"username"]=@"changed";row[@"name"]=@"changed";
 assert([snapshot[@"peer"][@"username"] isEqual:@"first"]);assert([snapshot[@"name"] isEqual:@"Sábira"]);
 NSMutableDictionary *pin=[@{@"_":@"inputPeerUser",@"user_id":@1} mutableCopy];NSMutableArray *pins=[NSMutableArray arrayWithObject:pin];
 NSDictionary *filter=TG18ImmutableFolder(@{@"contacts":@YES,@"pinned_peers":pins,@"exclude_peers":@[@{@"_":@"inputPeerUser",@"user_id":@3}]});
 pin[@"user_id"]=@99;[pins removeAllObjects];
 assert([filter[@"pinned_peers"][0][@"user_id"] isEqual:@1]);
 NSArray *folderInput=@[a,b,c,a,g];
 NSArray *filtered=TGFolderFilterRows(filter,folderInput,NULL);
 assert(([filtered isEqualToArray:@[a,b]]));
 NSUInteger unread=0;assert(TGFolderFilterRows(filter,folderInput,&unread)==nil);assert(unread==2);
 NSUInteger expected=0;for(NSDictionary *r in filtered)if([r[@"unread"] unsignedLongLongValue]>0||[r[@"tgFolderUnreadMark"] boolValue])expected++;
 assert(unread==expected);
 NSDictionary *onlyRead=@{@"contacts":@YES,@"exclude_read":@YES,@"exclude_muted":@YES};
 unread=0;NSArray *readFilter=TGFolderFilterRows(onlyRead,folderInput,NULL);TGFolderFilterRows(onlyRead,folderInput,&unread);assert(unread==2&&readFilter.count==2);
 // Production candidate fast path accepts unique peer keys only.
 NSMutableDictionary *selfRow=[c mutableCopy];selfRow[@"peer"]=@{@"id":@3,@"self":@YES,@"contact":@YES};
 NSArray *unique=@[a,b,selfRow,g];NSArray *candidates=TG19BadgeCandidateRows(unique);
 assert(candidates.count==4);assert([TG19BadgeCandidateRows(@[a,b,c,g]) count]==3);
 NSArray *filters=@[filter,onlyRead,@{@"contacts":@YES},@{@"include_peers":@[@{@"_":@"inputPeerSelf"}]},@{@"non_contacts":@YES},@{@"exclude_peers":@[@{@"_":@"inputPeerUser",@"user_id":@1}],@"contacts":@YES}];
 for(NSDictionary *f in filters){NSUInteger full=0,fast=0;TGFolderFilterRows(f,unique,&full);TGFolderFilterRows(f,candidates,&fast);assert(full==fast);}
 puts("sidebar-query5318-test PASS (search ordering/dedup/diacritics, snapshots, filter/count parity)");
 }return 0;}
