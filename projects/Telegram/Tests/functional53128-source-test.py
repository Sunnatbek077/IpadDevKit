#!/usr/bin/env python3
import pathlib,sys,json
r=pathlib.Path(sys.argv[1]);app=r/'App'
def read(f):return (app/f).read_text()
sidebar=read('TGChatsController.m')
render=sidebar.split('- (void)tgRenderFolderTabs {',1)[1].split('- (NSDictionary *)tg28FolderForID:',1)[0]
assert 'self.tg28FolderButtons[fid]' in render
assert 'removeAllObjects' not in render and 'self.tgFolderTabs.subviews copy' not in render
assert '[self.tgFolderTabs addGestureRecognizer:self.tg28FolderGesture]' in sidebar
assert 'self.tg28PressedFolderID=((TG28FolderButton *)v).folderID' in sidebar
assert 'manage.delegate=self;self.tg28ChatGesture=manage' in sidebar
assert 'v==self.tgHeader||v==self.tgFolderTabs)return NO' in sidebar
press=sidebar.split('- (void)tg27FolderPress:',1)[1].split('- (void)tgLayoutHeader',1)[0]
assert 'TGContextMenu showInView:host anchor:b' in press and 'TG26RPC(' not in press
contact=read('TGChatManagement53119.m')
imp=contact.split('- (void)importContact{',1)[1].split('- (void)addRow:',1)[0]
assert 'TG28OpenContactForm' in imp and 'UIAlertController' not in imp
form=contact.split('@implementation TG28ContactForm',1)[1].split('@end',1)[0]
assert 'TGThemeField(f)' in form and 'TGCMImport' in form and 'TGCMContactsChanged' in form
org=read('TGOrganization.m')
assert 'TG28FolderMayCreate' in org and 'TG28ChooseFolderPeers' in org and 'tg28Included' in org
assert 'tgOpenSearchMessageID:mid' in org
manage=read('TGManagement53126.m')
assert 'dispatch_async(encoder' in manage and 'TG28RefreshAfterMutation' in manage and 'TG28JoinRequests' in manage
assert 'messages.getPollVotes' in manage and 'RouteComment' in manage
chat=read('TGConversationController.m')
assert chat.count('cell.tgPollVoters=')==2
assert 'messages.saveDraft' in chat and 'messages.getPeerDialogs' in chat and 'TG28DraftMayApply' in chat and 'updateDraftMessage' in chat
assert 'if(message&&!error)[controller tg28QueueDraft]' in chat
assert 'tg28DraftTimerPending' in chat and 'if(rows.count==80)break' in chat
assert 'TG28OpenDiscussionResult' in chat
assert 'TG28FrameNeedsAttention' in sidebar
methods={x['method']:x for x in json.loads((r/'Schema/api.json').read_text())['methods']}
for name,id in [('messages.saveDraft','1420701838'),('messages.getPeerDialogs','-462373635'),('messages.getPollVotes','-1200736242')]:assert methods[name]['id']==id
print('functional53128-source-test PASS (contact form, stable folder identity, management refresh, cloud draft wiring, poll voters, comment routing and frame telemetry; static only)')
