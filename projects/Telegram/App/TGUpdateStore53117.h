#ifndef TG_UPDATE_STORE_53117_H
#define TG_UPDATE_STORE_53117_H
#include <sqlite3.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <limits.h>
/* Production portable SQLite transaction primitive. One owner DB / serial cache queue. */
typedef struct { uint32_t pts,qts,date,seq; uint64_t hash; } TGSyncCursor;
typedef struct { const char *scope; uint32_t mid; } TGSyncDeletion;
static inline bool TGSyncCursorValid(TGSyncCursor c,bool channel){
    return c.pts<=INT32_MAX&&c.qts<=INT32_MAX&&c.date<=INT32_MAX&&c.seq<=INT32_MAX&&
        (channel?(c.pts>0&&c.hash&&c.qts==0&&c.date==0&&c.seq==0):(c.date>0&&c.hash==0));
}
static inline bool TGSyncSame(TGSyncCursor a,TGSyncCursor b){
    return a.pts==b.pts&&a.qts==b.qts&&a.date==b.date&&a.seq==b.seq;
}
static inline bool TGSyncForward(TGSyncCursor a,TGSyncCursor b,bool channel){
    return TGSyncCursorValid(b,channel)&&b.pts>=a.pts&&
        (channel||(b.qts>=a.qts&&b.date>=a.date&&b.seq>=a.seq));
}
static inline bool TGSyncExec(sqlite3 *db,const char *sql){return sqlite3_exec(db,sql,0,0,0)==SQLITE_OK;}
static inline bool TGSyncSchema(sqlite3 *db){
    return TGSyncExec(db,
        "CREATE TABLE IF NOT EXISTS sync53117_cursor(scope TEXT PRIMARY KEY,pts INTEGER NOT NULL,qts INTEGER NOT NULL,date INTEGER NOT NULL,seq INTEGER NOT NULL,hash INTEGER NOT NULL,touched INTEGER NOT NULL);"
        "CREATE TABLE IF NOT EXISTS sync53117_journal(id INTEGER PRIMARY KEY AUTOINCREMENT,scope TEXT NOT NULL,payload BLOB NOT NULL,delivered INTEGER NOT NULL DEFAULT 0);"
        "CREATE TABLE IF NOT EXISTS sync53117_deletion(scope TEXT NOT NULL,mid INTEGER NOT NULL,touched INTEGER NOT NULL,PRIMARY KEY(scope,mid));");
}
/* 1 found, 0 absent, -1 error/corruption. */
static inline int TGSyncGet(sqlite3 *db,const char *scope,TGSyncCursor *out){
    sqlite3_stmt *s=0;int r=-1;
    if(sqlite3_prepare_v2(db,"SELECT pts,qts,date,seq,hash FROM sync53117_cursor WHERE scope=?",-1,&s,0)!=SQLITE_OK)goto done;
    if(sqlite3_bind_text(s,1,scope,-1,SQLITE_TRANSIENT)!=SQLITE_OK)goto done;
    int step=sqlite3_step(s);
    if(step==SQLITE_DONE){r=0;goto done;}
    if(step!=SQLITE_ROW)goto done;
    for(int i=0;i<4;i++)if(sqlite3_column_int64(s,i)<0||sqlite3_column_int64(s,i)>INT32_MAX)goto done;
    *out=(TGSyncCursor){(uint32_t)sqlite3_column_int64(s,0),(uint32_t)sqlite3_column_int64(s,1),(uint32_t)sqlite3_column_int64(s,2),(uint32_t)sqlite3_column_int64(s,3),(uint64_t)sqlite3_column_int64(s,4)};
    r=TGSyncCursorValid(*out,strcmp(scope,"global")!=0)?1:-1;
done: if(s)sqlite3_finalize(s);return r;
}
/* Compare-and-swap: expected may be absent only for first global state or seed.
 * A channel first fetched from a fresh snapshot may insert if not persisted yet.
 * Cursor and journal/tombstones share one FULL synchronous transaction. */
