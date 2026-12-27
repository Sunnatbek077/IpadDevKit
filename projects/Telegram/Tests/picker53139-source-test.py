from pathlib import Path
import sys
r=Path(sys.argv[1])
p=(r/'App/TGStickerPanel.m').read_text()
f=(r/'App/TGPhotoService.m').read_text()
a=(r/'App/TGAppDelegate.m').read_text()
assert 'timeIntervalSinceNow]>-604800' in p and 'timeIntervalSinceNow]>-300' in p
assert 'TG39Requests[requestKey]' in p and 'epoch!=TG39CacheEpoch' in p
assert 'TGStickerWarmLibrary(pickerSlot)' in a and 'TelegramLegacy/Picker' in a
assert 'if(TG39Fresh(self.slot,key))return;' in p
assert 'TG39Fetch(self.slot,key,self.pack' in p
assert 'picker_rpc_queue_ms' in p and 'picker_rpc_wire_ms' in p
assert 'picker_remote_ok' in f and 'retry[@"isolated"]=@YES' in f
deliver=f[f.index('static void TG38Deliver'):f.index('static BOOL TG38Build')]
assert 'TG38EmbeddedImage' not in deliver
print('picker53139-source-test PASS (local-first retention, coalescing, startup prewarm, stale-send refresh, isolated retries, metrics; static only)')
