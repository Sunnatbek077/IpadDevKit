import sys
from pathlib import Path
r=Path(sys.argv[1]);a=r/'App'
s=(a/'TGAnimatedSticker53145.m').read_text()
assert 'TG61FrameCount(self.duration,self.retry?MIN(20,self.rate):(self.fpsCap>0?MIN(self.rate,self.fpsCap):self.rate),measured' in s
assert 'TG56Prebuffer((unsigned)self.count,self.rate,measured)' in s
assert 'pass==0&&i%step' not in s
assert 'self.ip+(self.op-self.ip)*i/self.count' in s
assert 'self.frames.count==self.count' in s
assert 'tg56Total' in s
assert '"tg55Stage":@(stage)' in s and '[self snapshot:2]' in s and '[self snapshot:3]' in s
assert 'TGPerfMetric(@"tgs_first_frame_ms"' in s
g=(a/'TGPickerGIF53141.m').read_text()
assert 'TG84TGSAsyncFrames(file,TG61KeyPixels(key),[existing[@"tg61Incomplete"] boolValue],effect?30:0,[doc[@"tg84Tone"] unsignedIntegerValue],TG84KeyTint(key),TG55TGSDecoder()' in g
assert 'if(!Valid(slot)||!Wanted(key)||![pending containsObject:key])return;' in g
assert 'postNotificationName:TG55AnimationReadyNotification' in g
assert 'TG55TGSCache() removeAllObjects' in g
assert 'TG51WebMFrames(path,key)' in g
c=(a/'TGMessageCell.m').read_text()
assert 'c.tg55FrameStage!=[a[@"tg55Stage"] unsignedIntegerValue]' in c
assert 'TG64ReactionPosterKey(doc,slot)' in c
assert 'tg55ScheduleGIFTick' in c
p=(a/'TGStickerPanel.m').read_text()
assert 'tile.tg55FrameStage!=[animation[@"tg55Stage"] unsignedIntegerValue]' in p
assert (r/'VERSION').read_text().strip() in ('0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60','0.53.1.61','0.53.1.62','0.53.1.63','0.53.1.64','0.53.1.65','0.53.1.66','0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
print('tgs53155-source-test PASS (progressive lifecycle static wiring, updated to sequential producer)')
