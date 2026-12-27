import json,sys,pathlib
r=pathlib.Path(sys.argv[1])
schema=json.loads((r/'Schema/api.json').read_text())
catalog=json.loads(json.loads((r/'App/TGManagement53126Methods.h').read_text().split('#define TG26_METHODS_JSON ')[1]))
expected={x['method']:{'id':int(x['id'])&0xffffffff,'type':x['type'],'params':x['params']} for x in schema['methods']}
groups={
'folders':('messages.getSuggestedDialogFilters',),
'forums':('channels.toggleViewForumAsMessages',),
'scheduled':('messages.getScheduledMessages',),
'group':('channels.convertToGigagroup','channels.setEmojiStickers','messages.editChatCreator','messages.getChats','messages.getFutureChatCreatorAfterLeave'),
'2FA':('account.declinePasswordReset','account.getPasswordSettings'),
'channels':('channels.deleteParticipantHistory','channels.editLocation','channels.getAdminedPublicChannels','channels.getGroupsForDiscussion','channels.getInactiveChannels','channels.setDiscussionGroup','channels.setStickers','channels.toggleParticipantsHidden','channels.togglePreHistoryHidden','channels.toggleSignatures')
}
m=(r/'App/TGManagement53126.m').read_text()
c=(r/'App/TGConversationController.m').read_text()
f=(r/'App/TGForum.m').read_text()
o=(r/'App/TGOrganization.m').read_text()
for group,methods in groups.items():
 for k in methods:
  assert expected[k]==catalog[k],k
  assert '@"'+k+'"' in (c if group=='scheduled' else m),k
assert 'TG88GroupTools(c,group)' in m and 'TG88MemberTools(c,group,member,rec)' in m
assert 'TG88SecurityTools(s,state)' in m and 'TG88SuggestedFolders(self,slot' in o
assert 'TG88ForumSwitch(c,group)' in m and 'TG88OpenForumMode(c,c.dialog' in c
assert 'TG88RememberForumMode(group,l.slot,all)' in m and 'TG88ForumKey(dialog,slot)' in f
assert 'OPENSSL_cleanse(pw.mutableBytes,pw.length)' in m and 'TGLoginSRP(pw.bytes' in m
assert 'pending_reset_date' in m and 'inputCheckPasswordSRP' in m
assert 'TG88DeleteHistory(c,args,n+1)' in m and 'n<29' in m
assert 'tg88ScheduleVerified' in c and '[m[@"id"] isEqual:mid]' in c
assert 'TG88Write(w,@"messages.updateDialogFilter"' in m and 'fid<=255' in m
assert 'isfinite(*v)' in m and 'inputStickerSetEmpty' in m
assert len(set(sum(groups.values(),())))==20
print('completion53188-source-test PASS (20 exact Layer 225 RPC definitions, UI call paths and guards; static only)')
