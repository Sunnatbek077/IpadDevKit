import json, pathlib, re, sys
schema=json.loads(pathlib.Path(sys.argv[1]).read_text())
wire=pathlib.Path(sys.argv[2]).read_text()
byname={x.get('method',x.get('predicate')):x for x in schema['methods']+schema['constructors']}
for macro,name in [('SEARCH','messages.search'),('EMPTY_PEER','inputPeerEmpty'),('FILTER','inputMessagesFilterPhoneCalls')]:
    actual=int(re.search(r'#define TGCALL_'+macro+r' (0x[0-9a-f]+)u',wire).group(1),16)
    assert actual==int(byname[name]['id'])&0xffffffff
expected=['flags','peer','q','from_id','saved_peer_id','saved_reaction','top_msg_id','filter','min_date','max_date','offset_id','add_offset','limit','max_id','min_id','hash']
assert [p['name'] for p in byname['messages.search']['params']]==expected
assert byname['messages.search']['type']=='messages.Messages'
assert byname['inputMessagesFilterPhoneCalls']['params']==[{'name':'flags','type':'#'},{'name':'missed','type':'flags.0?true'}]
assert [p['name'] for p in byname['messageActionPhoneCall']['params']]==['flags','video','call_id','reason','duration']
print('call-history53122-schema-test PASS (Layer 225 request and call record)')
