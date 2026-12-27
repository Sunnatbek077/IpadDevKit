from pathlib import Path
import sys,json
r=Path(sys.argv[1]); a=r/'App'
ch=(a/'TGChatsController.m').read_text()
start=ch[ch.index('- (void)tg46ReadAllFolder:'):ch.index('- (void)tg27FolderPress:')]
finish=ch[ch.index('- (void)tg47ReadAllFinish:'):ch.index('- (void)tg49ScanMissing:')]
menu=ch[ch.index('- (void)tg27FolderPress:'):ch.index('- (void)tgLayoutHeader {',ch.index('- (void)tg27FolderPress:'))]
assert 'UIAlertController' not in start and 'presentViewController' not in start
assert 'tg46ReadAllBusy=YES' in start and 'tg49ScanMissing:snapshot' in start
assert 'TGCMShowError' not in finish and 'navigationItem.prompt' not in finish and 'tg46ReadAllBusy=NO' in finish
assert 'if(!self.tg46ReadAllBusy)[rows addObject' not in menu and '@"title":@"Read All"' in menu
mg=(a/'TGChatManagement53119.m').read_text()
f=mg[mg.index('static BOOL TG48Flood('):mg.index('static void TG24After(')]
assert all(x in f for x in ('TG25Fresh(row,slot,NO','fresh[@"readInbox"]','TG29ReadFinish','TGReadSeed(fresh)','TG48HistoryConfirmed','TG48MarkConfirmed','TGReadMerge(row)','TG48ReadOne(candidate,slot,NO,done)','if(!retry)','TG48Flood(error)','firstError?:error','[row mutableCopy]','candidate[@"peer"]=fresh[@"peer"]'))
assert 'candidate[@"topMessage"]=' not in f
assert 'r[@"readInbox"]=d[@"read_inbox_max_id"]' in mg
assert (r/'VERSION').read_text().strip() in ('0.53.1.49','0.53.1.50','0.53.1.51','0.53.1.52','0.53.1.53','0.53.1.54','0.53.1.55','0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60')
print('readall53148-source-test PASS (one tap, persistent menu, nonmodal status, bounded snapshot reconciliation; static only)')
