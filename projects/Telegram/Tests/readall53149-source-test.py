from pathlib import Path
import sys
r=Path(sys.argv[1]); ch=(r/'App/TGChatsController.m').read_text()
start=ch[ch.index('- (void)tg46ReadAllFolder:'):ch.index('- (void)tg27FolderPress:')]
assert start.index('[self tg49PresentReadRows:selected]')<start.index('TG46ReadFolderRows(selected,slot')<start.index('tg49ScanMissing:snapshot')
assert 'if(complete||error)' in start and 'read_all_local_ui_ms' in start and 'navigationItem.prompt' not in start
scan=ch[ch.index('- (void)tg49ScanMissing:'):ch.index('- (void)tg46ReadAllFolder:')]
assert 'TG49MissingPeerEligible' in scan and 'limit:50' in scan and 'pages>=400' in scan
finish=ch[ch.index('- (void)tg47ReadAllFinish:'):ch.index('- (void)tg49ScanMissing:')]
assert 'tg49ReadOverlay=nil' in finish and 'tg49RefreshReadUI' in finish and 'TGCMShowError' not in finish
visual=ch[ch.index('static BOOL TG49ReadCovered'):ch.index('- (void)tgUpdateFolderBadges {')]
assert 'TG29VisualReadCovers' in visual and 'tg49ReadThrough' in visual
assert 'TG49ReadBadgeRows(rows,overlay)' in ch
read=(r/'App/TGReadState.m').read_text()
merge=read[read.index('NSDictionary *TGReadMerge('):read.index('NSDictionary *TGReadDecorate(')]
assert 'tg49ReadThrough' not in merge and 'tg49ReadThrough' in read[read.index('NSDictionary *TGReadDecorate('):]
assert 'tg49DisplayReadRow' in ch[ch.index('cellForRowAtIndexPath:'):ch.index('- (void)scrollViewDidScroll:')]
assert (r/'VERSION').read_text().strip() in ('0.53.1.49','0.53.1.50','0.53.1.51','0.53.1.52','0.53.1.53','0.53.1.54','0.53.1.55','0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60')
print('readall53149-source-test PASS (local first, visual-only overlay, bounded missing-peer scan and rollback)')
