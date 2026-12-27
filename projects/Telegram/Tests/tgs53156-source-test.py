from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
s=(a/'TGAnimatedSticker53145.m').read_text()
assert 'TG56Rate(self.fr,measured)' in s and 'TG56Prebuffer((unsigned)self.count,self.rate,measured)' in s
assert 'self.frames.count%(self.nativeAnim?4:6)==0' in s
assert 'self.frames.count==self.count' in s and 'preview.count==count/step' not in s
g=(a/'TGPickerGIF53141.m').read_text()
assert 'TG56Display.frameInterval=1' in g
assert 'state.snapshot=fresh' in g and 'state.nextDue+=advance*period' in g
assert 'state.underruns++' in g and 'tgs_display_fps' in g
assert 'TG56StopAll();' in g and 'if(oldStage!=[preview[@"tg55Stage"] unsignedIntegerValue])' in g
c=(a/'TGMessageCell.m').read_text();p=(a/'TGStickerPanel.m').read_text()
assert 'TG56PresentPlayback(image,key,a,animate)' in c
assert 'TG64ReactionPosterRequest(job[@"doc"],slot)' in c
assert 'TG56PresentPlayback(tile.picture,key,animation,play)' in p
assert 'TG56StopPlayback(self.tg46EmojiImage)' in c and 'TG56StopPlayback(self.picture)' in p
assert (r/'VERSION').read_text().strip() in ('0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60','0.53.1.61','0.53.1.62','0.53.1.63','0.53.1.64','0.53.1.65','0.53.1.66','0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
print('tgs53156-source-test PASS (single clock, sequential buffer, UI lifecycle, frame telemetry)')
