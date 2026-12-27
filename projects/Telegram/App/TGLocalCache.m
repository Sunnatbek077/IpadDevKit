#import "TGLocalCache.h"
#include "auth_store.h"
#include "TGUpdateStore53117.h"
#include <sqlite3.h>
#include <stdlib.h>

static dispatch_queue_t Queue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("legacy.sqlite",DISPATCH_QUEUE_SERIAL);});return q;}
void TGCacheDrainForLogout(void){dispatch_sync(Queue(), ^{});}
static NSString *Slot(void){return [NSString stringWithUTF8String:tg_auth_store_slot()];}
static BOOL Matches(NSString *slot){return tg_auth_store_matches(slot.UTF8String);}
static sqlite3 *Open(NSString *slot){
    if(!Matches(slot))return NULL;
    TGAuthKey auth={0};int64_t offset=0;
    if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK||!Matches(slot)){tg_auth_clear(&auth);return NULL;}
    NSMutableString *owner=[NSMutableString string];
    for(unsigned i=0;i<8;i++)[owner appendFormat:@"%02x",(unsigned)auth.auth_key_id[i]];
    tg_auth_clear(&auth);
    NSString *root=[NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES) firstObject];
    NSString *dir=[root stringByAppendingPathComponent:@"TelegramLegacy/History"];
    if(![[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700,NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication} error:NULL])return NULL;
    NSString *path=[dir stringByAppendingPathComponent:[owner stringByAppendingString:@".sqlite"]];
    sqlite3 *db=NULL;
    if(sqlite3_open_v2(path.fileSystemRepresentation,&db,SQLITE_OPEN_READWRITE|SQLITE_OPEN_CREATE,NULL)!=SQLITE_OK){if(db)sqlite3_close(db);return NULL;}
    sqlite3_busy_timeout(db,1000);
    if(!Matches(slot)||!TGSyncExec(db,"PRAGMA journal_mode=WAL; PRAGMA synchronous=FULL; CREATE TABLE IF NOT EXISTS cache (k TEXT PRIMARY KEY, payload BLOB NOT NULL, touched INTEGER NOT NULL); CREATE TABLE IF NOT EXISTS clear53119 (peer TEXT PRIMARY KEY, max_id INTEGER NOT NULL);")||!TGSyncSchema(db)){sqlite3_close(db);return NULL;}
    return db;
}
static NSData *Pack(id object){return [NSPropertyListSerialization dataWithPropertyList:object format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];}
static id Unpack(sqlite3_stmt *s,int column){
    int n=sqlite3_column_bytes(s,column);if(n<=0||n>4*1024*1024)return nil;
    return [NSPropertyListSerialization propertyListWithData:[NSData dataWithBytes:sqlite3_column_blob(s,column) length:(NSUInteger)n] options:NSPropertyListImmutable format:NULL error:NULL];
}
// A message ID is unique in common chats or within one channel. Filter both reads
// and writes so a delayed UI cache write cannot resurrect a known deleted message.
static NSArray *Filter(sqlite3 *db,NSString *key,NSArray *rows){
    if(![key hasPrefix:@"history:"]&&![key hasPrefix:@"pins:"])return rows;
    NSRange range=[key rangeOfString:@"channel:" options:NSBackwardsSearch];
    NSString *scope=range.location==NSNotFound?@"global":[key substringFromIndex:range.location];
    uint32_t floor=0;NSString *peer=nil;
    for(NSString *prefix in @[@"history:v5198-comments:",@"history:v5198:",@"pins:v5191:",@"history:v531107-media0:",@"history:v531107-media1:",@"history:v531107-media2:",@"history:v531107-media3:",@"history:v531107-media4:"])if([key hasPrefix:prefix]){peer=[key substringFromIndex:prefix.length];break;}
    sqlite3_stmt *f=NULL;
    if(peer.length){if(sqlite3_prepare_v2(db,"SELECT max_id FROM clear53119 WHERE peer=?",-1,&f,NULL)!=SQLITE_OK)return nil;
        sqlite3_bind_text(f,1,peer.UTF8String,-1,SQLITE_TRANSIENT);int step=sqlite3_step(f);if(step==SQLITE_ROW)floor=(uint32_t)sqlite3_column_int64(f,0);sqlite3_finalize(f);if(step!=SQLITE_ROW&&step!=SQLITE_DONE)return nil;}
    sqlite3_stmt *s=NULL;NSMutableArray *out=[NSMutableArray arrayWithCapacity:rows.count];
    if(sqlite3_prepare_v2(db,"SELECT 1 FROM sync53117_deletion WHERE scope=? AND mid=?",-1,&s,NULL)!=SQLITE_OK)return nil;
    BOOL ok=YES;
    for(id row in rows){
        if(![row isKindOfClass:[NSDictionary class]])continue;
        uint32_t mid=[row[@"id"] unsignedIntValue];
        if(!mid){[out addObject:row];continue;}
        if(mid<=floor)continue;
        if(sqlite3_bind_text(s,1,scope.UTF8String,-1,SQLITE_TRANSIENT)!=SQLITE_OK||sqlite3_bind_int64(s,2,mid)!=SQLITE_OK){ok=NO;break;}
        int step=sqlite3_step(s);
        if(step==SQLITE_DONE)[out addObject:row];else if(step!=SQLITE_ROW){ok=NO;break;}
        if(sqlite3_reset(s)!=SQLITE_OK||sqlite3_clear_bindings(s)!=SQLITE_OK){ok=NO;break;}
    }
    sqlite3_finalize(s);return ok?out:nil;
}
void TGCacheRead(NSString *key,void (^completion)(NSArray *)){
    if(!key.length){if(completion)completion(nil);return;}
    NSString *slot=Slot();
    dispatch_async(Queue(),^{@autoreleasepool{
        NSArray *rows=nil;sqlite3 *db=Open(slot);sqlite3_stmt *st=NULL;
        if(db&&sqlite3_prepare_v2(db,"SELECT payload FROM cache WHERE k=?",-1,&st,NULL)==SQLITE_OK){
            sqlite3_bind_text(st,1,key.UTF8String,-1,SQLITE_TRANSIENT);
            if(sqlite3_step(st)==SQLITE_ROW){id obj=Unpack(st,0);if([obj isKindOfClass:[NSArray class]])rows=Filter(db,key,obj);}
        }
        if(st)sqlite3_finalize(st);if(db)sqlite3_close(db);
        dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(Matches(slot)?rows:nil);});
    }});
}
void TGCacheWrite(NSString *key,NSArray *rows){
    if(!key.length||!rows)return;NSArray *snapshot=[rows copy];NSString *slot=Slot();
    dispatch_async(Queue(),^{@autoreleasepool{
        sqlite3 *db=Open(slot);if(!db)return;
        // Normal history cache writes stay cheap; only cursor transactions require FULL.
        TGSyncExec(db,"PRAGMA synchronous=NORMAL");
        NSArray *safe=Filter(db,key,snapshot);NSData *data=safe?Pack(safe):nil;
        // Retain newest history even when one large media page exceeds the blob limit.
        if([key hasPrefix:@"history:"]){
            BOOL descending=[key hasPrefix:@"history:v531107-media"];
            while(data.length>4*1024*1024&&safe.count>1){
                NSUInteger count=(safe.count+1)/2;safe=[safe subarrayWithRange:NSMakeRange(descending?0:safe.count-count,count)];data=Pack(safe);
            }
        }
        sqlite3_stmt *st=NULL;
        if(data&&data.length<=4*1024*1024&&Matches(slot)&&sqlite3_prepare_v2(db,"INSERT OR REPLACE INTO cache(k,payload,touched) VALUES(?,?,strftime('%s','now'))",-1,&st,NULL)==SQLITE_OK){
            sqlite3_bind_text(st,1,key.UTF8String,-1,SQLITE_TRANSIENT);sqlite3_bind_blob(st,2,data.bytes,(int)data.length,SQLITE_TRANSIENT);sqlite3_step(st);
        }
        if(st)sqlite3_finalize(st);
        TGSyncExec(db,"DELETE FROM cache WHERE k IN (SELECT k FROM cache WHERE k LIKE 'history:v531107-media%' ORDER BY touched DESC,rowid DESC LIMIT -1 OFFSET 32); DELETE FROM cache WHERE k IN (SELECT k FROM cache WHERE k NOT LIKE 'history:v531107-media%' ORDER BY touched DESC,rowid DESC LIMIT -1 OFFSET 128);");sqlite3_close(db);
    }});
}
void TGCacheClearThrough(NSString *peerKey,uint32_t maxID,NSString *slot,void (^completion)(BOOL)){
    NSString *peer=[peerKey copy],*owner=[slot copy];
    dispatch_async(Queue(),^{@autoreleasepool{
        sqlite3 *db=owner.length&&peer.length&&maxID?Open(owner):NULL;sqlite3_stmt *st=NULL;BOOL ok=NO;
        // Single atomic write; never lower an already-confirmed floor.
        if(db&&Matches(owner)&&sqlite3_prepare_v2(db,"INSERT OR REPLACE INTO clear53119(peer,max_id) VALUES(?, MAX(?, COALESCE((SELECT max_id FROM clear53119 WHERE peer=?),0)))",-1,&st,NULL)==SQLITE_OK){
            sqlite3_bind_text(st,1,peer.UTF8String,-1,SQLITE_TRANSIENT);sqlite3_bind_int64(st,2,maxID);sqlite3_bind_text(st,3,peer.UTF8String,-1,SQLITE_TRANSIENT);ok=sqlite3_step(st)==SQLITE_DONE;
        }
        if(st)sqlite3_finalize(st);if(db)sqlite3_close(db);
        dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(ok&&Matches(owner));});
    }});
}
static TGSyncCursor Cursor(NSDictionary *d){
    return (TGSyncCursor){[d[@"pts"] unsignedIntValue],[d[@"qts"] unsignedIntValue],[d[@"date"] unsignedIntValue],[d[@"seq"] unsignedIntValue],[d[@"hash"] unsignedLongLongValue]};
}
static NSDictionary *Dict(TGSyncCursor c){
    return @{@"pts":@(c.pts),@"qts":@(c.qts),@"date":@(c.date),@"seq":@(c.seq),@"hash":@(c.hash)};
}
void TGSyncLoad(void (^completion)(NSDictionary *)){
    NSString *slot=Slot();
    dispatch_async(Queue(),^{@autoreleasepool{
        sqlite3 *db=Open(slot);sqlite3_stmt *s=NULL;BOOL ok=db!=NULL;
        NSMutableDictionary *cursors=[NSMutableDictionary new];NSMutableArray *pending=[NSMutableArray new];
        if(ok&&sqlite3_prepare_v2(db,"SELECT scope FROM sync53117_cursor ORDER BY touched DESC LIMIT 257",-1,&s,NULL)==SQLITE_OK){
            int step;
            while((step=sqlite3_step(s))==SQLITE_ROW){
                const unsigned char *raw=sqlite3_column_text(s,0);NSString *key=raw?[NSString stringWithUTF8String:(const char *)raw]:nil;TGSyncCursor c={0};
                if(!key||TGSyncGet(db,key.UTF8String,&c)!=1){ok=NO;break;}cursors[key]=Dict(c);
            }
            if(step!=SQLITE_DONE)ok=NO;
        }else ok=NO;
        if(s){sqlite3_finalize(s);s=NULL;}
        if(ok&&sqlite3_prepare_v2(db,"SELECT id,payload FROM sync53117_journal WHERE delivered=0 ORDER BY id",-1,&s,NULL)==SQLITE_OK){
            int step;
            while((step=sqlite3_step(s))==SQLITE_ROW){
                id d=Unpack(s,1);if(![d isKindOfClass:[NSDictionary class]]){ok=NO;break;}
                [pending addObject:@{@"id":@(sqlite3_column_int64(s,0)),@"delivery":d}];
            }
            if(step!=SQLITE_DONE)ok=NO;
        }else ok=NO;
        if(s)sqlite3_finalize(s);if(db)sqlite3_close(db);
        NSDictionary *result=ok?@{@"cursors":cursors,@"pending":pending}:nil;
        dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(Matches(slot)?result:nil);});
    }});
}
void TGSyncStore(NSString *scope,NSDictionary *old,NSDictionary *next,NSDictionary *delivery,void (^completion)(BOOL,NSNumber *)){
    NSString *slot=Slot();
    dispatch_async(Queue(),^{@autoreleasepool{
        sqlite3 *db=Open(slot);BOOL ok=NO;sqlite3_int64 journalID=0;
        NSData *data=delivery?Pack(delivery):nil;
        // Only explicit server deletion IDs are tombstones. Never infer deletions from
        // an incomplete difference slice or missing row in a paginated response.
        NSMutableArray *keys=[NSMutableArray new];NSMutableArray *ids=[NSMutableArray new];
        for(NSDictionary *e in delivery[@"events"]){
            NSString *kind=e[@"_"],*key=nil;
            if([kind isEqual:@"updateDeleteMessages"])key=@"global";
            else if([kind isEqual:@"updateDeleteChannelMessages"]&&[e[@"channel_id"] unsignedLongLongValue])key=[NSString stringWithFormat:@"channel:%@",e[@"channel_id"]];
            if(!key)continue;
            for(NSNumber *mid in e[@"messages"])if([mid unsignedIntValue]){[keys addObject:key];[ids addObject:mid];}
        }
        if(db&&Matches(slot)&&(!delivery||(data.length&&data.length<=4*1024*1024))&&ids.count<=10000){
            TGSyncDeletion *deletions=ids.count?calloc(ids.count,sizeof(*deletions)):NULL;
            if(!ids.count||deletions){
                for(NSUInteger i=0;i<ids.count;i++){deletions[i].scope=[keys[i] UTF8String];deletions[i].mid=[ids[i] unsignedIntValue];}
                TGSyncCursor before=Cursor(old),after=Cursor(next);
                ok=TGSyncCommit(db,scope.UTF8String,old?&before:NULL,after,![scope isEqual:@"global"],data.bytes,(int)data.length,deletions,ids.count,&journalID);
                free(deletions);
            }
        }
        if(db)sqlite3_close(db);
        dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(ok&&Matches(slot),journalID?@(journalID):nil);});
    }});
}
void TGSyncSeedMany(NSDictionary *cursors){
    if(!cursors.count)return;NSString *slot=Slot();
    dispatch_async(Queue(),^{@autoreleasepool{
        sqlite3 *db=Open(slot);if(!db)return;
        sqlite3_stmt *s=NULL;BOOL ok=TGSyncExec(db,"BEGIN IMMEDIATE");
        if(ok&&sqlite3_prepare_v2(db,"INSERT OR IGNORE INTO sync53117_cursor(scope,pts,qts,date,seq,hash,touched) VALUES(?,?,0,0,0,?,strftime('%s','now'))",-1,&s,NULL)==SQLITE_OK){
            for(NSString *key in cursors){
                TGSyncCursor c=Cursor(cursors[key]);if(![key hasPrefix:@"channel:"]||!TGSyncCursorValid(c,true))continue;
                if(sqlite3_bind_text(s,1,key.UTF8String,-1,SQLITE_TRANSIENT)!=SQLITE_OK||sqlite3_bind_int64(s,2,c.pts)!=SQLITE_OK||sqlite3_bind_int64(s,3,(sqlite3_int64)c.hash)!=SQLITE_OK||sqlite3_step(s)!=SQLITE_DONE||sqlite3_reset(s)!=SQLITE_OK||sqlite3_clear_bindings(s)!=SQLITE_OK){ok=NO;break;}
            }
        }else ok=NO;
        if(s)sqlite3_finalize(s);
        if(ok)ok=Matches(slot)&&TGSyncExec(db,"DELETE FROM sync53117_cursor WHERE scope IN (SELECT scope FROM sync53117_cursor WHERE scope<>'global' ORDER BY touched DESC,rowid DESC LIMIT -1 OFFSET 256);")&&TGSyncExec(db,"COMMIT");
        if(!ok)TGSyncExec(db,"ROLLBACK");
        sqlite3_close(db);
    }});
}
void TGSyncAcknowledge(NSNumber *journalID,NSString *slot){
    if(!journalID||!Matches(slot))return;
    dispatch_async(Queue(),^{@autoreleasepool{sqlite3 *db=Open(slot);if(db){if(Matches(slot))TGSyncAck(db,[journalID longLongValue]);sqlite3_close(db);}}});
}

