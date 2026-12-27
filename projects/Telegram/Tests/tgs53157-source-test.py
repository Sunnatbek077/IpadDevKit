from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
s=(a/'TGAnimatedSticker53145.m').read_text()
assert 'n<4&&self.frames.count<self.count' in s
assert 'CACurrentMediaTime()-slice<(self.nativeAnim?.020:.12)' in s
assert 'else TG57ContinueJob(job,queue,done)' in s
assert 'dispatch_async(queue,' in s
assert 'if(!opaqueGroup)CGContextBeginTransparencyLayer' in s
assert 'if(!opaqueGroup)CGContextEndTransparencyLayer' in s
assert 'before=trim?CGPathCreateMutable():out' in s
assert 'if(trim){if(before)CGPathRelease(before)' in s
assert 'self.bufferStarted=YES' in s
g=(a/'TGPickerGIF53141.m').read_text()
assert 'TG84TGSAsyncFrames(file,TG61KeyPixels(key),[existing[@"tg61Incomplete"] boolValue],effect?30:0,[doc[@"tg84Tone"] unsignedIntegerValue],TG84KeyTint(key),TG55TGSDecoder()' in g
assert 'DISPATCH_QUEUE_SERIAL,QOS_CLASS_USER_INITIATED' in g
assert all('@"'+x+'"' in g for x in ['tgs_render_queue_ms','tgs_request_poster_ms','tgs_request_play_ms'])
assert (r/'VERSION').read_text().strip()in ('0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60','0.53.1.61','0.53.1.62','0.53.1.63','0.53.1.64','0.53.1.65','0.53.1.66','0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
print('tgs53157-source-test PASS (bounded serial slices, opaque compositing, direct path collection, telemetry)')
