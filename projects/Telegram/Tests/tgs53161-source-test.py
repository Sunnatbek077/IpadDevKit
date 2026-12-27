from pathlib import Path
import sys
r=Path(sys.argv[1]);s=(r/'App/TGAnimatedSticker53145.m').read_text()
g=(r/'App/TGPickerGIF53141.m').read_text();c=(r/'App/TGMessageCell.m').read_text();p=(r/'App/TGStickerPanel.m').read_text()
assert 'w>TG61_MAX_PIXELS||h>TG61_MAX_PIXELS' in s
assert 'TG61FrameCount(self.duration,self.retry?MIN(20,self.rate):(self.fpsCap>0?MIN(self.rate,self.fpsCap):self.rate)' in s
assert 'TG84TGSAsyncFrames(file,TG61KeyPixels(key),[existing[@"tg61Incomplete"] boolValue]' in g
assert 'TG61Pixels(side,[UIScreen mainScreen].scale)' in c
assert c.count('TG61GIFKey(doc,slot,')==2
assert 'TG64ReactionPosterRequest(job[@"doc"],slot)' in c
assert 'tg61Incomplete' in c and 'tg61Incomplete' in p
assert '@"tg61Incomplete":@YES' in s and 'tgs61_partial_retry' in g
assert ('0x54475361' in g or '0x54475362' in g) and 'TG61RasterDimensions' in g and 'tgs61_reuse_compressed' in g
assert 'if(large>=2)return;' in g and 'count!=[animation[@"tg56Total"] unsignedIntegerValue]' in g
assert 'TG45AnimatedSticker(doc)&&!TG45AnimatedSticker(best)' in s
assert (r/'VERSION').read_text().strip()in ('0.53.1.61','0.53.1.62','0.53.1.63','0.53.1.64','0.53.1.65','0.53.1.66','0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
print('tgs53161-source-test PASS (quality key wiring, bounded retry, original compressed cache reuse, emoji mapping)')
