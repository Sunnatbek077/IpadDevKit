#define _POSIX_C_SOURCE 200809L
#include "TGUpdateRecovery53117.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <sys/wait.h>
#include <spawn.h>
#include <errno.h>
#include <string.h>
extern char **environ;
static sqlite3 *open_db(const char *file){
    sqlite3 *db=NULL;assert(sqlite3_open(file,&db)==SQLITE_OK);
    assert(TGSyncExec(db,"PRAGMA journal_mode=WAL; PRAGMA synchronous=FULL;"));
    assert(TGSyncSchema(db));return db;
}
static int scalar(sqlite3 *db,const char *sql){
    sqlite3_stmt *s=NULL;assert(sqlite3_prepare_v2(db,sql,-1,&s,0)==SQLITE_OK);
    assert(sqlite3_step(s)==SQLITE_ROW);int n=sqlite3_column_int(s,0);sqlite3_finalize(s);return n;
}
/* A fresh executable avoids inherited SQLite/Darwin library state after fork.
 * Deliberate _exit without sqlite3_close still simulates abrupt termination. */
static void run_child(char *exe, char *mode, char *file){
    char *args[]={exe,mode,file,NULL};pid_t child=0;
    int rc=posix_spawnp(&child,exe,NULL,NULL,args,environ);
    if(rc){fprintf(stderr,"recovery child spawn (%s): %s\n",mode,strerror(rc));abort();}
    int status=0;pid_t waited;
    do{waited=waitpid(child,&status,0);}while(waited<0&&errno==EINTR);
    if(waited!=child){perror("recovery child waitpid");abort();}
    if(!WIFEXITED(status)||WEXITSTATUS(status)!=0){
        if(WIFSIGNALED(status))fprintf(stderr,"recovery child %s signal=%d\n",mode,WTERMSIG(status));
        else if(WIFEXITED(status))fprintf(stderr,"recovery child %s exit=%d\n",mode,WEXITSTATUS(status));
        else fprintf(stderr,"recovery child %s status=%d\n",mode,status);
        abort();
    }
}
int main(int argc,char **argv){
    if(argc==3&&strcmp(argv[1],"--interrupt")==0){
        sqlite3 *childdb=open_db(argv[2]);TGSyncCursor inFlight={0};
        if(!TGSyncExec(childdb,"BEGIN IMMEDIATE; UPDATE sync53117_cursor SET pts=999 WHERE scope='global';")||
           sqlite3_get_autocommit(childdb)||TGSyncGet(childdb,"global",&inFlight)!=1||inFlight.pts!=999)_exit(2);
        _exit(0); // no commit or close
    }
    if(argc==3&&strcmp(argv[1],"--commit")==0){
        sqlite3 *childdb=open_db(argv[2]);sqlite3_int64 id=0;
        TGSyncCursor a={10,2,100,4,0},b={20,2,110,5,0};
        const TGSyncDeletion deletions[]={{"global",55},{"channel:123",55}};
        const char payload[]="pending-delivery";
        if(!TGSyncCommit(childdb,"global",&a,b,false,payload,sizeof(payload),deletions,2,&id)||!id)_exit(2);
        _exit(0); // committed, not acknowledged
    }
    if(argc!=1)return 2;
    uint8_t buf[24];TLWriter w;tl_writer_init(&w,buf,sizeof(buf));
    TGSyncCursor a={10,2,100,4,0},b={20,2,110,5,0},c={30,3,120,6,0},out={0};
    assert(TGSyncDifferenceWrite(&w,a,100));
    uint8_t expected[]={0x63,0xf7,0xc2,0x19,2,0,0,0,10,0,0,0,100,0,0,0,100,0,0,0,2,0,0,0};
    assert(w.offset==sizeof(expected)&&memcmp(buf,expected,sizeof(expected))==0);
    assert(!TGSyncDifferenceWrite(&w,a,101));
    assert(TGSyncOldEvent(20,20,1)&&TGSyncOldEvent(20,19,2));
    assert(!TGSyncOldEvent(20,21,1)&&!TGSyncOldEvent(20,20,0));
    assert(TGSyncForward(a,b,false)&&!TGSyncForward(b,a,false));
    TGSyncCursor bad=b;bad.qts=1;assert(!TGSyncForward(a,bad,false));
    char file[]="/tmp/tg53117-XXXXXX";int fd=mkstemp(file);assert(fd>=0);close(fd);
    sqlite3 *db=open_db(file);sqlite3_int64 jid=0;
    assert(TGSyncGet(db,"global",&out)==0);
    assert(TGSyncCommit(db,"global",NULL,a,false,NULL,0,NULL,0,&jid)&&jid==0);
    assert(TGSyncGet(db,"global",&out)==1&&TGSyncSame(out,a));
    TGSyncDeletion deletions[]={{"global",55},{"channel:123",55}};
    const char payload[]="pending-delivery";
    // Simulate disk/application failure during the transaction after cursor/journal write.
    assert(TGSyncExec(db,"CREATE TRIGGER fail_deletion BEFORE INSERT ON sync53117_deletion BEGIN SELECT RAISE(ABORT,'injected'); END;"));
    assert(!TGSyncCommit(db,"global",&a,b,false,payload,sizeof(payload),deletions,2,&jid)&&jid==0);
    assert(TGSyncGet(db,"global",&out)==1&&TGSyncSame(out,a));
    assert(scalar(db,"SELECT count(*) FROM sync53117_journal")==0);
    assert(scalar(db,"SELECT count(*) FROM sync53117_deletion")==0);
    assert(TGSyncExec(db,"DROP TRIGGER fail_deletion"));
    assert(sqlite3_close(db)==SQLITE_OK);
    // Crash with an uncommitted write: WAL recovery must retain the old cursor.
    run_child(argv[0],"--interrupt",file);
    db=open_db(file);assert(TGSyncGet(db,"global",&out)==1&&TGSyncSame(out,a));assert(sqlite3_close(db)==SQLITE_OK);
    // Crash after durable commit but before publication/ack.
    run_child(argv[0],"--commit",file);
    db=open_db(file);
    assert(TGSyncGet(db,"global",&out)==1&&TGSyncSame(out,b));
    assert(scalar(db,"SELECT count(*) FROM sync53117_journal")==1);
    assert(scalar(db,"SELECT count(*) FROM sync53117_deletion WHERE scope='global' AND mid=55")==1);
    assert(scalar(db,"SELECT count(*) FROM sync53117_deletion WHERE scope='channel:123' AND mid=55")==1);
    assert(!TGSyncCommit(db,"global",&a,b,false,payload,sizeof(payload),NULL,0,&jid)); // stale duplicate
    assert(scalar(db,"SELECT count(*) FROM sync53117_journal")==1);
    sqlite3_int64 pending=scalar(db,"SELECT id FROM sync53117_journal");
    assert(TGSyncAck(db,pending)&&TGSyncAck(db,pending));
    assert(scalar(db,"SELECT count(*) FROM sync53117_journal")==0);
    assert(scalar(db,"SELECT count(*) FROM sync53117_deletion")==2);
    assert(TGSyncCommit(db,"global",&b,c,false,NULL,0,NULL,0,&jid));
    TGSyncCursor ch={100,0,0,0,UINT64_C(0xfedcba9876543210)},ch2=ch;ch2.pts=105;
    assert(TGSyncCommit(db,"channel:123",&ch,ch2,true,payload,sizeof(payload),NULL,0,&jid));
    assert(TGSyncGet(db,"channel:123",&out)==1&&out.hash==ch.hash&&out.pts==105);
    assert(!TGSyncCommit(db,"channel:123",&ch,ch2,true,NULL,0,NULL,0,NULL));
    assert(TGSyncGet(db,"channel:456",&out)==0);
    sqlite3 *other=open_db(":memory:");assert(TGSyncGet(other,"global",&out)==0);sqlite3_close(other);
    // Journal backpressure cannot advance a cursor while delivery is unacknowledged.
    for(int i=0;i<63;i++){
        TGSyncCursor n=c;n.pts++;assert(TGSyncCommit(db,"global",&c,n,false,payload,sizeof(payload),NULL,0,&jid));c=n;
    }
    TGSyncCursor n=c;n.pts++;
    assert(!TGSyncCommit(db,"global",&c,n,false,payload,sizeof(payload),NULL,0,&jid));
    assert(TGSyncGet(db,"global",&out)==1&&TGSyncSame(c,out));
    assert(scalar(db,"SELECT count(*) FROM sync53117_journal")==64);
    assert(sqlite3_close(db)==SQLITE_OK);unlink(file);
    char extra[100];snprintf(extra,sizeof(extra),"%s-wal",file);unlink(extra);snprintf(extra,sizeof(extra),"%s-shm",file);unlink(extra);
    puts("update-recovery53117-test PASS (wire, monotonicity, rollback, fresh-process crash/reopen, pending replay, CAS dedup, tombstones, owner isolation, backlog bound)");
}
