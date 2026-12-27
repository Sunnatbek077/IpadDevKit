#!/usr/bin/env python3
import json, pathlib, sys
root=pathlib.Path(sys.argv[1])
app=root/'App'
methods=json.loads(json.loads((app/'TGManagement53126Methods.h').read_text().split('#define TG26_METHODS_JSON ')[1]))
schema=json.loads((root/'Schema/api.json').read_text())
expected={m['method']:{'id':int(m['id'])&0xffffffff,'type':m['type'],'params':m['params']} for m in schema['methods']}
added='''account.cancelPasswordEmail account.getNotifyExceptions account.getNotifySettings account.resetNotifySettings account.updateNotifySettings channels.createChannel channels.editTitle channels.exportMessageLink channels.getAdminLog channels.getParticipant channels.inviteToChannel channels.joinChannel channels.toggleForum channels.toggleSlowMode contacts.getContacts messages.addChatUser messages.clearAllDrafts messages.createChat messages.editChatAbout messages.editChatTitle messages.getMessagesReactions messages.getMessagesViews messages.getOutboxReadDate'''.split()
source='\n'.join(p.read_text() for p in [app/'TGManagement53126.m',app/'TGConversationController.m'])
for name in added:
    assert methods[name]==expected[name],name
    assert '@"'+name+'"' in source,name
assert len(methods)>=104
for filename,kind in [('TGPhotoService.m','TG80Photo'),('TGChatAvatarService.m','TG80Avatar'),('TGPickerGIF53141.m','TG80VideoFrames'),('TGPickerGIF53141.m','TG80TGSFrames'),('TGPickerGIF53141.m','TG80ReactionPoster')]:
    assert 'TG80MediaCache('+kind+')' in (app/filename).read_text()
assert 'TG80MediaClearAll();' in (app/'TGAppDelegate.m').read_text()
assert 'TG80MediaCache.m' in (root/'install.sh').read_text()
for name, entry in [('TGChatsController.m','TG80OpenCompose'),('TGProfileController.m','TG80OpenNotifications'),('TGConversationController.m','TG80MessageInfo'),('TGConversationController.m','TG80JoinPublic')]:
    assert entry in (app/name).read_text()
print('core53180-source-test PASS (23 Layer 225 catalog additions, UI entry points, 5 media cache integrations)')
