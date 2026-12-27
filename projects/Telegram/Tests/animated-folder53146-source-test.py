from pathlib import Path
import sys,json,re
r=Path(sys.argv[1]); a=r/'App'
s=json.loads((r/'Schema/api.json').read_text())
c={x['predicate']:x for x in s['constructors']}
m={x['method']:x for x in s['methods']}
assert not {'animated','videos'} & {p['name'] for p in c['stickerSet']['params']}
assert c['inputStickerSetAnimatedEmoji']['type']=='InputStickerSet'
assert m['messages.getCustomEmojiDocuments']['type']=='Vector<Document>'
assert m['messages.getCustomEmojiDocuments']['params']==[{'name':'document_id','type':'Vector<long>'}]
for name,id in [('channels.readHistory',0xcc104937),('messages.readHistory',0x0e306d3a)]:
 assert int(m[name]['id'])&0xffffffff==id
 assert m[name]['params'][-1]=={'name':'max_id','type':'int'}
panel=(a/'TGStickerPanel.m').read_text(); renderer=(a/'TGAnimatedSticker53145.m').read_text()
assert all(x in panel for x in ('TG46PackDocument','TG46RememberPack','TG46PackIndex','TG46StickerKind','tg46ScanAnimated','Animated packs (WebM / TGS)','keys.count>=8','TG46RememberStickerDocuments','[v[@"version"] intValue]==51'))
assert all(x in renderer for x in ('TG46TrimPath','TG45Point','messages.getStickerSet','inputStickerSetAnimatedEmoji','messages.getCustomEmojiDocuments','TG46EmojiCandidate','TG46EmojiSlotOK','messageEntityCustomEmoji','TG45_DEPTH_MAX'))
assert not re.search(r'\bPoint\s*\(',renderer)
cell=(a/'TGMessageCell.m').read_text(); assert all(x in cell for x in ('tg46PrepareEmoji','tg46EmojiImage','TG46ResolveTextEmoji','TG45StickerAutoplay()'))
ch=(a/'TGChatsController.m').read_text(); fn=ch[ch.index('- (NSMutableDictionary *)tg49KnownSnapshot'):ch.index('- (void)tg27FolderPress:')]
assert all(x in fn for x in ('TGOFilterIndexedRows(folder,unreadCandidates)','tgFolderArchive','tgFolderUnreadMark','TG46ReadFolderRows(selected,slot','tgFolderBadgeNext=0','tg49PresentReadRows'))
mg=(a/'TGChatManagement53119.m').read_text(); fn=mg[mg.index('static BOOL TG48Flood('):mg.index('static void TG24After(')]
assert all(x in fn for x in ('TG29ReadBegin(row)','TGCMPerform(TGCMRead,row,slot','TG24Busy()','FLOOD','TGCMSlotValid(slot)','index+1'))
assert 'Missing message watermark' in mg
assert (r/'VERSION').read_text().strip() in ('0.53.1.49','0.53.1.50','0.53.1.51','0.53.1.52','0.53.1.53','0.53.1.54','0.53.1.55','0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60')
print('animated-folder53146-source-test PASS (Layer 225 API and source wiring; no iOS runtime)')
