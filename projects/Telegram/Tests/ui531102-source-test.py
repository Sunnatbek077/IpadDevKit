from pathlib import Path
import sys
r=Path(sys.argv[1]);p=(r/'App/TGStickerPanel.m').read_text()
assert p.count('self.tg43SearchField=[UITextField new]')==1
assert 'TG102PickerGlyph(NO)' in p and 'UIImageRenderingModeAlwaysTemplate' in p
assert 'setTitle:@"Search"' not in p and 'setTitle:@"Done" forState:UIControlStateNormal];[self.manageButton' not in p
assert 'self.gifSearch' not in p and 'self.gifSaved' not in p
assert 'self.stickerSearch setImage:TG102PickerGlyph(open)' in p
assert 'if(self.gifMode)[self tg37Search];else [self tg36SearchForm]' in p
assert 'self.tg44SearchRow.hidden=!open' in p and 'self.tg43SearchField.hidden=!open' in p
assert 'self.tg102GIFSearchOpen=NO;[self.tg43SearchField resignFirstResponder]' in p
assert 'self.tg102GIFSearchOpen=YES;[self tg102UpdateSearchControls];[self.tg43SearchField becomeFirstResponder]' in p
assert 'self.gifMode&&self.tg102GIFSearchOpen&&generation==self.generation' in p
assert 'TG102PickerSearchLayoutForWidth(w,hasAction)' in p
assert 'tg102ReturnOffset animated:NO' in p
assert 'tg102StickerRequestGeneration!=self.generation' in p
assert 'if(!offset){[p showDocuments:@[]];p.status.text=nil;}' in p
assert 'self.stopped=YES;self.tg101StickerPending=NO' in p
assert 'messages.searchStickers' in p and 'messages.getInlineBotResults' in p
assert (r/'VERSION').read_text().strip() in ('0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
print('ui531102-source-test PASS (one field, vector icons, shared toggle, mode lifecycle, stale replies, geometry wiring; static only)')
