#!/usr/bin/env python3
import json,re,sys,pathlib
root=pathlib.Path(sys.argv[1])
schema=json.loads((root/'Schema/api.json').read_text())
header=(root/'App/TGManagement53126Methods.h').read_text()
methods=json.loads(json.loads(header.split('#define TG26_METHODS_JSON ')[1]))
expected={m['method']:{'id':int(m['id'])&0xffffffff,'type':m['type'],'params':m['params']} for m in schema['methods']}
assert all(expected[k]==v for k,v in methods.items())
source=(root/'App/TGManagement53126.m').read_text()
calls=set(re.findall(r'@"((?:messages|contacts|channels|chatlists)\.[A-Za-z][A-Za-z0-9]+)"',source))
# response predicate strings aren't methods
assert not ((calls & expected.keys())-methods.keys())
assert all(m['method'] in methods for m in schema['methods'] if m['method'].startswith('chatlists.'))
for f in ['TGConversationController.m','TGPeerProfile.m']:
 assert 'TG26OpenLink' in (root/'App'/f).read_text()
for f,entry in [('TGForum.m','TG26Topics'),('TGOrganization.m','TG26Folder'),('TGChatManagement53119.m','TG26Administration')]:
 assert entry in (root/'App'/f).read_text()
assert 'TGManagement53126.m' in (root/'install.sh').read_text()
assert 'TG26RawRPC(data,def[@"type"],slot,mutation,done)' in source
print('management53126-schema-test PASS (%d methods, exact IDs/types/field order, integration entry points)'%len(methods))
