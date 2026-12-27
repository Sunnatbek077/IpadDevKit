#!/usr/bin/env python3
import json, pathlib, sys, re
root=pathlib.Path(sys.argv[1]); app=root/'App'
def read(name):return (app/name).read_text()
methods={x['method']:x for x in json.loads((root/'Schema/api.json').read_text())['methods']}
assert methods['messages.sendVote']['id']=='283795844'
assert [x['type'] for x in methods['messages.sendVote']['params']]==['InputPeer','int','Vector<bytes>']
assert methods['messages.getPollResults']['id']=='-308026565'
assert [x['type'] for x in methods['messages.getPollResults']['params']]==['InputPeer','int','long']
assert [x['type'] for x in methods['messages.updateDialogFiltersOrder']['params']]==['Vector<int>']
cell=read('TGMessageCell.m');chat=read('TGConversationController.m');poll=read('TGPoll53127.m');org=read('TGOrganization.m');sidebar=read('TGChatsController.m');settings=read('TGProfileController.m')
assert 'TG27PollHeight(message[@"tgPoll"],bubbleWidth-24)' in cell
assert 'self.tgPollView.frame=self.messageLabel.frame' in cell
assert 'self.tgPollView.action=' in cell and 'self.tgPollAction=nil' in cell
assert chat.count('cell.tgPollAction=')==2
assert 'TG27PollOptionsValid(poll,options)' in chat
assert 'TG27PollOptionsValid(latest,options)' in chat
assert '[cell tgPollHit:[touch locationInView:cell]]' in chat
assert '[cell tgPollHit:hit]' in chat
assert 'UIControlEventTouchUpInside' in poll
assert 'TG27OpenLink' not in chat # existing router untouched
assert 'TG26OpenLink' in chat
assert 'TG27OpenNewFolder(self)' in sidebar
assert '@selector(tg27FolderPress:)' in sidebar
assert 'TGContextMenu showInView:host anchor:b' in sidebar
assert '[self.tgFolderTabs addGestureRecognizer:self.tg28FolderGesture]' in sidebar
assert 'TG27OpenFolderManager(owner)' in settings
assert 'moveRowAtIndexPath:' in org and 'messages.updateDialogFiltersOrder' in org
assert 'TG27FoldersChanged' in org and 'TG27FoldersChanged' in sidebar
assert 'tg27EnablePeerSearch' in read('TGManagement53126.m')
assert 'App/TGPoll53127.m' in (root/'install.sh').read_text()
print('poll-folder53127-source-test PASS (Layer 225 wire signatures and UI integration paths; not a runtime test)')
