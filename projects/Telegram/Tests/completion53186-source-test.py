#!/usr/bin/env python3
import json,re,sys,pathlib
root=pathlib.Path(sys.argv[1])
app=root/'App'
schema=json.loads((root/'Schema/api.json').read_text())
methods=json.loads(json.loads((app/'TGManagement53126Methods.h').read_text().split('#define TG26_METHODS_JSON ')[1]))
expected={x['method']:{'id':int(x['id'])&0xffffffff,'type':x['type'],'params':x['params']} for x in schema['methods']}
new={'messages.getFeaturedStickers','messages.getOldFeaturedStickers','messages.getArchivedStickers','messages.getMyStickers','messages.getStickers','messages.searchEmojiStickerSets','messages.clearRecentStickers','messages.toggleStickerSets','messages.readFeaturedStickers','stickers.renameStickerSet','stickers.deleteStickerSet'}
panel=(app/'TGStickerPanel.m').read_text()
for method in new:
 assert methods[method]==expected[method] and '@"'+method+'"' in panel
assert 'tg85CatalogMenu' in panel and 'g!=p.generation' in panel
assert 'Permanently delete this pack?' in panel and 'TG38InvalidateSnapshot(slot)' in panel
anim=(app/'TGAnimatedSticker53145.m').read_text()
picker=(app/'TGPickerGIF53141.m').read_text()
assert 'TG84ApplyTone(parsed,tone)' in anim and 'nativeKey.UTF8String' in anim
assert 'TG84ResolveEmoji(s.byText,text)' in anim and 'kCGBlendModeSourceIn' in anim
assert '-f84-%lu' in picker and '-c84-%06x' in picker and 'TG84KeyTint(key)' in picker
assert 'TG84Emoji.m' in (root/'install.sh').read_text() and 'TG86CDNWire.c' in (root/'install.sh').read_text()
wire=(app/'TG86CDNWire.c').read_text()
for macro,method in [('GET_CDN_FILE','upload.getCdnFile'),('GET_CDN_HASHES','upload.getCdnFileHashes'),('GET_FILE_HASHES','upload.getFileHashes'),('REUPLOAD','upload.reuploadCdnFile')]:
 row=next(x for x in schema['methods'] if x['method']==method)
 assert re.search(r'#define '+macro+r' .*'+re.escape(row['id']),wire)
assert 'SHA256(out,n,digest)' in wire and 'CRYPTO_memcmp' in wire and 'if(!ok)OPENSSL_cleanse(out,n)' in wire
document=(app/'TGDocument.m').read_text()
assert 'tg86_decode_redirect(data,size,&redirect)' in document
assert document.count('TG25_GET_FILE)||!tl_write_u32(&w,0)')==4 # no CDN advertising until authenticated CDN sessions exist
print('completion53186-source-test PASS (11 sticker RPCs, skin-tone / tint identity, safe direct transport, CDN wire declarations)')
