from pathlib import Path
import json,struct,sys
r=Path(sys.argv[1]);a=r/'App'
s=(a/'TGAnimatedSticker53145.m').read_text()
catalog=s[s.index('// Reaction catalog is account-scoped'):s.index('#define TG45_JSON_MAX')]
schema=json.loads((r/'Schema/api.json').read_text())
method=next(x for x in schema['methods'] if x['method']=='messages.getAvailableReactions')
assert struct.pack('<II',int(method['id'])&0xffffffff,0)==bytes.fromhex('aca0de1800000000')
assert method['type']=='messages.AvailableReactions'
ctor=next(x for x in schema['constructors'] if x['predicate']=='availableReaction')
assert {'name':'static_icon','type':'Document'} in ctor['params']
assert 'TG64ReactionDocument(row[@"static_icon"])' in catalog
assert 'TG64ReactionDocument(row[@"center_icon"])' in catalog
assert 'TG64CatalogWaiters.count<128' in catalog and 'generation!=TG64CatalogGeneration' in catalog
assert 'TG63ValidateMetadata(doc)' in catalog and 'docs.count>=256' in catalog
assert 'TG66.Reactions.' in catalog
g=(a/'TGPickerGIF53141.m').read_text()
assert 'TG64PosterKey(key))return TG64PosterCache()' in g and 'TG64PosterCache() removeAllObjects' in g
assert 'if(n>=2)return' in g and 'TG64PosterKey(key)?1:TG51StickerSampleCount' in g
assert 'if(tgs&&poster)' in g and 'TG84TGSPosterAsync(file,64' in g
assert 'if(self.posterOnly&&self.firstVisible)' in s and 'self.finished=YES;' in s
c=(a/'TGMessageCell.m').read_text()
tick=c[c.index('- (void)tg51ReactionTick:',c.index('@implementation TGMessageCell')):c.index('+ (void)tg43GIFTick:',c.index('@implementation TGMessageCell'))]
assert 'TG64ResolveStandardReaction(iv.standardEmoji,slot,ready)' in tick
assert 'if(iv.loading)continue;' in tick and 'TG64ReactionPosterCanRequest(key)' in tick
assert 'TG68PresentReactionPlayback' in tick and 'TG68ReactionAnimationKey' in tick
assert 'TG64GraphicReaction(r)' in c and 'custom?[NSString stringWithFormat:@"%@"' in c
p=(a/'TGPhotoService.m').read_text()
assert 'reaction?64:256' in p and '@"-r64"' in p and 'photo[@"tg64Reaction"]=@YES' in tick
assert (r/'VERSION').read_text().strip() in ('0.53.1.64','0.53.1.65','0.53.1.66','0.53.1.67','0.53.1.68','0.53.1.69','0.53.1.70','0.53.1.71','0.53.1.72','0.53.1.73','0.53.1.74','0.53.1.75','0.53.1.76','0.53.1.82','0.53.1.83','0.53.1.86','0.53.1.87','0.53.1.88','0.53.1.89','0.53.1.90','0.53.1.91','0.53.1.92','0.53.1.93','0.53.1.99','0.53.1.101','0.53.1.102','0.53.1.103','0.53.1.104','0.53.1.105','0.53.1.106','0.53.1.107','0.53.1.108','0.53.1.109')
if len(sys.argv)>2:Path(sys.argv[2]).write_text(catalog)
print('reaction53164-source-test PASS (Layer 225 catalog, account scope, separate 64px poster, bounded batch, bounded one-shot playback)')