void TGSyncReadCursor(NSString *scope,void (^completion)(BOOL,NSDictionary *)){
    NSString *slot=Slot();
    dispatch_async(Queue(),^{@autoreleasepool{
        sqlite3 *db=Open(slot);TGSyncCursor c={0};int status=db?TGSyncGet(db,scope.UTF8String,&c):-1;
        if(db)sqlite3_close(db);NSDictionary *value=status==1?Dict(c):nil;
        dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(status>=0&&Matches(slot),Matches(slot)?value:nil);});
    }});
}

void TGCacheRemoveDialog(NSString *peerKey,NSString *slot,BOOL purgeHistory,void (^completion)(BOOL)){
    NSString *peer=[peerKey copy],*owner=[slot copy];
    dispatch_async(Queue(),^{@autoreleasepool{
        sqlite3 *db=peer.length&&owner.length?Open(owner):NULL;BOOL ok=db&&TGSyncExec(db,"BEGIN IMMEDIATE");
        for(NSString *key in @[@"dialogs:main",@"dialogs:known"]){
            if(!ok)break;sqlite3_stmt *st=NULL;NSArray *rows=nil;
            if(sqlite3_prepare_v2(db,"SELECT payload FROM cache WHERE k=?",-1,&st,NULL)!=SQLITE_OK){ok=NO;break;}
            sqlite3_bind_text(st,1,key.UTF8String,-1,SQLITE_TRANSIENT);int step=sqlite3_step(st);
            if(step==SQLITE_ROW){id value=Unpack(st,0);if([value isKindOfClass:[NSArray class]])rows=value;else ok=NO;}else if(step!=SQLITE_DONE)ok=NO;
            sqlite3_finalize(st);st=NULL;if(!ok||!rows)continue;
            NSMutableArray *keep=[NSMutableArray arrayWithCapacity:rows.count];for(id r in rows)if(![r isKindOfClass:[NSDictionary class]]||![r[@"peerKey"] isEqual:peer])[keep addObject:r];
            NSData *blob=Pack(keep);if(!blob||sqlite3_prepare_v2(db,"UPDATE cache SET payload=? WHERE k=?",-1,&st,NULL)!=SQLITE_OK){ok=NO;break;}
            sqlite3_bind_blob(st,1,blob.bytes,(int)blob.length,SQLITE_TRANSIENT);sqlite3_bind_text(st,2,key.UTF8String,-1,SQLITE_TRANSIENT);ok=sqlite3_step(st)==SQLITE_DONE;sqlite3_finalize(st);
        }
        if(ok&&purgeHistory){
            // Exact keys only: never use wildcards on a peer ID.
            for(NSString *prefix in @[@"history:v5198:",@"history:v5198-comments:",@"pins:v5191:",@"history:v531107-media0:",@"history:v531107-media1:",@"history:v531107-media2:",@"history:v531107-media3:",@"history:v531107-media4:"]){
                sqlite3_stmt *st=NULL;NSString *key=[prefix stringByAppendingString:peer];
                if(sqlite3_prepare_v2(db,"DELETE FROM cache WHERE k=?",-1,&st,NULL)!=SQLITE_OK){ok=NO;break;}
                sqlite3_bind_text(st,1,key.UTF8String,-1,SQLITE_TRANSIENT);ok=sqlite3_step(st)==SQLITE_DONE;sqlite3_finalize(st);if(!ok)break;
            }
        }
        if(db){if(ok&&Matches(owner))ok=TGSyncExec(db,"COMMIT");else ok=NO;if(!ok)TGSyncExec(db,"ROLLBACK");sqlite3_close(db);}
        dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(ok&&Matches(owner));});
    }});
}
