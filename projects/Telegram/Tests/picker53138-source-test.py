import json,sys
from pathlib import Path
r=Path(sys.argv[1])
panel=(r/'App/TGStickerPanel.m').read_text();photo=(r/'App/TGPhotoService.m').read_text()
assert 'TG38ModeControl' in panel and 'side*.70' in panel
assert 'photoStrippedSize' in panel and 'photoCachedSize' in panel
assert 'TG38ExpandStripped' in photo and 'TGPhotoPickerPlaceholder' in panel
assert 'tg_rpc_media_rolling' in photo and 'Limit=6' in photo and 'group.count>=6' in photo
assert 'TGMediaDCOpenParallel' in photo and 'TG38SharedGroup' in photo
assert 'TG38PickerPending.count>=12' in photo and 'pending.count-TG38PickerPending.count>=2' in photo
assert 'TG38GroupBusy||TG38Scheduled' in photo and 'TG38LaneGeneration' in photo
assert 'TG38RestoreSnapshot' in panel and '2*1024*1024' in panel and 'TG38InvalidateSnapshot' in panel
assert 'TG38PickerDocument' in panel and 'picker_first_preview_ms' in panel
assert 'picker_mount_ms' in (r/'App/TGConversationController.m').read_text()
schema=json.loads((r/'Schema/api.json').read_text())
cs={c['predicate']:c for c in schema['constructors']}
assert [p['name'] for p in cs['photoStrippedSize']['params']]==['type','bytes']
assert [p['name'] for p in cs['photoCachedSize']['params']]==['type','w','h','bytes']
print('picker53138-source-test PASS (embedded thumbnails, bounded rolling media groups, private snapshots, picker UI and metrics; static only)')
