#!/usr/bin/env python3
import json,re,pathlib,sys
schema=json.loads(pathlib.Path(sys.argv[1]).read_text())
wire=pathlib.Path(sys.argv[2]).read_text()
byid={int(item['id'])&0xffffffff:item for item in schema['methods']+schema['constructors']}
expected={
'LEAVE_CHANNEL':('channels.leaveChannel','Updates',['InputChannel']),
'DELETE_CHANNEL':('channels.deleteChannel','Updates',['InputChannel']),
'DELETE_CHAT_USER':('messages.deleteChatUser','Updates',['#','flags.0?true','long','InputUser']),
'DELETE_GROUP':('messages.deleteChat','Bool',['long']),
'INPUT_USER_SELF':('inputUserSelf','InputUser',[]),
'REPORT_SPAM':('messages.reportSpam','Bool',['InputPeer']),
'EDIT_BANNED':('channels.editBanned','Updates',['InputChannel','InputPeer','ChatBannedRights']),
'GET_PARTICIPANTS':('channels.getParticipants','channels.ChannelParticipants',['InputChannel','ChannelParticipantsFilter','int','int','long']),
'RECENT':('channelParticipantsRecent','ChannelParticipantsFilter',[]),
}
ids=dict(re.findall(r'^#define TG24_(\w+) (0x[0-9a-f]+)u',wire,re.M))
assert set(ids)==set(expected)|{'BANNED_RIGHTS'}
for k,(name,ret,params) in expected.items():
    item=byid[int(ids[k],16)]
    assert item.get('method',item.get('predicate'))==name and item['type']==ret and [p['type'] for p in item['params']]==params,(k,item)
rights=byid[int(ids['BANNED_RIGHTS'],16)]
assert rights['predicate']=='chatBannedRights' and rights['type']=='ChatBannedRights'
assert {'name':'view_messages','type':'flags.0?true'} in rights['params'] and rights['params'][-1]=={'name':'until_date','type':'int'}
delete=byid[0xb08f922a]
assert delete['method']=='messages.deleteHistory' and delete['params'][:5]==[{'name':'flags','type':'#'},{'name':'just_clear','type':'flags.0?true'},{'name':'revoke','type':'flags.1?true'},{'name':'peer','type':'InputPeer'},{'name':'max_id','type':'int'}]
print('chat-management53124-schema-test PASS (10 new IDs and exact Layer 225 parameter layouts)')
