#import "TG83MediaDisk.h"
#include <sys/stat.h>
#include <TargetConditionals.h>
#include <dispatch/dispatch.h>
static NSString *const ModeKey=@"TG83.DiskBudgetMode";
NSInteger TG83DiskMode(void) {
    id value=[[NSUserDefaults standardUserDefaults] objectForKey:ModeKey];
    NSInteger n=value?[value integerValue]:2;return n>=0&&n<=2?n:2;
}
void TG83SetDiskMode(NSInteger mode) {
    if(mode>=0&&mode<=2)[[NSUserDefaults standardUserDefaults] setInteger:mode forKey:ModeKey];
}
uint64_t TG83CacheLimit(TG83DiskKind kind){return TG83DiskLimit((int)TG83DiskMode(),kind);}
static NSObject *DiskLock(void){static NSObject *l;static dispatch_once_t once;dispatch_once(&once,^{l=[NSObject new];});return l;}
static NSMutableDictionary *indexes;
static NSMutableSet *retiredDirectories;
void TG83RetireAccount(NSString *owner,NSString *slot){
    NSString *root=[[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject] stringByAppendingPathComponent:@"TelegramLegacy"];
    @synchronized(DiskLock()){
        if(!retiredDirectories)retiredDirectories=[NSMutableSet new];
        for(NSString *dir in @[[[root stringByAppendingPathComponent:@"Photos"] stringByAppendingPathComponent:owner],[[root stringByAppendingPathComponent:@"ChatAvatars"] stringByAppendingPathComponent:slot]]){
            [retiredDirectories addObject:dir];[indexes removeObjectForKey:dir];
        }
    }
}
static BOOL Regular(NSString *path,struct stat *st){return lstat(path.fileSystemRepresentation,st)==0&&S_ISREG(st->st_mode);}
void TG83Touch(NSString *path){
    if(!path.length)return;
    struct stat st;if(!Regular(path,&st))return;
    if([[NSDate date] timeIntervalSince1970]-(double)st.st_mtime<60)return;
    [[NSFileManager defaultManager] setAttributes:@{NSFileModificationDate:[NSDate date]} ofItemAtPath:path error:NULL];
}
static NSMutableDictionary *Index(NSString *dir){
    if(!indexes)indexes=[NSMutableDictionary new];
    NSMutableDictionary *index=indexes[dir];
    if(index&&[index[@"expires"] timeIntervalSinceNow]>0)return index;
    if(indexes.count>=8&&!index)[indexes removeAllObjects];
    NSMutableDictionary *files=[NSMutableDictionary new];uint64_t total=0;
    for(NSString *name in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:NULL]){
        if(![name hasSuffix:@".jpg"])continue;
        NSString *path=[dir stringByAppendingPathComponent:name];struct stat st;
        if(!Regular(path,&st))continue;
        files[path]=@((uint64_t)st.st_size);total+=(uint64_t)st.st_size;
    }
    index=[@{@"files":files,@"total":@(total),@"expires":[NSDate dateWithTimeIntervalSinceNow:60]} mutableCopy];indexes[dir]=index;return index;
}
BOOL TG83JPEGWrite(NSString *directory,NSString *path,NSData *data,TG83DiskKind kind){
    if(!directory.length||!path.length||!data.length||![path.stringByDeletingLastPathComponent isEqual:directory]||![path hasSuffix:@".jpg"]||(kind!=TG83DiskPhoto&&kind!=TG83DiskAvatar))return NO;
    @synchronized(DiskLock()){
        if([retiredDirectories containsObject:directory])return NO;
        NSFileManager *fm=[NSFileManager defaultManager];uint64_t cap=TG83CacheLimit(kind);
        if(data.length>cap||![fm createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:NULL])return NO;
        NSMutableDictionary *index=Index(directory),*files=index[@"files"];uint64_t total=[index[@"total"] unsignedLongLongValue],old=[files[path] unsignedLongLongValue];NSUInteger countLimit=kind==TG83DiskPhoto?1024:4096;
        if(!TG83DiskFits(total-old,data.length,cap)||files.count+(files[path]?0:1)>countLimit){
            // Only read timestamps if actually over budget. An old index cannot
            // cause deletion of a newly accessed file: use live mtime here.
            NSMutableArray *entries=[NSMutableArray new];
            for(NSString *p in [files allKeys]){
                if([p isEqual:path])continue;struct stat st;
                if(!Regular(p,&st)){total-=[files[p] unsignedLongLongValue];[files removeObjectForKey:p];continue;}
                [entries addObject:@{@"p":p,@"t":@((long long)st.st_mtime)}];
            }
            [entries sortUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"t" ascending:YES]]];
            for(NSDictionary *entry in entries){
                if(TG83DiskFits(total-old,data.length,cap)&&files.count+(files[path]?0:1)<=countLimit)break;
                NSString *p=entry[@"p"];if([fm removeItemAtPath:p error:NULL]){total-=[files[p] unsignedLongLongValue];[files removeObjectForKey:p];}
            }
        }
        index[@"total"]=@(total);
        if(!TG83DiskFits(total-old,data.length,cap)||files.count+(files[path]?0:1)>countLimit)return NO;
        NSDataWritingOptions options=NSDataWritingAtomic;
#if TARGET_OS_IPHONE
        options|=NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
        if(![data writeToFile:path options:options error:NULL])return NO;
        files[path]=@(data.length);index[@"total"]=@(total-old+data.length);
        [fm setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:path error:NULL];return YES;
    }
}
static NSObject *FlightLock(void){static NSObject *l;static dispatch_once_t once;dispatch_once(&once,^{l=[NSObject new];});return l;}
static NSMutableDictionary *flights;
static NSMutableSet *priority;
BOOL TG83RawJoin(NSString *identity,TG83RawCompletion callback){
    if(!identity.length||!callback)return NO;
    @synchronized(FlightLock()){
        if(!flights){flights=[NSMutableDictionary new];priority=[NSMutableSet new];}
        NSMutableArray *waiters=flights[identity];BOOL owner=waiters==nil;
        if(owner){waiters=[NSMutableArray new];flights[identity]=waiters;}
        [waiters addObject:[callback copy]];return owner;
    }
}
void TG83RawFinish(NSString *identity,NSData *data,NSString *error){
    NSArray *callbacks;@synchronized(FlightLock()){callbacks=[flights[identity] copy];[flights removeObjectForKey:identity];[priority removeObject:identity];}
    BOOL owner=YES;for(TG83RawCompletion callback in callbacks){callback(data,error,owner);owner=NO;}
}
void TG83RawPromote(NSString *identity){
    if(!identity.length)return;@synchronized(FlightLock()){if(flights[identity])[priority addObject:identity];}
}
NSSet *TG83RawPrioritySnapshot(void){@synchronized(FlightLock()){return [priority copy]?:[NSSet set];}}
