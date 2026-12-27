from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
c=(a/'TGMessageCell.m').read_text();g=(a/'TGPickerGIF53141.m').read_text();catalog=(a/'TGAnimatedSticker53145.m').read_text()
assert (r/'VERSION').read_text().strip()in ('0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
tap=c[c.index('- (void)tgTapReactionCapsule:'):c.index('- (void)tgTapPhoto {')]
assert 'animateWithDuration:.16' not in tap and 'TG70SelectionPulse' not in tap
sync=c[c.index('static void TG70StartSynchronized'):c.index('static void TG69CancelTap')]
assert sync.count('CACurrentMediaTime()')==1
assert 'TG101PresentCenterReactionAt(iv,centerKey,center,epoch)' in sync
assert 'TG70PresentReactionAt(TG70EffectView,effectKey,effect,epoch)' in sync
assert 'TG70SelectionPulse(iv,epoch)' in sync and 'convertTime:epoch fromLayer:nil' in c
assert 'TG70ReactionCanStart(ready,effectKey!=nil,effectReady,effectFailed' in c
assert 'TG70StartSynchronized(iv,fullKey,full,effectReady?effectKey:nil,effectReady?effect:nil);TG69ConsumeTap(iv)' in c
assert 'TG70ReactionFrameAt(now-state.syncEpoch,state.fps' in g and 'state.syncEpoch=epoch' in g
assert 'TG68Present(view,key,animation,YES,YES,epoch)' in g
assert 'row[@"around_animation"]' in catalog and '@"effectVersion":@1' in catalog and 'TG70AroundCatalog= [effects copy]' .replace('= ','=') in catalog
assert 'TG70ClearEffectForIcon(iv)' in c and 'TG70ClearEffect();[TG43GIFTimer invalidate]' in c
assert 'TG71EffectRequest(job[@"doc"],slot)' in c
print('reaction53170-source-test PASS (official around asset, shared start, readiness barrier, absolute clock, cleanup)')
