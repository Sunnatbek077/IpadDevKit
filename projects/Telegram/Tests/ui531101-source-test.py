from pathlib import Path
import sys
r=Path(sys.argv[1])
p=(r/'App/TGStickerPanel.m').read_text()
c=(r/'App/TGMessageCell.m').read_text()
g=(r/'App/TGPickerGIF53141.m').read_text()
v=(r/'App/TGConversationController.m').read_text()
form=p[p.index('- (void)tg36SearchForm {'):p.index('- (void)tg36Search:(NSString *)q offset:(uint32_t)offset {')]
assert 'UIAlertController' not in form and 'becomeFirstResponder' in form and 'tg101ReturnDocuments' in form
assert 'afterDelay:.35' in p and 'p.generation!=g||![[p tg101StickerQuery] isEqual:q]' in p
assert 'p.tg101StickerInFlight=NO' in p and 'p.tg101StickerPending=NO' in p
assert 'p.manageButton.enabled=p.tg36Next!=0' in p and 'No matching stickers' in p
assert 'TG101PresentCenterReactionAt(iv,centerKey,center,epoch)' in c
assert 'TG70PresentReactionAt(TG70EffectView,effectKey,effect,epoch)' in c
assert 'state.tg101RestPoster)view.image=state.tg101RestPoster' in g and 'TG101DisplayReactionFrame(view,state,frames[available])' in g
assert 'candidate.tg76MessageID==mid&&[candidate.tg76Identity isEqual:identity]' in c
assert v.count('TG101ResolveReactionAck(c.dialog,')==2
assert 'messages.getMessagesReactions' in v[v.index('static void TG101ResolveReactionAck'):v.index('// Do not reload the row')]
assert (r/'VERSION').read_text().strip() in ('0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
assert '"$REVISION" =~ ^[0-9]{1,3}$' in (r/'install.sh').read_text()
print('ui531101-source-test PASS (inline search, stale requests, reaction poster and identity, ACK lookup, 3-digit version; static only)')
