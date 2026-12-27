from pathlib import Path
import sys, sqlite3, re
r=Path(sys.argv[1])
def app(n):return (r/'App'/n).read_text()
h=app('TGHistoryService.m'); c=app('TGConversationController.m'); s=app('TGChatsController.m'); p=app('TGPeerProfile.m'); l=app('TGLocalCache.m')
assert 'if(foreground)TGNetworkUrgent(work);else TGNetworkBackground(work);' in h
assert 'foreground:YES attempt:0' in h and 'foreground&&attempt==0&&transient' in h
assert 'tg_auth_store_matches(slot.UTF8String)' in h
assert 'fetchVisibleDialog:self.dialog' in c and 'generation!=c.tg110HistoryGeneration' in c
assert '[c tg111CommitCachedHistory:[valid copy]]' in c and 'self.updateDirty=YES;[self tgReadTick];[self tgUpdate:nil]' in c
assert 'if(!self.tgServerHistory)[TGHistoryService fetchVisibleDialog' in c
assert 'self.tg19RoutePending=NO;\n    [self tg19RouteDialog:row];' in s
assert '[(TGConversationController *)root tg107RecoverVisibleHistory]' in s
assert 'cacheGeneration!=c.generation' in s and '(!c.loading&&!c.failed)' in s
assert 'if(replacingCache){[controller.dialogs removeAllObjects];[controller.seenPeers removeAllObjects];}' in s
assert 'TGCacheRead(cacheKey' in p and 'TGCacheWrite(cacheKey,rows)' in p
assert 'BOOL replace=first&&c.tg107CachedMedia' in p and 'Cached media · Tap to retry' in p
assert p.index('[self loadMore];') < p.index('TGPeerRequest(self.dialog,self.slot,NO,0')
for category in range(5):
    assert l.count('@"history:v531107-media%d:"'%category)==2
sql=re.search(r'TGSyncExec\(db,"(DELETE FROM cache WHERE k IN \(SELECT k FROM cache WHERE k LIKE \'history:v531107-media%\'.*?)"\);',l).group(1)
db=sqlite3.connect(':memory:')
db.execute('CREATE TABLE cache(k TEXT PRIMARY KEY, payload BLOB NOT NULL, touched INTEGER NOT NULL)')
for i in range(130):
    db.execute('INSERT INTO cache VALUES(?,?,?)',('history:v5198:user:%d'%i,b'x',i))
for i in range(40):
    db.execute('INSERT INTO cache VALUES(?,?,?)',('history:v531107-media0:user:%d'%i,b'x',500+i))
db.executescript(sql)
assert db.execute("SELECT COUNT(*) FROM cache WHERE k LIKE 'history:v5198:%'").fetchone()[0]==128
assert db.execute("SELECT COUNT(*) FROM cache WHERE k LIKE 'history:v531107-media%'").fetchone()[0]==32
assert db.execute("SELECT COUNT(*) FROM cache WHERE k='history:v5198:user:129'").fetchone()[0]==1
assert db.execute("SELECT COUNT(*) FROM cache WHERE k='history:v531107-media0:user:39'").fetchone()[0]==1
print('cache531107-source-test PASS (visible RPC, cache presentation, profile cache, actual SQLite eviction; UIKit not tested)')
