from pathlib import Path
import sys,json
r=Path(sys.argv[1]);a=r/'App'
def src(n):return (a/n).read_text()
send=src('TGSendService.m')
confirmed=send[send.rindex('message = TGConfirmedMessage('):send.rindex('cleanup:')]
assert all(x in confirmed for x in ('editable[@"tgPlainEditable"]=@YES','editable[@"tgEditSource"]=text','editable[@"tg97Entities"]=dialog[@"tg97Entities"]'))
cell=src('TGConversationController.m')
guard=cell[cell.index('static BOOL TG47CanEditText'):cell.index('static NSDictionary *TGSharedEditedRow')]
assert all(x in guard for x in ('row[@"outgoing"]','row[@"forwarded"]','row[@"tgService"]','row[@"document"]','row[@"photo"]','row[@"tgPoll"]','row[@"tgUploadToken"]','if(row[@"tgPlainEditable"])','row[@"state"] isEqual:@"sent"','row[@"randomID"]'))
assert cell.count('TG47CanEditText(fresh)')>=4
assert 'TG47CanEditText(row)' in cell
hist=src('TGHistoryService.m');assert 'messageMediaWebPage' in next(l for l in hist.splitlines() if '@"tgPlainEditable":' in l)
ch=src('TGChatsController.m')
scan=ch[ch.index('- (NSMutableDictionary *)tg49KnownSnapshot'):ch.index('- (void)tg27FolderPress:')]
assert 'tgFolderIndexComplete' in scan and 'tgKnownRows' in scan
assert all(x in scan for x in ('limit:50','pages>=400','[cursors containsObject:signature]','folder&&archive==0','TGOFilterIndexedRows(folder,unreadCandidates)','TG46ReadFolderRows(selected,slot','tgFolderAccountValid','TG49MissingPeerEligible','tgFolderUnreadMark'))
d=src('TGDialogsService.m');assert 'limit:20 completion:' in d and 'tl_write_u32(&writer, (uint32_t)limit)' in d
schema=json.loads((r/'Schema/api.json').read_text())
methods={m['method']:m for m in schema['methods']}
assert [p['name'] for p in methods['messages.getDialogs']['params']]==['flags','exclude_pinned','folder_id','offset_date','offset_id','offset_peer','limit','hash']
assert (r/'VERSION').read_text().strip() in ('0.53.1.49','0.53.1.50','0.53.1.51','0.53.1.52','0.53.1.53','0.53.1.54','0.53.1.55','0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60')
print('edit-readall53147-source-test PASS (text edit gates, independent bounded server pagination, Layer 225; static only)')