static inline bool TGSyncCommit(sqlite3 *db,const char *scope,const TGSyncCursor *expected,TGSyncCursor next,
    bool allowAbsent,const void *payload,int length,const TGSyncDeletion *deletions,size_t count,sqlite3_int64 *journalID){
    bool channel=strcmp(scope,"global")!=0,ok=false;sqlite3_stmt *s=0;TGSyncCursor old={0};
    if(journalID)*journalID=0;
    if(!TGSyncCursorValid(next,channel)||(expected&&!TGSyncForward(*expected,next,channel))||
       length<0||length>4*1024*1024||(length&&!payload)||count>10000)return false;
    if(!TGSyncExec(db,"BEGIN IMMEDIATE"))return false;
    int exists=TGSyncGet(db,scope,&old);
    if(exists<0||(exists==1&&(!expected||!TGSyncSame(old,*expected)))||(exists==0&&expected&&!allowAbsent))goto done;
    if(sqlite3_prepare_v2(db,"INSERT OR REPLACE INTO sync53117_cursor(scope,pts,qts,date,seq,hash,touched) VALUES(?,?,?,?,?,?,strftime('%s','now'))",-1,&s,0)!=SQLITE_OK)goto done;
    if(sqlite3_bind_text(s,1,scope,-1,SQLITE_TRANSIENT)!=SQLITE_OK||sqlite3_bind_int64(s,2,next.pts)!=SQLITE_OK||
       sqlite3_bind_int64(s,3,next.qts)!=SQLITE_OK||sqlite3_bind_int64(s,4,next.date)!=SQLITE_OK||
       sqlite3_bind_int64(s,5,next.seq)!=SQLITE_OK||sqlite3_bind_int64(s,6,(sqlite3_int64)next.hash)!=SQLITE_OK||
       sqlite3_step(s)!=SQLITE_DONE)goto done;
    sqlite3_finalize(s);s=0;
    if(length){
        if(sqlite3_prepare_v2(db,"INSERT INTO sync53117_journal(scope,payload) SELECT ?,? WHERE (SELECT count(*) FROM sync53117_journal WHERE delivered=0)<64 AND (SELECT coalesce(sum(length(payload)),0) FROM sync53117_journal WHERE delivered=0)+length(?)<=8388608",-1,&s,0)!=SQLITE_OK)goto done;
        if(sqlite3_bind_text(s,1,scope,-1,SQLITE_TRANSIENT)!=SQLITE_OK||sqlite3_bind_blob(s,2,payload,length,SQLITE_TRANSIENT)!=SQLITE_OK||sqlite3_bind_blob(s,3,payload,length,SQLITE_TRANSIENT)!=SQLITE_OK||sqlite3_step(s)!=SQLITE_DONE||sqlite3_changes(db)!=1)goto done;
        if(journalID)*journalID=sqlite3_last_insert_rowid(db);
        sqlite3_finalize(s);s=0;
    }
    if(count){
        if(sqlite3_prepare_v2(db,"INSERT OR REPLACE INTO sync53117_deletion(scope,mid,touched) VALUES(?,?,strftime('%s','now'))",-1,&s,0)!=SQLITE_OK)goto done;
        for(size_t i=0;i<count;i++){
            if(!deletions[i].mid||!deletions[i].scope||sqlite3_bind_text(s,1,deletions[i].scope,-1,SQLITE_TRANSIENT)!=SQLITE_OK||
                sqlite3_bind_int64(s,2,deletions[i].mid)!=SQLITE_OK||sqlite3_step(s)!=SQLITE_DONE)goto done;
            if(sqlite3_reset(s)!=SQLITE_OK||sqlite3_clear_bindings(s)!=SQLITE_OK)goto done;
        }
        sqlite3_finalize(s);s=0;
    }
    /* Keep only pending delivery records; bound tombstones by newest entries.
       The cache's latest-page revalidation covers old/evicted tombstones. */
    if(!TGSyncExec(db,"DELETE FROM sync53117_journal WHERE delivered=1;"
        "DELETE FROM sync53117_cursor WHERE scope IN (SELECT scope FROM sync53117_cursor WHERE scope<>'global' ORDER BY touched DESC,rowid DESC LIMIT -1 OFFSET 256);"
        "DELETE FROM sync53117_deletion WHERE rowid IN (SELECT rowid FROM sync53117_deletion ORDER BY touched DESC,rowid DESC LIMIT -1 OFFSET 32768);"))goto done;
    ok=TGSyncExec(db,"COMMIT");
done: if(s)sqlite3_finalize(s);if(!ok){TGSyncExec(db,"ROLLBACK");if(journalID)*journalID=0;}return ok;
}
static inline bool TGSyncAck(sqlite3 *db,sqlite3_int64 id){
    sqlite3_stmt *s=0;bool ok=false;
    if(sqlite3_prepare_v2(db,"DELETE FROM sync53117_journal WHERE id=?",-1,&s,0)==SQLITE_OK&&sqlite3_bind_int64(s,1,id)==SQLITE_OK)ok=sqlite3_step(s)==SQLITE_DONE;
    if(s)sqlite3_finalize(s);
    return ok;
}
#endif
