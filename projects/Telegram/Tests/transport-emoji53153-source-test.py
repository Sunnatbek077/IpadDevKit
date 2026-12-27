import json,sys
from pathlib import Path
r=Path(sys.argv[1]); a=r/'App'
read=lambda n:(r/n).read_text()
schema=json.loads(read('Schema/api.json'))
m=next(x for x in schema['methods'] if x['method']=='messages.getStickerSet')
assert int(m['id'])&0xffffffff==0xc8a0ec74
assert [f['type'] for f in m['params']]==['InputStickerSet','int']
c=next(x for x in schema['constructors'] if x['predicate']=='inputStickerSetAnimatedEmoji')
assert int(c['id'])&0xffffffff==0x028703c8
c=next(x for x in schema['constructors'] if x['predicate']=='messages.stickerSet')
assert [f['name'] for f in c['params']]==['set','packs','keywords','documents']
tcp=read('Core/Transport/tcp.c');rpc=read('Core/RPC/rpc_auth.c')
assert 'recv(fd, p, size, scope_get()?MSG_DONTWAIT:0)' in tcp
assert 'tg_abridged_ready' in tcp and 'MSG_PEEK|MSG_DONTWAIT' in tcp and 'TCP_NODELAY' in tcp
assert 'rpc_call_capacity(client,method,size,decoder,ctx,TG_MAX_RPC_PACKET)' in rpc
assert 'TG_MAX_RPC_PACKET (2u * 1024u * 1024u)' in read('Core/MTProto/encrypted.h')
assert 'tg_abridged_ready(retainedFD,TG_MAX_RPC_PACKET)' in read('App/TGSharedConnection.m')
assert 'TG53ReadRPC:tg_rpc_call' in read('App/TGStickerPanel.m')
assert 'mutation?tg_rpc_call:TG53ReadRPC' in read('App/TGChatManagement53119.m')
assert 'TG53BackgroundSync(^{\n        if(!Valid(slot))return;' in read('App/TGPickerGIF53141.m')
assert 'stickerSet?350000:100000' in read('App/TGSchemaDecoder.m')
assert 'TG53WarmEmoji' in read('App/TGUpdateService.m')
assert 'TG53InvalidateTextEmoji(c.message,slot)' in read('App/TGMessageCell.m')
assert '[Send53]' in read('App/TGSendService.m')
assert 'Core_RPC_rpc_auth.c.o' in read('install.sh')
assert (r/'VERSION').read_text().strip() in ('0.53.1.53','0.53.1.54','0.53.1.55','0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60')
print('transport-emoji53153-source-test PASS')
