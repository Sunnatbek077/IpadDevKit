from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
c=(a/'TGMessageCell.m').read_text();g=(a/'TGPickerGIF53141.m').read_text()
assert (r/'VERSION').read_text().strip() in ('0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
tick=c[c.index('- (void)tg51ReactionTick:',c.index('@implementation TGMessageCell')):c.index('+ (void)tg43GIFTick:',c.index('@implementation TGMessageCell'))]
for token in ['TG68AlphaBounds','TG68ArtworkFrame','setDisableActions:YES','tg68GeometryReady','tg68Replay=YES']:
    assert token in c,token
for token in ['TG68ReactionAnimationKey','TG68PresentReactionPlayback(iv,fullKey,full,YES)','*loops<1','TG69ReactionMayPlay','UIAccessibilityIsReduceMotionEnabled()','TG56StopPlayback(iv)','TG64ReactionPosterKey','TG42GIFFailure(fullKey)']:
    assert token in tick,token
assert 'if(iv.image||iv.loading' not in tick
assert 'TG68ReactionAnimationRequest(job[@"doc"],slot)' in c
assert 'state.oneShot&&state.position+advance>=state.total' in g
assert 'TG56PresentPlayback(UIImageView *view' in g and 'TG68Present(view,key,animation,play,NO,0)' in g
assert 'TG68Frame(f,a,cost,pixels)' in g and 'TG64PosterKey(key)||[key hasSuffix:@"-r68.webm"]' in g
assert 'if([key hasSuffix:@"-r68.webm"])' in g and 'key.length-9' in g
print('reaction53168-source-test PASS (full animation, bounded playback, replay, visibility, WebM raster size and raw cache)')
