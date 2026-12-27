#import "TG84Emoji.h"
#import "TGAnimatedSticker53145.h"
#import <QuartzCore/QuartzCore.h>
#include <zlib.h>
#include <math.h>
#include <float.h>
#include <stdlib.h>
#include "TG51StickerPolicy.h"
#include "TG59NativeStickerPolicy.h"
#include "TG60StartupPolicy.h"
#include "TG61RenderPolicy.h"
#include "rlottie_capi.h"
#include <string.h>
#import "TGPerf5316.h"
#include "auth_store.h"
#include "TGDCProtocol.h"
#import "TGManagement53126.h"
#import "TGDocument.h"

// Old history metadata may lack the explicit sticker flag. Only IDs learned from
// an authenticated sticker set are eligible; never treat arbitrary WebM as stickers.
static NSString *TG46Slot;
static NSMutableDictionary *TG46Known;
static NSMutableOrderedSet *TG46Order;
static NSString *TG46Index(void){
    if(![NSThread isMainThread]||tg_auth_store_disabled())return nil;const char *raw=tg_auth_store_slot();if(!raw)return nil;NSString *slot=[NSString stringWithUTF8String:raw];if(!slot.length)return nil;
    NSString *key=[@"TG46.StickerIDs." stringByAppendingString:slot];
    if(![slot isEqual:TG46Slot]){TG46Slot=slot;TG46Known=[[[NSUserDefaults standardUserDefaults] dictionaryForKey:key] mutableCopy]?:[NSMutableDictionary new];TG46Order=[NSMutableOrderedSet orderedSetWithArray:TG46Known.allKeys];}
    return key;
}
NSString *TG46StickerKind(NSDictionary *doc){
    if(![doc isKindOfClass:[NSDictionary class]]||[doc[@"tg43Protected"] boolValue])return nil;
    NSString *kind=[doc[@"tg45StickerKind"] isKindOfClass:[NSString class]]?doc[@"tg45StickerKind"]:nil;
    if(!kind&&[doc[@"id"] isKindOfClass:[NSNumber class]]&&TG46Index())kind=TG46Known[[doc[@"id"] stringValue]];
    if([kind isEqual:@"webm"]&&[doc[@"mime_type"] isEqual:@"video/webm"])return kind;
    if([kind isEqual:@"tgs"]&&[doc[@"mime_type"] isEqual:@"application/x-tgsticker"])return kind;
    return nil;
}
BOOL TG51StaticSticker(NSDictionary *doc){
    if(![doc isKindOfClass:[NSDictionary class]]||[doc[@"tg43Protected"] boolValue]||![doc[@"mime_type"] isEqual:@"image/webp"])return NO;
    return [doc[@"tgStaticSticker"] boolValue]||([doc[@"id"] isKindOfClass:[NSNumber class]]&&TG46Index()&&[TG46Known[[doc[@"id"] stringValue]] isEqual:@"webp"]);
}
BOOL TG45AnimatedSticker(NSDictionary *doc){return TG46StickerKind(doc)!=nil;}
void TG46RememberStickerDocuments(NSArray *docs){
    NSString *key=TG46Index();if(!key)return;BOOL changed=NO;
    for(NSDictionary *doc in docs){NSString *kind=[doc[@"tgStaticSticker"] boolValue]?@"webp":doc[@"tg45StickerKind"];if(![doc[@"id"] isKindOfClass:[NSNumber class]]||(![kind isEqual:@"webm"]&&![kind isEqual:@"tgs"]&&![kind isEqual:@"webp"]))continue;NSString *idKey=[doc[@"id"] stringValue];if(![TG46Known[idKey] isEqual:kind]){TG46Known[idKey]=kind;[TG46Order addObject:idKey];changed=YES;}}
    while(TG46Order.count>2048){[TG46Known removeObjectForKey:TG46Order.firstObject];[TG46Order removeObjectAtIndex:0];changed=YES;}if(changed)[[NSUserDefaults standardUserDefaults] setObject:TG46Known forKey:key];
}
BOOL TG45StickerAutoplay(void){id v=[[NSUserDefaults standardUserDefaults] objectForKey:@"TG45.StickerAutoplay"];return v?[v boolValue]:YES;}
void TG45SetStickerAutoplay(BOOL enabled){[[NSUserDefaults standardUserDefaults] setBool:enabled forKey:@"TG45.StickerAutoplay"];}

