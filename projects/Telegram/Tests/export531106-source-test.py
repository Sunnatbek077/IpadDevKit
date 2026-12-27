import sys
from pathlib import Path
r=Path(sys.argv[1])
read=lambda p:(r/p).read_text()
c=read('App/TGConversationController.m')
m=c[c.index('- (void)tgMessagePress:(UILongPressGestureRecognizer *)press {'):];m=m[:m.index('    TGMessageCell *cell=')]
for name in ['Download Engine Settings','Refresh reactions','Delete cache','@"React…"']:
    assert name not in m,name
for name in ['Report message','Attached sticker packs','Pin for me','Message information','More reactions']:
    assert '[extra addObject:[TGContextAction actionWithTitle:@"'+name+'"' in m,name
for name in ['Share video','Save to file','More…']:
    assert name in m,name
assert 'tg106AttachedStickers' in m and 'if(!protected)' in m
d=read('App/TGDocument.m')
for token in ['if(exportOnly)return;', 'job.exportRequested=YES;job.playAfterDownload=NO;', 'if(self.exportRequested){','TGDocumentReadyPath(doc)', 'TG106ExportQueue()', 'NSFileTypeRegular', 'moveItemAtPath:staged toPath:target','copyItemAtPath:source toPath:staged','completionWithItemsHandler','Continue in background','tg106ExportBlocked','noforwards','tg43Protected','TG106Visible']:
    assert token in d,token
assert 'TGInstallVideoExportControls(self,self.httpStream.doc)' in d
v=read('App/TGVideo.m')
assert 'TGInstallVideoExportControls(self,self.exportDoc)' in v and 'TGDocumentExport(actions.doc,v,save.boolValue)' in v
assert 'TGDocumentExportOrigin(r[@"document"],r,self.dialog)' in read('App/TGPeerProfile.m')
assert 'tg106ExportBlocked' in read('App/TGMessageCell.m')
print('export531106-source-test PASS (menu routing, protected media, full-file export, player and thread integration; static only)')
