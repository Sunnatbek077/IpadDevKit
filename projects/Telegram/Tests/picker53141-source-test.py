from pathlib import Path
import sys,json
r=Path(sys.argv[1]);p=(r/'App/TGStickerPanel.m').read_text();g=(r/'App/TGPickerGIF53141.m').read_text();link=(r/'App/TGManagement53126.m').read_text()
schema=json.loads((r/'Schema/api.json').read_text());m={x['method']:x for x in schema['methods']};c={x['predicate']:x for x in schema['constructors']}
for name,id,fields in [('messages.getStickerSet',0xc8a0ec74,[('stickerset','InputStickerSet'),('hash','int')]),('messages.installStickerSet',0xc78fe460,[('stickerset','InputStickerSet'),('archived','Bool')]),('messages.getAllStickers',0xb8a0a1a8,[('hash','long')])]:
 assert int(m[name]['id'])&0xffffffff==id and [(x['name'],x['type']) for x in m[name]['params']]==fields
assert c['messages.stickerSetInstallResultSuccess']['type']=='messages.StickerSetInstallResult'
assert c['messages.stickerSetInstallResultArchive']['type']=='messages.StickerSetInstallResult'
verify=p[p.index('void TGStickerInstallVerified'):p.index('static void TG39WarmThumbs')]
assert 'TGSPGet(pack,slot' in verify and 'TGSPManage(set,YES,slot' in verify
assert 'TG38InvalidateSnapshot(slot)' in verify and 'TG39Fetch(slot,@"packs"' in verify and '[row[@"id"] isEqual:set[@"id"]]' in verify
assert 'TGStickerInstallVerified(@{@"shortLookup":name}' in link and 'TGStickerInstallVerified(pack,self.slot' in p
assert 'tile.picture.animationImages=frames' in p and 'animationRepeatCount=0' in p and '[tile.picture startAnimating]' in p
assert 'didEndDisplayingCell' in p and 'tg41StopGIFs' in p and 'UIApplicationWillResignActiveNotification' in p
assert 'tg_sticker_request' in g and 'TGMediaDCOpenParallel' in g and 'TG41_MAX_PENDING' in g
assert 'CGImageSourceCreateThumbnailAtIndex' in g and 'copyCGImageAtTime' in g and 'TG41_MAX_PIXEL' in g
assert 'TG41_DISK_MAX' in g and 'TG41GIFSetWanted' in g and 'if(!Valid(slot)||!Wanted(key))' in g
assert '$ROOT/App/TGPickerGIF53141.m' in (r/'install.sh').read_text()
print('picker53141-source-test PASS (Layer 225 install verification and GIF decode/lifecycle/cache integration; static only)')