// Isolated single-emoji messages only. Never send emoji as a sticker or mutate
// message entities. Unsupported/multiple/inline emoji keep their original text.
static NSNumber *TG46CustomID(NSDictionary *row){
    NSArray *entities=row[@"tg97Entities"];NSString *text=row[@"text"];if(entities.count!=1||![text isKindOfClass:[NSString class]])return nil;
    NSDictionary *e=entities.firstObject;if([e[@"_"] isEqual:@"messageEntityCustomEmoji"]&&[e[@"offset"] intValue]==0&&[e[@"length"] unsignedIntegerValue]==text.length&&[e[@"document_id"] unsignedLongLongValue])return e[@"document_id"];return nil;
}
static NSString *TG46EmojiKey(NSString *s){return [[s precomposedStringWithCanonicalMapping] stringByReplacingOccurrencesOfString:@"\uFE0F" withString:@""];}
BOOL TG46EmojiCandidate(NSDictionary *row){
    if([row[@"document"] count]||[row[@"photo"] count]||[row[@"tgPoll"] count]||[row[@"tgService"] boolValue]||[row[@"tgAlbumCollapsed"] boolValue]||row[@"tgUploadToken"])return NO;
    NSString *text=row[@"text"];if(![text isKindOfClass:[NSString class]]||!text.length||text.length>32)return NO;
    if(TG46CustomID(row))return YES;if([row[@"tg97Entities"] count])return NO;
    NSUInteger tone=0;NSString *base=TG84ToneBase(text,&tone);
    if(tone&&base.length&&[base rangeOfComposedCharacterSequenceAtIndex:0].length==base.length)text=base;
    if([text rangeOfComposedCharacterSequenceAtIndex:0].length!=text.length)return NO;
    unichar ch=[text characterAtIndex:0];return (ch>=0xD83C&&ch<=0xD83E)||(ch>=0x2600&&ch<=0x27FF);
}
// Emoji metadata resolver. All mutable state belongs to main; disk IO is serial
// and never delays normal rendering. One custom RPC at a time, shared by every UI.
#define TG63_BATCH 32u
#define TG63_PENDING 128u
#define TG63_WAITERS 32u
#define TG63_CACHE 512u
#define TG63_DISK_MAX (3u*1024u*1024u)
#define TG63_TTL (24.0*60*60)
typedef void (^TG63EmojiReply)(NSDictionary *);
@interface TG63EmojiState:NSObject
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) NSMutableDictionary *docs,*dates,*byText,*pending,*failed;
@property(nonatomic,strong) NSMutableOrderedSet *queue,*lru;
@property(nonatomic,strong) NSMutableSet *invalidDuringRead;
@property(nonatomic,strong) NSMutableArray *standardWait,*standardLoadWait;
@property(nonatomic) BOOL standardReading;
@property(nonatomic,strong) NSDate *standardNext;
@property(nonatomic) BOOL reading,scheduled,busy,standardBusy,saveScheduled;
@end
@implementation TG63EmojiState
@end
static TG63EmojiState *TG63State;
static BOOL TG46EmojiSlotOK(NSString *slot){return slot.length&&!tg_auth_store_disabled()&&tg_auth_store_matches(slot.UTF8String);}
static BOOL TG63Current(TG63EmojiState *s){return s&&s==TG63State&&TG46EmojiSlotOK(s.slot);}
static dispatch_queue_t TG63IO(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("tg.emoji63.metadata",DISPATCH_QUEUE_SERIAL);});return q;}
static NSString *TG63DiskPath(NSString *slot){
    NSString *root=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];
    return [[[root stringByAppendingPathComponent:@"TelegramLegacy/Picker"] stringByAppendingPathComponent:slot] stringByAppendingPathComponent:@"Emoji63.plist"];
}
static NSDictionary *TG63ValidateMetadata(NSDictionary *d){
    if(![d isKindOfClass:[NSDictionary class]])return nil;
    for(NSString *k in @[@"id",@"access_hash",@"size",@"dc_id",@"w",@"h"])if(![d[k] isKindOfClass:[NSNumber class]])return nil;
    if(![d[@"id"] unsignedLongLongValue]||![d[@"size"] unsignedLongLongValue]||![d[@"dc_id"] unsignedIntValue]||[d[@"dc_id"] unsignedIntValue]>TG_DC_MAX_ID||![d[@"file_reference"] isKindOfClass:[NSData class]]||![d[@"file_reference"] length]||[d[@"file_reference"] length]>4096||![d[@"w"] unsignedIntValue]||![d[@"h"] unsignedIntValue]||[d[@"w"] unsignedIntValue]>512||[d[@"h"] unsignedIntValue]>512)return nil;
    NSString *name=d[@"name"];if(![name isKindOfClass:[NSString class]]||!name.length||name.length>255||![name isEqual:name.lastPathComponent]||[name isEqual:@"."]||[name isEqual:@".."])return nil;
    NSString *mime=d[@"mime_type"];BOOL tgs=[mime isEqual:@"application/x-tgsticker"],webm=[mime isEqual:@"video/webm"],webp=[mime isEqual:@"image/webp"];
    if((!tgs&&!webm&&!webp)||[d[@"size"] unsignedLongLongValue]>(tgs?256u*1024u:webm?1024u*1024u:512u*1024u))return nil;
    if(webp?![d[@"tgStaticSticker"] isEqual:@YES]:![d[@"tg45StickerKind"] isEqual:(tgs?@"tgs":@"webm")])return nil;
    return d;
}
static NSDictionary *TG46EmojiMetadata(NSDictionary *raw){
    if(![raw isKindOfClass:[NSDictionary class]]||![raw[@"attributes"] isKindOfClass:[NSArray class]])return nil;
    NSDictionary *doc=TGDocumentMetadata(@{@"document":raw});if(!doc)return nil;
    BOOL sticker=NO;unsigned w=512,h=512;NSDictionary *custom=nil;
    for(NSDictionary *a in raw[@"attributes"]){
        if(![a isKindOfClass:[NSDictionary class]])continue;
        if([a[@"_"] isEqual:@"documentAttributeCustomEmoji"]){custom=a;sticker=YES;}
        if([a[@"_"] isEqual:@"documentAttributeSticker"])sticker=YES;
        if([a[@"_"] isEqual:@"documentAttributeVideo"]||[a[@"_"] isEqual:@"documentAttributeImageSize"]){w=[a[@"w"] unsignedIntValue];h=[a[@"h"] unsignedIntValue];}
    }
    if(!sticker)return nil;
    BOOL webp=[doc[@"mime_type"] isEqual:@"image/webp"],tgs=[doc[@"mime_type"] isEqual:@"application/x-tgsticker"];
    NSMutableDictionary *m=[doc mutableCopy];if(webp)m[@"tgStaticSticker"]=@YES;else m[@"tg45StickerKind"]=tgs?@"tgs":@"webm";
    m[@"w"]=@(w);m[@"h"]=@(h);if(!m[@"name"])m[@"name"]=@"document";[m removeObjectForKey:@"video"];[m removeObjectForKey:@"tgGIF"];
    if(custom){m[@"tg63Custom"]=@YES;m[@"tg63Free"]=@([custom[@"free"] boolValue]);m[@"tg63TextColor"]=@([custom[@"text_color"] boolValue]);if([custom[@"alt"] isKindOfClass:[NSString class]]&&[custom[@"alt"] length]<=64)m[@"tg63Alt"]=custom[@"alt"];}
    return TG63ValidateMetadata(m);
}
static void TG63Touch(TG63EmojiState *s,NSNumber *key){
    [s.lru removeObject:key];[s.lru addObject:key];
    while(s.lru.count>TG63_CACHE){NSNumber *old=s.lru.firstObject;[s.lru removeObjectAtIndex:0];[s.docs removeObjectForKey:old];[s.dates removeObjectForKey:old];}
}
static void TG63Put(TG63EmojiState *s,NSNumber *key,NSDictionary *doc,NSDate *date){s.docs[key]=doc;s.dates[key]=date;TG63Touch(s,key);}
static void TG63Remove(TG63EmojiState *s,NSNumber *key){[s.docs removeObjectForKey:key];[s.dates removeObjectForKey:key];[s.lru removeObject:key];}
static NSDictionary *TG63DiskDocument(NSDictionary *doc){
    // Persist only bounded, property-list-safe document fields; media bytes stay
    // in existing picker cache. No message content or auth material is copied.
    NSMutableDictionary *d=[NSMutableDictionary new];
    for(NSString *k in @[@"id",@"access_hash",@"size",@"dc_id",@"w",@"h",@"name",@"file_reference",@"mime_type",@"tgStaticSticker",@"tg45StickerKind",@"tg63Custom",@"tg63Free",@"tg63TextColor",@"tg63Alt"])if(doc[k])d[k]=doc[k];
    return [d copy];
}
// Standard animated emoji use a separate bounded account-scoped catalog.
#define TG87_STANDARD_BYTES (8u*1024u*1024u)
#define TG87_STANDARD_COUNT 2048u
static NSString *TG87StandardPath(NSString *slot){return [[TG63DiskPath(slot) stringByDeletingLastPathComponent] stringByAppendingPathComponent:@"Emoji87Standard.plist"];}
static void TG87SaveStandard(TG63EmojiState *s){
    if(!TG63Current(s)||s.standardReading||!s.byText.count)return;
    // Copy the bounded mapping on main; sanitize and serialize on the IO queue.
    NSDictionary *snapshot=[s.byText copy];NSString *slot=[s.slot copy];NSDate *date=[NSDate date];NSString *path=TG87StandardPath(slot);
    dispatch_async(TG63IO(),^{@autoreleasepool{
        if(!TG46EmojiSlotOK(slot))return;
        NSMutableDictionary *rows=[NSMutableDictionary new];
        for(NSString *key in snapshot){if(rows.count>=TG87_STANDARD_COUNT)break;if(key.length&&key.length<=32)rows[key]=TG63DiskDocument(snapshot[key]);}
        NSData *bytes=[NSPropertyListSerialization dataWithPropertyList:@{@"date":date,@"docs":rows} format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
        if(!bytes.length||bytes.length>TG87_STANDARD_BYTES||!TG46EmojiSlotOK(slot))return;
        [[NSFileManager defaultManager] createDirectoryAtPath:path.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil];
        if(TG46EmojiSlotOK(slot))[bytes writeToFile:path options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:nil];
    }});
}
static void TG87ReadStandard(TG63EmojiState *s){
    NSString *slot=[s.slot copy],*path=TG87StandardPath(slot);
    dispatch_async(TG63IO(),^{@autoreleasepool{
        NSDictionary *attr=[[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];NSData *bytes=nil;
        if([attr[NSFileType] isEqual:NSFileTypeRegular]&&[attr fileSize]<=TG87_STANDARD_BYTES)bytes=[NSData dataWithContentsOfFile:path];
        id plist=bytes.length&&bytes.length<=TG87_STANDARD_BYTES?[NSPropertyListSerialization propertyListWithData:bytes options:NSPropertyListImmutable format:NULL error:nil]:nil;
        NSMutableDictionary *valid=[NSMutableDictionary new];NSDate *date=nil;
        if([plist isKindOfClass:[NSDictionary class]]){
            id stored=plist[@"docs"];id when=plist[@"date"];
            if([stored isKindOfClass:[NSDictionary class]]&&[stored count]<=TG87_STANDARD_COUNT&&[when isKindOfClass:[NSDate class]]&&[when timeIntervalSinceNow]<=60&&[when timeIntervalSinceNow]>=-TG63_TTL){
                date=when;for(id key in stored){if(![key isKindOfClass:[NSString class]]||![key length]||[key length]>32)continue;NSDictionary *doc=TG63ValidateMetadata(stored[key]);if(doc)valid[key]=doc;}
            }
        }
        dispatch_async(dispatch_get_main_queue(),^{
            if(!TG63Current(s))return;s.standardReading=NO;
            if(valid.count){[s.byText addEntriesFromDictionary:valid];s.standardNext=[date dateByAddingTimeInterval:3600];}
            NSArray *wait=[s.standardLoadWait copy];[s.standardLoadWait removeAllObjects];for(void (^cb)(void) in wait)cb();
        });
    }});
}
static void TG63Save(TG63EmojiState *s){
    if(s.reading||s.saveScheduled||!TG63Current(s))return;s.saveScheduled=YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,250*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        s.saveScheduled=NO;if(!TG63Current(s))return;
        NSMutableArray *rows=[NSMutableArray new];for(NSNumber *key in s.lru){NSDictionary *doc=s.docs[key];NSDate *date=s.dates[key];if(doc&&date)[rows addObject:@{@"doc":TG63DiskDocument(doc),@"date":date}];}
        NSArray *snapshot=[rows copy];NSString *slot=s.slot;NSString *path=TG63DiskPath(slot);
        dispatch_async(TG63IO(),^{@autoreleasepool{
            if(!TG46EmojiSlotOK(slot))return;
            NSData *data=[NSPropertyListSerialization dataWithPropertyList:snapshot format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
            if(!data||data.length>TG63_DISK_MAX||!TG46EmojiSlotOK(slot))return;
            [[NSFileManager defaultManager] createDirectoryAtPath:path.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil];
            if(TG46EmojiSlotOK(slot))[data writeToFile:path options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:nil];
        }});
    });
}
static void TG63Schedule(TG63EmojiState *s);
static void TG63ReplyPending(TG63EmojiState *s,NSNumber *key,NSDictionary *doc){
    NSArray *wait=[s.pending[key] copy];[s.pending removeObjectForKey:key];
    for(TG63EmojiReply cb in wait)cb(TG63Current(s)?doc:nil);
}
static TG63EmojiState *TG63GetState(NSString *slot){
    if([TG63State.slot isEqual:slot])return TG63State;
    [TG63State.standardWait removeAllObjects];[TG63State.standardLoadWait removeAllObjects];[TG63State.pending removeAllObjects];
    TG63EmojiState *s=[TG63EmojiState new];s.slot=slot;s.docs=[NSMutableDictionary new];s.dates=[NSMutableDictionary new];s.byText=[NSMutableDictionary new];s.pending=[NSMutableDictionary new];s.failed=[NSMutableDictionary new];s.queue=[NSMutableOrderedSet new];s.lru=[NSMutableOrderedSet new];s.standardWait=[NSMutableArray new];s.standardLoadWait=[NSMutableArray new];s.standardReading=YES;s.invalidDuringRead=[NSMutableSet new];s.reading=YES;TG63State=s;
    NSString *path=TG63DiskPath(slot);
    dispatch_async(TG63IO(),^{@autoreleasepool{
        NSDictionary *attr=[[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];NSData *data=nil;
        if([attr[NSFileType] isEqual:NSFileTypeRegular]&&[attr fileSize]<=TG63_DISK_MAX)data=[NSData dataWithContentsOfFile:path];
        id list=data.length&&data.length<=TG63_DISK_MAX?[NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:nil]:nil;
        NSMutableArray *valid=[NSMutableArray new];
        if([list isKindOfClass:[NSArray class]]&&[list count]<=TG63_CACHE)for(id e in list){
            if(![e isKindOfClass:[NSDictionary class]])continue;NSDate *date=e[@"date"];NSDictionary *doc=TG63ValidateMetadata(e[@"doc"]);
            if(!doc||![doc[@"tg63Custom"] isEqual:@YES]||![date isKindOfClass:[NSDate class]]||[date timeIntervalSinceNow]>60||[date timeIntervalSinceNow]<-TG63_TTL)continue;
            [valid addObject:e];
        }
        dispatch_async(dispatch_get_main_queue(),^{
            if(!TG63Current(s))return;s.reading=NO;
            for(NSDictionary *e in valid){NSDictionary *doc=e[@"doc"];NSNumber *key=doc[@"id"];if(!s.docs[key]&&![s.invalidDuringRead containsObject:key])TG63Put(s,key,doc,e[@"date"]);}
            for(NSNumber *key in [s.queue.array copy])if(s.docs[key]){[s.queue removeObject:key];TG63ReplyPending(s,key,s.docs[key]);}
            if(s.invalidDuringRead.count){[s.invalidDuringRead removeAllObjects];TG63Save(s);}
            TG63Schedule(s);
        });
    }});
    TG87ReadStandard(s);return s;
}
static void TG63Schedule(TG63EmojiState *s){
    if(!TG63Current(s)||s.reading||s.busy||s.scheduled||!s.queue.count)return;s.scheduled=YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,16*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        s.scheduled=NO;if(!TG63Current(s)||s.busy||!s.queue.count)return;
        NSUInteger n=MIN(s.queue.count,TG63_BATCH);NSArray *ids=[s.queue.array subarrayWithRange:NSMakeRange(0,n)];
        for(NSNumber *key in ids)[s.queue removeObject:key];s.busy=YES;TGPerfMetric(@"emoji63_batch_ids",n);
        TG26RPC(@"messages.getCustomEmojiDocuments",@{@"document_id":ids},s.slot,NO,^(id result,NSString *error){
            if(!TG63Current(s))return;s.busy=NO;NSSet *requested=[NSSet setWithArray:ids];NSMutableDictionary *received=[NSMutableDictionary new];
            if(!error&&[result isKindOfClass:[NSArray class]])for(id raw in result){
                if(![raw isKindOfClass:[NSDictionary class]]||![requested containsObject:raw[@"id"]?:@0])continue;
                NSDictionary *doc=TG46EmojiMetadata(raw);if([doc[@"tg63Custom"] isEqual:@YES])received[doc[@"id"]]=doc;
            }
            NSDate *now=[NSDate date];BOOL dirty=NO;
            for(NSNumber *key in ids){
                NSDictionary *doc=received[key];if(doc){TG63Put(s,key,doc,now);[s.failed removeObjectForKey:key];dirty=YES;}
                else{if(s.failed.count>=TG63_CACHE)[s.failed removeAllObjects];s.failed[key]=[NSDate dateWithTimeIntervalSinceNow:error?15:120];}
                TG63ReplyPending(s,key,doc);
            }
            if(dirty)TG63Save(s);TG63Schedule(s);
        });
    });
}
static void TG63ResolveCustom(TG63EmojiState *s,NSNumber *key,TG63EmojiReply done){
    NSDictionary *doc=s.docs[key];
    if(doc&&[s.dates[key] timeIntervalSinceNow]>=-TG63_TTL){TG63Touch(s,key);TGPerfMetric(@"emoji63_metadata_hit",1);done(doc);return;}
    if(doc){TG63Remove(s,key);TG63Save(s);}
    if([s.failed[key] timeIntervalSinceNow]>0){done(nil);return;}
    NSMutableArray *wait=s.pending[key];if(wait){if(wait.count<TG63_WAITERS)[wait addObject:[done copy]];else done(nil);return;}
    if(s.pending.count>=TG63_PENDING){done(nil);return;}
    s.pending[key]=[NSMutableArray arrayWithObject:[done copy]];[s.queue addObject:key];TG63Schedule(s);
}
static void TG51ResolveEmoji(NSNumber *custom,NSString *text,NSString *slot,TG63EmojiReply done){
    if(!done)return;if(![NSThread isMainThread]||!TG46EmojiSlotOK(slot)||(!custom&&!text.length)){done(nil);return;}
    TG63EmojiState *s=TG63GetState(slot);
    if(custom){TG63ResolveCustom(s,custom,done);return;}
    if(s.standardReading){
        if(s.standardLoadWait.count>=64){done(nil);return;}
        __weak TG63EmojiState *weak=s;[s.standardLoadWait addObject:[^{if(TG63Current(weak))TG51ResolveEmoji(nil,text,slot,done);else done(nil);} copy]];return;
    }
    NSDictionary *cached=TG84ResolveEmoji(s.byText,text);if(cached){done(cached);return;}
    if(!s.standardBusy&&[s.standardNext timeIntervalSinceNow]>0){done(nil);return;}
    if(s.standardWait.count>=64){done(nil);return;}
    __weak TG63EmojiState *weak=s;[s.standardWait addObject:[^{TG63EmojiState *state=weak;done(TG63Current(state)?TG84ResolveEmoji(state.byText,text):nil);} copy]];
    if(s.standardBusy)return;s.standardBusy=YES;
    TG26RPC(@"messages.getStickerSet",@{@"stickerset":@{@"_":@"inputStickerSetAnimatedEmoji"},@"hash":@0},slot,NO,^(id result,NSString *error){
        if(!TG63Current(s))return;s.standardBusy=NO;s.standardNext=[NSDate dateWithTimeIntervalSinceNow:15];
        if(!error&&[result isKindOfClass:[NSDictionary class]]&&[result[@"_"] isEqual:@"messages.stickerSet"]){
            [s.byText removeAllObjects];NSMutableDictionary *byID=[NSMutableDictionary new];
            for(NSDictionary *raw in result[@"documents"]){NSDictionary *doc=TG46EmojiMetadata(raw);if(doc&&byID.count<2048){byID[doc[@"id"]]=doc;for(NSDictionary *attr in raw[@"attributes"]){NSString *alt=attr[@"alt"];if(([attr[@"_"] isEqual:@"documentAttributeSticker"]||[attr[@"_"] isEqual:@"documentAttributeCustomEmoji"])&&[alt isKindOfClass:[NSString class]]&&alt.length){NSString *key=TG46EmojiKey(alt);if(!s.byText[key]||(TG45AnimatedSticker(doc)&&!TG45AnimatedSticker(s.byText[key])))s.byText[key]=doc;}}}}
            for(NSDictionary *pack in result[@"packs"]){if(![pack[@"emoticon"] isKindOfClass:[NSString class]])continue;NSString *key=TG46EmojiKey(pack[@"emoticon"]);NSDictionary *best=s.byText[key];for(NSNumber *docID in pack[@"documents"]){NSDictionary *doc=byID[docID];if(doc&&(!best||(TG45AnimatedSticker(doc)&&!TG45AnimatedSticker(best))))best=doc;if(TG45AnimatedSticker(best))break;}if(best)s.byText[key]=best;if(s.byText.count>=2048)break;}
        }
        if(!error&&[result isKindOfClass:[NSDictionary class]]&&[result[@"_"] isEqual:@"messages.stickerSet"]&&s.byText.count){s.standardNext=[NSDate dateWithTimeIntervalSinceNow:3600];TG87SaveStandard(s);}
        NSArray *wait=[s.standardWait copy];[s.standardWait removeAllObjects];for(void (^cb)(void) in wait)cb();
    });
}
void TG51InvalidateCustomEmoji(NSNumber *documentID,NSString *slot){
    if([NSThread isMainThread]&&documentID&&TG63Current(TG63State)&&[slot isEqual:TG63State.slot]){if(TG63State.reading&&TG63State.invalidDuringRead.count<TG63_PENDING)[TG63State.invalidDuringRead addObject:documentID];TG63Remove(TG63State,documentID);[TG63State.failed removeObjectForKey:documentID];TG63Save(TG63State);}
}
void TG51ResolveCustomEmoji(NSNumber *documentID,NSString *slot,void (^done)(NSDictionary *)){
    if(![documentID isKindOfClass:[NSNumber class]]||!documentID.unsignedLongLongValue){if(done)done(nil);return;}
    TG51ResolveEmoji(documentID,nil,slot,done);
}
void TG46ResolveTextEmoji(NSDictionary *row,NSString *slot,void (^done)(NSDictionary *)){
    if(!done)return;if(!TG46EmojiCandidate(row)){done(nil);return;}
    TG51ResolveEmoji(TG46CustomID(row),TG46EmojiKey(row[@"text"]),slot,done);
}
void TG53InvalidateTextEmoji(NSDictionary *row,NSString *slot){
    if(![NSThread isMainThread]||!TG63Current(TG63State)||![slot isEqual:TG63State.slot])return;
    NSNumber *custom=TG46CustomID(row);
    if(custom)TG51InvalidateCustomEmoji(custom,slot);
    else{NSString *key=TG46EmojiKey(row[@"text"]);[TG63State.byText removeObjectForKey:key];NSString *base=TG84ToneBase(key,NULL);if(base)[TG63State.byText removeObjectForKey:base];TG63State.standardNext=nil;NSString *path=TG87StandardPath(slot);dispatch_async(TG63IO(),^{if(TG46EmojiSlotOK(slot))[[NSFileManager defaultManager] removeItemAtPath:path error:nil];});}
}
void TG53WarmEmoji(void){
    if(![NSThread isMainThread])return;
    const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;
    if(TG46EmojiSlotOK(slot))TG51ResolveEmoji(nil,@"😂",slot,^(NSDictionary *doc){(void)doc;});
}
// Input limits are checked before Foundation JSON parsing or path construction.
// Reaction catalog is account-scoped and independent of AnimatedEmoji.
static NSString *TG64CatalogSlot;
static NSDictionary *TG64Catalog,*TG70AroundCatalog;
static NSMutableArray *TG64CatalogWaiters;
static NSDate *TG64CatalogNext;
static NSUInteger TG64CatalogGeneration;
static NSUInteger TG66CatalogRequestSerial;
static NSDictionary *TG64ReactionDocument(NSDictionary *raw){
    if(![raw isKindOfClass:[NSDictionary class]])return nil;
    NSMutableDictionary *doc=[TGDocumentMetadata(@{@"document":raw}) mutableCopy];
    if(!doc)return nil;
    NSString *mime=doc[@"mime_type"];
    if([mime isEqual:@"image/webp"])doc[@"tgStaticSticker"]=@YES;
    else if([mime isEqual:@"application/x-tgsticker"])doc[@"tg45StickerKind"]=@"tgs";
    else if([mime isEqual:@"video/webm"])doc[@"tg45StickerKind"]=@"webm";
    else return nil;
    doc[@"w"]=@512;doc[@"h"]=@512;
    for(NSDictionary *a in raw[@"attributes"])if([a[@"_"] isEqual:@"documentAttributeImageSize"]||[a[@"_"] isEqual:@"documentAttributeVideo"]){doc[@"w"]=a[@"w"]?:@512;doc[@"h"]=a[@"h"]?:@512;}
    [doc removeObjectForKey:@"video"];[doc removeObjectForKey:@"tgGIF"];
    NSDictionary *valid=TG63ValidateMetadata(doc);if(!valid)return nil;
    NSMutableDictionary *safe=[NSMutableDictionary new];for(NSString *k in @[@"id",@"access_hash",@"file_reference",@"size",@"dc_id",@"name",@"mime_type",@"w",@"h",@"tgStaticSticker",@"tg45StickerKind"])if(valid[k])safe[k]=valid[k];return safe;
}

