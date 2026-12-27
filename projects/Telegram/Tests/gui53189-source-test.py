import json,pathlib,sys,re
r=pathlib.Path(sys.argv[1]);app=r/'App'
schema=json.loads((r/'Schema/api.json').read_text())
methods=json.loads(json.loads((app/'TGManagement53126Methods.h').read_text().split('#define TG26_METHODS_JSON ')[1]))
definitions={m['method']:{'id':int(m['id'])&0xffffffff,'type':m['type'],'params':m['params']} for m in schema['methods']}
assert all(definitions[k]==v for k,v in methods.items())
files={p.name:p.read_text(errors='ignore') for p in app.glob('*') if p.suffix in ('.m','.c','.h') and p.name!='TGManagement53126Methods.h'}
missing={k for k in methods if not any('@"'+k+'"' in s for s in files.values())}
# File-part transport is automatically executed by uploads, not a user-facing screen.
assert missing=={'upload.saveFilePart'},missing
c=files['TGConversationController.m'];a=files['TGAdvancedMessaging.m'];o=files['TGOrganization.m'];p=files['TGProfileController.m'];st=files['TGStickerPanel.m'];f=files['TGForum.m'];m=files['TGManagement53126.m']
for tok in ['tg89SendPress:','[self.sendButton addGestureRecognizer:sendPress]','UIAccessibilityCustomAction','UIDatePickerModeDateAndTime','ed.initial=mid?nil:draft','@"newSchedule":@YES','tg89ScheduleEditorForID:mid date:','[parameters[@"consumeDraft"] boolValue]','[c.input.text isEqual:parameters[@"draftText"]]','@"entities":entities','@"replyID":@(reply)']:
 assert tok in c,tok
assert c.index('if(error||!result){',c.index('- (void)tgAMPerform:'))<c.index('parameters[@"consumeDraft"]')
assert 'TG89ScheduleFlags(reply' in a and 'TG89ScheduleReply(&w,reply)' in a and 'TG98WriteEntities(&w,entities,text)' in a
assert 'TGAMDateValid((uint64_t)serverNow,date)' in a and 'TGNetworkUrgent(work)' in a
reply=next(x for x in schema['constructors'] if x['predicate']=='inputReplyToMessage')
assert '0x%08x'% (int(reply['id'])&0xffffffff) in files['TGAdvancedMessagingWire.h']
assert 'messages.reorderPinnedSavedDialogs' in o and 'tg89PinnedComplete' in o and 'missingPinned' in o and 'outOfOrder' in o and 'canMoveRowAtIndexPath' in o
assert 'TG89OpenChatManagement(owner,TGCMCurrentSlot())' in p and '@"_":@"user",@"id":uid,@"self":@YES' in p
assert 'tg89ViewMode' in f and 'TG88OpenForumMode(self,self.dialog,self.slot)' in f
assert 'TG89OpenChatManagement' in m and 'channels.getInactiveChannels' in m
assert 'tg89InstallEmojiPack' in st and 'TG26RPC(@"messages.installStickerSet"' in st and 'fresh[@"installed_date"]' in st
assert 'TG88GroupTools(c,group)' in m and 'TG88SecurityTools(s,state)' in m
print('gui53189-source-test PASS (%d catalog definitions; %d named call references + upload wire; GUI paths, schedule guards and prior integration; static only)'%(len(methods),len(methods)-1))
