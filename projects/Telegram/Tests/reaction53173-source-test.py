from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
c=(a/'TGMessageCell.m').read_text();m=(a/'TGConversationController.m').read_text();g=(a/'TGPickerGIF53141.m').read_text()
assert (r/'VERSION').read_text().strip()in ('0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
fast=c[c.index('- (void)tg73StartPendingReaction {'):c.index('- (void)tgSetReactionPeerAvatar:')]
assert 'TG69TapMessageID' in fast and 'TG69TapTable' in fast and 'tg_auth_store_matches' in fast
assert 'TG70FramesReady(full)' in fast and 'TG70FramesReady(effect)' in fast
assert fast.index('TG73GIFSetTapWanted(wanted)')<fast.index('TG70StartSynchronized(iv,fullKey')
assert 'TG69ConsumeTap(iv)' in fast
assert '[tapWanted containsObject:key]' in g
assert 'TG51GIFSetReactionWanted(reactionKeys);if(!TG74Preparing)TG73GIFSetTapWanted(nil)' in c
apply=c[c.index('- (NSUInteger)tg73ApplyReactionRow:'):c.index('- (void)tg73StartPendingReaction {')]
assert 'if(!changed)return 0' in apply and 'if(!geometry)[self tgLayoutReactionCapsules]' in apply
assert 'tgUpdateReceipt' not in apply and 'return geometry?2:1' in apply
refresh=m[m.index('static void TG72RefreshVisibleRow'):m.index('static NSSet *TGSharedChosenReactions')]
assert 'if(change==2)' in refresh and 'fabs(oldHeight-height())>.5' in refresh
assert '[cell tg73StartPendingReaction]' in refresh and 'reloadRows' not in refresh
events=m[m.index('- (void)tgApplyReactionEventsNow:(NSArray *)events {'):m.index('- (void)tg71ScheduleReactionFlush')]
assert 'tg72RefreshConversationReaction' in events and 'reloadRows' not in events
assert 'if(TG74AckMaySettle(identical,TG74ReactionPreparing(table))){done();return;}' in m
assert 'if(!confirmed){owner.updateDirty=YES;[owner tgUpdate:nil];}' in m
assert 'if(reactionOnly)return;' in m
assert 'TG72ReactionVisualBusy(self.table) || self.tgSelectedIDs' in m
print('reaction53173-source-test PASS (cached direct start, targeted capsule refresh, geometry-only table updates, identical ACK fast settle)')