// Record stage counts, not account IDs, document IDs, references or message text.
static void TG66ReactionMetric(NSString *stage,NSUInteger n){
    TGPerfMetric([@"reaction66_" stringByAppendingString:stage],n);
}
static void TG66CatalogPrepare(NSString *slot){
    if([slot isEqual:TG64CatalogSlot])return;
    TG64CatalogGeneration++;TG64CatalogSlot=[slot copy];TG64Catalog=nil;TG70AroundCatalog=nil;TG64CatalogNext=nil;TG64CatalogWaiters=nil;
    // New key deliberately ignores the old static-only catalog.
    NSDictionary *saved=[[NSUserDefaults standardUserDefaults] dictionaryForKey:[@"TG66.Reactions." stringByAppendingString:slot]];
    if([saved[@"effectVersion"] integerValue]==1&&[saved[@"date"] isKindOfClass:[NSDate class]]&&[saved[@"date"] timeIntervalSinceNow]>-86400&&[saved[@"docs"] isKindOfClass:[NSDictionary class]]&&[saved[@"docs"] count]<=256){
        NSMutableDictionary *valid=[NSMutableDictionary new];
        for(NSString *key in saved[@"docs"]){NSDictionary *doc=TG63ValidateMetadata(saved[@"docs"][key]);if(doc)valid[key]=doc;}
        if(valid.count)TG64Catalog=[valid copy];
        NSMutableDictionary *effects=[NSMutableDictionary new];
        if([saved[@"around"] isKindOfClass:[NSDictionary class]]&&[saved[@"around"] count]<=256)for(NSString *key in saved[@"around"]){NSDictionary *doc=TG63ValidateMetadata(saved[@"around"][key]);if(doc&&TG45AnimatedSticker(doc))effects[key]=doc;}
        TG70AroundCatalog=[effects copy];
        TG66ReactionMetric(@"disk_catalog",valid.count);
    }
}
static void TG66CatalogFinish(void){
    NSArray *waiters=TG64CatalogWaiters;TG64CatalogWaiters=nil;
    for(NSArray *entry in waiters){void (^callback)(NSDictionary *)=entry[1];callback(TG64Catalog[entry[0]]);}
}
void TG66RememberReactionCatalog(NSArray *rows,NSString *slot){
    if(![NSThread isMainThread]||!TG46EmojiSlotOK(slot)||![rows isKindOfClass:[NSArray class]])return;
    TG66CatalogPrepare(slot);
    if(TG64Catalog&&!TG64CatalogWaiters)return;
    TG66ReactionMetric(@"rows_received",rows.count);
    NSMutableDictionary *docs=[NSMutableDictionary new],*effects=[NSMutableDictionary new];NSUInteger center=0,still=0,staticCount=0;
    for(NSDictionary *row in rows){
        if(docs.count>=256)break;
        if(![row isKindOfClass:[NSDictionary class]])continue;
        NSString *symbol=row[@"reaction"];if(![symbol isKindOfClass:[NSString class]]||!symbol.length||symbol.length>32)continue;
        // Actual reaction graphics: center animation, then select animation,
        // then the static icon if the animation document is unavailable.
        NSDictionary *doc=TG64ReactionDocument(row[@"center_icon"]);
        if(doc)center++;
        if(!doc){doc=TG64ReactionDocument(row[@"select_animation"]);if(doc)still++;}
        if(!doc){doc=TG64ReactionDocument(row[@"static_icon"]);if(doc)staticCount++;}
        if(doc){NSString *key=TG46EmojiKey(symbol);docs[key]=doc;
            NSDictionary *around=TG64ReactionDocument(row[@"around_animation"]);
            if(TG45AnimatedSticker(around))effects[key]=around;
        }
    }
    TG66ReactionMetric(@"center_documents",center);TG66ReactionMetric(@"select_documents",still);
    TG66ReactionMetric(@"static_documents",staticCount);TG66ReactionMetric(@"accepted_documents",docs.count);
    if(!docs.count)return;
    TG64Catalog=[docs copy];TG70AroundCatalog=[effects copy];TG64CatalogNext=nil;
    [[NSUserDefaults standardUserDefaults] setObject:@{@"date":[NSDate date],@"docs":TG64Catalog,@"around":TG70AroundCatalog,@"effectVersion":@1} forKey:[@"TG66.Reactions." stringByAppendingString:slot]];
    dispatch_async(TG63IO(),^{[[NSUserDefaults standardUserDefaults] synchronize];});
    // Policy RPC may have delivered while the independent request is queued.
    // Ignore older completion; don't discard its data if no catalog was saved.
    TG66CatalogRequestSerial++;TG66CatalogFinish();
}
void TG64InvalidateStandardReaction(NSString *slot){
    if(![NSThread isMainThread]||![slot isEqual:TG64CatalogSlot])return;
    if(TG64CatalogWaiters)return;
    TG64Catalog=nil;TG70AroundCatalog=nil;TG64CatalogNext=nil;
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:[@"TG66.Reactions." stringByAppendingString:slot]];
}
void TG64ResolveStandardReaction(NSString *emoji,NSString *slot,void (^done)(NSDictionary *)){
    if(!done)return;
    if(![NSThread isMainThread]||!TG46EmojiSlotOK(slot)||!emoji.length||emoji.length>32){done(nil);return;}
    TG66CatalogPrepare(slot);NSString *key=TG46EmojiKey(emoji);
    NSDictionary *hit=TG63ValidateMetadata(TG64Catalog[key]);
    if(hit||TG64Catalog||[TG64CatalogNext timeIntervalSinceNow]>0){done(hit);return;}
    if(TG64CatalogWaiters){if(TG64CatalogWaiters.count<128)[TG64CatalogWaiters addObject:@[key,[done copy]]];else done(nil);return;}
    TG64CatalogWaiters=[NSMutableArray arrayWithObject:@[key,[done copy]]];
    NSUInteger generation=TG64CatalogGeneration,serial=++TG66CatalogRequestSerial;
    const uint8_t request[]={0xac,0xa0,0xde,0x18,0,0,0,0};
    TG66ReactionMetric(@"rpc_requested",1);
    TG26RawRPC([NSData dataWithBytes:request length:sizeof(request)],@"messages.AvailableReactions",slot,NO,^(id result,NSString *error){
        if(generation!=TG64CatalogGeneration||serial!=TG66CatalogRequestSerial)return;
        if(!TG46EmojiSlotOK(slot)){TG64CatalogWaiters=nil;return;}
        NSArray *rows=[result isKindOfClass:[NSDictionary class]]?result[@"reactions"]:nil;
        TG66ReactionMetric(@"rpc_completed",1);TG66ReactionMetric(@"rpc_error",error.length?1:0);
        if(!error&&[rows isKindOfClass:[NSArray class]])TG66RememberReactionCatalog(rows,slot);
        if(TG64CatalogWaiters){TG64CatalogNext=[NSDate dateWithTimeIntervalSinceNow:10];TG66CatalogFinish();}
    });
}
NSDictionary *TG71CachedStandardReaction(NSString *emoji,NSString *slot){
    return [NSThread isMainThread]&&TG46EmojiSlotOK(slot)&&[slot isEqual:TG64CatalogSlot]&&emoji.length?TG64Catalog[TG46EmojiKey(emoji)]:nil;
}
NSDictionary *TG70ReactionAround(NSString *emoji,NSString *slot){
    if(![NSThread isMainThread]||!TG46EmojiSlotOK(slot)||!emoji.length)return nil;
    TG66CatalogPrepare(slot);return TG70AroundCatalog[TG46EmojiKey(emoji)];
}
void TG66WarmReactionCatalog(void){
    if(![NSThread isMainThread])return;
    const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;
    if(TG46EmojiSlotOK(slot)){TG66CatalogPrepare(slot);if(!TG64Catalog&&!TG64CatalogWaiters&&[TG64CatalogNext timeIntervalSinceNow]<=0)TG64ResolveStandardReaction(@"👍",slot,^(NSDictionary *doc){(void)doc;});}
}

#define TG45_JSON_MAX (2u*1024u*1024u)
#define TG45_NODES_MAX 120000u
#define TG45_DEPTH_MAX 48u
#define TG45_MAX_VERTICES 512u
#define TG45_MAX_FRAMES 24u

