#!/usr/bin/env python3
import json,pathlib,sys
r=pathlib.Path(sys.argv[1]); app=r/'App'
catalog=json.loads(json.loads((app/'TGManagement53126Methods.h').read_text().split('#define TG26_METHODS_JSON ')[1]))
schema=json.loads((r/'Schema/api.json').read_text())
official={m['method']:{'id':int(m['id'])&0xffffffff,'type':m['type'],'params':m['params']} for m in schema['methods']}
new_methods=['account.checkUsername', 'channels.checkSearchPostsFlood', 'channels.getSendAs', 'channels.searchPosts', 'messages.getAttachedStickers', 'messages.getDefaultTagReactions', 'messages.getMaskStickers', 'messages.getMessageEditData', 'messages.getOnlines', 'messages.getPeerSettings', 'messages.getRecentLocations', 'messages.getSearchCounters', 'messages.getSearchResultsCalendar', 'messages.getSearchResultsPositions', 'messages.hidePeerSettingsBar', 'messages.receivedMessages', 'messages.saveDefaultSendAs', 'messages.searchSentMedia', 'messages.sendScreenshotNotification', 'messages.setHistoryTTL', 'messages.unpinAllMessages', 'stickers.addStickerToSet', 'stickers.changeSticker', 'stickers.changeStickerPosition', 'stickers.checkShortName', 'stickers.createStickerSet', 'stickers.removeStickerFromSet', 'stickers.replaceSticker', 'stickers.setStickerSetThumb', 'stickers.suggestShortName']
assert len(new_methods)==30
for name in new_methods:
    assert catalog[name]==official[name],name
    assert any('@"'+name+'"' in f.read_text(errors='ignore') for f in app.glob('*.m')),name
m=(app/'TGManagement53126.m').read_text();p=(app/'TGProfileController.m').read_text()
c=(app/'TGConversationController.m').read_text();u=(app/'TGUpdateService.m').read_text();profile=(app/'TGProfileEditController.m').read_text();upload=(app/'TG82ChatPhoto.m').read_text()
for tok in ['TG91OpenStickerLibrary(owner,TGCMCurrentSlot())','@"Sticker Library"']:assert tok in p,tok
for tok in ['TG91OpenDialogTools','TG91OpenSearchTools','TG91OpenAttachedStickers','messages.getMessageEditData','messages.sendScreenshotNotification']:assert tok in c,tok
for tok in ['UIDocumentPickerModeImport','size&&size.unsignedLongLongValue>0','TG91UploadStickerBytes','inputStickerSetItem','messages.uploadMedia','next_rate','Paid searches are not enabled.','TGAdvancedCanPin(dialog)','TG91UnpinAll(w,peer,refresh,attempts+1)','TG91ResultRows','messages.getDefaultTagReactions']:assert tok in m,tok
assert 'account.checkUsername' in profile
assert u.index('TGSyncAcknowledge(journalID,slot);')<u.index('if(!channelKey&&journalID)TG91AcknowledgeReceived')
assert 'TG82WritePhotoPart(&w,id64,i' in upload and 'i<16&&tl_write_u32(&w,0xb304a621u)' in upload and 'CC_MD5' in upload
print('core53191-source-test PASS (30 exact Layer 225 RPC definitions; source routes, bounded upload, receipt guards; static only)')
