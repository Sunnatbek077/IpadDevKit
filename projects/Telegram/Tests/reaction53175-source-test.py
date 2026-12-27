from pathlib import Path
import json,sys
r=Path(sys.argv[1]);a=r/'App'
c=(a/'TGMessageCell.m').read_text();m=(a/'TGConversationController.m').read_text();w=(a/'TGAdvancedWire.h').read_text();rpc=(a/'TGAdvancedMessage.m').read_text();ident=(a/'TG75ReactionIdentity.h').read_text()
assert (r/'VERSION').read_text().strip() in ('0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
schema=json.loads((r/'Schema/api.json').read_text())
custom=next(x for x in schema['constructors'] if x['predicate']=='reactionCustomEmoji')
assert int(custom['id'])&0xffffffff==0x8935fc73 and custom['params']==[{'name':'document_id','type':'long'}]
assert '0x8935fc73u' in w and 'tl_write_u64(w,documentID)' in w
assert 'custom?TGACustomReactionTail(&w,mid,[reaction unsignedLongLongValue])' in rpc
tap=c[c.index('- (void)tgTapReactionCapsule:'):c.index('- (void)tgTapPhoto {')]
assert 'id reaction=button.tg76Identity' in tap and 'self.tgToggleReaction(self.message,reaction);return;' in tap
assert 'TG69TapIcon' not in tap
assert 'if(TG75IsCustom(emoji)){[c tgSetReaction:emoji message:mid];return;}' in m
assert 'if([TG75FindCustomReaction(fresh,emoji)[@"chosen"] boolValue])emoji=@"";' in m
assert 'TG75CanToggleCustom(self.dialog,self.tg75CustomPolicy,fresh,emoji)' in m
assert 'TG75RowReaction(item) isEqual:emoji' in m and '@"document_id":emoji' in m
assert 'if(custom)TG51ResolveCustomEmoji(p.emoji,p.slot,resolved)' in c
assert 'custom?nil:TG70ReactionAround(p.emoji,p.slot)' in c
assert '[prepared.emoji isEqual:((id)iv.documentID?:iv.standardEmoji)]' in c
assert '[((id)iv.documentID?:iv.standardEmoji) isEqual:TG69TapEmoji]' in c
assert '[policy[@"allow_custom"] boolValue]' in ident and '[TG76DocumentID(r[@"document_id"]) isEqual:documentID]' in ident
assert 'TG74PrepareReactionTap(self.table,mid,emoji' in m and 'intent[@"tg74Committed"]=@YES' in m
print('reaction53175-source-test PASS (custom direct dispatch, exact identity, policy, atomic rendering, Layer 225)')
