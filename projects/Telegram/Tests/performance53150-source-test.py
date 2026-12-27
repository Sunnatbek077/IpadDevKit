from pathlib import Path
import sys
r=Path(sys.argv[1])
photo=(r/'App/TGPhotoService.m').read_text()
fetch=photo[photo.index('BOOL TGPhotoFetch('):]
assert fetch.count('dispatch_async(TG50PhotoDecodeQueue()')==2
assert fetch.index('TG50Decode(data,')<fetch.index('TGNetworkBackground(')<fetch.index('Download(photo,s,large,&error)')<fetch.index('dispatch_async(TG50PhotoDecodeQueue()',fetch.index('Download(photo,s,large,&error)'))<fetch.index('TG50Decode(downloaded,')
assert fetch.index('TG37Finish(key,slot,decoded,')<fetch.index('TG37Write(directory,path,downloaded)')
assert 'pending.count-TG38PickerPending.count>=2' in fetch and fetch.count('tg_auth_store_matches(slot.UTF8String)')>=4
assert 'TGPhotoDiskKey(photo,large)' in fetch and 'photo-%s-%@' in photo
assert 'tg_auth_store_matches(requestSlot.UTF8String)' in photo
ch=(r/'App/TGChatsController.m').read_text()
read=ch[ch.index('- (void)tgReadChanged:'):ch.index('- (void)tgUpdate:')]
assert read.index('TGReadMerge(r)')<read.index('tg50ReadVisualScheduled')
assert 'if(pass&&full==visible)break;' in read and 'NSMutableArray *updated=nil' in read
assert '[self.tg50ReadVisualKeys addObject:key]' in read and 'if(self.tg50ReadVisualScheduled)return' in read
assert '[keys containsObject:key]' in read and 'NSArray *rows=[self tgDisplayedRows]' in read
assert '[self.tg50ReadVisualKeys removeAllObjects]' in ch
state=(r/'App/TGReadState.m').read_text()
merge=state[state.index('NSDictionary *TGReadMerge('):state.index('NSDictionary *TGReadDecorate(')]
assert merge.index('TGReadSeed(row)')<merge.index('return row;')
assert 'mark==row[@"tgFolderUnreadMark"]' in merge and 'if(unread)r[@"unread"]=unread' in merge
assert 'manualPending' not in merge and 'tg49ReadThrough' not in merge
cell=(r/'App/TGChatCell.m').read_text()
assert 'TG50SetLabel(self.name,' in cell and 'if(layoutChanged)[self setNeedsLayout]' in cell
assert 'TGThemeRevision()' in cell and 'self.tg50AppearanceValid=NO' in cell
assert 'session version=%s' in (r/'App/TGAppDelegate.m').read_text()
assert (r/'VERSION').read_text().strip() in ('0.53.1.50','0.53.1.51','0.53.1.52','0.53.1.53','0.53.1.54','0.53.1.55','0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60')
print('performance53150-source-test PASS (queue boundaries and admission, account scope, read projection, cell invalidation; static only)')
