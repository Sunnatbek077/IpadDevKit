#!/usr/bin/env python3
import json,re,sqlite3,sys,pathlib
schema=json.loads(pathlib.Path(sys.argv[1]).read_text())
wire=pathlib.Path(sys.argv[2]).read_text()
cache=pathlib.Path(sys.argv[3]).read_text()
byid={int(x['id'])&0xffffffff:x.get('method',x.get('predicate')) for x in schema['methods']+schema['constructors']}
expected=dict(FOLDER='folders.editPeerFolders',FOLDER_PEER='inputFolderPeer',PIN='messages.toggleDialogPin',UNREAD='messages.markDialogUnread',DIALOG_PEER='inputDialogPeer',GET_PINNED='messages.getPinnedDialogs',REORDER='messages.reorderPinnedDialogs',PEER_DIALOGS='messages.getPeerDialogs',GET_UNREAD='messages.getDialogUnreadMarks',CLEAR='messages.deleteHistory',CLEAR_CHANNEL='channels.deleteHistory',INPUT_CHANNEL='inputChannel',CONTACTS='contacts.getContacts',IMPORT='contacts.importContacts',PHONE_CONTACT='inputPhoneContact',ADD='contacts.addContact',DELETE='contacts.deleteContacts',RESOLVE_PHONE='contacts.resolvePhone',INPUT_USER='inputUser')
actual={k:byid[int(v,16)] for k,v in re.findall(r'^#define TGCM_(\w+) (0x[0-9a-f]+)u',wire,re.M)}
assert actual==expected,(actual,expected)
# Exercise the precise SQL literal used in production, including peer separation.
sql=re.search(r'"(INSERT OR REPLACE INTO clear53119\(peer,max_id\) VALUES\(.*?\))"',cache).group(1)
db=sqlite3.connect(':memory:')
db.execute('CREATE TABLE clear53119 (peer TEXT PRIMARY KEY, max_id INTEGER NOT NULL)')
for peer,mid in [('user:1',200),('user:1',100),('channel:1',7),('user:1',250)]:
    db.execute(sql,(peer,mid,peer))
assert dict(db.execute('SELECT peer,max_id FROM clear53119'))=={'user:1':250,'channel:1':7}
print('chat-management53119-schema-test PASS (19 IDs, monotonic per-peer clear floor)')
