#import <Foundation/Foundation.h>
#import "TG83MediaDisk.h"
#include <assert.h>
#include <stdio.h>
int main(void){@autoreleasepool{
    NSString *root=[NSTemporaryDirectory() stringByAppendingPathComponent:[[NSUUID UUID] UUIDString]];
    NSString *p=[root stringByAppendingPathComponent:@"media.jpg"];
    NSData *one=[@"first" dataUsingEncoding:NSUTF8StringEncoding],*two=[@"second" dataUsingEncoding:NSUTF8StringEncoding];
    assert(TG83JPEGWrite(root,p,one,TG83DiskPhoto));
    assert([[NSData dataWithContentsOfFile:p] isEqual:one]);
    assert(TG83JPEGWrite(root,p,two,TG83DiskPhoto));
    assert([[NSData dataWithContentsOfFile:p] isEqual:two]);
    assert(!TG83JPEGWrite(root,[root stringByAppendingPathComponent:@"keep.part"],one,TG83DiskPhoto));
    assert(!TG83JPEGWrite(root,[root.stringByDeletingLastPathComponent stringByAppendingPathComponent:@"outside.jpg"],one,TG83DiskAvatar));
    __block unsigned count=0;
    assert(TG83RawJoin(@"slot-a|source",^(NSData *d,NSString *e,BOOL primary){assert(primary&&[d isEqual:two]&&!e);count++;}));
    assert(!TG83RawJoin(@"slot-a|source",^(NSData *d,NSString *e,BOOL primary){assert(!primary&&[d isEqual:two]&&!e);count++;}));
    assert(TG83RawJoin(@"slot-b|source",^(NSData *d,NSString *e,BOOL primary){assert(primary&&!d&&e);count++;}));
    TG83RawPromote(@"slot-a|source");assert([TG83RawPrioritySnapshot() containsObject:@"slot-a|source"]);
    TG83RawFinish(@"slot-a|source",two,nil);assert(count==2);assert(![TG83RawPrioritySnapshot() containsObject:@"slot-a|source"]);
    TG83RawFinish(@"slot-a|source",two,nil);assert(count==2);
    TG83RawFinish(@"slot-b|source",nil,@"offline");assert(count==3);
    assert(TG83RawJoin(@"slot-a|source",^(NSData *d,NSString *e,BOOL primary){assert(primary&&!d&&e);count++;}));
    TG83RawFinish(@"slot-a|source",nil,@"retry");assert(count==4);
    [[NSFileManager defaultManager] removeItemAtPath:root error:NULL];
    puts("media53183-runtime-test PASS (atomic replacement, path guard, identity isolation, fan-out, retry)");
}return 0;}
