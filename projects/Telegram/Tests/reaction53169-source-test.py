from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
c=(a/'TGMessageCell.m').read_text();g=(a/'TGPickerGIF53141.m').read_text();m=(a/'TGConversationController.m').read_text()
assert (r/'VERSION').read_text().strip() in ('0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
tick=c[c.index('- (void)tg51ReactionTick:',c.index('@implementation TGMessageCell')):c.index('+ (void)tg43GIFTick:',c.index('@implementation TGMessageCell'))]
assert 'TG69ReactionMayPlay(motion,!terminalStill,TG69TappedIcon==iv,iv.tg68Replay,playing)' in tick
assert 'tg68Played' not in c and 'tg68NextLoop' not in c and 'TG45StickerAutoplay()' not in tick
assert '*loops<1' in tick and 'TG69ConsumeTap(iv)' in tick
assert 'TG69TapTable==table' in tick and '[TG69TapSlot isEqual:slot]' in tick
assert 'old.tg68Replay=NO;TG56StopPlayback(old)' in c
preview=c[c.index('@implementation TG69PreviewDriver'):c.index('static NSUInteger TG71WarmGeneration')]
assert 'TG69PreviewVisible(iv)' in preview and 'TG64ResolveStandardReaction' in preview
assert 'TG64ReactionPosterRequest(doc,slot)' in preview and 'TGPhotoFetch(photo,NO' in preview
assert 'TG68PresentReactionPlayback' not in preview and 'TG68ReactionAnimationRequest' not in preview
assert 'TG69GIFSetMenuWanted(nil)' in preview and 'TG69GIFSetMenuWanted(keys)' in preview
assert '[menuWanted containsObject:key]' in g
assert 'TG69NewReactionPreview(emoji)' in m and '[b setTitle:self.emojis[i]' not in m
assert 'TG69NewReactionPreview(r[@"emoji"])' in m and '@"tg69Reaction":@YES' in m
assert 'TG74PrepareReactionTap(self.table,mid,emoji' in m
print('reaction53169-source-test PASS (tap-only, account and table scope, context and picker artwork, bounded poster-only lifecycle)')
