from pathlib import Path
import sys
r=Path(sys.argv[1])
p=(r/'App/TGStickerPanel.m').read_text();f=(r/'App/TGPhotoService.m').read_text()
tick=p[p.index('- (void)tick{'):p.index('- (void)collectionView:(UICollectionView *)v didSelectItemAtIndexPath:')]
assert 'self.grid.dragging' not in tick and 'self.grid.decelerating' not in tick
assert 'NSRunLoopCommonModes' in p and 'TG40AllowLookahead(self.inflight)' in tick
assert 'CGRectIntersectsRect(a.frame,bounds)' in tick and 'started>=4' in tick
assert tick.index('for(NSDictionary *job in jobs)')<tick.index('TG40Lookahead(')
assert 'TGPhotoPrioritizePickerKeys(keys)' in tick and 'TG40VisibleKeys containsObject' in f
decoder=f[f.index('static bool TG40DecodePreview'):f.index('static BOOL TG38Build')]
assert 'reply.pickerDelivered=YES;TG38Deliver' in decoder
assert 'if(r.pickerDelivered)continue;' in f and 'lengths+first,TG40DecodePreview' in f
assert 'if(!t||![t.identity isEqual:key])continue;' in p
assert 'TG38PickerPending.count>=12' in f and 'pending.count-TG38PickerPending.count>=2' in f
print('picker53140-source-test PASS (scroll scheduling, viewport priority, early publication, deduplication; static only)')
