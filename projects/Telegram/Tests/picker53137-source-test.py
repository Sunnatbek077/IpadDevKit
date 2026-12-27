import json,sys
from pathlib import Path
r=Path(sys.argv[1])
def read(p): return (r/p).read_text()
panel=read('App/TGStickerPanel.m')
photo=read('App/TGPhotoService.m')
chat=read('App/TGConversationController.m')
schema=json.loads(read('Schema/api.json'))
methods={x['method']:x for x in schema['methods']}
encoded=json.loads(json.loads(read('App/TGManagement53126Methods.h').split('#define TG26_METHODS_JSON ')[1]))
for name in ('messages.getSavedGifs','messages.saveGif','messages.getInlineBotResults','messages.sendInlineBotResult','contacts.resolveUsername','messages.sendMedia'):
    m=methods[name]
    assert encoded[name]==dict(id=int(m['id'])&0xffffffff,params=m['params'],type=m['type']),name
    assert '@"'+name+'"' in panel
assert '@[@"Stickers",@"GIFs"]' in panel
assert 'TG36OpenGIFs(' not in chat and 'add(@"gif"' not in chat
assert 'panel.canGIFs=' in chat and 'panel.canStickers=' in chat
assert 'tg37GIFActions:' in panel and 'send_inline' in panel and 'send_gifs' in panel
assert 'g!=p.generation' in panel and 'p.generation!=g' in panel
assert 'query_id' in panel and 'random_id' in panel and 'top_msg_id' in panel
assert 'cache.countLimit=12' in panel and 'TG39Fresh' in panel and 'timeIntervalSinceNow]>-604800' in panel
assert 'self.inflight>=12' in panel and 'TG37PickerWork(photo,s,key,slot,sticker)' in photo
assert 'TG38PickerPending.count>=12' in photo
assert 'TG38GroupBusy||TG38Scheduled||!TG38Waiting.count' in photo
assert 'dispatch_async(TG37DiskQueue()' in photo and 'RenderSized(data,256)' in photo
assert 'TGMediaDCOpenDocument' in photo and 'TGMediaDCParkDocument' in photo
assert 'tg_auth_store_matches(slot.UTF8String)' in photo
disk=read('App/TG83MediaDisk.m')
assert 'TG83JPEGWrite(directory,path,data,TG83DiskPhoto)' in photo
assert '@synchronized(DiskLock())' in disk.split('BOOL TG83JPEGWrite(',1)[1].split('static NSObject *FlightLock',1)[0]
print('picker53137-source-test PASS (Layer 225, panel routing, permission/generation guards, bounded thumbnail scheduling; static only)')
