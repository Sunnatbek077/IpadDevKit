from pathlib import Path
import sys
r=Path(sys.argv[1]);a=r/'App'
s=(a/'TGAnimatedSticker53145.m').read_text()
c=s[s.index('// Reaction catalog is account-scoped'):s.index('#define TG45_JSON_MAX')]
assert c.index('TG64ReactionDocument(row[@"center_icon"])')<c.index('TG64ReactionDocument(row[@"select_animation"])')<c.index('TG64ReactionDocument(row[@"static_icon"])')
assert 'TG66CatalogRequestSerial' in c and 'serial!=TG66CatalogRequestSerial' in c
assert 'TG66RememberReactionCatalog(rows,slot)' in c and 'TG66CatalogFinish()' in c
assert all(x in c for x in ('@"rpc_requested"','@"rpc_completed"','@"rpc_error"','@"rows_received"','@"accepted_documents"'))
assert 'TG66RememberReactionCatalog(r.value[@"tgReactionCatalog"],slot)' in (a/'TGPeerProfile.m').read_text()
update=(a/'TGUpdateService.m').read_text();assert 'TG53WarmEmoji();' in update and 'TG66WarmReactionCatalog();' in update and update.index('TG53WarmEmoji();')<update.index('TG66WarmReactionCatalog();')
assert 'TG66WarmReactionCatalog();[self tg43RegisterGIF]' in (a/'TGMessageCell.m').read_text()
assert '||[type isEqual:@"messages.AvailableReactions"]' in (a/'TGSchemaDecoder.m').read_text()
g=(a/'TGPickerGIF53141.m').read_text()
assert 'TG66RasterDimensions' in g and 'if(TG64PosterKey(key))return count==1' in g
assert 'NSDictionary *raster=TG58ReadRaster(key)' in g
assert 'reaction66_rpc_decode_ok' in (a/'TGChatManagement53119.m').read_text()
print('reaction53166-source-test PASS (policy ingestion, independent warmup, priority, telemetry, bounded poster disk cache)')
