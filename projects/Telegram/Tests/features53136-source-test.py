import json,sys
from pathlib import Path
r=Path(sys.argv[1])
def read(p):return (r/p).read_text()
schema=json.loads(read('Schema/api.json'))
methods={m['method']:m for m in schema['methods']}
encoded=json.loads(json.loads(read('App/TGManagement53126Methods.h').split('#define TG26_METHODS_JSON ')[1]))
files=read('App/TGManagement53126.m')+read('App/TGStickerPanel.m')
names='messages.searchStickers messages.searchStickerSets messages.getRecentStickers messages.saveRecentSticker messages.getFavedStickers messages.faveSticker messages.getSavedGifs messages.saveGif messages.sendInlineBotResult messages.getInlineBotResults messages.reorderStickerSets account.getPassword account.updatePasswordSettings account.confirmPasswordEmail account.resendPasswordEmail auth.acceptLoginToken messages.sendMedia channels.getChannels users.getUsers'.split()
for key in names:
 item=methods[key]
 assert encoded[key]=={'id':int(item['id'])&0xffffffff,'params':item['params'],'type':item['type']},key
 assert '@"'+key+'"' in files,key
assert 'tgForwardSavedID' in read('App/TGHistoryService.m')
assert 'tgForwardOriginLink.frame' in read('App/TGMessageCell.m')
assert 'self.tgOpenForwardOrigin=nil' in read('App/TGMessageCell.m')
assert 'inputChannelFromMessage' in files and 'inputUserFromMessage' in files
assert 'TG36PasswordVerifier' in files and 'has_secure_values' in files
assert 'RAND_bytes(rnd,32)' in files and 'OPENSSL_cleanse' in files
assert 'Authorize another device?' in files and 'tg://login?token=' in files
assert 'TG36OpenSecurity' in read('App/TGPrivacyController.m')
print('features53136-source-test PASS (19 RPC definitions and wiring, forwarded identities, conservative account guards; static only)')
