import json,pathlib,re,sys
schema=json.loads(pathlib.Path(sys.argv[1]).read_text())
wire=pathlib.Path(sys.argv[2]).read_text()
byname={x.get('method',x.get('predicate')):x for x in schema['methods']+schema['constructors']}
for macro,name in [('SEARCH_GLOBAL','messages.searchGlobal'),('GET_PREVIEW','messages.getWebPagePreview'),('FILTER_ALL','inputMessagesFilterEmpty'),('FILTER_LINKS','inputMessagesFilterUrl')]:
    assert int(re.search(r'#define TG23_'+macro+r' (0x[0-9a-f]+)u',wire).group(1),16)==int(byname[name]['id'])&0xffffffff
assert [p['name'] for p in byname['messages.searchGlobal']['params']]==['flags','broadcasts_only','groups_only','users_only','folder_id','q','filter','min_date','max_date','offset_rate','offset_peer','offset_id','limit']
assert [p['name'] for p in byname['messages.getWebPagePreview']['params']]==['flags','message','entities']
assert byname['messages.getWebPagePreview']['type']=='messages.WebPagePreview'
assert byname['messages.searchGlobal']['type']=='messages.Messages'
assert dict((p['name'],p['type']) for p in byname['messages.sendMessage']['params'])['no_webpage']=='flags.1?true'
assert int(byname['inputPeerUser']['id'])&0xffffffff==0xdde8a54c
print('search53123-schema-test PASS (Layer 225 search, preview and send flags)')
