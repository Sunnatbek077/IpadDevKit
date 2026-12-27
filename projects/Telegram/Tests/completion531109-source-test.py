from pathlib import Path
import csv,json,sys
r=Path(sys.argv[1]);m=(r/'App/TGManagement53126.m').read_text();p=(r/'App/TGProfileController.m').read_text();b=(r/'App/TGBotService.m').read_text();c=(r/'App/TGConversationController.m').read_text()
schema=json.loads((r/'Schema/api.json').read_text())
assert (r/'VERSION').read_text().strip()=='0.53.1.109'
rows=list(csv.DictReader((r/'Tests/API-56-Completion.csv').open()))
assert len(rows)==len({x['method'] for x in rows})==56
methods={x['method']:int(x['id'])&0xffffffff for x in schema['methods']}
for row in rows:
    assert methods[row['method']]==int(row['id'],16)
    assert row['runtime_verified']=='no'
    if row['status']=='source_candidate':
        assert ('@"'+row['method']+'"' in m or (row['method']=='invokeWithMessagesRange' and '0x365275f2u' in m)),row['method']
assert sum(x['status']=='source_candidate' for x in rows)==18
for name in ('TG109OpenStars','TG109OpenPassport','TG109OpenExport'):
    assert name in p and name in m
assert 'TG109OpenRequestedPeer' in c and 'requestPeerTypeUser' in b and 'Share selected users?' in m
assert 'TG109TakeoutFinish(slot,tid,NO,' in m and 'Full archive export is not available' in m
assert 'No payment is submitted by this app.' in m and 'Delete this Passport value?' in m
assert 'TG109MonoTopics' in m and 'parent_peer' in m
print('completion531109-source-test PASS (18 candidate routes, exact 56 audit IDs, account guards/consent markers; no device runtime verification)')

preview=m[m.index('static void TG109SavedPreview('):m.index('static NSData *TG109RangeBody(')]
assert 'TG26RPC(@"messages.getHistory",args,slot,NO,' in preview
assert 'Obj(@"inputPeerSelf")' in preview and '@"limit":@50' in preview
assert 'account.initTakeoutSession' not in preview and 'TG109Takeout' not in preview
assert 'Add(view,@"Retry"' in preview and 'Add(view,@"Refresh"' in preview
assert 'Visible(view,slot)' in preview and 'count==50' in preview
assert 'TG109SavedPreview(d);' in m
print('Saved Messages preview source wiring PASS (read-only history, no Takeout, 50-message limit, retry, account guard; device untested)')
