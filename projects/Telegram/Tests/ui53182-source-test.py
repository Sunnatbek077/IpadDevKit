#!/usr/bin/env python3
import json,pathlib,re,sys
root=pathlib.Path(sys.argv[1]);app=root/'App'
m=(app/'TGManagement53126.m').read_text();f=(app/'TG81Form.m').read_text();icon=(app/'TG82Icon.m').read_text();photo=(app/'TG82ChatPhoto.m').read_text()
assert 'CGContextStrokePath' in icon and 'drawAtPoint' not in icon and 'NSFontAttributeName' not in icon
rowicon=m.split('static UIImage *TG81RowIcon',1)[1].split('@interface TG26List',1)[0]
assert 'TG82Icon(symbol' in rowicon and 'drawAtPoint' not in rowicon
for sym in re.findall(r'TG81Add\([^,]+,@"([^"]+)"',m): assert re.fullmatch('[a-z]+',sym),sym
assert '@"channel",@"New channel"' in m and '@"group",@"New group"' in m and '@"message",@"New message"' in m
for item in ['choosePhoto','UIImagePickerControllerSourceTypeCamera','UIImagePickerControllerSourceTypePhotoLibrary','p.allowsEditing=YES','popoverPresentationController.sourceView','TG82PreparePhoto','photoData=jpeg','avatar.userInteractionEnabled']:
 assert item in f,item
assert 'TG82GenericInput' in f and 'TG82GenericInput' in m
assert 'TG82UsernameValid' in f and 'publicUsername' in f and 'inviteMembersNow' in f
assert 'TG82WritePhotoPart(&w,id64,i' in photo and 'TG82PartConfirmed' in photo and 'CC_MD5' in photo and 'inputChatUploadedPhoto' in photo
assert 'dispatch_get_global_queue' in photo and 'TGNetworkUrgent' in photo and 'TGCMSlotValid(account)' in photo
schema=json.loads((root/'Schema/api.json').read_text());catalog=json.loads(json.loads((app/'TGManagement53126Methods.h').read_text().split('#define TG26_METHODS_JSON ')[1]))
expected={e['method']:{'id':int(e['id'])&0xffffffff,'type':e['type'],'params':e['params']} for e in schema['methods']}
for method in ['messages.editChatPhoto','channels.editPhoto','channels.checkUsername','channels.updateUsername','messages.migrateChat','upload.saveFilePart']:
 assert catalog[method]==expected[method],method
 if method!='upload.saveFilePart':assert '@"'+method+'"' in m,method
wire=(app/'TG82PhotoWire.h').read_text();assert f'0x{expected["upload.saveFilePart"]["id"]:08x}u' in wire
setup=m.split('@implementation TG82SetupList',1)[1].split('@end',1)[0]
assert 'channels.createChannel' not in setup and 'messages.createChat' not in setup
assert 'pendingPhoto=nil' in setup and 'pendingUsername=nil' in setup and 'pendingAbout=nil' in setup and 'pendingUsers=nil' in setup
assert 'TG82ApplyPhoto' in setup and 'TG82SetUsername' in setup and 'messages.exportChatInvite' in setup and 'openConfirmed' in setup
assert 'popToViewController:origin' in setup and 'route(row)' in setup
assert 'TG82OpenEditPhoto' in m and 'TG82EditPublicAddress' in m and 'inputChatPhotoEmpty' in m
for path in ['TG82Icon.m','TG82ChatPhoto.m','TG81Form.m']:assert path in (root/'install.sh').read_text()
print('ui53182-source-test PASS (vector-only icons, photo picker and wire upload, public address, separate creation/setup, optional invite, admin paths)')
