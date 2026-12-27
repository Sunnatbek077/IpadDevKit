#import "TGAnimatedSticker53145.h"
#import "TGPerf5316.h"
#import "TGPickerGIF53141.h"
#import "TGStickerPanel.h"
#import "TGManagement53126.h"
#import "TGStickerPackWire.h"
#import "TGPhotoService.h"
#import "TGDocument.h"
#import "TGVideo.h"
#import "TGAppearance.h"
#import "TGAdvancedMessage.h"
#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#import "TGReadRPC53153.h"
#import "TGInputPeer.h"
#import "TGUploadManager.h"
#import "TGSchemaDecoder.h"
#include "auth_store.h"
#include "TGDCProtocol.h"
#include <openssl/rand.h>
#include <unistd.h>
#include <math.h>
#include "TGPickerWindow53140.h"
#include "TG102PickerSearchLayout.h"
extern void TGUpdatesWake(void);
static NSDictionary *TG38PickerDocument(NSDictionary *raw){
 NSDictionary *doc=TGDocumentMetadata(@{@"document":raw?:@{}});if(!doc)return nil;
 NSMutableDictionary *m=[doc mutableCopy];NSMutableArray *sizes=[NSMutableArray new];NSData *embedded=nil;BOOL stripped=NO;
 for(NSDictionary *t in raw[@"thumbs"]){NSString *type=t[@"type"],*kind=t[@"_"];NSData *bytes=t[@"bytes"];
  if([bytes isKindOfClass:[NSData class]]&&bytes.length>3){
   if([kind isEqual:@"photoCachedSize"]&&bytes.length<=64*1024){embedded=bytes;stripped=NO;}
   else if(!embedded&&[kind isEqual:@"photoStrippedSize"]&&bytes.length<=4096){embedded=bytes;stripped=YES;}
  }
  NSUInteger n=[kind isEqual:@"photoSize"]?[t[@"size"] unsignedIntegerValue]:([kind isEqual:@"photoSizeProgressive"]?[[t[@"sizes"] lastObject] unsignedIntegerValue]:0);
  if(n&&n<=512*1024&&type.length&&type.length<=8&&[type rangeOfCharacterFromSet:[[NSCharacterSet alphanumericCharacterSet] invertedSet]].location==NSNotFound&&[t[@"w"] unsignedIntValue]&&[t[@"h"] unsignedIntValue])[sizes addObject:@{@"type":type,@"w":t[@"w"],@"h":t[@"h"],@"size":@(n)}];
 }
 if(sizes.count)m[@"videoThumbs"]=sizes;if(embedded){m[@"tg38Embedded"]=embedded;m[@"tg38Stripped"]=@(stripped);}return m;
}
// Layer 225 stickerSet no longer has the old animated/videos flags.
// Learn format from actual documents in the authenticated set response.
static NSString *TG46PackSlot;static NSMutableDictionary *TG46PackTypes;
static NSString *TG46PackIndex(void){
    if(![NSThread isMainThread]||tg_auth_store_disabled())return nil;const char *raw=tg_auth_store_slot();if(!raw)return nil;NSString *slot=[NSString stringWithUTF8String:raw];if(!slot.length)return nil;
    NSString *key=[@"TG46.PackTypes." stringByAppendingString:slot];
    if(![slot isEqual:TG46PackSlot]){TG46PackSlot=slot;TG46PackTypes=[[[NSUserDefaults standardUserDefaults] dictionaryForKey:key] mutableCopy]?:[NSMutableDictionary new];}return key;
}
static NSString *TG46PackType(NSDictionary *pack){return TG46PackIndex()&&[pack[@"id"] isKindOfClass:[NSNumber class]]?TG46PackTypes[[pack[@"id"] stringValue]]:nil;}
static NSString *TG46PackKind(NSDictionary *pack){NSString *kind=TG46PackType(pack);return [kind isEqual:@"WebP"]||[kind isEqual:@"Empty"]?nil:kind;}
static void TG46RememberPack(NSDictionary *pack,NSArray *docs){
    NSString *key=TG46PackIndex();if(!key||![pack[@"id"] isKindOfClass:[NSNumber class]])return;BOOL webm=NO,tgs=NO;
    for(NSDictionary *d in docs){NSString *kind=TG46StickerKind(d);webm|=[kind isEqual:@"webm"];tgs|=[kind isEqual:@"tgs"];}
    NSString *type=webm?(tgs?@"WebM/TGS":@"WebM"):tgs?@"TGS":docs.count?@"WebP":@"Empty";NSString *idKey=[pack[@"id"] stringValue];
    if([TG46PackTypes[idKey] isEqual:type])return;if(TG46PackTypes.count>=512)[TG46PackTypes removeAllObjects];TG46PackTypes[idKey]=type;[[NSUserDefaults standardUserDefaults] setObject:TG46PackTypes forKey:key];
}
static NSDictionary *TG46PackDocument(NSDictionary *raw,NSDictionary *pack){
    NSDictionary *doc=TG38PickerDocument(raw);if(!doc||TG45AnimatedSticker(doc)||[doc[@"tgStaticSticker"] boolValue])return doc;
    // Only trust MIME alone here when membership in a real, non-emoji sticker set is known.
    if(![pack[@"_"] isEqual:@"stickerSet"]||![pack[@"id"] unsignedLongLongValue]||[pack[@"masks"] boolValue]||[pack[@"emojis"] boolValue])return doc;
    BOOL webm=[doc[@"mime_type"] isEqual:@"video/webm"],tgs=[doc[@"mime_type"] isEqual:@"application/x-tgsticker"],webp=[doc[@"mime_type"] isEqual:@"image/webp"];
    if((!webm&&!tgs&&!webp)||![doc[@"id"] unsignedLongLongValue]||![doc[@"size"] unsignedLongLongValue]||[doc[@"size"] unsignedLongLongValue]>(webm?1024u*1024u:webp?512u*1024u:256u*1024u)||![doc[@"file_reference"] length]||[doc[@"file_reference"] length]>4096||![doc[@"dc_id"] unsignedIntValue]||[doc[@"dc_id"] unsignedIntValue]>TG_DC_MAX_ID)return doc;
    NSMutableDictionary *m=[doc mutableCopy];if(webp)m[@"tgStaticSticker"]=@YES;else m[@"tg45StickerKind"]=webm?@"webm":@"tgs";unsigned w=[m[@"w"] unsignedIntValue],h=[m[@"h"] unsignedIntValue];m[@"w"]=@(w&&w<=512?w:512);m[@"h"]=@(h&&h<=512?h:512);[m removeObjectForKey:@"video"];[m removeObjectForKey:@"tgGIF"];return m;
}
static NSDictionary *TG37GIFDocument(NSDictionary *raw){return TG38PickerDocument(raw);}
static NSDictionary *TGPickerPhoto(NSDictionary *doc){
 NSDictionary *p=doc[@"tg37GIFKind"]?(TGVideoThumb(doc)?:doc[@"tg37Photo"]):TGStickerPhoto(doc);
 if(!p&&doc[@"tg38Embedded"]&&doc[@"id"]&&doc[@"dc_id"])p=@{@"id":doc[@"id"],@"dc_id":doc[@"dc_id"],@"sizes":@[@{@"type":@"embed",@"size":@([doc[@"tg38Embedded"] length]),@"w":@40,@"h":@40}],@"tg38EmbeddedOnly":@YES};
 if(!p)return nil;NSMutableDictionary *m=[p mutableCopy];m[@"tgPickerPreview"]=@YES;if(doc[@"tg38Embedded"]){m[@"tg38Embedded"]=doc[@"tg38Embedded"];m[@"tg38Stripped"]=doc[@"tg38Stripped"]?:@NO;}return m;
}
static NSDictionary *TG38PackCover(NSDictionary *pack){for(NSDictionary *thumb in pack[@"thumbs"]){NSData *b=thumb[@"bytes"];if([thumb[@"_"] isEqual:@"photoStrippedSize"]&&[b isKindOfClass:[NSData class]]&&b.length>3&&b.length<=4096&&pack[@"id"]&&pack[@"thumb_dc_id"])return @{@"id":pack[@"id"],@"dc_id":pack[@"thumb_dc_id"],@"tgPickerPreview":@YES,@"tg38Embedded":b,@"tg38Stripped":@YES,@"sizes":@[@{@"type":@"packcover",@"size":@(b.length),@"w":@40,@"h":@40}]};}return nil;}
NSDictionary *TG92StickerPreviewPhoto(NSDictionary *raw,NSDictionary *pack){
    NSDictionary *doc=TG46PackDocument(raw,pack);if(!doc)return nil;
    NSDictionary *photo=TGVideoThumb(doc);if(!photo)photo=TGPickerPhoto(doc);if(!photo)return nil;NSMutableDictionary *m=[photo mutableCopy];m[@"tgPickerPreview"]=@YES;return m;
}
NSDictionary *TG92StickerPackPreviewPhoto(NSDictionary *pack){return TG38PackCover(pack);}
static BOOL SlotOK(NSString *slot){return slot.length&&!tg_auth_store_disabled()&&tg_auth_store_matches(slot.UTF8String);}
@interface TGSPResult:NSObject
@property(nonatomic,copy) NSString *type;
@property(nonatomic,strong) id object;
@property(nonatomic,copy) NSString *error;
@end
@implementation TGSPResult
@end
static bool TGSPDecode(const uint8_t *p,size_t n,void *ctx){TGSPResult *r=(__bridge TGSPResult *)ctx;TGSchemaDecoder *d=[TGSchemaDecoder new];r.object=[d decodeData:[NSData dataWithBytes:p length:n] type:r.type];r.error=d.error;return r.object!=nil;}
static void TGSPRequest(NSData *body,NSString *type,NSString *slot,void (^done)(id,NSString *)){
    BOOL readOnly=[type isEqual:@"messages.AllStickers"]||[type isEqual:@"messages.StickerSet"];
    CFTimeInterval queued=CACurrentMediaTime();dispatch_block_t work=^{@autoreleasepool{
        CFTimeInterval started=CACurrentMediaTime();TGPerfMetric(@"picker_rpc_queue_ms",(started-queued)*1000);
        TGAuthKey auth={0};TGRPCClient c={0};int fd=-1;int64_t offset=0;
        TGSPResult *r=[TGSPResult new];r.type=type;NSString *error=@"Connection unavailable";
        if(!body.length||!TGAdvancedLayerSupported())error=@"Unsupported or invalid sticker request";
        else if(!SlotOK(slot))error=@"Account changed";
        else if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK)error=@"Session unavailable";
        else {fd=readOnly?TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10):TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);
            if(fd>=0&&TGSharedStart(fd)&&TGSharedInit(&c,fd,&auth,offset)&&SlotOK(slot)){
                if((readOnly?TG53ReadRPC:tg_rpc_call)(&c,body.bytes,body.length,TGSPDecode,(__bridge void *)r))error=nil;
                else error=c.last_error[0]?[NSString stringWithUTF8String:c.last_error]:(r.error?:@"Request unconfirmed — check before retrying");
            }
        }
        if(fd>=0){if(c.usable&&SlotOK(slot))tg_rpc_persist(&c);TGSharedClear(&c);close(fd);}tg_auth_clear(&auth);
        TGPerfMetric(@"picker_rpc_wire_ms",(CACurrentMediaTime()-started)*1000);dispatch_async(dispatch_get_main_queue(),^{if(done)done(SlotOK(slot)?r.object:nil,SlotOK(slot)?error:@"Account changed");});
    }};
    if([type isEqual:@"messages.AllStickers"]||[type isEqual:@"messages.StickerSet"])TGNetworkBackground(work);else TGNetworkUrgent(work);
}
static void TGSPList(NSString *slot,void (^done)(id,NSString *)){uint8_t b[16];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=TGSPAll(&w);TGSPRequest(ok?[NSData dataWithBytes:b length:w.offset]:nil,@"messages.AllStickers",slot,done);}
static BOOL WriteSet(TLWriter *w,NSDictionary *pack){return pack[@"shortLookup"]?TGSPSetName(w,[pack[@"shortLookup"] UTF8String]):TGSPSetID(w,[pack[@"id"] unsignedLongLongValue],[pack[@"access_hash"] unsignedLongLongValue]);}
static void TGSPGet(NSDictionary *pack,NSString *slot,void (^done)(id,NSString *)){uint8_t b[512];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=TGSPGetHead(&w)&&WriteSet(&w,pack)&&TGSPGetTail(&w);TGSPRequest(ok?[NSData dataWithBytes:b length:w.offset]:nil,@"messages.StickerSet",slot,done);}
static void TGSPManage(NSDictionary *pack,BOOL install,NSString *slot,void (^done)(id,NSString *)){uint8_t b[512];TLWriter w;tl_writer_init(&w,b,sizeof(b));BOOL ok=TGSPManageHead(&w,install)&&WriteSet(&w,pack)&&TGSPManageTail(&w,install);TGSPRequest(ok?[NSData dataWithBytes:b length:w.offset]:nil,install?@"messages.StickerSetInstallResult":@"Bool",slot,done);}
static void TG37SendGIF(NSDictionary *doc,NSDictionary *dialog,uint32_t reply,NSString *slot,void (^completion)(NSString *)){
 NSDictionary *peer=TG26Peer(dialog);uint64_t random=0;if(!SlotOK(slot)||!peer||(dialog[@"tg93Slot"]&&![dialog[@"tg93Slot"] isEqual:slot])||!TGForwardWritable(dialog,[NSSet setWithObject:@"send_gifs"])||RAND_bytes((uint8_t *)&random,sizeof(random))!=1||!random){if(completion)completion(@"Invalid GIF or account changed");return;}
 NSMutableDictionary *args=[@{@"peer":peer,@"random_id":@(random)} mutableCopy];if(reply){NSMutableDictionary *rt=[@{@"_":@"inputReplyToMessage",@"reply_to_msg_id":@(reply)} mutableCopy];if([dialog[@"tg93Top"] unsignedIntValue])rt[@"top_msg_id"]=dialog[@"tg93Top"];args[@"reply_to"]=rt;}
 BOOL inlineResult=[doc[@"tg37GIFKind"] isEqual:@"inline"];NSString *method=inlineResult?@"messages.sendInlineBotResult":@"messages.sendMedia";
 if(inlineResult){if(!TGForwardWritable(dialog,[NSSet setWithObject:@"send_inline"])){if(completion)completion(@"Inline results are restricted in this chat");return;}if(!doc[@"tg37QueryID"]||![doc[@"tg37ResultID"] length]){if(completion)completion(@"GIF search result expired");return;}args[@"query_id"]=doc[@"tg37QueryID"];args[@"id"]=doc[@"tg37ResultID"];}
 else {if(!doc[@"id"]||!doc[@"access_hash"]||![doc[@"file_reference"] isKindOfClass:[NSData class]]){if(completion)completion(@"Invalid saved GIF");return;}args[@"media"]=@{@"_":@"inputMediaDocument",@"id":@{@"_":@"inputDocument",@"id":doc[@"id"],@"access_hash":doc[@"access_hash"],@"file_reference":doc[@"file_reference"]}};args[@"message"]=@"";}
 TG26RPC(method,args,slot,YES,^(NSDictionary *v,NSString *e){if(!e){BOOL ok=[v[@"_"] isEqual:@"updateShortSentMessage"]&&[v[@"id"] unsignedIntValue];NSArray *events=v[@"updates"];if(v[@"update"])events=@[v[@"update"]];for(NSDictionary *u in events)if([u[@"_"] isEqual:@"updateMessageID"]&&[u[@"random_id"] unsignedLongLongValue]==random&&[u[@"id"] unsignedIntValue])ok=YES;if(!ok)e=@"Delivery unconfirmed — check chat before retrying";}if(completion)completion(e);});
}
void TGStickerSend(NSDictionary *doc,NSDictionary *dialog,uint32_t reply,NSString *slot,void (^completion)(NSString *)){
    if(doc[@"tg37GIFKind"]){TG37SendGIF(doc,dialog,reply,slot,completion);return;}
    uint8_t b[8192];TLWriter w;tl_writer_init(&w,b,sizeof(b));uint64_t random=0;NSData *ref=doc[@"file_reference"];
    BOOL ok=SlotOK(slot)&&(!dialog[@"tg93Slot"]||[dialog[@"tg93Slot"] isEqual:slot])&&(TGPickerPhoto(doc)||TG45AnimatedSticker(doc))&&RAND_bytes((uint8_t *)&random,sizeof(random))==1&&TGSPSendHead(&w,reply)&&TGWriteInputPeer(&w,dialog)&&TGSPSendTailThread(&w,reply,[dialog[@"tg93Top"] unsignedIntValue],[doc[@"id"] unsignedLongLongValue],[doc[@"access_hash"] unsignedLongLongValue],ref.bytes,ref.length,random);
    if(!ok){if(completion)completion(@"Invalid sticker or chat");return;}
    TGSPRequest([NSData dataWithBytes:b length:w.offset],@"Updates",slot,^(id value,NSString *error){
        if(!error){BOOL confirmed=[value[@"_"] isEqual:@"updateShortSentMessage"]&&[value[@"id"] unsignedIntValue];NSArray *events=value[@"updates"];if([value[@"_"] isEqual:@"updateShort"]&&value[@"update"])events=@[value[@"update"]];for(NSDictionary *u in events)if([u[@"_"] isEqual:@"updateMessageID"]&&[u[@"random_id"] unsignedLongLongValue]==random&&[u[@"id"] unsignedIntValue])confirmed=YES;if(!confirmed)error=@"Delivery unconfirmed — check chat before retrying";}
        if(SlotOK(slot)){TGUpdatesWake();if(!error){NSDictionary *idoc=@{@"_":@"inputDocument",@"id":doc[@"id"],@"access_hash":doc[@"access_hash"],@"file_reference":ref};TG26RPC(@"messages.saveRecentSticker",@{@"id":idoc,@"unsave":@NO},slot,YES,nil);}}if(completion)completion(error);
    });
}
// Lightweight native controls, no blur/compositing or newer iOS APIs.
@interface TG38ModeControl:UIControl
@property(nonatomic) NSInteger selectedSegmentIndex;
@property(nonatomic,strong) NSArray *buttons;
@property(nonatomic,strong) NSMutableIndexSet *allowed;
- (instancetype)initWithItems:(NSArray *)items;
- (void)setEnabled:(BOOL)enabled forSegmentAtIndex:(NSUInteger)i;
@end
@implementation TG38ModeControl
- (instancetype)initWithItems:(NSArray *)items{if((self=[super initWithFrame:CGRectZero])){self.backgroundColor=TGThemeColor(@"group");self.layer.cornerRadius=15;self.allowed=[NSMutableIndexSet indexSetWithIndexesInRange:NSMakeRange(0,items.count)];NSMutableArray *buttons=[NSMutableArray new];for(NSUInteger i=0;i<items.count;i++){UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.tag=i;b.titleLabel.font=[UIFont boldSystemFontOfSize:12];b.layer.cornerRadius=12;[b setTitle:items[i] forState:UIControlStateNormal];[b addTarget:self action:@selector(pick:) forControlEvents:UIControlEventTouchUpInside];[self addSubview:b];[buttons addObject:b];}self.buttons=buttons;[self paint];}return self;}
- (void)layoutSubviews{[super layoutSubviews];CGFloat w=MAX(0,(self.bounds.size.width-6)/2);for(UIButton *b in self.buttons)b.frame=CGRectMake(3+b.tag*w,3,w,MAX(0,self.bounds.size.height-6));}
- (void)paint{for(UIButton *b in self.buttons){BOOL active=b.tag==self.selectedSegmentIndex;b.backgroundColor=active?TGThemeColor(@"accent"):[UIColor clearColor];[b setTitleColor:active?[UIColor whiteColor]:TGThemeColor(@"secondary") forState:UIControlStateNormal];b.enabled=self.enabled&&[self.allowed containsIndex:b.tag];b.alpha=b.enabled?1:.45;b.accessibilityTraits=UIAccessibilityTraitButton|(active?UIAccessibilityTraitSelected:0);}}
- (void)setSelectedSegmentIndex:(NSInteger)i{_selectedSegmentIndex=i;[self paint];}
- (void)setEnabled:(BOOL)enabled{[super setEnabled:enabled];[self paint];}
- (void)setEnabled:(BOOL)enabled forSegmentAtIndex:(NSUInteger)i{if(enabled)[self.allowed addIndex:i];else [self.allowed removeIndex:i];[self paint];}
- (void)pick:(UIButton *)sender{if(sender.tag==self.selectedSegmentIndex)return;self.selectedSegmentIndex=sender.tag;[self sendActionsForControlEvents:UIControlEventValueChanged];}
@end
@interface TGStickerTile:UICollectionViewCell
@property(nonatomic,strong) UIImageView *picture;
@property(nonatomic,strong) UILabel *hint;
@property(nonatomic,copy) NSString *identity;
@property(nonatomic,copy) NSString *tg41AnimationKey;
@property(nonatomic) NSUInteger tg55FrameStage;
- (void)tg41StopAnimation;
@property(nonatomic) BOOL loading,previewOnly;
@property(nonatomic) NSUInteger failures, requestToken;
@end
@implementation TGStickerTile
- (instancetype)initWithFrame:(CGRect)frame{if((self=[super initWithFrame:frame])){self.picture=[[UIImageView alloc]initWithFrame:CGRectInset(self.contentView.bounds,8,8)];self.picture.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.picture.contentMode=UIViewContentModeScaleAspectFit;[self.contentView addSubview:self.picture];self.hint=[[UILabel alloc]initWithFrame:self.contentView.bounds];self.hint.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.hint.textAlignment=NSTextAlignmentCenter;self.hint.font=[UIFont systemFontOfSize:12];[self.contentView addSubview:self.hint];self.isAccessibilityElement=YES;}return self;}
- (void)tg41StopAnimation{TG56StopPlayback(self.picture);[self.picture stopAnimating];self.picture.animationImages=nil;self.tg41AnimationKey=nil;self.tg55FrameStage=0;}
- (void)prepareForReuse{[super prepareForReuse];[self tg41StopAnimation];self.requestToken++;self.identity=nil;self.loading=NO;self.previewOnly=NO;self.failures=0;self.picture.image=nil;self.hint.text=nil;}
@end
static NSCache *TG37PackMemory(void){static NSCache *cache;static dispatch_once_t once;dispatch_once(&once,^{cache=[NSCache new];cache.countLimit=12;});return cache;}
// Persistent, account-scoped metadata only. Maximum 2 MiB per account.
static dispatch_queue_t TG38SnapshotQueue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("tg.picker.snapshot",DISPATCH_QUEUE_SERIAL);});return q;}
static NSString *TG38SnapshotPath(NSString *slot){
 if(!slot.length||[slot rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-"] invertedSet]].location!=NSNotFound)return nil;
 NSString *root=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];return [[[root stringByAppendingPathComponent:@"TelegramLegacy/Picker"] stringByAppendingPathComponent:slot] stringByAppendingPathComponent:@"snapshot.plist"];
}
static NSMutableDictionary *TG38ReadSnapshot(NSString *path){
 if(!path)return [NSMutableDictionary new];NSDictionary *attr=[[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];if(![attr[NSFileType] isEqual:NSFileTypeRegular]||[attr[NSFileSize] unsignedLongLongValue]>2*1024*1024)return [NSMutableDictionary new];
 NSDictionary *saved=[NSDictionary dictionaryWithContentsOfFile:path];NSMutableDictionary *rows=[NSMutableDictionary new];for(NSString *key in saved){NSDictionary *v=saved[key];if([v isKindOfClass:[NSDictionary class]]&&[v[@"time"] isKindOfClass:[NSDate class]]&&[v[@"time"] timeIntervalSinceNow]>-604800&&[v[@"rows"] isKindOfClass:[NSArray class]]&&([key isEqual:@"packs"]||[key isEqual:@"savedGifs"]||[v[@"version"] intValue]==51))rows[key]=v;}return rows;
}
static void TG38StoreSnapshot(NSString *slot,id key,NSArray *rows){
 NSString *path=TG38SnapshotPath(slot),*name=[key description];if(!path||!name.length)return;dispatch_async(TG38SnapshotQueue(),^{@autoreleasepool{
  if(!SlotOK(slot))return;NSMutableDictionary *saved=TG38ReadSnapshot(path);saved[name]=@{@"rows":rows,@"time":[NSDate date],@"version":@51};
  while(saved.count>4){NSString *old=nil;for(NSString *k in saved)if(![k isEqual:@"packs"]&&![k isEqual:@"savedGifs"]&&(!old||[saved[k][@"time"] compare:saved[old][@"time"]]==NSOrderedAscending))old=k;if(!old)break;[saved removeObjectForKey:old];}
  if(![NSPropertyListSerialization propertyList:saved isValidForFormat:NSPropertyListBinaryFormat_v1_0])return;NSData *data=[NSPropertyListSerialization dataWithPropertyList:saved format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];while(data.length>2*1024*1024&&saved.count>1){NSString *drop=nil;for(NSString *k in saved)if(![k isEqual:name]&&![k isEqual:@"packs"]&&(!drop||[saved[k][@"time"] compare:saved[drop][@"time"]]==NSOrderedAscending))drop=k;if(!drop)break;[saved removeObjectForKey:drop];data=[NSPropertyListSerialization dataWithPropertyList:saved format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];}if(!data||data.length>2*1024*1024||!SlotOK(slot))return;
  [[NSFileManager defaultManager] createDirectoryAtPath:[path stringByDeletingLastPathComponent] withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:NULL];[data writeToFile:path options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:NULL];[[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:path error:NULL];
 }});
}
static NSUInteger TG39CacheEpoch;
static void TG38InvalidateSnapshot(NSString *slot){NSString *typeKey=TG46PackIndex();if(typeKey&&[slot isEqual:TG46PackSlot]){[TG46PackTypes removeAllObjects];[[NSUserDefaults standardUserDefaults] removeObjectForKey:typeKey];}TG39CacheEpoch++;[TG37PackMemory() removeAllObjects];NSString *path=TG38SnapshotPath(slot);if(path)dispatch_async(TG38SnapshotQueue(),^{[[NSFileManager defaultManager] removeItemAtPath:path error:NULL];});}
static void TG38RestoreSnapshot(NSString *slot,void (^done)(void)){
 NSUInteger epoch=TG39CacheEpoch;NSString *path=TG38SnapshotPath(slot);dispatch_async(TG38SnapshotQueue(),^{@autoreleasepool{
  NSDictionary *saved=TG38ReadSnapshot(path);dispatch_async(dispatch_get_main_queue(),^{if(SlotOK(slot)&&epoch==TG39CacheEpoch){for(NSString *k in saved){NSString *key=[NSString stringWithFormat:@"%@:%@",slot,k];NSDictionary *existing=[TG37PackMemory() objectForKey:key];if(!existing||[existing[@"time"] compare:saved[k][@"time"]]==NSOrderedAscending)[TG37PackMemory() setObject:saved[k] forKey:key];}}if(done)done();});
 }});
}
// Metadata requests are shared between startup warming and the visible picker.
typedef void (^TG39RowsDone)(NSArray *,NSString *);
static NSMutableDictionary *TG39Requests;
static NSString *TG39Key(NSString *slot,id key){return [NSString stringWithFormat:@"%@:%@",slot,key];}
static NSDictionary *TG39Entry(NSString *slot,id key){return [TG37PackMemory() objectForKey:TG39Key(slot,key)];}
static NSArray *TG39Rows(NSString *slot,id key){NSDictionary *v=TG39Entry(slot,key);return [v[@"time"] timeIntervalSinceNow]>-604800?v[@"rows"]:nil;}
static BOOL TG39Fresh(NSString *slot,id key){NSDictionary *v=TG39Entry(slot,key);return v&&[v[@"time"] timeIntervalSinceNow]>-300;}
static void TG39Cache(NSString *slot,id key,NSArray *rows){if(rows&&SlotOK(slot)){[TG37PackMemory() setObject:@{@"rows":rows,@"time":[NSDate date],@"version":@51} forKey:TG39Key(slot,key)];TG38StoreSnapshot(slot,key,rows);}}
static void TG39Fetch(NSString *slot,id key,NSDictionary *pack,TG39RowsDone done){
 if(!SlotOK(slot)||!key){if(done)done(nil,@"Account changed");return;}
 if(!TG39Requests)TG39Requests=[NSMutableDictionary new];
 NSString *requestKey=[NSString stringWithFormat:@"%@:%lu",TG39Key(slot,key),(unsigned long)TG39CacheEpoch];NSMutableArray *waiting=TG39Requests[requestKey];
 if(waiting){if(done){if(waiting.count>=32){done(nil,@"Media library busy");return;}[waiting addObject:[done copy]];}return;}waiting=[NSMutableArray new];if(done)[waiting addObject:[done copy]];TG39Requests[requestKey]=waiting;
 NSUInteger epoch=TG39CacheEpoch;CFTimeInterval started=CACurrentMediaTime();BOOL list=[key isEqual:@"packs"],gifs=[key isEqual:@"savedGifs"];
 void (^finished)(id,NSString *)=^(id result,NSString *error){
  // RPC callback on main; lightweight metadata extraction goes to snapshot queue.
  dispatch_async(TG38SnapshotQueue(),^{@autoreleasepool{
   NSMutableArray *rows=[NSMutableArray new];NSString *e=error;
   NSString *type=list?@"messages.allStickers":gifs?@"messages.savedGifs":@"messages.stickerSet";
   if(!e&&![result[@"_"] isEqual:type])e=@"Unexpected media library response";if(!e&&!list&&!gifs&&(![result[@"set"][@"id"] isEqual:pack[@"id"]]||[result[@"set"][@"emojis"] boolValue]||[result[@"set"][@"masks"] boolValue]))e=@"Sticker set changed or unavailable";
   if(!e){NSArray *raw=list?result[@"sets"]:gifs?result[@"gifs"]:result[@"documents"];for(NSDictionary *v in raw){
    if(![v isKindOfClass:[NSDictionary class]])continue;
    if(list){if([v[@"_"] isEqual:@"stickerSet"]&&![v[@"masks"] boolValue]&&![v[@"emojis"] boolValue]&&![v[@"archived"] boolValue]&&[v[@"id"] unsignedLongLongValue]&&v[@"access_hash"])[rows addObject:v];}
    else {NSDictionary *d=gifs?TG38PickerDocument(v):TG46PackDocument(v,result[@"set"]?:pack);if(gifs&&d){NSMutableDictionary *gif=[d mutableCopy];gif[@"tg37GIFKind"]=@"saved";gif[@"tg37Title"]=@"GIF";[rows addObject:gif];}else if(!gifs&&(TGStickerPhoto(d)||TG45AnimatedSticker(d)))[rows addObject:d];}
    if(rows.count>=(gifs?256:512))break;
   }}
   dispatch_async(dispatch_get_main_queue(),^{NSString *failure=e;if(epoch!=TG39CacheEpoch||!SlotOK(slot))failure=@"Account or library changed";NSArray *handlers=[TG39Requests[requestKey] copy];[TG39Requests removeObjectForKey:requestKey];if(!failure){if(!list&&!gifs){TG46RememberStickerDocuments(rows);TG46RememberPack(result[@"set"]?:pack,rows);}TG39Cache(slot,key,rows);}TGPerfMetric(list?@"picker_pack_list_ms":gifs?@"picker_saved_gifs_ms":@"picker_pack_docs_ms",(CACurrentMediaTime()-started)*1000);for(TG39RowsDone handler in handlers)handler(failure?nil:rows,failure);});
  }});
 };
 if(list)TGSPList(slot,finished);else if(gifs)TG26RPC(@"messages.getSavedGifs",@{@"hash":@0},slot,NO,finished);else TGSPGet(pack,slot,finished);
}
void TGStickerInstallVerified(NSDictionary *pack,NSString *slot,void (^done)(NSDictionary *,NSString *)){
    if(!SlotOK(slot)){if(done)done(nil,@"Account changed");return;}
    TGSPGet(pack,slot,^(id result,NSString *error){
        NSDictionary *set=[result isKindOfClass:[NSDictionary class]]?result[@"set"]:nil;
        if(error||![set[@"id"] unsignedLongLongValue]||!set[@"access_hash"]||[set[@"masks"] boolValue]||[set[@"emojis"] boolValue]){
            if(done)done(nil,error?:@"Unsupported or unavailable sticker pack");return;
        }
        // Even an already-installed set is verified against the authoritative list.
        void (^verify)(NSString *)=^(NSString *installError){
            if(!SlotOK(slot)){if(done)done(nil,@"Account changed");return;}
            TG38InvalidateSnapshot(slot);
            TG39Fetch(slot,@"packs",nil,^(NSArray *packs,NSString *listError){
                for(NSDictionary *row in packs){if([row[@"id"] isEqual:set[@"id"]]){if(done)done(row,nil);return;}}
                if(done)done(nil,listError?:installError?:@"Installation not confirmed in the installed pack list. Refresh before retrying.");
            });
        };
        if([set[@"installed_date"] unsignedIntValue]&&![set[@"archived"] boolValue]){verify(nil);return;}
        TGSPManage(set,YES,slot,^(id response,NSString *e){
            if(!e&&(![response isKindOfClass:[NSDictionary class]]||(![response[@"_"] isEqual:@"messages.stickerSetInstallResultSuccess"]&&![response[@"_"] isEqual:@"messages.stickerSetInstallResultArchive"])))e=@"Unexpected installation response";
            // A lost reply may still have installed the pack; never blindly resend.
            verify(e);
        });
    });
}
static void TG39WarmThumbs(NSString *slot,NSArray *rows){if(!SlotOK(slot))return;NSUInteger count=0;for(NSDictionary *doc in rows){NSDictionary *photo=TGPickerPhoto(doc);if(photo){if(++count>4)break;if(!TGPhotoCached(photo,NO))TGPhotoFetch(photo,NO,nil);}}}
void TGStickerWarmLibrary(NSString *slot){
 if(!SlotOK(slot))return;
 TG38RestoreSnapshot(slot,^{if(!SlotOK(slot)||[[UIApplication sharedApplication] applicationState]!=UIApplicationStateActive)return;
  void (^afterList)(NSArray *,NSString *)=^(NSArray *packs,NSString *error){
   if(!SlotOK(slot)||[[UIApplication sharedApplication] applicationState]!=UIApplicationStateActive)return;
   NSDictionary *first=packs.firstObject;id key=first[@"id"];
   void (^afterPack)(NSArray *,NSString *)=^(NSArray *docs,NSString *e){if(!SlotOK(slot))return;TG39WarmThumbs(slot,docs);if(!TG39Fresh(slot,@"savedGifs"))TG39Fetch(slot,@"savedGifs",nil,^(NSArray *gifs,NSString *error){TG39WarmThumbs(slot,gifs);});else TG39WarmThumbs(slot,TG39Rows(slot,@"savedGifs"));};
   if(key&&!TG39Fresh(slot,key))TG39Fetch(slot,key,first,afterPack);else afterPack(key?TG39Rows(slot,key):nil,error);
  };
  if(TG39Fresh(slot,@"packs"))afterList(TG39Rows(slot,@"packs"),nil);else TG39Fetch(slot,@"packs",nil,afterList);
 });
}
// Asset-free, scale-aware template glyphs. UIKit's SF Symbols are not available on iOS 8.
static UIImage *TG102PickerGlyph(BOOL close){
    static UIImage *searchImage,*closeImage;static dispatch_once_t once;
    dispatch_once(&once,^{
        for(NSUInteger i=0;i<2;i++){
            UIGraphicsBeginImageContextWithOptions(CGSizeMake(22,22),NO,0);
            [[UIColor blackColor] setStroke];
            UIBezierPath *path=[UIBezierPath bezierPath];path.lineWidth=1.8;path.lineCapStyle=kCGLineCapRound;
            if(i){[path moveToPoint:CGPointMake(5,5)];[path addLineToPoint:CGPointMake(17,17)];[path moveToPoint:CGPointMake(17,5)];[path addLineToPoint:CGPointMake(5,17)];}
            else{[path appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(3,3,12.5,12.5)]];[path moveToPoint:CGPointMake(14,14)];[path addLineToPoint:CGPointMake(19,19)];}
            [path stroke];UIImage *image=[UIGraphicsGetImageFromCurrentImageContext() imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];UIGraphicsEndImageContext();
            if(i)closeImage=image;else searchImage=image;
        }
    });return close?closeImage:searchImage;
}
@interface TGStickerPanel ()<UICollectionViewDataSource,UICollectionViewDelegate,UICollectionViewDelegateFlowLayout>
@property(nonatomic,strong) UICollectionView *strip,*grid;
@property(nonatomic,strong) UILabel *status,*heading;
@property(nonatomic,strong) UIButton *manageButton,*gifMore;
@property(nonatomic,strong) UITextField *tg43SearchField;
@property(nonatomic) BOOL tg101StickerSearch,tg101StickerInFlight,tg101StickerPending,tg102GIFSearchOpen;
@property(nonatomic) CGPoint tg102ReturnOffset;
@property(nonatomic) NSUInteger tg102StickerRequestGeneration;
@property(nonatomic,strong) NSDictionary *tg101ReturnPack;
@property(nonatomic,strong) NSArray *tg101ReturnDocuments;
@property(nonatomic,copy) NSString *tg101ReturnHeading;
@property(nonatomic,strong) UIView *tg44SearchRow;
@property(nonatomic,strong) UIButton *tg44SearchSubmit,*tg44Clear;
@property(nonatomic,strong) UILabel *tg44SearchStatus;
@property(nonatomic,copy) NSString *tg44DisplayedQuery;
@property(nonatomic) BOOL tg44InFlight,tg44PendingSubmit;
@property(nonatomic) NSUInteger tg44RequestGeneration;
@property(nonatomic,strong) TG38ModeControl *mode;
@property(nonatomic,strong) UIButton *stickerSearch;
@property(nonatomic,strong) UIView *topDivider;
@property(nonatomic) BOOL gifMode;
@property(nonatomic,strong) NSDictionary *gifBot;
@property(nonatomic,copy) NSString *gifQuery,*gifOffset;
@property(nonatomic,strong) NSMutableSet *gifOffsets;
@property(nonatomic,strong) NSArray *packs,*documents;
@property(nonatomic,strong) NSDictionary *pack;
@property(nonatomic,strong) NSMutableDictionary *packCache;
@property(nonatomic,strong) NSMutableArray *cacheOrder;
@property(nonatomic,strong) NSTimer *timer;
@property(nonatomic) BOOL busy,stopped;
@property(nonatomic) NSUInteger generation,inflight;
@property(nonatomic,strong) NSMutableSet *tg40PendingKeys;
@property(nonatomic,strong) NSSet *tg40VisibleKeys;
@property(nonatomic) CGFloat tg40LastY;
@property(nonatomic) NSInteger tg40Direction;
@property(nonatomic) BOOL tg40TickQueued,tg42RefRefreshing;
@property(nonatomic) CFTimeInterval tg42LastRefresh;
- (void)tick;
- (void)tg40ScheduleTick;
- (void)tg40Request:(NSDictionary *)photo key:(NSString *)key;
- (void)tg41StopGIFs;
- (void)tg41AnimateVisible:(NSArray *)paths;
- (void)tg42RefreshGIFReferences;
@property(nonatomic) CFTimeInterval tg38OpenedAt;
@property(nonatomic) BOOL tg38FirstVisible;
@property(nonatomic,copy) NSString *tg36Query;
@property(nonatomic) uint32_t tg36Next;
@property(nonatomic,strong) NSDictionary *tg36PreviewDoc;
- (void)tg36Search:(NSString *)q offset:(uint32_t)offset;
- (void)tg36SearchForm;
- (BOOL)tg102SearchOpen;
- (void)tg102ToggleSearch;
- (void)tg102UpdateSearchControls;
- (NSString *)tg101StickerQuery;
- (void)tg85CatalogMenu;
- (void)tg85Browse:(NSString *)method args:(NSDictionary *)args title:(NSString *)title;
- (void)tg85PackActions:(NSDictionary *)pack owned:(BOOL)owned featured:(BOOL)featured;
- (void)tg89InstallEmojiPack:(NSDictionary *)pack;
- (void)tg85Mutation:(NSString *)method args:(NSDictionary *)args;
- (void)tg85TextSearch:(BOOL)packs;
- (void)tg36SearchPacks;
- (void)tg46AnimatedPacks;
- (void)tg46ScanAnimated:(NSUInteger)position generation:(NSUInteger)generation;
- (void)tg36LoadLibrary:(BOOL)favorites;
- (void)tg36MoveFirst;
- (void)tg37ModeChanged;
- (void)tg37Saved;
- (void)tg37Search;
- (void)tg43SubmitSearch;
- (void)tg44SubmitTap;
- (void)tg44ClearTap;
- (void)tg44SearchFeedback:(NSString *)message;
- (BOOL)tg44FinishRPC:(NSUInteger)generation;
- (void)tg37More;
- (void)tg37GIFActions:(NSDictionary *)doc;
- (void)tg37GIFPage:(NSString *)offset;
@end
@implementation TGStickerPanel
@synthesize busy=_busy;
- (void)viewDidLoad {
    TGPerfBegin(@"sticker_open");self.tg38OpenedAt=CACurrentMediaTime();[super viewDidLoad];self.view.backgroundColor=TGThemeColor(@"surface");self.view.clipsToBounds=YES;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(tg41Resign:) name:UIApplicationWillResignActiveNotification object:nil];
    self.packCache=[NSMutableDictionary new];self.cacheOrder=[NSMutableArray new];self.tg40PendingKeys=[NSMutableSet new];self.tg40Direction=1;
    UICollectionViewFlowLayout *bar=[UICollectionViewFlowLayout new];bar.scrollDirection=UICollectionViewScrollDirectionHorizontal;bar.minimumLineSpacing=4;bar.sectionInset=UIEdgeInsetsMake(2,6,2,6);bar.itemSize=CGSizeMake(48,37);
    self.strip=[[UICollectionView alloc]initWithFrame:CGRectZero collectionViewLayout:bar];self.strip.showsHorizontalScrollIndicator=NO;
    UICollectionViewFlowLayout *flow=[UICollectionViewFlowLayout new];flow.minimumInteritemSpacing=4;flow.minimumLineSpacing=4;flow.sectionInset=UIEdgeInsetsMake(4,8,4,8);
    self.grid=[[UICollectionView alloc]initWithFrame:CGRectZero collectionViewLayout:flow];
    for(UICollectionView *v in @[self.strip,self.grid]){v.backgroundColor=TGThemeColor(@"surface");v.dataSource=self;v.delegate=self;[v registerClass:[TGStickerTile class] forCellWithReuseIdentifier:@"sticker"];[self.view addSubview:v];}
    self.heading=[UILabel new];self.heading.font=[UIFont boldSystemFontOfSize:13];self.heading.textColor=TGThemeColor(@"secondary");[self.view addSubview:self.heading];
    self.manageButton=[UIButton buttonWithType:UIButtonTypeSystem];[self.manageButton setTitle:@"Manage" forState:UIControlStateNormal];self.manageButton.tintColor=TGThemeColor(@"accent");self.manageButton.titleLabel.font=[UIFont systemFontOfSize:13];[self.manageButton addTarget:self action:@selector(manageMenu) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:self.manageButton];
    self.status=[UILabel new];self.status.textColor=TGThemeColor(@"secondary");self.status.font=[UIFont systemFontOfSize:13];self.status.textAlignment=NSTextAlignmentCenter;self.status.numberOfLines=0;self.status.userInteractionEnabled=NO;[self.view addSubview:self.status];
    UILongPressGestureRecognizer *press=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(preview:)];press.minimumPressDuration=.4;[self.grid addGestureRecognizer:press];
    self.mode=[[TG38ModeControl alloc]initWithItems:@[@"Stickers",@"GIFs"]];self.mode.selectedSegmentIndex=self.canStickers?0:1;[self.mode setEnabled:self.canStickers forSegmentAtIndex:0];[self.mode setEnabled:self.canGIFs forSegmentAtIndex:1];[self.mode addTarget:self action:@selector(tg37ModeChanged) forControlEvents:UIControlEventValueChanged];[self.view addSubview:self.mode];
    self.topDivider=[UIView new];self.topDivider.backgroundColor=TGThemeColor(@"pressed");[self.view addSubview:self.topDivider];
    self.stickerSearch=[UIButton buttonWithType:UIButtonTypeSystem];[self.stickerSearch setImage:TG102PickerGlyph(NO) forState:UIControlStateNormal];self.stickerSearch.accessibilityLabel=@"Search stickers";[self.stickerSearch addTarget:self action:@selector(tg102ToggleSearch) forControlEvents:UIControlEventTouchUpInside];self.stickerSearch.tintColor=TGThemeColor(@"accent");[self.view addSubview:self.stickerSearch];
    // An explicitly styled search row avoids the old iOS roundedRect artwork,
    // which may paint a white field behind white dark-theme input text.
    self.tg44SearchRow=[UIView new];self.tg44SearchRow.backgroundColor=TGThemeColor(@"group");self.tg44SearchRow.layer.cornerRadius=8;self.tg44SearchRow.hidden=YES;[self.view addSubview:self.tg44SearchRow];
    self.tg43SearchField=[UITextField new];self.tg43SearchField.placeholder=@"Search GIFs";self.tg43SearchField.font=[UIFont systemFontOfSize:15];self.tg43SearchField.borderStyle=UITextBorderStyleNone;TGThemeField(self.tg43SearchField);self.tg43SearchField.backgroundColor=[UIColor clearColor];self.tg43SearchField.clearButtonMode=UITextFieldViewModeNever;self.tg43SearchField.returnKeyType=UIReturnKeySearch;self.tg43SearchField.autocorrectionType=UITextAutocorrectionTypeNo;self.tg43SearchField.autocapitalizationType=UITextAutocapitalizationTypeNone;self.tg43SearchField.accessibilityLabel=@"Search GIFs";self.tg43SearchField.attributedPlaceholder=[[NSAttributedString alloc] initWithString:@"Search GIFs" attributes:@{NSForegroundColorAttributeName:TGThemeColor(@"secondary")}];self.tg43SearchField.hidden=YES;
    [self.tg43SearchField addTarget:self action:@selector(tg43SearchChanged) forControlEvents:UIControlEventEditingChanged];[self.tg43SearchField addTarget:self action:@selector(tg43SearchReturn) forControlEvents:UIControlEventEditingDidEndOnExit];[self.tg44SearchRow addSubview:self.tg43SearchField];
    self.tg44SearchSubmit=[UIButton buttonWithType:UIButtonTypeSystem];[self.tg44SearchSubmit setImage:TG102PickerGlyph(NO) forState:UIControlStateNormal];self.tg44SearchSubmit.accessibilityLabel=@"Submit search";self.tg44SearchSubmit.tintColor=TGThemeColor(@"accent");[self.tg44SearchSubmit addTarget:self action:@selector(tg44SubmitTap) forControlEvents:UIControlEventTouchUpInside];[self.tg44SearchRow addSubview:self.tg44SearchSubmit];
    self.tg44Clear=[UIButton buttonWithType:UIButtonTypeSystem];[self.tg44Clear setImage:TG102PickerGlyph(YES) forState:UIControlStateNormal];self.tg44Clear.tintColor=TGThemeColor(@"secondary");self.tg44Clear.accessibilityLabel=@"Clear GIF search";self.tg44Clear.hidden=YES;[self.tg44Clear addTarget:self action:@selector(tg44ClearTap) forControlEvents:UIControlEventTouchUpInside];[self.tg44SearchRow addSubview:self.tg44Clear];
    self.tg44SearchStatus=[UILabel new];self.tg44SearchStatus.textColor=TGThemeColor(@"secondary");self.tg44SearchStatus.font=[UIFont systemFontOfSize:12];self.tg44SearchStatus.numberOfLines=2;self.tg44SearchStatus.hidden=YES;[self.view addSubview:self.tg44SearchStatus];
    self.gifMore=[UIButton buttonWithType:UIButtonTypeSystem];self.gifMore.tintColor=TGThemeColor(@"accent");self.gifMore.titleLabel.font=[UIFont systemFontOfSize:13];[self.gifMore setTitle:@"More" forState:UIControlStateNormal];self.gifMore.accessibilityLabel=@"More GIF results";[self.gifMore addTarget:self action:@selector(tg37More) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:self.gifMore];self.gifMore.hidden=YES;
    [self tg102UpdateSearchControls];
    if([self tg37Cached:@"packs"]||(!self.canStickers&&[self tg37Cached:@"savedGifs"])){[self tg37ModeChanged];return;}self.mode.enabled=NO;self.stickerSearch.enabled=NO;self.manageButton.enabled=NO;self.gifMore.enabled=NO;self.status.text=@"Loading…";__weak TGStickerPanel *weak=self;TG38RestoreSnapshot(self.slot,^{TGStickerPanel *p=weak;if(!p||p.stopped||!SlotOK(p.slot))return;p.mode.enabled=YES;p.stickerSearch.enabled=YES;[p tg37ModeChanged];});
}
- (BOOL)tg102SearchOpen{return self.gifMode?self.tg102GIFSearchOpen:self.tg101StickerSearch;}
- (void)tg102UpdateSearchControls{
    BOOL open=[self tg102SearchOpen];
    [self.stickerSearch setImage:TG102PickerGlyph(open) forState:UIControlStateNormal];
    self.stickerSearch.accessibilityLabel=open?@"Close search":(self.gifMode?@"Search GIFs":@"Search stickers");
    self.stickerSearch.enabled=open||!self.gifMode||TGForwardWritable(self.dialog,[NSSet setWithObject:@"send_inline"]);
    self.tg44SearchRow.hidden=!open;self.tg43SearchField.hidden=!open;
    self.strip.hidden=self.gifMode||open;self.manageButton.hidden=self.gifMode;self.gifMore.hidden=!(self.gifMode&&open);
    self.tg44Clear.hidden=!open||!self.tg43SearchField.text.length;
    [self.view setNeedsLayout];
}
- (void)tg102ToggleSearch{
    if(self.stopped||!self.mode.enabled||!SlotOK(self.slot))return;
    if(self.gifMode)[self tg37Search];else [self tg36SearchForm];
}
- (void)viewDidLayoutSubviews{
 [super viewDidLayoutSubviews];CGFloat w=self.view.bounds.size.width,h=self.view.bounds.size.height;
 BOOL open=[self tg102SearchOpen],hasAction=!self.gifMode||open;
 TG102PickerSearchLayout l=TG102PickerSearchLayoutForWidth(w,hasAction);
 CGFloat top=open?90:(self.gifMode?44:85);
 self.tg44SearchRow.frame=CGRectMake(l.rowX,46,l.rowWidth,40);
 self.tg44SearchSubmit.frame=CGRectMake(0,0,l.submitWidth,40);
 self.tg43SearchField.frame=CGRectMake(l.fieldX,0,l.fieldWidth,40);
 self.tg44Clear.frame=CGRectMake(l.clearX,0,l.clearWidth,40);
 BOOL feedback=open&&self.tg44SearchStatus.text.length>0;self.tg44SearchStatus.hidden=!feedback;
 if(feedback){self.tg44SearchStatus.frame=CGRectMake(12,90,MAX(0,w-24),24);top=118;}
 CGRect f=CGRectMake(0,top,w,MAX(0,h-top));BOOL resize=fabs(self.grid.frame.size.width-w)>.5;self.grid.frame=f;
 self.mode.frame=CGRectMake(l.modeX,6,l.modeWidth,32);self.topDivider.frame=CGRectMake(0,43,w,1);
 self.strip.frame=CGRectMake(0,44,w,41);
 self.manageButton.frame=CGRectMake(l.actionX,0,l.actionWidth,44);self.gifMore.frame=self.manageButton.frame;
 self.stickerSearch.frame=CGRectMake(l.searchX,0,l.searchWidth,44);
 self.heading.hidden=l.titleWidth<80;self.heading.frame=CGRectMake(l.titleX,0,l.titleWidth,44);
 self.heading.lineBreakMode=NSLineBreakByTruncatingTail;self.status.frame=CGRectInset(f,10,8);if(resize)[self.grid.collectionViewLayout invalidateLayout];
}
- (void)dealloc{[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)tg41Resign:(NSNotification *)note{(void)note;[self tg41StopGIFs];}
- (void)didReceiveMemoryWarning{[super didReceiveMemoryWarning];[self tg41StopGIFs];TG41GIFClearMemory();[self.packCache removeAllObjects];[self.cacheOrder removeAllObjects];TGPhotoClearMemory();}
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];if(!self.stopped&&!self.timer){self.timer=[NSTimer timerWithTimeInterval:.10 target:self selector:@selector(tick) userInfo:nil repeats:YES];[[NSRunLoop mainRunLoop] addTimer:self.timer forMode:NSRunLoopCommonModes];}[self tick];}
- (void)viewWillDisappear:(BOOL)animated{[super viewWillDisappear:animated];[self tg41StopGIFs];[self.timer invalidate];self.timer=nil;}
- (void)stop{self.stopped=YES;self.tg101StickerPending=NO;self.tg44PendingSubmit=NO;[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tg43SubmitSearch) object:nil];[self.tg43SearchField resignFirstResponder];[self tg41StopGIFs];TGPhotoPrioritizePickerKeys(nil);self.generation++;[self.timer invalidate];self.timer=nil;self.selected=nil;self.closed=nil;}
- (void)close{void (^closed)(void)=[self.closed copy];[self stop];if(closed)closed();}
- (UIViewController *)host{return self.parentViewController?:self;}
- (void)alert:(NSString *)message{UIViewController *host=[self host];if(!self.view.window||host.presentedViewController)return;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Stickers" message:message preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[host presentViewController:a animated:YES completion:nil];}
- (void)setBusy:(BOOL)busy{_busy=busy;self.manageButton.enabled=!busy;self.grid.userInteractionEnabled=!busy;}
- (NSString *)tg37CacheKey:(id)key{return [NSString stringWithFormat:@"%@:%@",self.slot,key];}
- (NSArray *)tg37Cached:(id)key{return TG39Rows(self.slot,key);}
- (void)reloadPacks{
 self.tg36Query=nil;self.tg36Next=0;self.pack=nil;self.documents=nil;self.packs=nil;[self.grid reloadData];[self.strip reloadData];self.heading.text=@"Stickers";NSUInteger g=++self.generation;
 NSArray *snapshot=[self tg37Cached:@"packs"];if(snapshot){self.packs=snapshot;self.busy=NO;[self.strip reloadData];self.status.text=snapshot.count?nil:@"No installed packs";if(snapshot.count)[self openPack:snapshot.firstObject];}
 else{self.busy=YES;self.status.text=@"Loading sticker packs…";}
 if(TG39Fresh(self.slot,@"packs"))return;
 __weak TGStickerPanel *weak=self;TG39Fetch(self.slot,@"packs",nil,^(NSArray *rows,NSString *error){TGStickerPanel *p=weak;if(!p||p.stopped||p.gifMode||!SlotOK(p.slot))return;
  if(snapshot){if(p.tg101StickerSearch||p.packs!=snapshot)return;if(!error){p.packs=rows;[p.strip reloadData];if(p.pack){BOOL found=NO;for(NSDictionary *item in rows)if([item[@"id"] isEqual:p.pack[@"id"]]){found=YES;break;}if(!found&&!p.tg36Query.length){if(rows.count)[p openPack:rows.firstObject];else{p.pack=nil;[p showDocuments:@[]];}}}else if(!p.tg36Query.length&&rows.count)[p openPack:rows.firstObject];}return;}
  if(g!=p.generation)return;p.busy=NO;if(error){p.status.text=error;return;}p.packs=rows;[p.strip reloadData];p.status.text=rows.count?nil:@"No installed packs";if(rows.count)[p openPack:rows.firstObject];
 });
}
- (void)refreshVisibleStrip {
    for(NSIndexPath *path in self.strip.indexPathsForVisibleItems){
        if(path.item>=self.packs.count)continue;
        TGStickerTile *tile=(TGStickerTile *)[self.strip cellForItemAtIndexPath:path];if(!tile)continue;
        NSDictionary *pack=self.packs[path.item];NSDictionary *photo=TGPickerPhoto([self.packCache[pack[@"id"]] firstObject]);
        UIImage *image=photo?TGPhotoCached(photo,NO):nil;if(!image)image=TGPhotoPickerPlaceholder(TG38PackCover(pack));
        if(tile.picture.image!=image)tile.picture.image=image;
        NSString *title=pack[@"title"]?:@"?";NSString *kind=TG46PackKind(pack);tile.hint.text=image?nil:kind?:[title substringToIndex:MIN((NSUInteger)3,title.length)];
        tile.contentView.backgroundColor=[pack[@"id"] isEqual:self.pack[@"id"]]?TGThemeColor(@"pressed"):TGThemeColor(@"group");
    }
}
- (void)showDocuments:(NSArray *)docs{if(self.gifMode)TG43RememberGIFDocuments(docs);else TG46RememberStickerDocuments(docs);[self tg41StopGIFs];self.documents=docs;self.tg40LastY=0;self.tg40Direction=1;TGPerfCountReload();[self.grid reloadData];[self.grid setContentOffset:CGPointZero animated:NO];self.status.text=docs.count?nil:(self.gifMode?@"No GIFs found":@"No stickers in this pack");[self refreshVisibleStrip];[self tick];}
- (void)openPack:(NSDictionary *)pack{
 if(self.stopped||!pack)return;TGPerfBegin(@"sticker_pack");self.tg36Query=nil;self.tg36Next=0;self.pack=pack;NSString *kind=TG46PackKind(pack);NSString *title=pack[@"title"]?:@"Sticker pack";self.heading.text=kind?[NSString stringWithFormat:@"%@ · %@",kind,title]:title;NSUInteger g=++self.generation;NSNumber *key=pack[@"id"];if(!key)return;
 NSArray *cached=[self tg37Cached:key];if(cached){TG46RememberPack(pack,cached);NSString *cachedKind=TG46PackKind(pack);if(cachedKind)self.heading.text=[NSString stringWithFormat:@"%@ · %@",cachedKind,pack[@"title"]?:@"Sticker pack"];self.packCache[key]=cached;self.busy=NO;[self showDocuments:cached];}
 else{self.documents=nil;[self.grid reloadData];[self refreshVisibleStrip];self.busy=YES;self.status.text=@"Loading stickers…";}
 [self.cacheOrder removeObject:key];[self.cacheOrder addObject:key];while(self.cacheOrder.count>3){[self.packCache removeObjectForKey:self.cacheOrder.firstObject];[self.cacheOrder removeObjectAtIndex:0];}
 if(TG39Fresh(self.slot,key))return;
 __weak TGStickerPanel *weak=self;TG39Fetch(self.slot,key,pack,^(NSArray *docs,NSString *error){TGStickerPanel *p=weak;if(!p||p.stopped||p.gifMode||g!=p.generation||!SlotOK(p.slot))return;p.busy=NO;if(error){if(!cached)p.status.text=error;return;}p.packCache[key]=docs;NSString *kind=TG46PackKind(pack);p.heading.text=kind?[NSString stringWithFormat:@"%@ · %@",kind,pack[@"title"]?:@"Sticker pack"]:pack[@"title"]?:@"Sticker pack";if(![p.documents isEqualToArray:docs]){CGPoint offset=p.grid.contentOffset;[p showDocuments:docs];if(cached)[p.grid setContentOffset:offset animated:NO];}});
}
- (NSInteger)collectionView:(UICollectionView *)v numberOfItemsInSection:(NSInteger)section{(void)section;return v==self.strip?self.packs.count:self.documents.count;}
- (CGSize)collectionView:(UICollectionView *)v layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)path{
 (void)layout;(void)path;if(v==self.strip)return CGSizeMake(48,37);CGFloat width=v.bounds.size.width;NSUInteger cols=self.gifMode?MAX(2,MIN(4,(NSUInteger)(width/145))):MAX(4,MIN(8,(NSUInteger)(width/72)));CGFloat side=floor((width-16-(cols-1)*4)/cols);return CGSizeMake(MAX(30,side),MAX(30,self.gifMode?side*.70:side));
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)v cellForItemAtIndexPath:(NSIndexPath *)path{
 TGStickerTile *c=[v dequeueReusableCellWithReuseIdentifier:@"sticker" forIndexPath:path];[c tg41StopAnimation];c.hint.textColor=TGThemeColor(@"secondary");c.backgroundColor=[UIColor clearColor];c.requestToken++;c.loading=NO;c.previewOnly=NO;c.failures=0;c.hint.numberOfLines=2;c.hint.font=[UIFont systemFontOfSize:11];c.contentView.layer.cornerRadius=8;c.contentView.clipsToBounds=YES;c.picture.contentMode=UIViewContentModeScaleAspectFit;c.picture.frame=CGRectInset(c.contentView.bounds,6,6);
 if(v==self.strip){NSDictionary *pack=self.packs[path.item];NSDictionary *first=[self.packCache[pack[@"id"]] firstObject];NSDictionary *photo=TGPickerPhoto(first);c.identity=nil;c.picture.image=photo?TGPhotoCached(photo,NO):nil;if(!c.picture.image)c.picture.image=TGPhotoPickerPlaceholder(TG38PackCover(pack));NSString *title=pack[@"title"]?:@"?";c.hint.text=c.picture.image?nil:TG46PackKind(pack)?:[title substringToIndex:MIN((NSUInteger)3,title.length)];c.hint.font=[UIFont boldSystemFontOfSize:12];c.contentView.backgroundColor=[pack[@"id"] isEqual:self.pack[@"id"]]?TGThemeColor(@"pressed"):TGThemeColor(@"group");c.accessibilityLabel=TG46PackKind(pack)?[NSString stringWithFormat:@"%@, %@",title,TG46PackKind(pack)]:title;return c;}
 NSDictionary *photo=TGPickerPhoto(self.documents[path.item]);c.identity=TGPhotoKey(photo,NO);c.picture.image=TGPhotoCached(photo,NO);if(!c.picture.image){c.picture.image=TGPhotoPickerPlaceholder(photo);c.previewOnly=c.picture.image!=nil;}
 c.contentView.backgroundColor=self.gifMode||!c.picture.image?TGThemeColor(@"group"):[UIColor clearColor];if(self.gifMode){c.picture.frame=c.contentView.bounds;c.picture.contentMode=UIViewContentModeScaleAspectFill;}
 if(c.picture.image&&!self.tg38FirstVisible){self.tg38FirstVisible=YES;TGPerfMetric(@"picker_first_preview_ms",(CACurrentMediaTime()-self.tg38OpenedAt)*1000);}NSString *kind=TG46StickerKind(self.documents[path.item]);c.hint.text=c.picture.image?nil:(kind?@"Loading animation…":(photo?@"":@"No preview"));c.accessibilityLabel=self.gifMode?@"GIF":@"Sticker";return c;
}
// On reuse a completion may belong to a different cell. Paint by current media identity.
- (void)tg40Paint:(TGStickerTile *)tile image:(UIImage *)image{
    if(!image||tile.tg41AnimationKey)return;
    if(!self.tg38FirstVisible){self.tg38FirstVisible=YES;TGPerfMetric(@"picker_first_preview_ms",(CACurrentMediaTime()-self.tg38OpenedAt)*1000);}
    tile.picture.image=image;tile.previewOnly=NO;tile.failures=0;tile.hint.text=nil;
    tile.contentView.backgroundColor=self.gifMode?TGThemeColor(@"group"):[UIColor clearColor];
}
- (void)tg40ScheduleTick{
    if(self.tg40TickQueued||self.stopped)return;self.tg40TickQueued=YES;
    __weak TGStickerPanel *weak=self;
    dispatch_async(dispatch_get_main_queue(),^{TGStickerPanel *p=weak;if(p){p.tg40TickQueued=NO;[p tick];}});
}
- (void)tg40Request:(NSDictionary *)photo key:(NSString *)key{
    if(!key||[self.tg40PendingKeys containsObject:key]||self.inflight>=12)return;
    [self.tg40PendingKeys addObject:key];self.inflight++;
    __weak TGStickerPanel *weakSelf=self;
    BOOL accepted=TGPhotoFetch(photo,NO,^(UIImage *image,NSString *error){
        TGStickerPanel *p=weakSelf;if(!p)return;
        [p.tg40PendingKeys removeObject:key];if(p.inflight)p.inflight--;
        if(p.stopped||!SlotOK(p.slot))return;
        if(!p.gifMode&&p.pack&&error.length&&[error rangeOfString:@"FILE_REFERENCE_"].location!=NSNotFound)[p tg42RefreshGIFReferences];
        for(NSIndexPath *path in p.grid.indexPathsForVisibleItems){
            if(path.item>=p.documents.count)continue;
            TGStickerTile *t=(TGStickerTile *)[p.grid cellForItemAtIndexPath:path];
            if(!t||![t.identity isEqual:key])continue;
            if(image)[p tg40Paint:t image:image];else{t.failures++;t.hint.text=t.failures>=2?@"Retry":nil;}
            if(image&&path.item==0&&!p.gifMode)[p refreshVisibleStrip];
        }
        [p tg40ScheduleTick];
    });
    if(!accepted){[self.tg40PendingKeys removeObject:key];if(self.inflight)self.inflight--;}
}
- (void)tg41StopGIFs{
    TG41GIFSetWanted(nil);for(TGStickerTile *tile in self.grid.visibleCells)[tile tg41StopAnimation];
}
- (void)collectionView:(UICollectionView *)v didEndDisplayingCell:(UICollectionViewCell *)cell forItemAtIndexPath:(NSIndexPath *)path{
    (void)path;if(v==self.grid&&[cell isKindOfClass:[TGStickerTile class]])[(TGStickerTile *)cell tg41StopAnimation];
}
- (void)tg42RefreshGIFReferences{
    if(self.tg42RefRefreshing||CACurrentMediaTime()-self.tg42LastRefresh<15||!SlotOK(self.slot))return;
    self.tg42RefRefreshing=YES;self.tg42LastRefresh=CACurrentMediaTime();NSUInteger g=self.generation;__weak TGStickerPanel *weak=self;
    BOOL gifMode=self.gifMode;id library=gifMode?@"savedGifs":self.pack[@"id"];if(!library){self.tg42RefRefreshing=NO;return;}TG39Fetch(self.slot,library,gifMode?nil:self.pack,^(NSArray *fresh,NSString *error){
        TGStickerPanel *p=weak;if(!p)return;p.tg42RefRefreshing=NO;
        if(p.stopped||p.gifMode!=gifMode||p.generation!=g||!SlotOK(p.slot)||error)return;
        NSMutableDictionary *byID=[NSMutableDictionary new];for(NSDictionary *d in fresh)if(d[@"id"])byID[d[@"id"]]=d;
        NSMutableArray *rows=[p.documents mutableCopy];BOOL changed=NO;
        for(NSUInteger i=0;i<rows.count;i++){
            NSDictionary *old=rows[i],*updated=old[@"id"]?byID[old[@"id"]]:nil;
            if((gifMode&&![old[@"tg37GIFKind"] isEqual:@"saved"])||!updated||[updated[@"file_reference"] isEqual:old[@"file_reference"]])continue;
            NSString *key=TG41GIFKey(old,p.slot);if(key)TG42GIFRetryReference(key);rows[i]=updated;changed=YES;
        }
        if(changed){p.documents=rows;if(!gifMode){p.packCache[library]=rows;for(TGStickerTile *tile in p.grid.visibleCells)tile.failures=0;}[p tg40ScheduleTick];}
    });
}
- (void)tg41AnimateVisible:(NSArray *)paths{
    BOOL play=(self.gifMode?TG43GIFAutoplayEnabled():TG45StickerAutoplay())&&TGThemeMotion()&&!UIAccessibilityIsReduceMotionEnabled();if(self.gifMode&&!play){[self tg41StopGIFs];return;}
    NSMutableSet *keys=[NSMutableSet new];NSMutableArray *jobs=[NSMutableArray new];
    for(NSIndexPath *path in paths){
        if(path.item>=self.documents.count)continue;
        TGStickerTile *tile=(TGStickerTile *)[self.grid cellForItemAtIndexPath:path];if(!tile)continue;
        NSDictionary *doc=self.documents[path.item];if(!self.gifMode&&!TG45AnimatedSticker(doc))continue;if(!self.gifMode&&keys.count>=8){[tile tg41StopAnimation];continue;}NSString *key=TG41GIFKey(doc,self.slot);
        if(!key){[tile tg41StopAnimation];tile.hint.text=@"Preview only";continue;}
        [keys addObject:key];NSDictionary *animation=TG41GIFCached(key);NSString *failure=TG42GIFFailure(key);if([animation[@"tg61Incomplete"] boolValue])[jobs addObject:doc];
        if(!animation&&[failure isEqual:@"reference"]&&([doc[@"tg37GIFKind"] isEqual:@"saved"]||(!self.gifMode&&self.pack)))[self tg42RefreshGIFReferences];
        if([animation[@"tg56Total"] unsignedIntegerValue]){
            if(![tile.tg41AnimationKey isEqual:key])[tile tg41StopAnimation];
            tile.tg41AnimationKey=key;tile.tg55FrameStage=[animation[@"tg55Stage"] unsignedIntegerValue];tile.hint.text=nil;tile.previewOnly=NO;
            TG56PresentPlayback(tile.picture,key,animation,play);
        }else if(animation){
            if(![tile.tg41AnimationKey isEqual:key]||tile.tg55FrameStage!=[animation[@"tg55Stage"] unsignedIntegerValue]){
                [tile tg41StopAnimation];NSArray *frames=animation[@"frames"];tile.picture.image=animation[@"poster"]?:frames.firstObject;tile.picture.animationImages=frames;tile.picture.animationDuration=[animation[@"duration"] doubleValue];tile.picture.animationRepeatCount=0;tile.tg41AnimationKey=key;tile.tg55FrameStage=[animation[@"tg55Stage"] unsignedIntegerValue];tile.hint.text=nil;tile.previewOnly=NO;if(play&&frames.count>1)[tile.picture startAnimating];
            }
        if(!play)[tile.picture stopAnimating];else if(tile.picture.animationImages.count>1&&!tile.picture.isAnimating)[tile.picture startAnimating];
        }else if(![tile.tg41AnimationKey isEqual:key]||([key hasSuffix:@".tgs"]&&!TG56PlaybackActive(tile.picture))){[tile tg41StopAnimation];if(failure)tile.hint.text=[failure isEqual:@"reference"]?@"Refreshing…":[failure isEqual:@"decode"]?@"Preview unavailable":@"Preview · retrying";[jobs addObject:doc];}
    }
    TG41GIFSetWanted(keys);
    __weak TGStickerPanel *weak=self;
    for(NSDictionary *doc in jobs)TG41GIFRequest(doc,self.slot,^(NSDictionary *animation){(void)animation;[weak tg40ScheduleTick];});
}
- (void)tick{
    if(self.stopped)return;
    if(!SlotOK(self.slot)){[self close];return;}
    if(self.busy||!self.view.window||[self host].presentedViewController||[[UIApplication sharedApplication] applicationState]!=UIApplicationStateActive){[self tg41StopGIFs];return;}
    NSArray *visible=[self.grid.indexPathsForVisibleItems sortedArrayUsingSelector:@selector(compare:)];
    if(!visible.count){[self tg41StopGIFs];return;}
    [self tg41AnimateVisible:visible];
    NSMutableSet *keys=[NSMutableSet new];NSMutableArray *jobs=[NSMutableArray new];
    for(NSIndexPath *path in visible){
        if(path.item>=self.documents.count)continue;
        TGStickerTile *tile=(TGStickerTile *)[self.grid cellForItemAtIndexPath:path];if(!tile)continue;
        if(tile.picture.image&&!tile.previewOnly)continue;
        if((self.gifMode||TG45AnimatedSticker(self.documents[path.item]))&&tile.previewOnly){NSString *gifKey=TG41GIFKey(self.documents[path.item],self.slot);if(gifKey&&(self.gifMode?TG43GIFAutoplayEnabled():TG45StickerAutoplay())&&TGThemeMotion()&&!UIAccessibilityIsReduceMotionEnabled()&&!TG42GIFFailure(gifKey))continue;}
        NSDictionary *photo=TGPickerPhoto(self.documents[path.item]);NSString *key=TGPhotoKey(photo,NO);
        if(!key||![tile.identity isEqual:key])continue;
        UIImage *cached=TGPhotoCached(photo,NO);if(cached){[self tg40Paint:tile image:cached];continue;}
        if(tile.failures>=2)continue;
        [keys addObject:key];[jobs addObject:@{@"photo":photo,@"key":key}];
    }
    if(![keys isEqual:self.tg40VisibleKeys]){self.tg40VisibleKeys=keys;TGPhotoPrioritizePickerKeys(keys);TGPerfMetric(@"picker_visible_missing",keys.count);}
    for(NSDictionary *job in jobs){if(self.inflight>=12)break;[self tg40Request:job[@"photo"] key:job[@"key"]];}
    // Reserve four slots for newly visible tiles; speculative work never fills the queue.
    if(!TG40AllowLookahead(self.inflight)||TG42GIFHasWork())return;
    CGRect bounds=self.grid.bounds;if(bounds.size.height<=0)return;
    CGFloat y=bounds.origin.y;if(fabs(y-self.tg40LastY)>1){self.tg40Direction=y>self.tg40LastY?1:-1;self.tg40LastY=y;}
    TG40Range range=TG40Lookahead(y,bounds.size.height,self.tg40Direction);
    CGRect rect=CGRectMake(bounds.origin.x,range.start,bounds.size.width,range.end-range.start);
    NSArray *attrs=[[self.grid.collectionViewLayout layoutAttributesForElementsInRect:rect] sortedArrayUsingComparator:^NSComparisonResult(UICollectionViewLayoutAttributes *a,UICollectionViewLayoutAttributes *b){
        double da=TG40Distance(CGRectGetMidY(a.frame),y,bounds.size.height,self.tg40Direction),db=TG40Distance(CGRectGetMidY(b.frame),y,bounds.size.height,self.tg40Direction);
        return da<db?NSOrderedAscending:(da>db?NSOrderedDescending:NSOrderedSame);
    }];
    NSUInteger started=0;
    for(UICollectionViewLayoutAttributes *a in attrs){
        if(!TG40AllowLookahead(self.inflight)||started>=4)break;
        NSIndexPath *path=a.indexPath;if(a.representedElementCategory!=UICollectionElementCategoryCell||path.item>=self.documents.count||CGRectIntersectsRect(a.frame,bounds))continue;
        NSDictionary *photo=TGPickerPhoto(self.documents[path.item]);NSString *key=TGPhotoKey(photo,NO);
        if(!key||[self.tg40PendingKeys containsObject:key]||TGPhotoCached(photo,NO))continue;
        NSUInteger before=self.inflight;[self tg40Request:photo key:key];if(self.inflight>before)started++;
    }
    if(started)TGPerfMetric(@"picker_lookahead_count",started);
}
- (void)collectionView:(UICollectionView *)v didSelectItemAtIndexPath:(NSIndexPath *)path{if(self.stopped||self.busy||!SlotOK(self.slot))return;if(v==self.strip){if(path.item<self.packs.count)[self openPack:self.packs[path.item]];return;}if(path.item>=self.documents.count)return;if(self.gifMode&&self.gifQuery.length&&![self.tg44DisplayedQuery isEqual:self.gifQuery])return;NSDictionary *doc=self.documents[path.item];TGStickerTile *tile=(TGStickerTile *)[self.grid cellForItemAtIndexPath:path];if(tile.failures>=2&&tile.previewOnly&&!TG45AnimatedSticker(doc)){tile.failures=0;[self tick];return;}if(!self.gifMode&&!TG45AnimatedSticker(doc)&&!tile.picture.image&&!TGPhotoCached(TGPickerPhoto(doc),NO)){tile.failures=0;[self tick];return;}id key=self.gifMode&&[doc[@"tg37GIFKind"] isEqual:@"saved"]?@"savedGifs":(!self.gifMode?self.pack[@"id"]:nil);if(key&&!TG39Fresh(self.slot,key)){NSUInteger g=self.generation;self.busy=YES;__weak TGStickerPanel *weak=self;TG39Fetch(self.slot,key,self.pack,^(NSArray *rows,NSString *e){TGStickerPanel *p=weak;if(!p||p.stopped||g!=p.generation||!SlotOK(p.slot))return;p.busy=NO;for(NSDictionary *fresh in rows)if([fresh[@"id"] isEqual:doc[@"id"]]){void (^chosen)(NSDictionary *)=[p.selected copy];[p close];if(chosen)chosen(fresh);return;}[p alert:e?:@"Item no longer available"];});return;}void (^chosen)(NSDictionary *)=[self.selected copy];[self close];if(chosen)chosen(doc);}
- (void)preview:(UILongPressGestureRecognizer *)press{if(press.state!=UIGestureRecognizerStateBegan||self.busy)return;NSIndexPath *path=[self.grid indexPathForItemAtPoint:[press locationInView:self.grid]];if(!path||path.item>=self.documents.count)return;if(self.gifMode){if(!self.gifQuery.length||[self.tg44DisplayedQuery isEqual:self.gifQuery])[self tg37GIFActions:self.documents[path.item]];return;}TGStickerTile *tile=(TGStickerTile *)[self.grid cellForItemAtIndexPath:path];if(!tile.picture.image)return;UIViewController *host=[self host];if(host.presentedViewController)return;UIViewController *preview=[UIViewController new];preview.modalPresentationStyle=UIModalPresentationFormSheet;preview.preferredContentSize=CGSizeMake(320,404);self.tg36PreviewDoc=self.documents[path.item];preview.view.backgroundColor=TGThemeColor(@"surface");UIImageView *iv=[[UIImageView alloc]initWithFrame:CGRectMake(12,12,296,296)];iv.contentMode=UIViewContentModeScaleAspectFit;iv.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;iv.image=tile.picture.image;NSDictionary *tg56Preview=TG41GIFCached(TG41GIFKey(self.tg36PreviewDoc,self.slot));NSArray *tg56Frames=([tg56Preview[@"tg55Stage"] intValue]==3&&[tg56Preview[@"tg56Total"] unsignedIntegerValue])?tg56Preview[@"frames"]:tile.picture.animationImages;
    if(TG45AnimatedSticker(self.tg36PreviewDoc)&&tg56Frames.count>1){iv.animationImages=tg56Frames;iv.animationDuration=[tg56Preview[@"tg56Total"] unsignedIntegerValue]?[tg56Preview[@"duration"] doubleValue]:tile.picture.animationDuration;iv.animationRepeatCount=0;[iv startAnimating];}[preview.view addSubview:iv];UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];close.frame=CGRectMake(0,310,320,44);close.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleTopMargin;[close setTitle:@"Close" forState:UIControlStateNormal];[close addTarget:self action:@selector(closePreview) forControlEvents:UIControlEventTouchUpInside];[preview.view addSubview:close];for(NSNumber *remove in @[@NO,@YES]){UIButton *fav=[UIButton buttonWithType:UIButtonTypeSystem];fav.frame=CGRectMake(remove.boolValue?160:0,354,160,44);fav.tag=remove.boolValue?1:0;[fav setTitle:remove.boolValue?@"Unfavorite":@"Favorite" forState:UIControlStateNormal];[fav addTarget:self action:@selector(tg36Favorite:) forControlEvents:UIControlEventTouchUpInside];[preview.view addSubview:fav];}[host presentViewController:preview animated:TGThemeMotion() completion:nil];NSDictionary *full=TGStickerPhoto(self.documents[path.item]);__weak UIImageView *weakImage=iv;TGPhotoFetch(full,NO,^(UIImage *image,NSString *error){(void)error;if(image&&!weakImage.animationImages.count)weakImage.image=image;});}
