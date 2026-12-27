from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
c=(a/'TGMessageCell.m').read_text();m=(a/'TGConversationController.m').read_text()
assert (r/'VERSION').read_text().strip()in ('0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
op=m[m.index('static NSDictionary *TG72OptimisticReactionRow'):m.index('static NSDictionary *TG72ConfirmedReaction')]
assert 'TG72ReactionCount' in op and 'if(paid)' in op and 'if(TG75HasReaction(emoji)&&!found)' in op and 'tg72IntentEmoji' in op
for name,refresh in [('tgSetReaction:(id)emoji message:(uint32_t)mid','tg72RefreshConversationReaction'),('tg99SetReaction:(id)emoji row:(NSDictionary *)row','tg72RefreshThreadReaction')]:
    method=m[m.index('- (void)'+name+' {'):]
    assert method.index('self.tg72Intent=intent')<method.index('TG74PrepareReactionTap(self.table,mid,emoji')<method.index('TGAdvancedSetReaction')
    assert method.index(refresh)<method.index('TGAdvancedSetReaction')
    assert ('TG72AfterVisual' in method or 'TG73AfterVisual' in method) and 'TG72CancelReactionVisual' in method and 'owner.tg72Intent=nil' in method
assert 'TG74PresentationReactionRow([self tg110DisplayRowAt:index rows:self.messages],self.tg72Intent)' in m
assert 'TG74PresentationReactionRow(self.rows[i],self.tg72Intent)' in m
assert ('if(self.tg72Intent)return;if(TG71ReactionPlaying' in m or 'if(self.tg72Intent)return;if(TG72ReactionVisualBusy' in m)
sync=c[c.index('static void TG70StartSynchronized'):c.index('static void TG69CancelTap')]
assert 'TG72RevealSelection(iv)' in sync and 'TG70SelectionPulse(iv,epoch)' in sync
assert 'TG101PresentCenterReactionAt(iv,centerKey,center,epoch)' in sync and 'TG70PresentReactionAt(TG70EffectView,effectKey,effect,epoch)' in sync
assert 'TG72PendingSelection(CACurrentMediaTime(),TG69PendingUntil,matches,chosen)' in c
assert 'TG69PendingUntil=CACurrentMediaTime()+3' in c
assert 'TG72RevealSelection(view)' in c
assert 'TG72RefreshVisibleRow' in m and ('[cell tgUpdateReceipt:row]' in m or '[cell tg73ApplyReactionRow:row]' in m)
print('reaction53172-source-test PASS (optimistic view-only state, shared selection epoch, new capsule, rollback and confirmation)')
