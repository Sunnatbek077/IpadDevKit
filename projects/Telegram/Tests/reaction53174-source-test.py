from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
c=(a/'TGMessageCell.m').read_text();m=(a/'TGConversationController.m').read_text()
assert (r/'VERSION').read_text().strip()in ('0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
presentation=m[m.index('static NSDictionary *TG74PresentationReactionRow'):m.index('static NSDictionary *TG72ConfirmedReaction')]
assert 'return [intent[@"tg74Committed"] boolValue]?TG72OptimisticReactionRow(row,intent):row;' in presentation
for name,refresh in [('tgSetReaction:(id)emoji message:(uint32_t)mid','tg72RefreshConversationReaction'),('tg99SetReaction:(id)emoji row:(NSDictionary *)row','tg72RefreshThreadReaction')]:
    method=m[m.index('- (void)'+name+' {'):]
    start=method.index('TG74PrepareReactionTap(self.table,mid,emoji')
    assert start<method.index('intent[@"tg74Committed"]=@YES;')<method.index(refresh)<method.index('TGAdvancedSetReaction')
    assert refresh not in method[:start]
    assert 'TG72CancelReactionVisual(c.table)' in method
assert 'TG74AckMaySettle(identical,TG74ReactionPreparing(table))' in m
commit=c[c.index('static void TG74FinishPreparation'):c.index('static void TG74TryPrepare(TG74ReactionPreparation *p);')]
assert commit.index('[CATransaction begin]')<commit.index('TG74CommitReady=p;')<commit.index('commit();')<commit.index('[CATransaction commit]')
assert 'if(TG69TapTable==p.table&&TG69TapMessageID==p.mid)TG69CancelTap()' in commit
prepare=c[c.index('static void TG74TryPrepare(TG74ReactionPreparation *p){'):c.index('void TG74PrepareReactionTap')]
assert 'TG74Decide' in prepare and 'TG70FramesReady(p.center)' in prepare
assert 'if(decision==TG74CommitMotion)' in prepare and 'if(!effectReady){p.effect=nil;p.effectKey=nil;}' in prepare
assert 'TG74FinishPreparation(p,YES)' in prepare
assert 'TG68ReactionAnimationRequest(p.document,p.slot)' in prepare and 'TG71EffectRequest(effectDoc,p.slot)' in prepare
assert 'tg73ApplyReactionRow' not in prepare
fast=c[c.index('- (void)tg73StartPendingReaction {'):c.index('- (void)tgSetReactionPeerAvatar:')]
assert 'TG74CommitReady' in fast and 'TG70StartSynchronized(iv,prepared.centerKey,prepared.center,prepared.effectKey,prepared.effect);TG69ConsumeTap(iv)' in fast
assert 'if(!TG74Preparing)TG73GIFSetTapWanted(nil)' in c
print('reaction53174-source-test PASS (no optimistic count before readiness, one commit, new capsule, early ACK barrier, no delayed effect)')
