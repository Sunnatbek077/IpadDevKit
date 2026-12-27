from pathlib import Path
import sys
root=Path(sys.argv[1]);a=root/'App'
cell=(a/'TGMessageCell.m').read_text()
controller=(a/'TGConversationController.m').read_text()
header=(a/'TGMessageCell.h').read_text()
wire=(a/'TGAdvancedMessage.m').read_text()
assert (root/'VERSION').read_text().strip() in ('0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
assert 'tgOpenReactions' not in cell+controller+header
assert 'tgTapReactions' not in cell
# Only explicit context action can launch the ordinary chooser.
assert controller.count('tgShowReactionPicker:')==3
assert 'actionWithTitle:@"React…"' in next(l for l in controller.splitlines() if '[weakSelf tgShowReactionPicker:' in l)
tap=cell[cell.index('- (void)tgTapReactionCapsule:'):cell.index('- (void)tgTapPhoto {')]
assert 'button.tag' not in tap and 'button.tg76Identity' in tap
assert 'button.tg76MessageID!=[self.message[@"id"] unsignedIntValue]' in tap
assert '[TG75RowReaction(r) isEqual:reaction]' in tap
assert 'self.tgToggleReaction(self.message,reaction)' in tap
config=cell[cell.index('- (void)tg73ConfigureReactionCapsulesFrom:'):cell.index('- (void)tgLayoutReactionCapsules {')]
assert config.index('b.tg76Identity=i<rows.count?TG75RowReaction(rows[i]):nil')<config.index('if(samePosition&&stable&&sameAvatar&&')
assert 'TG51ResetReactionIcon(iv,b.tg76Identity,slot)' in config
assert 'b.tg76Identity=nil;b.tg76MessageID=0;' in cell
assert controller.count('tg76ReactionHit:')==3
assert 'if(TG75IsCustom(emoji)){[c tgSetReaction:emoji message:mid];return;}' in controller
assert 'if(![[c tgReactionOptions] containsObject:emoji]){[c tgRefreshChatPolicy];return;}' in controller
assert 'if(customID)row[@"document_id"]=customID;' in wire
print('reaction53176-source-test PASS (no implicit chooser; stable exact capsule identity, reuse, gesture exclusion)')