static BOOL JSONDepth(NSData *data){
    const unsigned char *p=data.bytes;NSUInteger depth=0;BOOL inString=NO,escape=NO;
    for(NSUInteger i=0;i<data.length;i++){
        unsigned char c=p[i];if(inString){if(escape)escape=NO;else if(c=='\\')escape=YES;else if(c=='"')inString=NO;continue;}
        if(c=='"')inString=YES;else if(c=='['||c=='{'){if(++depth>TG45_DEPTH_MAX)return NO;}else if(c==']'||c=='}'){if(!depth)return NO;depth--;}
    }return !depth&&!inString;
}
static NSMutableData *Inflated(NSString *path){
    NSDictionary *a=[[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL];if(![a[NSFileType] isEqual:NSFileTypeRegular]||![a fileSize]||[a fileSize]>256*1024)return nil;
    NSData *compressed=[NSData dataWithContentsOfFile:path];if(!compressed.length||compressed.length>256*1024)return nil;
    NSMutableData *output=[NSMutableData dataWithLength:TG45_JSON_MAX];z_stream z={0};z.next_in=(Bytef *)compressed.bytes;z.avail_in=(uInt)compressed.length;z.next_out=output.mutableBytes;z.avail_out=(uInt)output.length;
    if(inflateInit2(&z,15+16)!=Z_OK)return nil;int status=inflate(&z,Z_FINISH);NSUInteger len=z.total_out;BOOL ok=status==Z_STREAM_END&&z.avail_in==0&&len>0;inflateEnd(&z);if(!ok)return nil;output.length=len;return JSONDepth(output)?output:nil;
}
// Root-only TGS Fitzpatrick palette: packed unsigned 24-bit colors,
// not coordinates or transform magnitudes. Preserve the existing aggregate
// node limit and do not widen numeric validation anywhere else.
static BOOL TG60FitzOK(id palette,NSUInteger *count){
    if(![palette isKindOfClass:[NSArray class]]||[palette count]>256)return NO;
    NSUInteger used=1;
    for(id row in palette){
        if(![row isKindOfClass:[NSDictionary class]]||![row count]||[row count]>6||!row[@"o"])return NO;
        used++;
        for(id key in row){
            if(![key isKindOfClass:[NSString class]]||!([key isEqual:@"o"]||[key isEqual:@"f12"]||[key isEqual:@"f3"]||[key isEqual:@"f4"]||[key isEqual:@"f5"]||[key isEqual:@"f6"]))return NO;
            id value=row[key];if(![value isKindOfClass:[NSNumber class]])return NO;
            double n=[value doubleValue];if(!isfinite(n)||n<0||n>0xFFFFFF||floor(n)!=n)return NO;
            used++;
        }
    }
    if(*count>TG45_NODES_MAX||used>TG45_NODES_MAX-*count)return NO;
    *count+=used;return YES;
}
static BOOL TreeOK(id value,NSUInteger depth,NSUInteger *count){
    if(depth>TG45_DEPTH_MAX||++*count>TG45_NODES_MAX)return NO;
    if([value isKindOfClass:[NSNumber class]]){double n=[value doubleValue];return isfinite(n)&&fabs(n)<=1000000;}
    if([value isKindOfClass:[NSString class]])return [value length]<=4096;
    if(value==[NSNull null])return YES;
    if([value isKindOfClass:[NSArray class]]){if([value count]>4096)return NO;for(id child in value)if(!TreeOK(child,depth+1,count))return NO;return YES;}
    if([value isKindOfClass:[NSDictionary class]]){
        if([value count]>128)return NO;
        for(id key in value){
            if(![key isKindOfClass:[NSString class]])return NO;
            if(depth==0&&[key isEqual:@"fitz"]&&TG60FitzOK(value[key],count))continue;
            if(!TreeOK(value[key],depth+1,count))return NO;
        }
        return YES;
    }
    return NO;
}
static NSArray *TG54Arr(id x){return [x isKindOfClass:[NSArray class]]?x:@[];}
static NSDictionary *TG54Dict(id x){return [x isKindOfClass:[NSDictionary class]]?x:@{};}
static double TG54Number(id x,double fallback){return [x isKindOfClass:[NSNumber class]]?[x doubleValue]:fallback;}
static double TG54Limit(double x,double lo,double hi){return MIN(hi,MAX(lo,x));}
static double TG54Component(id x,NSUInteger i,double fallback){NSArray *a=TG54Arr(x);return i<a.count?TG54Number(a[i],fallback):i==0?TG54Number(x,fallback):fallback;}
static double TG54Cubic(double p,double q,double u){double v=1-u;return 3*v*v*u*p+3*v*u*u*q+u*u*u;}
static double TG54Eased(NSDictionary *key,double u){
    NSDictionary *o=TG54Dict(key[@"o"]),*i=TG54Dict(key[@"i"]);if(!o.count||!i.count)return u;
    double x1=TG54Limit(TG54Component(o[@"x"],0,0),0,1),x2=TG54Limit(TG54Component(i[@"x"],0,1),0,1),y1=TG54Component(o[@"y"],0,0),y2=TG54Component(i[@"y"],0,1);
    double lo=0,hi=1;for(int j=0;j<14;j++){double mid=(lo+hi)/2;if(TG54Cubic(x1,x2,mid)<u)lo=mid;else hi=mid;}return TG54Limit(TG54Cubic(y1,y2,(lo+hi)/2),-2,3);
}
static id TG54Mix(id a,id b,double u,NSUInteger depth){
    if(depth>6||!a||!b)return a?:b;
    if([a isKindOfClass:[NSNumber class]]&&[b isKindOfClass:[NSNumber class]])return @([a doubleValue]+([b doubleValue]-[a doubleValue])*u);
    if([a isKindOfClass:[NSArray class]]&&[b isKindOfClass:[NSArray class]]&&[a count]==[b count]&&[a count]<=TG45_MAX_VERTICES){NSMutableArray *v=[NSMutableArray new];for(NSUInteger j=0;j<[a count];j++)[v addObject:TG54Mix(a[j],b[j],u,depth+1)?:@0];return v;}
    if([a isKindOfClass:[NSDictionary class]]&&[b isKindOfClass:[NSDictionary class]]&&a[@"v"]&&b[@"v"]){return @{@"v":TG54Mix(a[@"v"],b[@"v"],u,depth+1)?:@[],@"i":TG54Mix(a[@"i"],b[@"i"],u,depth+1)?:@[],@"o":TG54Mix(a[@"o"],b[@"o"],u,depth+1)?:@[],@"c":a[@"c"]?:@NO};}
    return a;
}
static id TG58Evaluate(id property,double t){
    NSDictionary *p=TG54Dict(property);id k=p.count?p[@"k"]:property;NSArray *keys=TG54Arr(k);
    if(!keys.count||![keys[0] isKindOfClass:[NSDictionary class]]||!keys[0][@"t"])return k;
    NSUInteger lo=0,hi=keys.count;while(lo+1<hi){NSUInteger mid=lo+(hi-lo)/2;if(TG54Number(TG54Dict(keys[mid])[@"t"],DBL_MAX)<=t)lo=mid;else hi=mid;}NSUInteger idx=lo;
    NSDictionary *a=TG54Dict(keys[idx]),*b=idx+1<keys.count?TG54Dict(keys[idx+1]):nil;
    id begin=a[@"s"];if(!begin&&idx)begin=TG54Dict(keys[idx-1])[@"e"]?:TG54Dict(keys[idx-1])[@"s"];if(!begin)return nil;
    double l=TG54Number(a[@"t"],t),r=TG54Number(b[@"t"],l);if(!b||r<=l||[a[@"h"] boolValue])return begin;
    double u=TG54Eased(a,TG54Limit((t-l)/(r-l),0,1));id end=a[@"e"]?:b[@"s"]?:begin;
    if(TG54Arr(a[@"to"]).count>=2&&TG54Arr(a[@"ti"]).count>=2&&TG54Arr(begin).count>=2&&TG54Arr(end).count>=2){
        double v=1-u;NSMutableArray *point=[NSMutableArray new];for(NSUInteger j=0;j<2;j++){double p0=TG54Component(begin,j,0),p3=TG54Component(end,j,0),p1=p0+TG54Component(a[@"to"],j,0),p2=p3+TG54Component(a[@"ti"],j,0);[point addObject:@(v*v*v*p0+3*v*v*u*p1+3*v*u*u*p2+u*u*u*p3)];}return point;
    }return TG54Mix(begin,end,u,0);
}
// Per job: the JSON tree is immutable. Use identity, never recursive NSDictionary hashing.
static NSString * const TG58ContextKey=@"TG58RenderContext";
static NSMapTable *TG58IdentityMap(void){
    return [NSMapTable mapTableWithKeyOptions:NSPointerFunctionsStrongMemory|NSPointerFunctionsObjectPointerPersonality valueOptions:NSPointerFunctionsStrongMemory];
}
@interface TG58RenderContext : NSObject
@property(nonatomic,strong) NSMapTable *paths,*values;
@property(nonatomic) NSUInteger pathHits,pathMisses,valueHits;
@end
@implementation TG58RenderContext
- (instancetype)init{if((self=[super init])){self.paths=TG58IdentityMap();self.values=TG58IdentityMap();}return self;}
@end
static TG58RenderContext *TG58Context(void){return [NSThread currentThread].threadDictionary[TG58ContextKey];}
static BOOL TG58Animated(id property){
    id k=[property isKindOfClass:[NSDictionary class]]?property[@"k"]:property;
    NSArray *a=TG54Arr(k);return a.count&&[a[0] isKindOfClass:[NSDictionary class]]&&a[0][@"t"]!=nil;
}
static id TG54Value(id property,double t){
    if(!TG58Animated(property)){NSDictionary *p=TG54Dict(property);return p.count?p[@"k"]:property;}
    TG58RenderContext *cache=TG58Context();NSArray *entry=[cache.values objectForKey:property];
    if(entry&&[entry[0] doubleValue]==t){cache.valueHits++;return entry[1]==[NSNull null]?nil:entry[1];}
    id value=TG58Evaluate(property,t);
    if(cache&&cache.values.count<1024)[cache.values setObject:@[@(t),value?:[NSNull null]] forKey:property];
    return value;
}
static double TG54Scalar(id p,double t,double fallback){return TG54Component(TG54Value(p,t),0,fallback);}
static CGPoint TG45Point(id p,double t,CGPoint fallback){id v=TG54Value(p,t);return CGPointMake(TG54Component(v,0,fallback.x),TG54Component(v,1,fallback.y));}
static CGPoint TG54At(NSArray *a,NSUInteger i){return i<a.count?CGPointMake(TG54Component(a[i],0,0),TG54Component(a[i],1,0)):CGPointZero;}
static CGPoint TG54Plus(CGPoint a,CGPoint b){return CGPointMake(a.x+b.x,a.y+b.y);}
static CGAffineTransform TG54TransformMatrix(NSDictionary *tr,double t){
    CGPoint a=TG45Point(tr[@"a"],t,CGPointZero),p=TG45Point(tr[@"p"],t,CGPointZero),s=TG45Point(tr[@"s"],t,CGPointMake(100,100));
    NSDictionary *split=TG54Dict(tr[@"p"]);if([split[@"s"] boolValue])p=CGPointMake(TG54Scalar(split[@"x"],t,0),TG54Scalar(split[@"y"],t,0));
    CGAffineTransform m=CGAffineTransformMakeTranslation(p.x,p.y);
    m=CGAffineTransformRotate(m,TG54Scalar(tr[@"r"]?:tr[@"rz"],t,0)*M_PI/180.0);
    m=CGAffineTransformScale(m,TG54Limit(s.x/100,-20,20),TG54Limit(s.y/100,-20,20));
    return CGAffineTransformTranslate(m,-a.x,-a.y);
}
static void TG54Transform(CGContextRef c,NSDictionary *tr,double t){CGContextConcatCTM(c,TG54TransformMatrix(tr,t));}
static CGPathRef TG58BuildShapePath(NSDictionary *shape,double t){
    NSString *type=shape[@"ty"];CGMutablePathRef path=CGPathCreateMutable();if(!path)return NULL;
    if([type isEqual:@"sh"]){
        id v=TG54Value(shape[@"ks"],t);if([v isKindOfClass:[NSArray class]])v=[v firstObject];NSDictionary *d=TG54Dict(v);NSArray *points=TG54Arr(d[@"v"]),*in=TG54Arr(d[@"i"]),*out=TG54Arr(d[@"o"]);
        NSUInteger n=points.count;if(!n||n>TG45_MAX_VERTICES||in.count!=n||out.count!=n){CGPathRelease(path);return NULL;}
        CGPoint start=TG54At(points,0);CGPathMoveToPoint(path,NULL,start.x,start.y);BOOL close=[d[@"c"] boolValue];
        for(NSUInteger j=1;j<n+(close?1:0);j++){NSUInteger last=(j-1)%n,next=j%n;CGPoint p=TG54At(points,last),q=TG54At(points,next),c1=TG54Plus(p,TG54At(out,last)),c2=TG54Plus(q,TG54At(in,next));CGPathAddCurveToPoint(path,NULL,c1.x,c1.y,c2.x,c2.y,q.x,q.y);}if(close)CGPathCloseSubpath(path);
    }else if([type isEqual:@"el"]||[type isEqual:@"rc"]){
        CGPoint p=TG45Point(shape[@"p"],t,CGPointZero),s=TG45Point(shape[@"s"],t,CGPointZero);CGRect rect=CGRectMake(p.x-fabs(s.x)/2,p.y-fabs(s.y)/2,fabs(s.x),fabs(s.y));
        BOOL reverse=[shape[@"d"] intValue]==3;
        if([type isEqual:@"el"]){
            CGFloat rx=rect.size.width/2,ry=rect.size.height/2,k=.5522847498307936f,dx=reverse?-rx:rx;
            CGPathMoveToPoint(path,NULL,p.x,p.y-ry);
            CGPathAddCurveToPoint(path,NULL,p.x+k*dx,p.y-ry,p.x+dx,p.y-k*ry,p.x+dx,p.y);
            CGPathAddCurveToPoint(path,NULL,p.x+dx,p.y+k*ry,p.x+k*dx,p.y+ry,p.x,p.y+ry);
            CGPathAddCurveToPoint(path,NULL,p.x-k*dx,p.y+ry,p.x-dx,p.y+k*ry,p.x-dx,p.y);
            CGPathAddCurveToPoint(path,NULL,p.x-dx,p.y-k*ry,p.x-k*dx,p.y-ry,p.x,p.y-ry);
            CGPathCloseSubpath(path);
        }else{CGFloat n=TG54Limit(TG54Scalar(shape[@"r"],t,0),0,MIN(rect.size.width,rect.size.height)/2);
            // Same bounds, opposite winding for nonzero-fill holes.
            CGAffineTransform mirror=CGAffineTransformMake(-1,0,0,1,2*p.x,0);
            const CGAffineTransform *m=reverse?&mirror:NULL;
            if(n)CGPathAddRoundedRect(path,m,rect,n,n);else CGPathAddRect(path,m,rect);}
    }else if([type isEqual:@"sr"]){
        CGPoint p=TG45Point(shape[@"p"],t,CGPointZero);unsigned n=(unsigned)TG54Limit(round(TG54Scalar(shape[@"pt"],t,5)),2,64);BOOL star=[shape[@"sy"] intValue]==1;double outer=fabs(TG54Scalar(shape[@"or"],t,0)),inner=fabs(TG54Scalar(shape[@"ir"],t,outer/2)),rot=(TG54Scalar(shape[@"r"],t,0)-90)*M_PI/180;unsigned total=star?n*2:n;
        for(unsigned j=0;j<total;j++){double ang=rot+([shape[@"d"] intValue]==3?-1:1)*2*M_PI*j/total,r=(star&&j%2)?inner:outer;CGFloat x=p.x+cos(ang)*r,y=p.y+sin(ang)*r;if(!j)CGPathMoveToPoint(path,NULL,x,y);else CGPathAddLineToPoint(path,NULL,x,y);}CGPathCloseSubpath(path);
    }else{CGPathRelease(path);return NULL;}return path;
}
// Cache immutable local geometry separately from animated transforms and paint.
static BOOL TG58StaticShape(NSDictionary *shape){
    NSString *ty=shape[@"ty"];
    if([ty isEqual:@"sh"])return !TG58Animated(shape[@"ks"]);
    if([ty isEqual:@"el"]||[ty isEqual:@"rc"])return !TG58Animated(shape[@"p"])&&!TG58Animated(shape[@"s"])&&!TG58Animated(shape[@"r"]);
    if([ty isEqual:@"sr"])return !TG58Animated(shape[@"p"])&&!TG58Animated(shape[@"pt"])&&!TG58Animated(shape[@"or"])&&!TG58Animated(shape[@"ir"])&&!TG58Animated(shape[@"r"]);
    return NO;
}
static CGPathRef TG54ShapePath(NSDictionary *shape,double t){
    TG58RenderContext *cache=TG58Context();
    if(!cache)return TG58BuildShapePath(shape,t);
    id hit=[cache.paths objectForKey:shape];
    if(hit){cache.pathHits++;return hit==[NSNull null]?NULL:CGPathRetain((__bridge CGPathRef)hit);}
    if(!TG58StaticShape(shape))return TG58BuildShapePath(shape,t);
    cache.pathMisses++;CGPathRef path=TG58BuildShapePath(shape,t);
    if(cache.paths.count<256)[cache.paths setObject:path?(__bridge id)path:[NSNull null] forKey:shape];
    return path;
}
// Approximate Trim Paths with bounded polyline subdivision. Preserve move-to
// discontinuities; split wrapped ranges without connecting separate subpaths.
#define TG46_TRIM_MAX 2048u
typedef struct {CGPoint a,b;double length;BOOL move;} TG46TrimSegment;
typedef struct {TG46TrimSegment *segments;NSUInteger count;CGPoint current,start;BOOL move,overflow;} TG46TrimState;
static CGPoint TG46Lerp(CGPoint a,CGPoint b,double t){return CGPointMake(a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t);}
static void TG46TrimLine(TG46TrimState *s,CGPoint p){
    if(s->overflow)return;if(s->count>=TG46_TRIM_MAX){s->overflow=YES;return;}
    double length=hypot(p.x-s->current.x,p.y-s->current.y);if(length>1e-5){s->segments[s->count++]=(TG46TrimSegment){s->current,p,length,s->move};s->move=NO;}s->current=p;
}
static void TG46TrimApply(void *opaque,const CGPathElement *e){
    TG46TrimState *s=opaque;if(s->overflow)return;CGPoint start=s->current;
    switch(e->type){
    case kCGPathElementMoveToPoint:s->current=s->start=e->points[0];s->move=YES;break;
    case kCGPathElementAddLineToPoint:TG46TrimLine(s,e->points[0]);break;
    case kCGPathElementAddQuadCurveToPoint:for(int i=1;i<=12;i++){double u=i/12.0;TG46TrimLine(s,TG46Lerp(TG46Lerp(start,e->points[0],u),TG46Lerp(e->points[0],e->points[1],u),u));}break;
    case kCGPathElementAddCurveToPoint:for(int i=1;i<=16;i++){double u=i/16.0;CGPoint a=TG46Lerp(start,e->points[0],u),b=TG46Lerp(e->points[0],e->points[1],u),c=TG46Lerp(e->points[1],e->points[2],u);TG46TrimLine(s,TG46Lerp(TG46Lerp(a,b,u),TG46Lerp(b,c,u),u));}break;
    case kCGPathElementCloseSubpath:TG46TrimLine(s,s->start);s->move=YES;break;
    }
}
static void TG46TrimRange(CGMutablePathRef out,TG46TrimState *s,double from,double to){
    double at=0;BOOL move=YES;for(NSUInteger i=0;i<s->count;i++){TG46TrimSegment seg=s->segments[i];double end=at+seg.length,lo=MAX(from,at),hi=MIN(to,end);if(hi>lo){CGPoint a=TG46Lerp(seg.a,seg.b,(lo-at)/seg.length),b=TG46Lerp(seg.a,seg.b,(hi-at)/seg.length);if(move||seg.move||lo>at)CGPathMoveToPoint(out,NULL,a.x,a.y);CGPathAddLineToPoint(out,NULL,b.x,b.y);move=NO;}at=end;if(at>=to)break;}
}
static CGPathRef TG46TrimPath(CGPathRef path,NSDictionary *trim,double t){
    if([trim[@"m"] intValue]==2)return NULL; // per-shape trim needs separate geometry order
    double a=TG54Limit(TG54Scalar(trim[@"s"],t,0)/100,0,1),b=TG54Limit(TG54Scalar(trim[@"e"],t,100)/100,0,1);
    double span=fabs(b-a);if(span>=.99999)return CGPathCreateCopy(path);
    CGMutablePathRef out=CGPathCreateMutable();if(!out)return NULL;if(span<=.00001)return out;
    TG46TrimState state={0};state.segments=calloc(TG46_TRIM_MAX,sizeof(TG46TrimSegment));state.move=YES;if(!state.segments){CGPathRelease(out);return NULL;}
    CGPathApply(path,&state,TG46TrimApply);if(state.overflow){free(state.segments);CGPathRelease(out);return NULL;}
    double length=0;for(NSUInteger i=0;i<state.count;i++)length+=state.segments[i].length;
    double start=fmod(MIN(a,b)+TG54Scalar(trim[@"o"],t,0)/360,1);if(start<0)start+=1;double finish=start+span;
    if(length>0){TG46TrimRange(out,&state,start*length,MIN(1,finish)*length);if(finish>1)TG46TrimRange(out,&state,0,(finish-1)*length);}free(state.segments);return out;
}
static BOOL TG54IsPath(NSString *t){return [t isEqual:@"sh"]||[t isEqual:@"el"]||[t isEqual:@"rc"]||[t isEqual:@"sr"];}
static void TG54SetColor(CGContextRef c,id p,double t,BOOL stroke){
    id v=TG54Value(p,t);CGFloat r=TG54Limit(TG54Component(v,0,0),0,1),g=TG54Limit(TG54Component(v,1,0),0,1),b=TG54Limit(TG54Component(v,2,0),0,1),a=TG54Limit(TG54Component(v,3,1),0,1);
    if(stroke)CGContextSetRGBStrokeColor(c,r,g,b,a);else CGContextSetRGBFillColor(c,r,g,b,a);
}
static CGFloat TG54GradientComponent(NSArray *v,NSUInteger start,NSUInteger count,NSUInteger stride,NSUInteger component,double pos){
    NSUInteger i=0;while(i+1<count&&TG54Number(v[start+(i+1)*stride],0)<=pos)i++;
    double x=TG54Number(v[start+i*stride],0),a=TG54Number(v[start+i*stride+component],0);
    if(i+1==count||pos<=x)return TG54Limit(a,0,1);
    double next=TG54Number(v[start+(i+1)*stride],1),b=TG54Number(v[start+(i+1)*stride+component],0);
    return TG54Limit(a+(b-a)*TG54Limit((pos-x)/MAX(1e-6,next-x),0,1),0,1);
}
static BOOL TG54Gradient(CGContextRef c,NSDictionary *style,double t){
    NSDictionary *g=TG54Dict(style[@"g"]);NSArray *v=TG54Arr(TG54Value(g[@"k"],t));NSUInteger n=(NSUInteger)TG54Limit(TG54Number(g[@"p"],0),0,32);if(n<2||v.count<n*4)return NO;
    NSUInteger extra=v.count-n*4;if(extra%2||extra>64)return NO;NSUInteger alphaCount=extra/2;
    for(NSUInteger j=1;j<n;j++)if(TG54Number(v[j*4],0)<TG54Number(v[(j-1)*4],0))return NO;
    for(NSUInteger j=1;j<alphaCount;j++)if(TG54Number(v[n*4+j*2],0)<TG54Number(v[n*4+(j-1)*2],0))return NO;
    CGFloat values[256],locations[64];NSUInteger ci=0,ai=0,total=0;
    while(ci<n||ai<alphaCount){
        double cp=ci<n?TG54Number(v[ci*4],0):DBL_MAX,ap=ai<alphaCount?TG54Number(v[n*4+ai*2],0):DBL_MAX;
        double pos=MIN(cp,ap);locations[total]=TG54Limit(pos,0,1);
        for(NSUInteger k=0;k<3;k++)values[total*4+k]=cp<=ap?TG54Limit(TG54Number(v[ci*4+k+1],0),0,1):TG54GradientComponent(v,0,n,4,k+1,pos);
        values[total*4+3]=!alphaCount?1:ap<=cp?TG54Limit(TG54Number(v[n*4+ai*2+1],1),0,1):TG54GradientComponent(v,n*4,alphaCount,2,1,pos);
        total++;if(cp<=ap)ci++;if(ap<=cp)ai++;
    }
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();CGGradientRef grad=cs?CGGradientCreateWithColorComponents(cs,values,locations,total):NULL;if(cs)CGColorSpaceRelease(cs);if(!grad)return NO;
    CGPoint start=TG45Point(style[@"s"],t,CGPointZero),end=TG45Point(style[@"e"],t,CGPointZero);
    if([style[@"t"] intValue]==2){double radius=MAX(.01,hypot(end.x-start.x,end.y-start.y)),angle=atan2(end.y-start.y,end.x-start.x)+TG54Scalar(style[@"a"],t,0)*M_PI/180.0;
        double highlight=TG54Limit(TG54Scalar(style[@"h"],t,0)/100,-.999,.999)*radius;
        CGPoint focus=CGPointMake(start.x+cos(angle)*highlight,start.y+sin(angle)*highlight);
        CGContextDrawRadialGradient(c,grad,focus,0,start,radius,kCGGradientDrawsBeforeStartLocation|kCGGradientDrawsAfterEndLocation);
    }else CGContextDrawLinearGradient(c,grad,start,end,kCGGradientDrawsBeforeStartLocation|kCGGradientDrawsAfterEndLocation);
    CGGradientRelease(grad);return YES;
}
static BOOL TG54DrawGroup(CGContextRef c,NSArray *items,double t,NSUInteger depth,NSUInteger *budget);
static BOOL TG54DrawStyles(CGContextRef c,CGPathRef path,NSArray *styles,double t){
    for(NSDictionary *s in [styles reverseObjectEnumerator]){
        NSString *ty=s[@"ty"];if([s[@"hd"] boolValue])continue;CGContextSaveGState(c);CGContextSetAlpha(c,TG54Limit(TG54Scalar(s[@"o"],t,100)/100,0,1));CGContextAddPath(c,path);
        if([ty isEqual:@"fl"]){TG54SetColor(c,s[@"c"],t,NO);if([s[@"r"] intValue]==2)CGContextEOFillPath(c);else CGContextFillPath(c);}
        else if([ty isEqual:@"gf"]){if([s[@"r"] intValue]==2)CGContextEOClip(c);else CGContextClip(c);if(!TG54Gradient(c,s,t)){CGContextRestoreGState(c);return NO;}}
        else if([ty isEqual:@"st"]||[ty isEqual:@"gs"]){
            CGContextSetLineWidth(c,TG54Limit(TG54Scalar(s[@"w"],t,1),0,512));CGContextSetLineCap(c,(CGLineCap)TG54Limit([s[@"lc"] intValue]-1,0,2));CGContextSetLineJoin(c,(CGLineJoin)TG54Limit([s[@"lj"] intValue]-1,0,2));CGContextSetMiterLimit(c,TG54Limit(TG54Scalar(s[@"ml"],t,4),1,20));
            NSArray *dashes=TG54Arr(s[@"d"]);CGFloat dash[16],offset=0;NSUInteger count=0;for(NSDictionary *entry in dashes){if([entry[@"n"] isEqual:@"o"])offset=TG54Scalar(entry[@"v"],t,0);else if(count<16)dash[count++]=MAX(.1,TG54Scalar(entry[@"v"],t,1));}if(count)CGContextSetLineDash(c,offset,dash,count);
            if([ty isEqual:@"gs"]){CGContextReplacePathWithStrokedPath(c);CGContextClip(c);if(!TG54Gradient(c,s,t)){CGContextRestoreGState(c);return NO;}}else{TG54SetColor(c,s[@"c"],t,YES);CGContextStrokePath(c);}
        }else{CGContextRestoreGState(c);return NO;}CGContextRestoreGState(c);
    }return YES;
}
static BOOL TG54IsStyle(NSString *ty){return [ty isEqual:@"fl"]||[ty isEqual:@"st"]||[ty isEqual:@"gf"]||[ty isEqual:@"gs"];}
// Collect only geometry preceding the requested style. Groups contribute their
// transformed geometry to ancestor styles, but also draw their own styles in stack order.
static BOOL TG54CollectPaths(CGMutablePathRef out,NSArray *items,NSUInteger limit,double t,NSUInteger depth,NSUInteger *budget){
    if(depth>12||items.count>512||*budget<items.count)return NO;*budget-=items.count;
    NSUInteger trimIndex=NSNotFound;NSDictionary *trim=nil;
    for(NSUInteger i=0;i<items.count;i++){NSDictionary *item=items[i];if([item[@"hd"] boolValue])continue;
        if([item[@"ty"] isEqual:@"tm"]){if(trim)return NO;trim=item;trimIndex=i;}
    }
    CGMutablePathRef before=trim?CGPathCreateMutable():out,after=trim?CGPathCreateMutable():out;BOOL ok=before&&after;
    for(NSUInteger i=0;i<MIN(limit,items.count)&&ok;i++){
        NSDictionary *item=items[i];if([item[@"hd"] boolValue])continue;NSString *ty=item[@"ty"];CGMutablePathRef dst=i<trimIndex?before:after;
        if(TG54IsPath(ty)){
            id v=TG54Value(item[@"ks"],t);if([v isKindOfClass:[NSArray class]])v=[v firstObject];
            NSUInteger n=MAX(8u,TG54Arr(TG54Dict(v)[@"v"]).count);if(*budget<n){ok=NO;break;}*budget-=n;
            CGPathRef path=TG54ShapePath(item,t);if(!path){ok=NO;break;}CGPathAddPath(dst,NULL,path);CGPathRelease(path);
        }else if([ty isEqual:@"gr"]){
            NSArray *children=TG54Arr(item[@"it"]);CGMutablePathRef child=CGPathCreateMutable();if(!child){ok=NO;break;}
            CGAffineTransform transform=CGAffineTransformIdentity;
            for(NSDictionary *part in children)if([part[@"ty"] isEqual:@"tr"]&&![part[@"hd"] boolValue])transform=TG54TransformMatrix(part,t);
            ok=TG54CollectPaths(child,children,children.count,t,depth+1,budget);
            if(ok)CGPathAddPath(dst,&transform,child);CGPathRelease(child);
        }else if(!TG54IsStyle(ty)&&![ty isEqual:@"tm"]&&![ty isEqual:@"tr"]){ok=NO;}
    }
    if(ok&&trim){
        if(trim&&!CGPathIsEmpty(before)){CGPathRef trimmed=TG46TrimPath(before,trim,t);if(trimmed){CGPathAddPath(out,NULL,trimmed);CGPathRelease(trimmed);}else ok=NO;}
        else CGPathAddPath(out,NULL,before);
        if(ok)CGPathAddPath(out,NULL,after);
    }
    if(trim){if(before)CGPathRelease(before);if(after)CGPathRelease(after);}return ok;
}
static BOOL TG54DrawGroup(CGContextRef c,NSArray *items,double t,NSUInteger depth,NSUInteger *budget){
    if(depth>12||items.count>512||*budget<items.count)return NO;*budget-=items.count;CGContextSaveGState(c);
    BOOL opaqueGroup=NO;
    for(NSDictionary *item in items)if([item[@"ty"] isEqual:@"tr"]&&![item[@"hd"] boolValue]){TG54Transform(c,item,t);double alpha=TG54Limit(TG54Scalar(item[@"o"],t,100)/100,0,1);CGContextSetAlpha(c,alpha);opaqueGroup=alpha==1;}
    // Common Lottie repeater: render the preceding shape group with bounded
    // translated/rotated/scaled copies; reject unsupported placement.
    NSUInteger repeatIndex=NSNotFound;for(NSUInteger j=0;j<items.count;j++)if([items[j][@"ty"] isEqual:@"rp"]&&![items[j][@"hd"] boolValue]){if(repeatIndex!=NSNotFound){CGContextRestoreGState(c);return NO;}repeatIndex=j;}
    if(repeatIndex!=NSNotFound){
        NSDictionary *rp=items[repeatIndex];for(NSUInteger j=repeatIndex+1;j<items.count;j++)if(![items[j][@"ty"] isEqual:@"tr"]&&![items[j][@"hd"] boolValue]){CGContextRestoreGState(c);return NO;}
        double copies=TG54Scalar(rp[@"c"],t,0),offset=TG54Scalar(rp[@"o"],t,0);if(copies<0||copies>32||fabs(offset)>32){CGContextRestoreGState(c);return NO;}
        NSArray *prefix=[items subarrayWithRange:NSMakeRange(0,repeatIndex)];NSDictionary *tr=TG54Dict(rp[@"tr"]);CGPoint a=TG45Point(tr[@"a"],t,CGPointZero),p=TG45Point(tr[@"p"],t,CGPointZero),scale=TG45Point(tr[@"s"],t,CGPointMake(100,100));
        if(scale.x<=0||scale.y<=0){CGContextRestoreGState(c);return NO;}
        NSUInteger n=(NSUInteger)ceil(copies);BOOL ok=YES;CGContextBeginTransparencyLayer(c,NULL);
        for(NSUInteger j=0;j<n&&ok;j++){NSUInteger idx=[rp[@"m"] intValue]==2?j:n-1-j;double k=idx+offset;CGFloat sx=TG54Limit(pow(scale.x/100,k),.001,20),sy=TG54Limit(pow(scale.y/100,k),.001,20);
            CGContextSaveGState(c);CGContextTranslateCTM(c,p.x*k+a.x,p.y*k+a.y);CGContextRotateCTM(c,TG54Scalar(tr[@"r"],t,0)*k*M_PI/180);CGContextScaleCTM(c,sx,sy);CGContextTranslateCTM(c,-a.x,-a.y);
            double start=TG54Scalar(tr[@"so"],t,100),end=TG54Scalar(tr[@"eo"],t,100);CGContextSetAlpha(c,TG54Limit((start+(end-start)*(n>1?(double)idx/(n-1):0))/100,0,1)*TG54Limit(copies-idx,0,1));
            ok=TG54DrawGroup(c,prefix,t,depth+1,budget);CGContextRestoreGState(c);
        }CGContextEndTransparencyLayer(c);CGContextRestoreGState(c);return ok;
    }
    if(!opaqueGroup)CGContextBeginTransparencyLayer(c,NULL);
    BOOL ok=YES;NSUInteger trims=0;
    // Validate the group even when no style is present; unsupported operations
    // must not silently turn into a successful but incomplete frame.
    for(NSDictionary *item in items){if([item[@"hd"] boolValue])continue;NSString *ty=item[@"ty"];
        if([ty isEqual:@"tm"]){if(++trims>1){ok=NO;break;}}
        else if(!TG54IsPath(ty)&&!TG54IsStyle(ty)&&![ty isEqual:@"gr"]&&![ty isEqual:@"tr"]){NSLog(@"[TGS54] unsupported shape %@",ty);ok=NO;break;}
    }
    // Lottie stack: first item is frontmost. Each paint operation sees only
    // preceding geometry, never a path belonging to a later paint operation.
    for(NSInteger j=(NSInteger)items.count-1;j>=0&&ok;j--){
        NSDictionary *item=items[j];if([item[@"hd"] boolValue])continue;NSString *ty=item[@"ty"];
        if([ty isEqual:@"gr"])ok=TG54DrawGroup(c,TG54Arr(item[@"it"]),t,depth+1,budget);
        else if(TG54IsStyle(ty)){
            CGMutablePathRef paths=CGPathCreateMutable();if(!paths){ok=NO;break;}
            ok=TG54CollectPaths(paths,items,(NSUInteger)j,t,depth,budget);
            if(ok&&!CGPathIsEmpty(paths))ok=TG54DrawStyles(c,paths,@[item],t);
            CGPathRelease(paths);
        }
    }
    if(!opaqueGroup)CGContextEndTransparencyLayer(c);CGContextRestoreGState(c);return ok;
}
static BOOL TG54DrawLayers(CGContextRef c,NSArray *layers,NSDictionary *assets,double t,NSUInteger depth,NSUInteger *budget);
static BOOL TG51LayerVisible(NSDictionary *l,double t){return ![l[@"hd"] boolValue]&&t>=TG54Number(l[@"ip"],-DBL_MAX)&&t<TG54Number(l[@"op"],DBL_MAX);}
static CGBlendMode TG51Blend(int bm){
    switch(bm){case 1:return kCGBlendModeMultiply;case 2:return kCGBlendModeScreen;case 3:return kCGBlendModeOverlay;case 4:return kCGBlendModeDarken;case 5:return kCGBlendModeLighten;case 6:return kCGBlendModeColorDodge;case 7:return kCGBlendModeColorBurn;case 8:return kCGBlendModeHardLight;case 9:return kCGBlendModeSoftLight;case 10:return kCGBlendModeDifference;case 11:return kCGBlendModeExclusion;case 12:return kCGBlendModeHue;case 13:return kCGBlendModeSaturation;case 14:return kCGBlendModeColor;case 15:return kCGBlendModeLuminosity;case 16:return kCGBlendModePlusLighter;default:return kCGBlendModeNormal;}
}
// Apply additive masks as a union, not a series of intersecting clips.
// Subtract/invert use even-odd complement; fractional opacity is not silently ignored.
static BOOL TG51Masks(CGContextRef c,NSArray *masks,double t){
    if(!masks.count)return YES;
    CGMutablePathRef add=CGPathCreateMutable();if(!add)return NO;BOOL hasAdd=NO,ok=YES;
    for(NSDictionary *m in masks){NSString *mode=m[@"mode"];if([mode isEqual:@"n"])continue;if(TG54Scalar(m[@"o"],t,100)!=100||TG54Scalar(m[@"x"],t,0)!=0||TG54Component(TG54Value(m[@"f"],t),0,0)!=0||TG54Component(TG54Value(m[@"f"],t),1,0)!=0){ok=NO;break;}
        CGPathRef p=TG58BuildShapePath(@{@"ty":@"sh",@"ks":m[@"pt"]?:@{}},t);if(!p){ok=NO;break;}
        if([mode isEqual:@"a"]&&![m[@"inv"] boolValue]){CGPathAddPath(add,NULL,p);hasAdd=YES;}CGPathRelease(p);
    }
    if(ok&&hasAdd){CGContextAddPath(c,add);CGContextClip(c);}CGPathRelease(add);if(!ok)return NO;
    for(NSDictionary *m in masks){NSString *mode=m[@"mode"];BOOL inv=[m[@"inv"] boolValue];if([mode isEqual:@"n"]||([mode isEqual:@"a"]&&!inv))continue;
        if(![mode isEqual:@"a"]&&![mode isEqual:@"s"]&&![mode isEqual:@"i"])return NO;
        CGPathRef p=TG58BuildShapePath(@{@"ty":@"sh",@"ks":m[@"pt"]?:@{}},t);if(!p)return NO;
        BOOL complement=[mode isEqual:@"s"]?!inv:inv;
        if(complement){CGRect bounds=CGContextGetClipBoundingBox(c);CGContextAddRect(c,bounds);CGContextAddPath(c,p);CGContextEOClip(c);}else{CGContextAddPath(c,p);CGContextClip(c);}CGPathRelease(p);
    }return YES;
}
static BOOL TG51DrawLayer(CGContextRef c,NSDictionary *l,NSDictionary *byID,NSDictionary *assets,double t,NSUInteger depth,NSUInteger *budget){
    if(!TG51LayerVisible(l,t)||[l[@"ty"] intValue]==3)return YES;
    int type=[l[@"ty"] intValue],bm=[l[@"bm"] intValue];if([l[@"ddd"] boolValue]||[l[@"ef"] count]||l[@"tm"]||bm>16||bm<0)return NO;
    CGContextSaveGState(c);id parent=l[@"parent"];NSMutableArray *parents=parent?[NSMutableArray new]:nil;NSMutableSet *seen=parent?[NSMutableSet new]:nil;BOOL ok=YES;
    while(parent){NSDictionary *p=byID[parent];if(!p||[seen containsObject:parent]||parents.count>=12){ok=NO;break;}[seen addObject:parent];[parents addObject:p];parent=p[@"parent"];}
    if(ok)for(NSDictionary *p in [parents reverseObjectEnumerator])TG54Transform(c,TG54Dict(p[@"ks"]),t);
    NSDictionary *tr=TG54Dict(l[@"ks"]);TG54Transform(c,tr,t);double alpha=TG54Limit(TG54Scalar(tr[@"o"],t,100)/100,0,1);CGContextSetAlpha(c,alpha);CGContextSetBlendMode(c,TG51Blend(bm));
    if(ok)ok=TG51Masks(c,TG54Arr(l[@"masksProperties"]),t);
    double stretch=TG54Number(l[@"sr"],1);double local=(t-TG54Number(l[@"st"],0))/(fabs(stretch)>.01?stretch:1);
    BOOL isolate=type!=4||bm!=0||alpha!=1||TG54Arr(l[@"masksProperties"]).count!=0;
    if(isolate)CGContextBeginTransparencyLayer(c,NULL);
    if(ok&&type==4)ok=TG54DrawGroup(c,TG54Arr(l[@"shapes"]),local,0,budget);
    else if(ok&&type==0){NSDictionary *a=assets[l[@"refId"]?:@""];ok=a&&TG54DrawLayers(c,TG54Arr(a[@"layers"]),assets,local,depth+1,budget);}
    else if(ok&&type==1){NSString *hex=l[@"sc"];unsigned rgb=0;NSScanner *scan=[NSScanner scannerWithString:[hex hasPrefix:@"#"]?[hex substringFromIndex:1]:hex?:@""];double w=TG54Number(l[@"sw"],0),h=TG54Number(l[@"sh"],0);ok=w>0&&h>0&&w<=4096&&h<=4096&&[scan scanHexInt:&rgb]&&scan.isAtEnd;if(ok){CGContextSetRGBFillColor(c,((rgb>>16)&255)/255.,((rgb>>8)&255)/255.,(rgb&255)/255.,1);CGContextFillRect(c,CGRectMake(0,0,w,h));}}
    else if(ok)ok=NO;
    if(isolate)CGContextEndTransparencyLayer(c);CGContextRestoreGState(c);return ok;
}
// Standard adjacent alpha/luma track mattes. Composite in device-pixel space
// so nested precomposition transforms remain intact. Two bounded device-pixel buffers
// per nesting level; all work shares the global complexity/depth budget.
static BOOL TG51Matte(CGContextRef c,NSDictionary *l,NSDictionary *m,NSDictionary *byID,NSDictionary *assets,double t,NSUInteger depth,NSUInteger *budget,int kind){
    if(kind<1||kind>4||!*budget)return NO;(*budget)--;
    size_t w=CGBitmapContextGetWidth(c),h=CGBitmapContextGetHeight(c);if(!w||!h||w>TG61_MAX_PIXELS||h>TG61_MAX_PIXELS)return NO;
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();if(!cs)return NO;
    CGContextRef subject=CGBitmapContextCreate(NULL,w,h,8,w*4,cs,kCGBitmapByteOrder32Big|kCGImageAlphaPremultipliedLast);
    CGContextRef mask=CGBitmapContextCreate(NULL,w,h,8,w*4,cs,kCGBitmapByteOrder32Big|kCGImageAlphaPremultipliedLast);CGColorSpaceRelease(cs);
    if(!subject||!mask){if(subject)CGContextRelease(subject);if(mask)CGContextRelease(mask);return NO;}
    CGContextClearRect(subject,CGRectMake(0,0,w,h));CGContextClearRect(mask,CGRectMake(0,0,w,h));
    CGAffineTransform tr=CGContextGetCTM(c);CGContextConcatCTM(subject,tr);CGContextConcatCTM(mask,tr);
    BOOL ok=TG51DrawLayer(subject,l,byID,assets,t,depth,budget)&&TG51DrawLayer(mask,m,byID,assets,t,depth,budget);
    if(ok){uint8_t *p=CGBitmapContextGetData(subject),*q=CGBitmapContextGetData(mask);for(size_t i=0;i<w*h;i++){unsigned a=kind<=2?q[4*i+3]:(54u*q[4*i]+183u*q[4*i+1]+19u*q[4*i+2]+128u)/256u;if(kind==2||kind==4)a=255-a;for(unsigned k=0;k<4;k++)p[i*4+k]=(uint8_t)((p[i*4+k]*a+127)/255);}
        CGImageRef cg=CGBitmapContextCreateImage(subject);if(cg){CGContextSaveGState(c);CGContextConcatCTM(c,CGAffineTransformInvert(tr));CGContextSetBlendMode(c,TG51Blend([l[@"bm"] intValue]));CGContextDrawImage(c,CGRectMake(0,0,w,h),cg);CGContextRestoreGState(c);CGImageRelease(cg);}else ok=NO;}
    CGContextRelease(subject);CGContextRelease(mask);return ok;
}
static BOOL TG54DrawLayers(CGContextRef c,NSArray *layers,NSDictionary *assets,double t,NSUInteger depth,NSUInteger *budget){
    if(depth>8||layers.count>256||*budget<layers.count)return NO;*budget-=layers.count;
    NSMutableDictionary *byID=[NSMutableDictionary new];for(NSDictionary *l in layers)if([l[@"ind"] isKindOfClass:[NSNumber class]])byID[l[@"ind"]]=l;
    for(NSInteger i=(NSInteger)layers.count-1;i>=0;i--){
        NSDictionary *l=layers[i];int matte=[l[@"tt"] intValue];if(matte){
            // Lottie track matte can reference explicit 'tp' layer, older TGS
            // uses the preceding layer. Explicit non-adjacent mattes stay unsupported.
            if(i==0)return NO;NSDictionary *m=layers[i-1];if(l[@"tp"]&&![l[@"tp"] isEqual:m[@"ind"]])return NO;
            if(TG51LayerVisible(l,t)&&!TG51Matte(c,l,m,byID,assets,t,depth,budget,matte))return NO;i--;continue;
        }
        if([l[@"td"] intValue])continue;
        if(!TG51DrawLayer(c,l,byID,assets,t,depth,budget))return NO;
    }return YES;
}
// Native admission guards: Telegram TGS is vector-only. Bound composition
// expansion, reject parent cycles and external/non-vector resources.
static BOOL TG59NativeLayers(NSArray *layers,NSDictionary *assets,NSMutableSet *active,NSUInteger depth,NSUInteger *budget){
    if(depth>8||layers.count>256||*budget<layers.count)return NO;*budget-=layers.count;
    NSMutableDictionary *byID=[NSMutableDictionary new];
    for(id l in layers){
        if(![l isKindOfClass:[NSDictionary class]]||![l[@"ty"] isKindOfClass:[NSNumber class]])return NO;
        NSInteger ty=[l[@"ty"] integerValue];if(ty!=0&&ty!=1&&ty!=3&&ty!=4)return NO;
        if(l[@"ind"]){if(![l[@"ind"] isKindOfClass:[NSNumber class]]||byID[l[@"ind"]])return NO;byID[l[@"ind"]]=l;}
    }
    for(NSDictionary *l in layers){
        id parent=l[@"parent"];NSMutableSet *seen=parent?[NSMutableSet new]:nil;
        while(parent){if(![parent isKindOfClass:[NSNumber class]]||[seen containsObject:parent]||seen.count>=12||!byID[parent])return NO;[seen addObject:parent];parent=byID[parent][@"parent"];}
        if([l[@"ty"] intValue]==0){
            id ref=l[@"refId"];if(![ref isKindOfClass:[NSString class]]||[active containsObject:ref]||!assets[ref])return NO;
            [active addObject:ref];BOOL ok=TG59NativeLayers(TG54Arr(assets[ref][@"layers"]),assets,active,depth+1,budget);[active removeObject:ref];if(!ok)return NO;
        }
    }
    return YES;
}
// The immutable image provider owns the native frame allocation.  No
// CGBitmapContext snapshot or per-pixel RGBA swizzle is needed on ARM.
static void TG60ReleaseFrame(void *info,const void *data,size_t size){
    (void)info;(void)size;free((void *)data);
}
static CGImageRef TG60NativeImage(Lottie_Animation *anim,size_t index,size_t w,size_t h,CGColorSpaceRef cs,BOOL *visible){
    size_t bytes=w*h*4;uint32_t *pixels=calloc(w*h,sizeof(uint32_t));if(!pixels)return NULL;
    lottie_animation_render(anim,index,pixels,w,h,w*4);
    *visible=TG60HasAlphaBGRA(pixels,w*h);
    CGDataProviderRef provider=CGDataProviderCreateWithData(NULL,pixels,bytes,TG60ReleaseFrame);
    if(!provider){free(pixels);return NULL;}
    CGImageRef image=CGImageCreate(w,h,8,32,w*4,cs,kCGBitmapByteOrder32Little|kCGImageAlphaPremultipliedFirst,provider,NULL,true,kCGRenderingIntentDefault);
    CGDataProviderRelease(provider);return image;
}
@interface TG57TGSJob : NSObject
@property(nonatomic,strong) NSDictionary *root,*assets;
@property(nonatomic,strong) TG58RenderContext *renderContext;
@property(nonatomic,assign) Lottie_Animation *nativeAnim;
@property(nonatomic) size_t nativeFrames;
@property(nonatomic) double renderStart;
@property(nonatomic,strong) NSMutableArray *frames;
@property(nonatomic,strong) UIImage *firstVisible;
@property(nonatomic,copy) BOOL (^wanted)(void);
@property(nonatomic,copy) void (^publish)(NSDictionary *);
@property(nonatomic) double ip,op,fr,duration,scale,rate,renderSeconds,start,fpsCap;
@property(nonatomic) NSUInteger tw,th,count,prebuffer,cost;
@property(nonatomic,strong) NSNumber *toneTint;
@property(nonatomic) BOOL finished,bufferStarted,retry,posterOnly;
@property(nonatomic,strong) NSDictionary *result;
- (instancetype)initWithPath:(NSString *)path pixels:(NSUInteger)pixels retry:(BOOL)retry tone:(NSUInteger)tone tint:(NSNumber *)tint wanted:(BOOL (^)(void))wanted publish:(void (^)(NSDictionary *))publish;
- (void)step;
@end
@implementation TG57TGSJob
- (instancetype)initWithPath:(NSString *)path pixels:(NSUInteger)pixels retry:(BOOL)retry tone:(NSUInteger)tone tint:(NSNumber *)tint wanted:(BOOL (^)(void))wanted publish:(void (^)(NSDictionary *))publish{
    if(!(self=[super init]))return nil;self.wanted=wanted;self.publish=publish;self.retry=retry;self.toneTint=tint;self.start=CACurrentMediaTime();
    if(!wanted())return nil;NSMutableData *json=Inflated(path);if(!json){TGPerfMetric(@"tgs60_reject_inflate",1);return nil;}if(!wanted())return nil;
    TGPerfMetric(@"tgs60_inflate_ms",(CACurrentMediaTime()-self.start)*1000);double validateStart=CACurrentMediaTime();
    id parsed=[NSJSONSerialization JSONObjectWithData:json options:(tone?NSJSONReadingMutableContainers:0) error:NULL];NSUInteger nodes=0;
    if(![parsed isKindOfClass:[NSDictionary class]]){TGPerfMetric(@"tgs60_reject_json",1);return nil;}
    if(!TreeOK(parsed,0,&nodes)){TGPerfMetric(@"tgs60_reject_tree",1);return nil;}
    if([parsed[@"fitz"] isKindOfClass:[NSArray class]])TGPerfMetric(@"tgs60_fitz_entries",[parsed[@"fitz"] count]);
    if(tone){
        if(!TG84ApplyTone(parsed,tone)){TGPerfMetric(@"tgs84_tone_unavailable",1);return nil;}
        NSData *colored=[NSJSONSerialization dataWithJSONObject:parsed options:0 error:NULL];
        if(!colored.length)return nil;json=[colored mutableCopy];
    }
    self.root=parsed;double w=TG54Number(self.root[@"w"],0),h=TG54Number(self.root[@"h"],0);
    self.fr=TG54Number(self.root[@"fr"],0);self.ip=TG54Number(self.root[@"ip"],0);self.op=TG54Number(self.root[@"op"],0);self.duration=(self.op-self.ip)/MAX(self.fr,1);
    if(w<=0||h<=0||w>512||h>512||self.fr<1||self.fr>60||self.duration<=0||self.duration>3.1||!TG54Arr(self.root[@"layers"]).count){TGPerfMetric(@"tgs60_reject_geometry",1);return nil;}
    NSMutableDictionary *assets=[NSMutableDictionary new];for(NSDictionary *a in TG54Arr(self.root[@"assets"])){if(![a isKindOfClass:[NSDictionary class]]||![a[@"id"] isKindOfClass:[NSString class]]||a[@"p"]||a[@"u"]){TGPerfMetric(@"tgs60_reject_asset",1);return nil;}if(TG54Arr(a[@"layers"]).count)assets[a[@"id"]]=a;}self.assets=assets;
    pixels=MIN(TG61_MAX_PIXELS,MAX(64u,pixels));self.scale=MIN(pixels/w,pixels/h);self.tw=MIN(pixels,MAX(1,(size_t)llround(w*self.scale)));self.th=MIN(pixels,MAX(1,(size_t)llround(h*self.scale)));TGPerfMetric(@"tgs61_pixels",pixels);
    self.count=1;self.prebuffer=1;self.frames=[NSMutableArray new];
    TGPerfMetric(@"tgs60_json_validate_ms",(CACurrentMediaTime()-validateStart)*1000);
    NSUInteger nativeBudget=20000;double parseStart=CACurrentMediaTime();
    if(![[NSUserDefaults standardUserDefaults] boolForKey:@"TG59.DisableRLottie"]&&wanted()&&TG59NativeLayers(TG54Arr(self.root[@"layers"]),self.assets,[NSMutableSet new],0,&nativeBudget)){
        const char nul=0;[json appendBytes:&nul length:1];
        NSString *nativeKey=tone?[path stringByAppendingFormat:@"-f84-%lu",(unsigned long)tone]:path;
        self.nativeAnim=lottie_animation_from_data((const char *)json.bytes,nativeKey.UTF8String,"");
        if(self.nativeAnim){
            self.nativeFrames=lottie_animation_get_totalframe(self.nativeAnim);
            double fps=lottie_animation_get_framerate(self.nativeAnim);
            if(!self.nativeFrames||self.nativeFrames>186||fabs((double)self.nativeFrames-(self.op-self.ip))>2||!isfinite(fps)||fabs(fps-self.fr)>.1){lottie_animation_destroy(self.nativeAnim);self.nativeAnim=NULL;self.nativeFrames=0;}
        }
    }
    TGPerfMetric(@"tgs59_native_init_ms",(CACurrentMediaTime()-parseStart)*1000);
    TGPerfMetric(self.nativeAnim?@"tgs59_engine_rlottie":@"tgs59_engine_coregraphics",1);
    if(!self.nativeAnim)self.renderContext=[TG58RenderContext new];
    self.renderStart=CACurrentMediaTime();return self;
}
- (void)dealloc{if(_nativeAnim)lottie_animation_destroy(_nativeAnim);}
- (void)disableNative{
    if(self.nativeAnim){lottie_animation_destroy(self.nativeAnim);self.nativeAnim=NULL;self.nativeFrames=0;}
    TGPerfMetric(@"tgs59_native_fallback",1);
    if(!self.renderContext)self.renderContext=[TG58RenderContext new];
    [self.frames removeAllObjects];self.firstVisible=nil;self.count=1;self.rate=0;self.cost=0;self.prebuffer=1;self.bufferStarted=NO;self.renderStart=CACurrentMediaTime();
}
- (NSDictionary *)snapshot:(NSUInteger)stage{
    return @{@"frames":[self.frames copy],@"poster":self.firstVisible,@"duration":@(self.duration),@"cost":@(self.cost),@"native":@NO,@"tg55Stage":@(stage),@"tg56Total":@(self.count),@"tg56FPS":@(self.rate),@"tg59Engine":@(self.nativeAnim!=NULL)};
}
- (void)complete{
    // A completely transparent native loop may indicate an unsupported asset.
    // No visible poster has been published, so safe to retry the legacy renderer.
    if(self.nativeAnim&&!self.firstVisible&&self.frames.count==self.count&&self.wanted()&&self.renderSeconds<18&&CACurrentMediaTime()-self.start<30){[self disableNative];return;}
    self.finished=YES;
    TGPerfMetric(@"tgs58_path_hits",self.renderContext.pathHits);TGPerfMetric(@"tgs58_path_misses",self.renderContext.pathMisses);TGPerfMetric(@"tgs58_value_hits",self.renderContext.valueHits);
    if(!self.firstVisible||!TG51KeepPoster(self.frames.count,self.wanted())){TGPerfMetric(@"tgs_render_failed",1);return;}
    if(self.posterOnly){UIImage *im=self.firstVisible;self.result=@{@"frames":@[im],@"poster":im,@"duration":@1,@"cost":@(CGImageGetBytesPerRow(im.CGImage)*CGImageGetHeight(im.CGImage)),@"native":@NO,@"tg55Stage":@3,@"tg59Engine":@(self.nativeAnim!=NULL)};return;}
    if(self.frames.count==self.count){TGPerfMetric(@"tgs_full_loop_ms",(CACurrentMediaTime()-self.start)*1000);TGPerfMetric(@"tgs_active_render_ms",self.renderSeconds*1000);self.result=[self snapshot:3];return;}
    UIImage *im=self.firstVisible;TGPerfMetric(@"tgs_poster_only",1);self.result=@{@"frames":@[im],@"poster":im,@"duration":@1,@"cost":@(CGImageGetBytesPerRow(im.CGImage)*CGImageGetHeight(im.CGImage)),@"native":@NO,@"tg55Stage":@3,@"tg61Incomplete":@YES};
}
- (void)step{
    if(self.finished)return;if(CACurrentMediaTime()-self.start>=35||!self.wanted()){[self complete];return;}
    // Prioritize the first native frame in the init turn. Subsequent native
    // slices yield after roughly 20ms; legacy fallback retains its old budget.
    BOOL firstNative=self.nativeAnim&&self.frames.count==0;
    CFTimeInterval slice=CACurrentMediaTime();CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();if(!cs){[self complete];return;}
    for(NSUInteger n=0;n<4&&self.frames.count<self.count&&self.wanted()&&self.renderSeconds<18&&(n==0||(!firstNative&&CACurrentMediaTime()-slice<(self.nativeAnim?.020:.12)));n++){@autoreleasepool{
        CFTimeInterval frameBegin=CACurrentMediaTime();NSUInteger i=self.frames.count;size_t tw=self.tw,th=self.th;
        CGImageRef cg=NULL;BOOL visible=NO;UIImage *im=nil;NSUInteger bytes=0;
        if(self.nativeAnim){
            cg=TG60NativeImage(self.nativeAnim,TG59SourceFrame(i,self.count,self.nativeFrames),tw,th,cs,&visible);
        }else{
            CGContextRef c=CGBitmapContextCreate(NULL,tw,th,8,tw*4,cs,kCGBitmapByteOrder32Big|kCGImageAlphaPremultipliedLast);
            if(c){
                CGContextClearRect(c,CGRectMake(0,0,tw,th));CGContextTranslateCTM(c,0,th);CGContextScaleCTM(c,self.scale,-self.scale);
                NSUInteger budget=20000;BOOL ok=NO;
                NSMutableDictionary *thread=[NSThread currentThread].threadDictionary;id old=thread[TG58ContextKey];
                [self.renderContext.values removeAllObjects];thread[TG58ContextKey]=self.renderContext;
                @try{ok=TG54DrawLayers(c,TG54Arr(self.root[@"layers"]),self.assets,self.ip+(self.op-self.ip)*i/self.count,0,&budget);}
                @catch(NSException *exception){(void)exception;ok=NO;}
                @finally{if(old)thread[TG58ContextKey]=old;else [thread removeObjectForKey:TG58ContextKey];}
                if(ok){cg=CGBitmapContextCreateImage(c);const uint8_t *pixels=CGBitmapContextGetData(c);if(pixels)for(size_t j=0;j<tw*th;j++)if(pixels[4*j+3]){visible=YES;break;}}
                CGContextRelease(c);
            }
        }
        if(cg&&self.toneTint){
            // Preserve alpha; text-color custom emoji are an artwork-shaped tint.
            CGContextRef mask=CGBitmapContextCreate(NULL,tw,th,8,tw*4,cs,kCGBitmapByteOrder32Big|kCGImageAlphaPremultipliedLast);
            CGImageRef tinted=NULL;
            if(mask){CGRect rect=CGRectMake(0,0,tw,th);CGContextClearRect(mask,rect);CGContextDrawImage(mask,rect,cg);CGContextSetBlendMode(mask,kCGBlendModeSourceIn);unsigned rgb=self.toneTint.unsignedIntValue;CGContextSetRGBFillColor(mask,((rgb>>16)&255)/255.0,((rgb>>8)&255)/255.0,(rgb&255)/255.0,1);CGContextFillRect(mask,rect);tinted=CGBitmapContextCreateImage(mask);CGContextRelease(mask);}
            CGImageRelease(cg);cg=tinted;
        }
        if(cg){im=[UIImage imageWithCGImage:cg];bytes=CGImageGetBytesPerRow(cg)*CGImageGetHeight(cg);CGImageRelease(cg);}
        double measured=CACurrentMediaTime()-frameBegin;self.renderSeconds+=measured;if(!im){if(self.nativeAnim&&!self.firstVisible&&self.renderSeconds<18){[self disableNative];break;}self.renderSeconds=18;break;}
        if(i==0){self.rate=self.nativeAnim?self.fr:TG56Rate(self.fr,measured);self.count=TG61FrameCount(self.duration,self.retry?MIN(20,self.rate):(self.fpsCap>0?MIN(self.rate,self.fpsCap):self.rate),measured,(unsigned)tw,(unsigned)th);self.rate=self.count/self.duration;self.prebuffer=self.nativeAnim?TG60NativePrebuffer((unsigned)self.count,self.rate,measured,1):TG56Prebuffer((unsigned)self.count,self.rate,measured);
            TGPerfMetric(@"tgs_target_fps",self.rate);TGPerfMetric(@"tgs_prebuffer_frames",self.prebuffer);}
        [self.frames addObject:im];self.cost+=bytes;
        if(visible&&!self.firstVisible){self.firstVisible=im;TGPerfMetric(@"tgs_first_frame_ms",(CACurrentMediaTime()-self.start)*1000);if(self.publish&&self.wanted())self.publish(@{@"frames":@[im],@"poster":im,@"duration":@1,@"cost":@(bytes),@"native":@NO,@"tg55Stage":@1});}
        if(self.posterOnly&&self.firstVisible){
            UIImage *poster=self.firstVisible;self.finished=YES;
            self.result=@{@"frames":@[poster],@"poster":poster,@"duration":@1,@"cost":@(CGImageGetBytesPerRow(poster.CGImage)*CGImageGetHeight(poster.CGImage)),@"native":@NO,@"tg55Stage":@3,@"tg59Engine":@(self.nativeAnim!=NULL)};
            break;
        }
        if(!self.bufferStarted&&self.frames.count>=4){
            double elapsed=(CACurrentMediaTime()-self.renderStart)/self.frames.count;
            self.prebuffer=self.nativeAnim?TG60NativePrebuffer((unsigned)self.count,self.rate,elapsed,(unsigned)self.frames.count):TG56Prebuffer((unsigned)self.count,self.rate,elapsed);
        }
        if(self.publish&&self.firstVisible&&self.frames.count>=self.prebuffer&&self.frames.count<self.count&&(!self.bufferStarted||self.frames.count%(self.nativeAnim?4:6)==0)&&self.wanted()){
            if(!self.bufferStarted)TGPerfMetric(@"tgs60_actual_prebuffer_frames",self.frames.count);
            self.bufferStarted=YES;self.publish([self snapshot:2]);}
    }}
    CGColorSpaceRelease(cs);
    if(self.finished)return;
    if(self.frames.count==self.count||self.renderSeconds>=18||CACurrentMediaTime()-self.start>=35||!self.wanted())[self complete];
}
@end
static void TG57ContinueJob(TG57TGSJob *job,dispatch_queue_t queue,void (^done)(NSDictionary *)){
    dispatch_async(queue,^{@autoreleasepool{
        @try{[job step];if(job.finished)done(job.result);else TG57ContinueJob(job,queue,done);}
        @catch(NSException *e){(void)e;TGPerfMetric(@"tgs61_exception",1);done(nil);}
    }});
}
void TG84TGSAsyncFrames(NSString *path,NSUInteger pixels,BOOL retry,double fpsCap,NSUInteger tone,NSNumber *tint,dispatch_queue_t queue,BOOL (^wanted)(void),void (^publish)(NSDictionary *),void (^done)(NSDictionary *)){
    dispatch_async(queue,^{@autoreleasepool{
        @try{TG57TGSJob *job=[[TG57TGSJob alloc]initWithPath:path pixels:pixels retry:retry tone:tone tint:tint wanted:wanted publish:publish];if(!job){done(nil);return;}job.fpsCap=fpsCap;if(job.nativeAnim){[job step];if(job.finished){done(job.result);return;}}TG57ContinueJob(job,queue,done);}
        @catch(NSException *e){(void)e;TGPerfMetric(@"tgs61_exception",1);done(nil);}
    }});
}
void TG71TGSAsyncFrames(NSString *path,NSUInteger pixels,BOOL retry,double fpsCap,dispatch_queue_t queue,BOOL (^wanted)(void),void (^publish)(NSDictionary *),void (^done)(NSDictionary *)){
    TG84TGSAsyncFrames(path,pixels,retry,fpsCap,0,nil,queue,wanted,publish,done);
}
void TG61TGSAsyncFrames(NSString *path,NSUInteger pixels,BOOL retry,dispatch_queue_t queue,BOOL (^wanted)(void),void (^publish)(NSDictionary *),void (^done)(NSDictionary *)){
    TG71TGSAsyncFrames(path,pixels,retry,0,queue,wanted,publish,done);
}
void TG84TGSPosterAsync(NSString *path,NSUInteger pixels,NSUInteger tone,NSNumber *tint,dispatch_queue_t queue,BOOL (^wanted)(void),void (^done)(NSDictionary *)){
    dispatch_async(queue,^{@autoreleasepool{
        @try{TG57TGSJob *job=[[TG57TGSJob alloc]initWithPath:path pixels:pixels retry:NO tone:tone tint:tint wanted:wanted publish:nil];if(!job){done(nil);return;}job.posterOnly=YES;[job step];if(job.finished)done(job.result);else TG57ContinueJob(job,queue,done);}
        @catch(NSException *e){(void)e;done(nil);}
    }});
}
void TG64TGSPosterAsync(NSString *path,NSUInteger pixels,dispatch_queue_t queue,BOOL (^wanted)(void),void (^done)(NSDictionary *)){
    TG84TGSPosterAsync(path,pixels,0,nil,queue,wanted,done);
}
void TG57TGSAsyncFrames(NSString *path,dispatch_queue_t queue,BOOL (^wanted)(void),void (^publish)(NSDictionary *),void (^done)(NSDictionary *)){TG61TGSAsyncFrames(path,112,NO,queue,wanted,publish,done);}
NSDictionary *TG55TGSFrames(NSString *path,BOOL (^wanted)(void),void (^publish)(NSDictionary *)){@try{
    TG57TGSJob *job=[[TG57TGSJob alloc]initWithPath:path pixels:112 retry:NO tone:0 tint:nil wanted:wanted publish:publish];if(!job)return nil;while(!job.finished)[job step];return job.result;
}@catch(NSException *exception){(void)exception;return nil;}}
NSDictionary *TG45TGSFrames(NSString *path,BOOL (^wanted)(void)){return TG55TGSFrames(path,wanted,nil);}
