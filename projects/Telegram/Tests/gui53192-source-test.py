#!/usr/bin/env python3
import pathlib,sys,json
root=pathlib.Path(sys.argv[1]);app=root/'App'
p=(app/'TGProfileEditController.m').read_text();m=(app/'TGManagement53126.m').read_text();f=(app/'TG81Form.m').read_text();s=(app/'TGStickerPanel.m').read_text()
editor=p.split('@implementation TG92UsernameEditor',1)[1].split('@end',1)[0]
assert 'UIAlertController' not in editor
for tok in ['450*NSEC_PER_MSEC','gen!=c.generation','self.checking||self.saving','account.checkUsername','account.updateUsername','TG92UsernameCanSave','ProfileAccountMatches(slot)','[user[@"id"] isEqual:uid]','USERNAME_OCCUPIED','USERNAME_PURCHASE_AVAILABLE','UIKeyboardWillChangeFrameNotification','UIPasteboard']:
 assert tok in editor,tok
for tok in ['TG92PackRow','TG92Artwork','TG92StickerPreviewPhoto','TG92Attach(s,@"peerRow",r)','tg92PackBusy','indexPathsForVisibleRows','rows[p.row]==row','TGPhotoFetch','Search packs','inputAction=@"Next"']:
 assert tok in m,tok
assert 'TGVideoThumb(doc)' in s and 'TGPickerPhoto(doc)' in s
assert 'self.inputLabel' in f and 'self.inputMaxLength' in f and 'viewDidAppear:' in f
print('gui53192-source-test PASS (source wiring: dedicated username editor, stale checks, account and cell identity, bounded previews, semantic input)')
