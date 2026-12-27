from pathlib import Path
import sys, json
root=Path(sys.argv[1])
def get(name):return (root/name).read_text()
side=get('App/TGChatsController.m')
assert 'TG29FolderScroll alloc' in side and 'touchesShouldCancelInContentView:' in side
assert '!self.tgFolderTabs.tracking' in side
assert 'scrollView!=self.tableView' in side
assert '.045*NSEC_PER_SEC' not in side
assert 'visualOnly' in side and 'self.tgFilteredRows=[updated copy]' in side
read=get('App/TGReadState.m')
assert 'TG29VisualReadCovers' in read and 'TG29ReadWatermark' in read
merge=read.split('NSDictionary *TGReadMerge(',1)[1].split('NSDictionary *TGReadDecorate(',1)[0]
assert 'manualPending' not in merge
assert 'tg_auth_store_matches(slot.UTF8String)' in read
manage=get('App/TGChatManagement53119.m')
assert 'fastAction==TGCMRead' in manage and 'TG29ReadBegin(row)' in manage
r=manage.split('if(action==TGCMRead){',1)[1].split('if(action!=TGCMArchive',1)[0]
assert 'TG29ReadFinish' in r and 'if(!marked)' in r and 'TGCM_GET_UNREAD' not in r
assert 'action!=TGCMRead)TG24Changed' in manage
chat=get('App/TGConversationController.m')
assert '[self tg5315StartHistory];\n    TGPerfMetric(@"conversation_will_appear_ms"' in chat
assert 'foregroundOwner' in chat and 'self.tgReadVisibleNow=YES;[self tg5315StartHistory]' in chat
installer=get('install.sh')
assert installer.index('AVAILABLE_KIB=')<installer.index('tar -xf -')
assert installer.index('STAGE_CLEAN=0\n\n"${REMOTE_SSH[@]}" /bin/sh')<installer.index('mv "$dest" "$backup"')
assert installer.index('INSTALLED BINARY SHA256: PASS')<installer.index('TG_KEEP_ALL_BACKUPS')
print('responsiveness53129-source-test PASS (folder cancellation, read overlay, cache timing, safe deployment ordering)')
