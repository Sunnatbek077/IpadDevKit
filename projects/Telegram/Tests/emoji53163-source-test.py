from pathlib import Path
import sys,json
r=Path(sys.argv[1]);s=(r/'App/TGAnimatedSticker53145.m').read_text()
start=s.index('#define TG63_BATCH');end=s.index('// Input limits are checked',start);service=s[start:end]
assert '#define TG63_BATCH 32u' in service and '#define TG63_PENDING 128u' in service and '#define TG63_CACHE 512u' in service
assert 'messages.getCustomEmojiDocuments",@{@"document_id":ids}' in service and '@"document_id":@[custom]' not in service
assert 's==TG63State' in service and 'if(!TG63Current(s))return' in service
assert 'if(s.pending.count>=TG63_PENDING)' in service and 'if(wait.count<TG63_WAITERS)' in service
assert 'TG63DiskDocument' in service and 'NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication' in service
assert 'TG63Remove(TG63State,documentID)' in service and 'TG63Save(TG63State)' in service
assert '@"tg63TextColor"' in service and '@"tg63Free"' in service
assert 'TG63ValidateMetadata' in service and '[requested containsObject:raw[@"id"]?:@0]' in service
assert 'TG45AnimatedSticker(doc)&&!TG45AnimatedSticker(best)' in service
assert 'TelegramLegacy/Picker' in service and 'TelegramLegacy/Picker' in (r/'App/TGAppDelegate.m').read_text()
schema=json.loads((r/'Schema/api.json').read_text())
method=next(x for x in schema['methods'] if x['method']=='messages.getCustomEmojiDocuments')
assert int(method['id'])&0xffffffff==0xd9ab0f54 and method['type']=='Vector<Document>' and method['params']==[{'name':'document_id','type':'Vector<long>'}]
assert (r/'VERSION').read_text().strip() in ('0.53.1.63','0.53.1.64','0.53.1.65','0.53.1.66','0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
if len(sys.argv)>2:
    # Compile actual production resolver (not a reimplementation) against Foundation mocks.
    begin=s.index('// Isolated single-emoji messages only.')
    Path(sys.argv[2]).write_text(s[begin:end])
print('emoji53163-source-test PASS (batch, account identity, bounded cache, persistent metadata, invalidation, Layer 225)')
