#!/usr/bin/env python3
"""Static candidate checks, not a device or end-to-end test."""
import csv,json,sys,pathlib
root=pathlib.Path(sys.argv[1])
read=lambda path:(root/path).read_text()
schema={m['method']:m for m in json.loads(read('Schema/api.json'))['methods']}
catalog=json.loads(json.loads(read('App/TGManagement53126Methods.h').split('#define TG26_METHODS_JSON ')[1]))
rows=list(csv.DictReader((root/'Tests/API-88-Completion.csv').open()))
assert len(rows)==len({r['method'] for r in rows})==88
done={r['method'] for r in rows if r['source_status']=='source_integrated_unverified'}
excluded={r['method'] for r in rows if r['source_status']=='not_applicable'}
assert len(done)==45 and len(excluded)==14
assert all(r['runtime_status']==('not applicable' if r['method'] in excluded else 'not tested') for r in rows)
login=read('App/TGLoginController.m')
source=read('App/TGManagement53126.m')+read('App/TGConversationController.m')+read('App/TGAppDelegate.m')
for r in rows:
 m=r['method']
 assert int(r['constructor_id'],16)==int(schema[m]['id'])&0xffffffff
 if m not in done: continue
 if m.startswith('auth.') or m in ('account.sendVerifyEmailCode','account.verifyEmail'):
  assert ('0x%08xu'%(int(schema[m]['id'])&0xffffffff)) in login,m
 else:
  assert m in catalog and '@"'+m+'"' in source,m
  assert catalog[m]==dict(type=schema[m]['type'],params=schema[m]['params'],id=int(schema[m]['id'])&0xffffffff),m
profile=read('App/TGProfileController.m')
for route in ('TG103OpenProfile','TG103OpenPinnedSaved','TG103OpenSessions','TG103OpenSupport'):
 assert route in profile and route in source
assert 'TG103Report' in read('App/TGConversationController.m')
print('completion531103-source-test PASS (45 source candidates, 29 unfinished applicable, 14 excluded, 88 audited; static only)')
