import json,sys
from pathlib import Path
root=Path(sys.argv[1]);a=root/'App'
read=lambda n:(a/n).read_text()
schema=json.loads((root/'Schema/api.json').read_text())
method=next(m for m in schema['methods'] if m['method']=='messages.getCustomEmojiDocuments')
methods=json.loads(json.loads(read('TGManagement53126Methods.h').split('#define TG26_METHODS_JSON ')[1]))
assert methods[method['method']]=={'id':int(method['id'])&0xffffffff,'type':'Vector<Document>','params':[{'name':'document_id','type':'Vector<long>'}]}
assert methods[method['method']]['id']==0xd9ab0f54
advanced=read('TGAdvancedMessage.m')
assert 'row[@"document_id"]=r[@"document_id"]' in advanced
tgs=read('TGAnimatedSticker53145.m')
assert all(x in tgs for x in ['TG51ResolveCustomEmoji','TG51InvalidateCustomEmoji','TG51ResolveEmoji(documentID,nil,slot,done)','TG51StaticSticker','TG51Matte','TG51Masks','CGContextGetCTM','CGAffineTransformInvert','TG51Blend','TG51KeepPoster','tgs_poster_only'])
assert 'TG46EmojiFailed[request]=[NSDate dateWithTimeIntervalSinceNow:' in tgs
gif=read('TGPickerGIF53141.m')
assert all(x in gif for x in ['TG51WebMFrames','TG51FrameQueue','TG51PairOrder','TG51Drain','av_frame_clone','TG51Feed','AV_PKT_DATA_MATROSKA_BLOCKADDITIONAL','TG51GIFSetReactionWanted','webm_poster_only'])
assert 'if([key hasSuffix:@".webm"])return TG51WebMFrames(path,key);' in gif
assert '[wanted containsObject:key]||[chatWanted containsObject:key]||[reactionWanted containsObject:key]' in gif
cell=read('TGMessageCell.m')
assert all(x in cell for x in ['TG51ReactionIcon','TG51CustomReaction','TG51HasCustomReactions','TG51ResolveCustomEmoji(iv.documentID','v.generation!=generation','reactionBudget=12,reactionLoops=2','TG51GIFSetReactionWanted(reactionKeys)','TG51ResetReactionIcon','TG51StaticSticker(doc)','BOOL poster=sticker','TGStickerPhoto(doc)','TG42GIFRetryReference(key)'])
assert 'TG51ReactionIcon *iv=[TG51ReactionIcon new]' in cell
assert cell.index('tg51ReactionTick:(NSString *)slot')<cell.index('@implementation TGMessageCell')
assert cell.index('tg51ReactionTick:(NSString *)slot',cell.index('@implementation TGMessageCell'))<cell.index('+ (void)tg43GIFTick:(NSTimer *)timer{')
doc=read('TGDocument.m');panel=read('TGStickerPanel.m');photo=read('TGPhotoService.m')
assert 'documentAttributeCustomEmoji' in doc
assert 'webp=[doc[@"mime_type"] isEqual:@"image/webp"]' in panel
assert 'TG51StaticSticker(d)' in photo and 'tg38EmbeddedOnly' in photo
assert '[v[@"version"] intValue]==51' in panel
assert 'if(self.gifMode&&!play)' in panel
assert (root/'VERSION').read_text().strip()in ('0.53.1.51','0.53.1.52','0.53.1.53','0.53.1.54','0.53.1.55','0.53.1.56','0.53.1.57','0.53.1.58','0.53.1.59','0.53.1.60')
print('sticker53151-source-test PASS (Layer 225 actual registry, custom reaction ID/lifecycle, WebP cache, TGS composition, independent WebM route; static only)')
