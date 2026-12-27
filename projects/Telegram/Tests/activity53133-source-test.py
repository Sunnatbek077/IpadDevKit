import json,sys
from pathlib import Path
r=Path(sys.argv[1])
def read(p):return (r/p).read_text()
schema=json.loads(read('Schema/api.json'))
methods={m['method']:m for m in schema['methods']}
encoded=json.loads(json.loads(read('App/TGManagement53126Methods.h').split('#define TG26_METHODS_JSON ')[1]))
required=['getUnreadMentions','getUnreadReactions','readMentions','readReactions','getMessageReadParticipants','getMessageReactionsList','getAllDrafts','getMessages','sendReaction']
m=read('App/TGManagement53126.m')
for name in required:
 key='messages.'+name
 item=methods[key]
 assert encoded[key]=={'id':int(item['id'])&0xffffffff,'params':item['params'],'type':item['type']}
 assert '@"'+key+'"' in m
assert next(f['type'] for f in methods['messages.sendMessage']['params'] if f['name']=='silent')=='flags.5?true'
assert 'next<offset' in m and 'remaining>1' in m
assert 'reactions_as_tags' in m and 'chosen_order' in m and 'inputPeerSelf' in m
assert m.index('Unsupported existing tag; no changes sent')<m.index('Call(s,@"messages.sendReaction"')
assert 'TG33SendFlags' in read('App/TGSendService.m')
c=read('App/TGConversationController.m')
assert 'if(silent)destination[@"tg33Silent"]=@YES' in c
assert 'TG33OpenUnread' in c and 'TG33OpenSavedTagPicker' in c and 'TG33OpenReaders' in c and 'TG33OpenReactions' in c
assert 'TG33OpenActivity' in read('App/TGProfileController.m') and 'TG33OpenDrafts' in read('App/TGProfileController.m')
assert 'tgUnreadMentions' in read('App/TGDialogsService.m') and 'tgUnreadReactions' in read('App/TGDialogsService.m')
print('activity53133-source-test PASS (9 exact Layer 225 RPCs, silent flag, integration and conservative tag guards; static only)')
