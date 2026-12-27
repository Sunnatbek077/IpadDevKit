#!/usr/bin/env python3
"""Static integration checks only; actual iOS/MTProto execution requires hardware."""
import json, pathlib, re, sys
root=pathlib.Path(sys.argv[1])
schema=json.loads((root/'Schema/api.json').read_text())
catalog=json.loads(json.loads((root/'App/TGManagement53126Methods.h').read_text().split('#define TG26_METHODS_JSON ')[1]))
methods={x['method']:x for x in schema['methods']}
s=(root/'App/TGManagement53126.m').read_text()
expected='''account.changePhone account.sendChangePhoneCode account.getReactionsNotifySettings account.setReactionsNotifySettings messages.deleteParticipantReactions messages.deleteParticipantReaction messages.reportReaction messages.setChatAvailableReactions account.getContactSignUpNotification account.getGlobalPrivacySettings account.setContactSignUpNotification account.setGlobalPrivacySettings channels.toggleJoinRequest channels.toggleJoinToSend contacts.acceptContact contacts.deleteByPhones contacts.editCloseFriends contacts.getStatuses contacts.getTopPeers contacts.resetSaved contacts.resetTopPeerRating contacts.toggleTopPeers messages.addPollAnswer messages.clearRecentReactions messages.deleteExportedChatInvite messages.deletePollAnswer messages.deleteRevokedExportedChatInvites messages.getAdminsWithInvites messages.getDefaultHistoryTTL messages.getDocumentByHash messages.getEmojiStickers messages.getExportedChatInvite messages.getFeaturedEmojiStickers messages.getRecentReactions messages.getTopReactions messages.getUnreadPollVotes messages.hideAllChatJoinRequests messages.readPollVotes messages.searchCustomEmoji messages.setDefaultHistoryTTL messages.setDefaultReaction users.getRequirementsToContact'''.split()
assert len(expected)==42
for method in expected:
    m=methods[method]
    assert catalog[method]==dict(id=int(m['id'])&0xffffffff,params=m['params'],type=m['type']),method
    assert '@"'+method+'"' in s,method
profile=(root/'App/TGProfileController.m').read_text()
for entry in ['TG99OpenContacts','TG99OpenPrivacy','TG99OpenReactions']:
    assert entry+'(owner,TGCMCurrentSlot())' in profile
assert 'TG99OpenPollOptions(c,c.dialog' in (root/'App/TGConversationController.m').read_text()
assert '@"creator":@([poll[@"creator"] boolValue])' in (root/'App/TGAdvancedMessaging.m').read_text()
assert '@"inputPollAnswer"' in s and '@"answer":@{@"_":@"inputPollAnswer",@"text":text}' in s
assert 'TG99CloseFriendIDs(current)' in s and '[fresh isEqual:original]' in s
assert 'TG99InvitePage(w,peer,admin,revoked,last)' in s
assert 'TG99UnreadPolls(w,dialog,last)' in s
assert 'TG69NewReactionPreview(r[@"tg99Reaction"])' in s
assert 'if(iv.documentID)TG51ResolveCustomEmoji(iv.documentID,slot,resolved)' in (root/'App/TGMessageCell.m').read_text()
assert 'SHA256(data.bytes,data.length,digest)' in s and 'else upload();' in s
assert 'NSMutableDictionary *settings=[current mutableCopy]' in s
assert 'TG99GroupJoinPolicy(d,group)' in s and 'TG99InviteArchive(d,peer' in s
assert 'if(boolean&&(![v isKindOfClass:[NSNumber class]]||![v boolValue]))' in s
assert (root/'VERSION').read_text().strip() in ('0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
print('completion53199-source-test PASS (42 exact Layer 225 method definitions, GUI routes, account guard, full-list preservation, hash lookup fallback; static only)')