- (void)closePreview{self.tg36PreviewDoc=nil;[[self host] dismissViewControllerAnimated:TGThemeMotion() completion:nil];}
- (void)manageMenu{if(self.busy)return;if(self.tg101StickerSearch){if(self.tg36Next)[self tg36Search:self.tg36Query offset:self.tg36Next];return;}UIViewController *host=[self host];if(host.presentedViewController)return;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Sticker packs" message:nil preferredStyle:UIAlertControllerStyleAlert];__weak TGStickerPanel *weak=self;
[a addAction:[UIAlertAction actionWithTitle:@"Animated packs (WebM / TGS)" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[weak tg46AnimatedPacks];});}]];
[a addAction:[UIAlertAction actionWithTitle:@"Search packs" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){dispatch_async(dispatch_get_main_queue(),^{[weak tg36SearchPacks];});}]];
[a addAction:[UIAlertAction actionWithTitle:@"Sticker library" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[weak tg85CatalogMenu];});}]];
[a addAction:[UIAlertAction actionWithTitle:@"Recent stickers" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[weak tg36LoadLibrary:NO];}]];
[a addAction:[UIAlertAction actionWithTitle:@"Favorite stickers" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[weak tg36LoadLibrary:YES];}]];
if(self.pack&&self.packs.count>1)[a addAction:[UIAlertAction actionWithTitle:@"Move current pack first" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[weak tg36MoveFirst];}]];
[a addAction:[UIAlertAction actionWithTitle:@"Add pack" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){dispatch_async(dispatch_get_main_queue(),^{[weak addPack];});}]];if(self.pack)[a addAction:[UIAlertAction actionWithTitle:@"Remove current pack" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){dispatch_async(dispatch_get_main_queue(),^{[weak removePack];});}]];[a addAction:[UIAlertAction actionWithTitle:@"Refresh" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){TG38InvalidateSnapshot(weak.slot);[weak.packCache removeAllObjects];[weak.cacheOrder removeAllObjects];[weak reloadPacks];}]];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[host presentViewController:a animated:YES completion:nil];}
- (void)tg46AnimatedPacks{
    if(self.stopped||self.busy||!SlotOK(self.slot))return;UIViewController *host=[self host];if(host.presentedViewController)return;
    NSMutableArray *packs=[NSMutableArray new];for(NSDictionary *pack in self.packs)if(TG46PackKind(pack))[packs addObject:pack];
    BOOL more=NO;for(NSDictionary *pack in self.packs)if(!TG46PackType(pack)){more=YES;break;}
    if(!packs.count){if(more){self.busy=YES;self.heading.text=@"Finding animated packs…";[self tg46ScanAnimated:0 generation:++self.generation];}else [self alert:@"No installed WebM or TGS packs. Use Manage → Search packs or Add pack to install one."];return;}
    UIAlertController *list=[UIAlertController alertControllerWithTitle:@"Animated packs" message:nil preferredStyle:UIAlertControllerStyleActionSheet];__weak TGStickerPanel *weak=self;
    for(NSDictionary *pack in packs)[list addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@ · %@",TG46PackKind(pack),pack[@"title"]?:@"Sticker pack"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGStickerPanel *p=weak;if(!p||p.stopped)return;[p openPack:pack];NSUInteger i=[p.packs indexOfObject:pack];if(i!=NSNotFound)[p.strip scrollToItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0] atScrollPosition:UICollectionViewScrollPositionCenteredHorizontally animated:NO];}]];
    if(more)[list addAction:[UIAlertAction actionWithTitle:@"Find more animated packs" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){(void)a;TGStickerPanel *p=weak;if(p&&!p.stopped&&!p.busy){p.busy=YES;p.heading.text=@"Finding animated packs…";[p tg46ScanAnimated:0 generation:++p.generation];}}]];
    [list addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];if(list.popoverPresentationController){list.popoverPresentationController.sourceView=self.manageButton;list.popoverPresentationController.sourceRect=self.manageButton.bounds;}[host presentViewController:list animated:YES completion:nil];
}
- (void)tg46ScanAnimated:(NSUInteger)position generation:(NSUInteger)generation{
    if(self.stopped||self.gifMode||generation!=self.generation||!SlotOK(self.slot))return;
    while(position<self.packs.count&&TG46PackType(self.packs[position]))position++;
    if(position>=self.packs.count){self.busy=NO;self.status.text=nil;self.heading.text=self.pack[@"title"]?:@"Stickers";[self alert:@"No further animated packs found."];return;}
    NSDictionary *pack=self.packs[position];self.status.text=[NSString stringWithFormat:@"Checking pack %lu of %lu…",(unsigned long)(position+1),(unsigned long)self.packs.count];__weak TGStickerPanel *weak=self;
    TG39Fetch(self.slot,pack[@"id"],pack,^(NSArray *docs,NSString *error){
        TGStickerPanel *p=weak;if(!p||p.stopped||generation!=p.generation||!SlotOK(p.slot))return;
        if(error){p.busy=NO;p.status.text=nil;[p alert:error];return;}
        if(TG46PackKind(pack)){p.busy=NO;p.status.text=nil;[p openPack:pack];NSUInteger i=[p.packs indexOfObject:pack];if(i!=NSNotFound)[p.strip scrollToItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0] atScrollPosition:UICollectionViewScrollPositionCenteredHorizontally animated:NO];return;}
        [p tg46ScanAnimated:position+1 generation:generation];
    });
}
- (void)addPack{if(self.busy)return;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Add sticker pack" message:@"Enter its short name or t.me/addstickers/ link." preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"Pack short name";f.autocorrectionType=UITextAutocorrectionTypeNo;f.autocapitalizationType=UITextAutocapitalizationTypeNone;}];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];__weak TGStickerPanel *weak=self;__weak UIAlertController *weakAlert=a;[a addAction:[UIAlertAction actionWithTitle:@"Add" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){(void)action;NSString *name=[weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];for(NSString *prefix in @[@"https://t.me/addstickers/",@"http://t.me/addstickers/",@"t.me/addstickers/"])if([name hasPrefix:prefix]){name=[name substringFromIndex:prefix.length];break;}TGStickerPanel *p=weak;if(!name.length||name.length>64||[name rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_"] invertedSet]].location!=NSNotFound){dispatch_async(dispatch_get_main_queue(),^{[p alert:@"Invalid pack short name"];});return;}[p manage:@{@"shortLookup":name} install:YES];}]];[[self host] presentViewController:a animated:YES completion:nil];}
- (void)removePack{if(self.busy||!self.pack)return;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Remove pack?" message:self.pack[@"title"] preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];__weak TGStickerPanel *weak=self;[a addAction:[UIAlertAction actionWithTitle:@"Remove" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){(void)action;[weak manage:weak.pack install:NO];}]];[[self host] presentViewController:a animated:YES completion:nil];}
- (void)manage:(NSDictionary *)pack install:(BOOL)install{
    if(self.busy||!SlotOK(self.slot))return;
    self.busy=YES;self.status.text=install?@"Installing pack…":@"Removing pack…";self.mode.enabled=NO;NSUInteger g=++self.generation;__weak TGStickerPanel *weak=self;
    if(install){
        TGStickerInstallVerified(pack,self.slot,^(NSDictionary *installed,NSString *error){
            TGStickerPanel *p=weak;if(!p||p.stopped||g!=p.generation||!SlotOK(p.slot))return;
            p.mode.enabled=YES;p.busy=NO;
            if(error||!installed){p.status.text=error?:@"Installation not confirmed";[p alert:p.status.text];return;}
            [p.packCache removeAllObjects];[p.cacheOrder removeAllObjects];p.packs=[p tg37Cached:@"packs"];[p.strip reloadData];
            [p openPack:installed];NSUInteger index=[p.packs indexOfObject:installed];
            if(index!=NSNotFound&&index<p.packs.count)[p.strip scrollToItemAtIndexPath:[NSIndexPath indexPathForItem:index inSection:0] atScrollPosition:UICollectionViewScrollPositionCenteredHorizontally animated:NO];
        });return;
    }
    TGSPManage(pack,NO,self.slot,^(id result,NSString *error){
        if(!error&&[result boolValue])TG38InvalidateSnapshot(weak.slot);
        TGStickerPanel *p=weak;if(!p||p.stopped||g!=p.generation||!SlotOK(p.slot))return;p.mode.enabled=YES;p.busy=NO;
        if(error||![result boolValue]){p.status.text=error?:@"Server did not confirm removal";[p alert:p.status.text];return;}
        [p.packCache removeAllObjects];[p.cacheOrder removeAllObjects];[p reloadPacks];
    });
}
- (void)tg36Results:(NSArray *)raw append:(BOOL)append {
 NSMutableArray *docs=append?[self.documents mutableCopy]:[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];for(NSDictionary *d in docs)if(d[@"id"])[seen addObject:d[@"id"]];
 for(NSDictionary *v in raw){NSDictionary *d=TG38PickerDocument(v);if((!TGStickerPhoto(d)&&!TG45AnimatedSticker(d))||[seen containsObject:d[@"id"]])continue;[docs addObject:d];[seen addObject:d[@"id"]];if(docs.count>=512)break;}
 CGPoint old=self.grid.contentOffset;[self showDocuments:docs];if(append)[self.grid setContentOffset:old animated:NO];
}
// Layer 225 catalog browsing; do not overwrite installed-pack snapshots.
- (void)tg85CatalogMenu {
 UIViewController *h=[self host];if(self.stopped||self.busy||!SlotOK(self.slot)||h.presentedViewController)return;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Sticker library" message:nil preferredStyle:UIAlertControllerStyleAlert];__weak TGStickerPanel *w=self;
 NSArray *entries=@[@[@"Featured",@"messages.getFeaturedStickers",@{@"hash":@0}],@[@"Older featured",@"messages.getOldFeaturedStickers",@{@"offset":@0,@"limit":@20,@"hash":@0}],@[@"Archived",@"messages.getArchivedStickers",@{@"offset_id":@0,@"limit":@20}],@[@"My sticker packs",@"messages.getMyStickers",@{@"offset_id":@0,@"limit":@20}]];
 for(NSArray *entry in entries)[a addAction:[UIAlertAction actionWithTitle:entry[0] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[w tg85Browse:entry[1] args:entry[2] title:entry[0]];}]];
 [a addAction:[UIAlertAction actionWithTitle:@"Find by emoji" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[w tg85TextSearch:NO];});}]];
 [a addAction:[UIAlertAction actionWithTitle:@"Search emoji packs" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[w tg85TextSearch:YES];});}]];
 [a addAction:[UIAlertAction actionWithTitle:@"Clear recent stickers" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TGStickerPanel *p=w;if(!p||p.stopped||!SlotOK(p.slot))return;UIAlertController *c=[UIAlertController alertControllerWithTitle:@"Clear recent stickers?" message:@"Favorites and installed packs will remain." preferredStyle:UIAlertControllerStyleAlert];[c addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[c addAction:[UIAlertAction actionWithTitle:@"Clear" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *z){[w tg85Mutation:@"messages.clearRecentStickers" args:@{}];}]];[[p host] presentViewController:c animated:YES completion:nil];});}]];
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[h presentViewController:a animated:YES completion:nil];
}
- (void)tg85TextSearch:(BOOL)packs {
 UIViewController *h=[self host];if(self.stopped||!SlotOK(self.slot)||h.presentedViewController)return;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:packs?@"Search emoji packs":@"Find stickers by emoji" message:nil preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=packs?@"Pack name":@"Emoji";}];__weak UIAlertController *wa=a;__weak TGStickerPanel *w=self;
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 [a addAction:[UIAlertAction actionWithTitle:@"Search" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *q=[wa.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];if(!q.length||[q lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>256)return;[w tg85Browse:packs?@"messages.searchEmojiStickerSets":@"messages.getStickers" args:packs?@{@"q":q,@"hash":@0}:@{@"emoticon":q,@"hash":@0} title:@"Search results"];}]];[h presentViewController:a animated:YES completion:nil];
}
- (void)tg85Browse:(NSString *)method args:(NSDictionary *)args title:(NSString *)title {
 if(self.stopped||self.busy||!SlotOK(self.slot))return;self.busy=YES;NSUInteger g=++self.generation;__weak TGStickerPanel *w=self;
 TG26RPC(method,args,self.slot,NO,^(id r,NSString *e){TGStickerPanel *p=w;if(!p||p.stopped||g!=p.generation||!SlotOK(p.slot))return;p.busy=NO;if(e){[p alert:e];return;}if(![r isKindOfClass:[NSDictionary class]]){[p alert:@"Invalid library response"];return;}
 if([method isEqual:@"messages.getStickers"]){p.pack=nil;p.tg36Query=nil;p.tg36Next=0;p.heading.text=title;[p tg36Results:r[@"stickers"] append:NO];return;}
 NSArray *rows=r[@"sets"];if(![rows isKindOfClass:[NSArray class]]){[p alert:@"No packs found"];return;}NSMutableArray *valid=[NSMutableArray new];for(id row in rows){if(![row isKindOfClass:[NSDictionary class]])continue;NSDictionary *pack=[row[@"set"] isKindOfClass:[NSDictionary class]]?row[@"set"]:row;if([pack[@"id"] unsignedLongLongValue]&&pack[@"access_hash"])[valid addObject:pack];}
 if(!valid.count){[p alert:@"No packs found"];return;}
 // Present once the previous alert has dismissed, even for a cached response.
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TGStickerPanel *s=w;if(!s||s.stopped||g!=s.generation||!SlotOK(s.slot)||[s host].presentedViewController)return;
 UIAlertController *list=[UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleAlert];NSUInteger count=0;
 for(NSDictionary *pack in valid){[list addAction:[UIAlertAction actionWithTitle:pack[@"title"]?:@"Sticker pack" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[w tg85PackActions:pack owned:[method isEqual:@"messages.getMyStickers"] featured:[method isEqual:@"messages.getFeaturedStickers"]||[method isEqual:@"messages.getOldFeaturedStickers"]];});}]];if(++count==20)break;}
 NSMutableDictionary *next=[args mutableCopy];BOOL page=NO;
 if(count==20&&([method isEqual:@"messages.getArchivedStickers"]||[method isEqual:@"messages.getMyStickers"])){id last=valid[count-1][@"id"];if(![last isEqual:args[@"offset_id"]]){next[@"offset_id"]=last;page=YES;}}
 if(count==20&&[method isEqual:@"messages.getOldFeaturedStickers"]&&[args[@"offset"] intValue]<INT32_MAX-20){next[@"offset"]=@([args[@"offset"] intValue]+20);page=YES;}
 if(count==20&&[method isEqual:@"messages.getFeaturedStickers"]){page=YES;next=[@{@"offset":@20,@"limit":@20,@"hash":@0} mutableCopy];}
 if(page)[list addAction:[UIAlertAction actionWithTitle:@"Next page" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[w tg85Browse:[method isEqual:@"messages.getFeaturedStickers"]?@"messages.getOldFeaturedStickers":method args:next title:title];}]];
 [list addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[[s host] presentViewController:list animated:YES completion:nil];});});
}
- (void)tg85PackActions:(NSDictionary *)pack owned:(BOOL)owned featured:(BOOL)featured {
 UIViewController *h=[self host];if(self.stopped||!SlotOK(self.slot)||h.presentedViewController)return;__weak TGStickerPanel *w=self;
 NSDictionary *set=@{@"_":@"inputStickerSetID",@"id":pack[@"id"],@"access_hash":pack[@"access_hash"]};
 UIAlertController *a=[UIAlertController alertControllerWithTitle:pack[@"title"]?:@"Sticker pack" message:nil preferredStyle:UIAlertControllerStyleAlert];
 if(![pack[@"masks"] boolValue]&&![pack[@"emojis"] boolValue])[a addAction:[UIAlertAction actionWithTitle:@"Install pack" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[w manage:pack install:YES];}]];
 if([pack[@"emojis"] boolValue]&&(![pack[@"installed_date"] intValue]||[pack[@"archived"] boolValue]))[a addAction:[UIAlertAction actionWithTitle:@"Install emoji pack" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[w tg89InstallEmojiPack:pack];}]];
 if([pack[@"archived"] boolValue]||[pack[@"installed_date"] intValue]){BOOL restore=[pack[@"archived"] boolValue];[a addAction:[UIAlertAction actionWithTitle:restore?@"Restore pack":@"Archive pack" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[w tg85Mutation:@"messages.toggleStickerSets" args:@{(restore?@"unarchive":@"archive"):@YES,@"stickersets":@[set]}];}]];}
 if(featured)[a addAction:[UIAlertAction actionWithTitle:@"Mark viewed" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[w tg85Mutation:@"messages.readFeaturedStickers" args:@{@"id":@[pack[@"id"]]}];}]];
 if(owned){[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.text=pack[@"title"];f.placeholder=@"Pack title";}];__weak UIAlertController *wa=a;[a addAction:[UIAlertAction actionWithTitle:@"Rename" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *title=[wa.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];if(title.length&&[title lengthOfBytesUsingEncoding:NSUTF8StringEncoding]<=128)[w tg85Mutation:@"stickers.renameStickerSet" args:@{@"stickerset":set,@"title":title}];}]];
 [a addAction:[UIAlertAction actionWithTitle:@"Delete pack…" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{TGStickerPanel *p=w;if(!p||p.stopped||!SlotOK(p.slot)||[p host].presentedViewController)return;UIAlertController *c=[UIAlertController alertControllerWithTitle:@"Permanently delete this pack?" message:pack[@"title"] preferredStyle:UIAlertControllerStyleAlert];[c addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[c addAction:[UIAlertAction actionWithTitle:@"Delete" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *z){[w tg85Mutation:@"stickers.deleteStickerSet" args:@{@"stickerset":set}];}]];[[p host] presentViewController:c animated:YES completion:nil];});}]];}
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[h presentViewController:a animated:YES completion:nil];
}
- (void)tg89InstallEmojiPack:(NSDictionary *)pack {
 if(self.stopped||self.busy||!SlotOK(self.slot)||![pack[@"emojis"] boolValue]||![pack[@"id"] unsignedLongLongValue]||!pack[@"access_hash"])return;
 NSDictionary *set=@{@"_":@"inputStickerSetID",@"id":pack[@"id"],@"access_hash":pack[@"access_hash"]};NSString *slot=[self.slot copy];self.busy=YES;NSUInteger g=++self.generation;self.status.text=@"Installing emoji pack…";__weak TGStickerPanel *w=self;
 TG26RPC(@"messages.installStickerSet",@{@"stickerset":set,@"archived":@NO},slot,YES,^(id result,NSString *err){
    TGStickerPanel *p=w;if(!p||p.stopped||g!=p.generation||!SlotOK(slot))return;
    TG26RPC(@"messages.getStickerSet",@{@"stickerset":set,@"hash":@0},slot,NO,^(NSDictionary *v,NSString *e){TGStickerPanel *s=w;if(!s||s.stopped||g!=s.generation||!SlotOK(slot))return;s.busy=NO;NSDictionary *fresh=v[@"set"];
        if(!e&&[fresh[@"id"] isEqual:pack[@"id"]]&&[fresh[@"installed_date"] unsignedIntValue]&&![fresh[@"archived"] boolValue]){TG38InvalidateSnapshot(slot);s.status.text=@"Emoji pack installed";[s alert:@"Emoji pack installed on your account."];return;}
        s.status.text=e?:err?:@"Installation not confirmed. Refresh before retrying.";[s alert:s.status.text];
    });
 });
}
- (void)tg85Mutation:(NSString *)method args:(NSDictionary *)args {
 if(self.stopped||self.busy||!SlotOK(self.slot))return;self.busy=YES;NSUInteger g=++self.generation;NSString *slot=[self.slot copy];__weak TGStickerPanel *w=self;
 TG26RPC(method,args,slot,YES,^(id r,NSString *e){TGStickerPanel *p=w;if(!e&&SlotOK(slot))TG38InvalidateSnapshot(slot);if(!p||p.stopped||g!=p.generation||!SlotOK(slot))return;p.busy=NO;if(e){p.status.text=e;return;}[p.packCache removeAllObjects];[p.cacheOrder removeAllObjects];if([method isEqual:@"messages.clearRecentStickers"])[p tg36LoadLibrary:NO];else [p reloadPacks];});
}
- (void)tg36LoadLibrary:(BOOL)favorites {
 if(self.stopped||self.busy||!SlotOK(self.slot))return;self.tg36Query=nil;self.tg36Next=0;self.pack=nil;self.heading.text=favorites?@"Favorite stickers":@"Recent stickers";self.busy=YES;self.status.text=@"Loading…";NSUInteger g=++self.generation;__weak TGStickerPanel *w=self;
 TG26RPC(favorites?@"messages.getFavedStickers":@"messages.getRecentStickers",@{@"hash":@0},self.slot,NO,^(NSDictionary *r,NSString *e){TGStickerPanel *p=w;if(!p||p.stopped||p.generation!=g||!SlotOK(p.slot))return;p.busy=NO;if(e){p.status.text=e;return;}[p tg36Results:r[@"stickers"] append:NO];});
}
- (NSString *)tg101StickerQuery {
 return [self.tg43SearchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]?:@"";
}
- (void)tg36SearchForm {
 if(self.stopped||self.gifMode||!SlotOK(self.slot))return;
 if(self.tg101StickerSearch){
  self.generation++;self.tg101StickerPending=NO;self.tg101StickerSearch=NO;
  [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tg43SubmitSearch) object:nil];
  [self.tg43SearchField resignFirstResponder];self.tg43SearchField.text=@"";self.tg44SearchRow.hidden=YES;self.tg43SearchField.hidden=YES;
  self.strip.hidden=NO;self.busy=NO;self.tg36Query=nil;self.tg36Next=0;
  [self.manageButton setTitle:@"Manage" forState:UIControlStateNormal];self.manageButton.enabled=YES;
  [self tg44SearchFeedback:nil];self.pack=self.tg101ReturnPack;self.heading.text=self.tg101ReturnHeading;
  [self showDocuments:self.tg101ReturnDocuments?:@[]];[self.grid setContentOffset:self.tg102ReturnOffset animated:NO];self.tg101ReturnPack=nil;self.tg101ReturnDocuments=nil;self.tg101ReturnHeading=nil;
  [self tg102UpdateSearchControls];return;
 }
 if(self.busy)return;
 self.generation++;self.tg102ReturnOffset=self.grid.contentOffset;self.tg101ReturnPack=self.pack;self.tg101ReturnDocuments=self.documents;self.tg101ReturnHeading=self.heading.text;
 self.tg101StickerSearch=YES;self.tg36Query=nil;self.tg36Next=0;self.tg43SearchField.text=@"";
 self.tg43SearchField.attributedPlaceholder=[[NSAttributedString alloc] initWithString:@"Search stickers or emoji" attributes:@{NSForegroundColorAttributeName:TGThemeColor(@"secondary")}];self.tg43SearchField.accessibilityLabel=@"Search stickers";
 self.tg44Clear.accessibilityLabel=@"Clear sticker search";self.tg44Clear.hidden=YES;self.tg44SearchRow.hidden=NO;self.tg43SearchField.hidden=NO;
 TGThemeField(self.tg43SearchField);self.tg43SearchField.backgroundColor=[UIColor clearColor];
 self.strip.hidden=YES;self.heading.text=@"Sticker search";[self.manageButton setTitle:@"More" forState:UIControlStateNormal];self.manageButton.enabled=NO;
 [self tg44SearchFeedback:nil];[self tg102UpdateSearchControls];[self.tg43SearchField becomeFirstResponder];
}
- (void)tg36Search:(NSString *)q offset:(uint32_t)offset {
 if(self.stopped||!self.tg101StickerSearch||!SlotOK(self.slot)||!q.length)return;
 if([q lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>256){self.busy=NO;[self showDocuments:@[]];self.status.text=nil;self.manageButton.enabled=NO;[self tg44SearchFeedback:@"Search is too long."];return;}
 if(self.tg101StickerInFlight){if(self.tg102StickerRequestGeneration!=self.generation||![self.tg36Query isEqual:q])self.tg101StickerPending=YES;return;}
 self.pack=nil;self.tg36Query=q;self.tg36Next=0;self.heading.text=@"Sticker search";self.busy=YES;self.status.text=nil;
 [self tg44SearchFeedback:@"Searching…"];NSUInteger g=++self.generation;self.tg101StickerInFlight=YES;self.tg102StickerRequestGeneration=g;__weak TGStickerPanel *w=self;
 BOOL emoji=[q rangeOfCharacterFromSet:[NSCharacterSet alphanumericCharacterSet]].location==NSNotFound;
 TG26RPC(@"messages.searchStickers",@{@"q":emoji?@"":q,@"emoticon":emoji?q:@"",@"lang_code":@[[NSLocale preferredLanguages].firstObject?:@"en"],@"offset":@(offset),@"limit":@50,@"hash":@0},self.slot,NO,^(NSDictionary *r,NSString *e){
  TGStickerPanel *p=w;if(!p)return;p.tg101StickerInFlight=NO;
  if(p.stopped||!p.tg101StickerSearch||!SlotOK(p.slot))return;
  if(p.tg101StickerPending){p.tg101StickerPending=NO;[NSObject cancelPreviousPerformRequestsWithTarget:p selector:@selector(tg43SubmitSearch) object:nil];[p tg43SubmitSearch];return;}
  if(p.generation!=g||![[p tg101StickerQuery] isEqual:q])return;
  p.busy=NO;if(e){if(!offset){[p showDocuments:@[]];p.status.text=nil;}p.tg36Next=offset;p.manageButton.enabled=offset!=0;[p tg44SearchFeedback:e];return;}
  [p tg36Results:r[@"stickers"] append:offset!=0];uint32_t next=[r[@"next_offset"] unsignedIntValue];p.tg36Next=next>offset&&next<=INT32_MAX&&p.documents.count<512?next:0;
  p.manageButton.enabled=p.tg36Next!=0;if(!p.documents.count)p.status.text=@"No matching stickers";[p tg44SearchFeedback:nil];
 });
}
- (void)tg36Favorite:(UIButton *)button {
 NSDictionary *d=self.tg36PreviewDoc;if(!d||!SlotOK(self.slot)||!d[@"id"]||!d[@"access_hash"]||!d[@"file_reference"])return;NSDictionary *idoc=@{@"_":@"inputDocument",@"id":d[@"id"],@"access_hash":d[@"access_hash"],@"file_reference":d[@"file_reference"]};button.enabled=NO;__weak TGStickerPanel *w=self;__weak UIButton *wb=button;
 TG26RPC(@"messages.faveSticker",@{@"id":idoc,@"unfave":@(button.tag==1)},self.slot,YES,^(id r,NSString *e){TGStickerPanel *p=w;if(!p||p.stopped||!SlotOK(p.slot))return;wb.enabled=YES;[wb setTitle:e?@"Failed":@"Done" forState:UIControlStateNormal];});
}
- (void)tg36MoveFirst {
 if(self.stopped||self.busy||!self.pack[@"id"]||!SlotOK(self.slot))return;NSMutableArray *order=[NSMutableArray arrayWithObject:self.pack[@"id"]];for(NSDictionary *p in self.packs)if(p[@"id"]&&![order containsObject:p[@"id"]])[order addObject:p[@"id"]];self.busy=YES;NSUInteger g=++self.generation;__weak TGStickerPanel *w=self;
 TG26RPC(@"messages.reorderStickerSets",@{@"order":order},self.slot,YES,^(id r,NSString *e){TGStickerPanel *p=w;if(!e&&p)TG38InvalidateSnapshot(p.slot);if(!p||p.stopped||g!=p.generation||!SlotOK(p.slot))return;p.busy=NO;if(e){p.status.text=e;return;}[p.packCache removeAllObjects];[p.cacheOrder removeAllObjects];[p reloadPacks];});
}
- (void)tg36SearchPacks {
 UIViewController *host=[self host];if(self.stopped||self.busy||host.presentedViewController)return;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Search sticker packs" message:nil preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"Pack name";}];__weak TGStickerPanel *w=self;__weak UIAlertController *wa=a;
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 [a addAction:[UIAlertAction actionWithTitle:@"Search" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *q=[wa.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];TGStickerPanel *p=w;if(!p||!q.length||[q lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>256||!SlotOK(p.slot))return;p.busy=YES;NSUInteger g=++p.generation;TG26RPC(@"messages.searchStickerSets",@{@"q":q,@"hash":@0},p.slot,NO,^(NSDictionary *v,NSString *e){TGStickerPanel *s=w;if(!s||s.stopped||g!=s.generation||!SlotOK(s.slot))return;s.busy=NO;if(e){[s alert:e];return;}UIViewController *h=[s host];if(h.presentedViewController)return;UIAlertController *results=[UIAlertController alertControllerWithTitle:@"Search results — choose to install" message:nil preferredStyle:UIAlertControllerStyleAlert];NSUInteger count=0;for(NSDictionary *covered in v[@"sets"]){NSDictionary *pack=covered[@"set"];if(![pack[@"id"] unsignedLongLongValue]||!pack[@"access_hash"]||[pack[@"masks"] boolValue]||[pack[@"emojis"] boolValue])continue;[results addAction:[UIAlertAction actionWithTitle:pack[@"title"]?:@"Sticker pack" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){[w manage:pack install:YES];}]];if(++count==12)break;}if(!count){[s alert:@"No sticker packs found"];return;}[results addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[h presentViewController:results animated:YES completion:nil];});}]];
 [host presentViewController:a animated:YES completion:nil];
}
- (void)tg37ModeChanged{
 if(self.stopped||!SlotOK(self.slot))return;
 [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tg43SubmitSearch) object:nil];
 self.generation++;self.tg101StickerSearch=NO;self.tg102GIFSearchOpen=NO;self.tg101StickerPending=NO;self.tg44PendingSubmit=NO;
 self.tg101ReturnPack=nil;self.tg101ReturnDocuments=nil;self.tg101ReturnHeading=nil;self.tg36Next=0;self.tg36Query=nil;
 self.gifMode=self.mode.selectedSegmentIndex==1;[self.tg43SearchField resignFirstResponder];self.tg43SearchField.text=@"";
 [self.manageButton setTitle:@"Manage" forState:UIControlStateNormal];self.manageButton.enabled=YES;self.gifMore.enabled=NO;
 self.tg43SearchField.attributedPlaceholder=[[NSAttributedString alloc] initWithString:@"Search GIFs" attributes:@{NSForegroundColorAttributeName:TGThemeColor(@"secondary")}];self.tg43SearchField.accessibilityLabel=@"Search GIFs";self.tg44Clear.accessibilityLabel=@"Clear GIF search";
 [self tg41StopGIFs];self.busy=NO;[self tg44SearchFeedback:nil];
 TGThemeField(self.tg43SearchField);self.tg43SearchField.backgroundColor=[UIColor clearColor];
 self.tg38OpenedAt=CACurrentMediaTime();self.tg38FirstVisible=NO;self.documents=nil;[self.grid reloadData];[self.grid.collectionViewLayout invalidateLayout];[self tg102UpdateSearchControls];
 if(self.gifMode)[self tg37Saved];else [self reloadPacks];
}
- (void)tg37Saved{
 if(!self.gifMode||self.stopped||!SlotOK(self.slot))return;[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tg43SubmitSearch) object:nil];self.tg43SearchField.text=@"";self.tg44Clear.hidden=YES;self.tg44PendingSubmit=NO;self.tg44DisplayedQuery=nil;[self tg44SearchFeedback:nil];self.gifQuery=nil;self.gifOffset=nil;self.gifMore.enabled=NO;self.heading.text=@"Saved GIFs";NSUInteger g=++self.generation;NSArray *cached=[self tg37Cached:@"savedGifs"];
 if(cached){self.busy=NO;[self showDocuments:cached];}else{self.busy=YES;self.documents=@[];[self.grid reloadData];self.status.text=@"Loading GIFs…";}
 if(TG39Fresh(self.slot,@"savedGifs"))return;__weak TGStickerPanel *w=self;TG39Fetch(self.slot,@"savedGifs",nil,^(NSArray *rows,NSString *e){TGStickerPanel *p=w;if(!p||p.stopped||p.generation!=g||!SlotOK(p.slot))return;p.busy=NO;if(e){if(!cached)p.status.text=e;return;}if(![p.documents isEqualToArray:rows]){CGPoint offset=p.grid.contentOffset;[p showDocuments:rows];if(cached)[p.grid setContentOffset:offset animated:NO];}else p.status.text=rows.count?nil:@"No GIFs found";});
}
- (void)tg44SearchFeedback:(NSString *)message{
    self.tg44SearchStatus.text=message;self.tg44SearchStatus.hidden=!message.length;[self.view setNeedsLayout];
}
- (void)tg37Search{
    if(!self.gifMode||self.stopped||!SlotOK(self.slot))return;
    if(self.tg102GIFSearchOpen){
        self.tg102GIFSearchOpen=NO;[self.tg43SearchField resignFirstResponder];[self tg102UpdateSearchControls];[self tg37Saved];return;
    }
    if(!TGForwardWritable(self.dialog,[NSSet setWithObject:@"send_inline"]))return;
    self.tg102GIFSearchOpen=YES;[self tg102UpdateSearchControls];[self.tg43SearchField becomeFirstResponder];
}
- (void)tg44SubmitTap{
    if(self.stopped||![self tg102SearchOpen])return;
    if(!self.tg43SearchField.text.length){[self.tg43SearchField becomeFirstResponder];return;}
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tg43SubmitSearch) object:nil];[self tg43SubmitSearch];
}
- (void)tg44ClearTap{
    self.tg43SearchField.text=@"";if(self.tg101StickerSearch){[self tg43SearchChanged];return;}[self tg37Saved];
}
- (void)tg43SearchChanged{
    if(self.tg101StickerSearch&&!self.stopped){
      [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tg43SubmitSearch) object:nil];self.generation++;self.tg101StickerPending=NO;self.tg36Next=0;
      NSString *q=[self tg101StickerQuery];self.tg44Clear.hidden=!self.tg43SearchField.text.length;
      if(!q.length){self.busy=NO;self.manageButton.enabled=NO;self.tg36Query=nil;self.pack=self.tg101ReturnPack;[self showDocuments:self.tg101ReturnDocuments?:@[]];[self.grid setContentOffset:self.tg102ReturnOffset animated:NO];[self tg44SearchFeedback:nil];return;}
      self.busy=YES;[self tg44SearchFeedback:@"Searching…"];[self performSelector:@selector(tg43SubmitSearch) withObject:nil afterDelay:.35];return;
    }
    if(!self.gifMode||!self.tg102GIFSearchOpen||self.stopped)return;
    self.tg44Clear.hidden=!self.tg43SearchField.text.length;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tg43SubmitSearch) object:nil];
    self.generation++;self.tg44PendingSubmit=NO;self.busy=YES;self.gifOffset=nil;self.gifMore.enabled=NO;[self tg41StopGIFs];
    if(!self.tg43SearchField.text.length){[self tg37Saved];return;}
    [self tg44SearchFeedback:@"Searching…"];[self performSelector:@selector(tg43SubmitSearch) withObject:nil afterDelay:.4];
}
- (void)tg43SearchReturn{if(![self tg102SearchOpen]||self.stopped)return;[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tg43SubmitSearch) object:nil];[self.tg43SearchField resignFirstResponder];[self tg43SubmitSearch];}
- (BOOL)tg44FinishRPC:(NSUInteger)generation{
    self.tg44InFlight=NO;BOOL current=!self.stopped&&self.gifMode&&self.tg102GIFSearchOpen&&generation==self.generation&&SlotOK(self.slot);
    if(self.tg44PendingSubmit){self.tg44PendingSubmit=NO;[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tg43SubmitSearch) object:nil];if(self.gifMode&&self.tg102GIFSearchOpen&&!self.stopped)[self tg43SubmitSearch];return NO;}
    return current;
}
- (void)tg43SubmitSearch{
    if(self.tg101StickerSearch){NSString *q=[self tg101StickerQuery];if(q.length)[self tg36Search:q offset:0];return;}
    TGStickerPanel *p=self;__weak TGStickerPanel *w=self;NSString *q=[self.tg43SearchField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]?:@"";
    if(!p.gifMode||!p.tg102GIFSearchOpen||p.stopped||!SlotOK(p.slot))return;
    if(!q.length){p.busy=NO;[p tg37Saved];return;}
    if(!TGForwardWritable(p.dialog,[NSSet setWithObject:@"send_inline"])||!TG26Peer(p.dialog)||[q lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>512){p.gifQuery=q;p.busy=NO;[p tg44SearchFeedback:@"Search unavailable in this chat or query too long."];return;}
    if(p.tg44InFlight){if(![p.gifQuery isEqual:q]||p.tg44RequestGeneration!=p.generation)p.tg44PendingSubmit=YES;p.busy=YES;return;}
    p.gifQuery=q;p.gifOffsets=[NSMutableSet new];p.gifOffset=nil;p.gifMore.enabled=NO;p.heading.text=@"GIF search";p.busy=YES;p.status.text=nil;[p tg44SearchFeedback:@"Searching…"];NSUInteger g=++p.generation;
    if(p.gifBot){[p tg37GIFPage:@""];return;}
    p.tg44InFlight=YES;p.tg44RequestGeneration=g;
    TG26RPC(@"contacts.resolveUsername",@{@"username":@"gif"},p.slot,NO,^(NSDictionary *v,NSString *e){
        TGStickerPanel *s=w;if(!s||![s tg44FinishRPC:g])return;
        NSDictionary *peer=v[@"peer"];for(NSDictionary *u in v[@"users"])if([u[@"id"] isEqual:peer[@"user_id"]]&&[u[@"bot"] boolValue]&&u[@"bot_inline_placeholder"]&&![u[@"bot_inline_geo"] boolValue]&&![u[@"min"] boolValue]&&u[@"access_hash"]){s.gifBot=@{@"_":@"inputUser",@"user_id":u[@"id"],@"access_hash":u[@"access_hash"]};break;}
        if(e||!s.gifBot){s.busy=NO;[s tg44SearchFeedback:e?:@"GIF bot unavailable. Tap the search icon to retry."];return;}[s tg37GIFPage:@""];
    });
}
- (void)tg37GIFActions:(NSDictionary *)doc{
 if(!doc[@"id"]||!doc[@"access_hash"]||![doc[@"file_reference"] isKindOfClass:[NSData class]]||self.stopped||!SlotOK(self.slot)||[self host].presentedViewController)return;
 BOOL remove=[doc[@"tg37GIFKind"] isEqual:@"saved"];NSDictionary *input=@{@"_":@"inputDocument",@"id":doc[@"id"],@"access_hash":doc[@"access_hash"],@"file_reference":doc[@"file_reference"]};
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"GIF" message:nil preferredStyle:UIAlertControllerStyleAlert];__weak TGStickerPanel *w=self;
 [a addAction:[UIAlertAction actionWithTitle:remove?@"Remove from saved":@"Save GIF" style:remove?UIAlertActionStyleDestructive:UIAlertActionStyleDefault handler:^(UIAlertAction *x){TGStickerPanel *p=w;if(!p||p.stopped||!p.gifMode||!SlotOK(p.slot))return;NSUInteger g=++p.generation;p.busy=YES;p.mode.enabled=NO;
 TG26RPC(@"messages.saveGif",@{@"id":input,@"unsave":@(remove)},p.slot,YES,^(id v,NSString *e){TGStickerPanel *t=w;if(!t||t.stopped||g!=t.generation||!SlotOK(t.slot))return;t.mode.enabled=YES;t.busy=NO;if(e||![v boolValue]){[t alert:e?:@"Server did not confirm"];return;}if(remove){TG38InvalidateSnapshot(t.slot);[t tg37Saved];}else TG38InvalidateSnapshot(t.slot);});}]];
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[[self host] presentViewController:a animated:YES completion:nil];
}
- (void)tg37More{if(self.gifMode&&self.tg102GIFSearchOpen&&!self.busy&&self.gifOffset.length)[self tg37GIFPage:self.gifOffset];}
- (void)tg37GIFPage:(NSString *)offset{
 NSDictionary *peer=TG26Peer(self.dialog);if(!peer||!self.gifBot||self.stopped||!self.gifMode||!self.tg102GIFSearchOpen||self.tg44InFlight)return;self.tg44InFlight=YES;self.busy=YES;self.gifMore.enabled=NO;NSUInteger g=++self.generation;self.tg44RequestGeneration=g;__weak TGStickerPanel *w=self;
 TG26RPC(@"messages.getInlineBotResults",@{@"bot":self.gifBot,@"peer":peer,@"query":self.gifQuery?:@"",@"offset":offset?:@""},self.slot,NO,^(NSDictionary *v,NSString *e){TGStickerPanel *p=w;if(!p||![p tg44FinishRPC:g])return;p.busy=NO;if(e||!v[@"query_id"]){[p tg44SearchFeedback:e?:@"GIF response unavailable. Tap the search icon to retry."];return;}NSMutableArray *rows=offset.length?[p.documents mutableCopy]:[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];for(NSDictionary *old in rows)if(old[@"tg37ResultID"])[seen addObject:old[@"tg37ResultID"]];for(NSDictionary *raw in v[@"results"]){NSString *rid=raw[@"id"];if(!rid.length||[seen containsObject:rid]||![@[@"gif",@"mpeg4_gif"] containsObject:raw[@"type"]?:@""])continue;NSDictionary *doc=TG37GIFDocument(raw[@"document"]);NSMutableDictionary *d=doc?[doc mutableCopy]:[NSMutableDictionary new];NSDictionary *photo=TGPhotoMetadata(@{@"_":@"messageMediaPhoto",@"photo":raw[@"photo"]?:@{}});if(photo)d[@"tg37Photo"]=photo;d[@"tg37GIFKind"]=@"inline";d[@"tg37Title"]=raw[@"title"]?:@"GIF";d[@"tg37QueryID"]=v[@"query_id"];d[@"tg37ResultID"]=rid;[seen addObject:rid];[rows addObject:d];if(rows.count>=256)break;}CGPoint old=p.grid.contentOffset;p.tg44DisplayedQuery=p.gifQuery;[p tg44SearchFeedback:nil];[p showDocuments:rows];if(offset.length)[p.grid setContentOffset:old animated:NO];NSString *next=v[@"next_offset"];p.gifOffset=next.length&&rows.count<256&&p.gifOffsets.count<10&&![p.gifOffsets containsObject:next]?next:nil;if(p.gifOffset)[p.gifOffsets addObject:p.gifOffset];p.gifMore.enabled=p.gifOffset.length>0;});
}
@end
