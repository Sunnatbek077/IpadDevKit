#!/usr/bin/env python3
"""Static architecture guards; no claim of UIKit/device timing measurement."""
from pathlib import Path
import sys
root=Path(sys.argv[1])
m=(root/'App/TGChatManagement53119.m').read_text()
def section(start,end):
    return m.split(start,1)[1].split(end,1)[0]
entry=section('void TG25PresentAnchoredManagement(', 'void TG24PresentManagement(')
assert 'TG25Menu(' in entry and 'TG25Fresh(' not in entry and 'TG25RequestManagement(' not in entry
body=m.rsplit('static void TG25Menu(',1)[1].split('void TG25PresentAnchoredManagement(',1)[0]
assert 'TG25Panel(' in body and 'TG25Select(' in body
assert 'TG25Fresh(' not in body and 'RPC(' not in body and 'TGFetchPeerDetails(' not in body
selection=section('static void TG25Select(', 'static void TG25Menu(')
assert 'TG25RequestManagement(' in selection and 'TG25RequiresFull(key)' in selection
request=section('static void TG25RequestManagement(', 'static BOOL TG25ActionAllowed(')
assert 'TG25Fresh(row,slot,full' in request and '!pending.superview' in request and '!=token' in request
fresh=section('static void TG25Fresh(', 'static void TG24Fresh(')
assert fresh.index('if(!fullNeeded)') < fresh.index('TGFetchPeerDetails(')
assert 'TGCM_PEER_DIALOGS' in fresh and 'tg24PolicyVerified' in fresh
execute=section('static void TG25Execute(', 'static void TG25Menu(')
assert 'TG25ActionAllowed(action,row)' in execute and 'TG25DeleteOptions' in execute and 'TG25Confirm' in execute
delete=section('static void TG25DeleteOptions(', 'static NSString *TG25ActionKey(')
assert 'Delete for Me' in delete and 'Delete for Both' in delete and 'TGCMDeleteBoth' in delete
assert 'UIAlertControllerStyleActionSheet' not in body
ui=(root/'App/TGContextMenu.m').read_text()
assert 'TGThemeColor(@"surface")' in ui and 'TGCMManagementLayout' in ui and 'TGCMIcon(row[@"icon"]' in ui
sidebar=(root/'App/TGChatsController.m').read_text()
assert 'manage.minimumPressDuration=.32' in sidebar and 'TG25PresentAnchoredManagement(self,row,self.tgFolderSlot,[self.tableView cellForRowAtIndexPath:p]' in sidebar
assert 'chat_manage_menu_open_ms' in entry
print('context-menu53125-source-test PASS (local-only entry, selection preflight, cancellation and confirmation gates)')
