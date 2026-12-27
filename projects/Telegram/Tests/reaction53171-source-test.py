from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
c=(a/'TGMessageCell.m').read_text();g=(a/'TGPickerGIF53141.m').read_text();m=(a/'TGConversationController.m').read_text();anim=(a/'TGAnimatedSticker53145.m').read_text()
assert (r/'VERSION').read_text().strip()in ('0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
assert 'count>=total' in c and '[a[@"tg55Stage"] intValue]>=3' in c
assert 'state.syncEpoch>0?nil:TG41GIFCached(state.key)' in g
assert 'self.tg71AlphaAttempts<3' in c and 'if(layout)[self tg68LayoutArtwork]' in c
assert 'TG71EffectView' in c and 'effect?30:0' in g and 'job.fpsCap=fpsCap' in anim
assert '-e71.tgs' in g and 'TG67RawAnimationKey' in g
assert 'iv.alpha=.72' not in c and 'iv.alpha=1' in c
assert 'v.document=TG71CachedStandardReaction(emoji,v.slot);if(v.document)v.image=TG71CachedPoster' in c
assert 'TG71GIFSetWarmWanted' in g and '[warmWanted containsObject:key]' in g
assert 'MIN((NSUInteger)7,symbols.count)' in c and 't.dragging||t.decelerating' in c
assert 'TG71WarmReactionMenu(c.table' in m and 'if(unchanged){for(UIButton' in m
assert 'TG71ReactionPlaying(c.table)' in m and 'tg71ScheduleReactionFlush' in m
print('reaction53171-source-test PASS (full-buffer playback, fast layer update, isolated 30fps effect, immediate cached menu, bounded warmup, delayed row reload)')
