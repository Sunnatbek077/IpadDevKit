#include <stdlib.h>
#include "v25_generated.h"
#import "TGUploadWire.h"
#include "TGUploadCheckpoint.h"
#import "TGAdvancedMessage.h"
#include "TGSearch53123Wire.h"
#include <openssl/rand.h>
#include <openssl/md5.h>
#include <openssl/sha.h>
#import "TGSharedConnection.h"
#import "TGSendService.h"
#import "TGInputPeer.h"
#import "TGNetworkQueue.h"
#import "TGSchemaDecoder.h"

#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <errno.h>
#include <mach/mach_time.h>
#include <syslog.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#ifndef TG_RECOVERY_CLOCK_OFFSET
#define TG_RECOVERY_CLOCK_OFFSET 0
#endif

#include "auth_store.h"
#include "profile_api.h"
#include "rpc.h"
#include "tcp.h"
#include "tl.h"
#include "send_generated.h"

#include <openssl/crypto.h>

@interface TGSendResult : NSObject

@property(nonatomic, strong)
    NSDictionary *object;

@property(nonatomic, strong)
    NSString *error;

@end

@implementation TGSendResult
@end

BOOL TG98WriteEntities(TLWriter *w,NSArray *entities,NSString *text){
    if(entities.count>128||!tl_write_vector(w,(uint32_t)entities.count))return NO;
    for(NSDictionary *e in entities){if(![e isKindOfClass:[NSDictionary class]])return NO;NSString *k=e[@"_"];uint32_t kind=0;BOOL quote=NO;NSString *extra=nil;
        if([k isEqual:@"messageEntityBold"])kind=(uint32_t)-1117713463;else if([k isEqual:@"messageEntityItalic"])kind=(uint32_t)-2106619040;else if([k isEqual:@"messageEntityUnderline"])kind=(uint32_t)-1672577397;else if([k isEqual:@"messageEntityStrike"])kind=(uint32_t)-1090087980;
        else if([k isEqual:@"messageEntityCode"])kind=681706865u;else if([k isEqual:@"messageEntityPre"]){kind=1938967520u;extra=e[@"language"]?:@"";}else if([k isEqual:@"messageEntitySpoiler"])kind=852137487u;else if([k isEqual:@"messageEntityTextUrl"]){kind=1990644519u;extra=e[@"url"];if(![extra isKindOfClass:[NSString class]]||!extra.length)return NO;}else if([k isEqual:@"messageEntityBlockquote"]){kind=(uint32_t)-238245204;quote=YES;}else return NO;
        NSUInteger o=[e[@"offset"] unsignedIntegerValue],n=[e[@"length"] unsignedIntegerValue];if(!n||o>text.length||n>text.length-o||CFStringIsSurrogateLowCharacter([text characterAtIndex:o])||(o+n<text.length&&CFStringIsSurrogateLowCharacter([text characterAtIndex:o+n])))return NO;
        if(!tl_write_u32(w,kind)||(quote&&!tl_write_u32(w,0))||!tl_write_u32(w,(uint32_t)o)||!tl_write_u32(w,(uint32_t)n))return NO;
        if(extra){if(![extra isKindOfClass:[NSString class]])return NO;NSData *d=[extra dataUsingEncoding:NSUTF8StringEncoding];if(d.length>2048||!tl_write_bytes(w,d.bytes,d.length))return NO;}
    }return YES;
}
static bool TGUDecodeMedia(const uint8_t *bytes,size_t size,void *ctx){TGSendResult *r=(__bridge TGSendResult *)ctx;TGSchemaDecoder *d=[TGSchemaDecoder new];id o=[d decodeData:[NSData dataWithBytes:bytes length:size] type:@"MessageMedia"];if(![o isKindOfClass:[NSDictionary class]])return false;r.object=o;return true;}
static bool TGDecodeSendResult(
    const uint8_t *bytes,
    size_t size,
    void *context
)
{
    TGSendResult *result =
        (__bridge TGSendResult *)context;

    TGSchemaDecoder *decoder =
        [[TGSchemaDecoder alloc] init];

    id object = [decoder
        decodeData:
            [NSData dataWithBytes:bytes
                           length:size]
        type:@"Updates"];

    if (![object isKindOfClass:
        [NSDictionary class]]) {

        result.error =
            decoder.error ?:
            @"Unable to decode send response";

        return false;
    }

    result.object = object;

    return true;
}

static NSDictionary *TGConfirmedMessage(
    NSDictionary *response,
    uint64_t randomID,
    NSString *text
)
{
    NSString *kind = response[@"_"];

    NSNumber *messageID = nil;
    NSNumber *date = nil;

    if ([kind isEqualToString:
        @"updateShortSentMessage"]) {

        messageID = response[@"id"];
        date = response[@"date"];

    } else {

        NSArray *updates =
            response[@"updates"];

        if ([kind isEqualToString:
            @"updateShort"] &&
            response[@"update"]) {

            updates = @[
                response[@"update"]
            ];
        }

        for (NSDictionary *update in updates) {

            if ([update[@"_"]
                isEqualToString:@"updateMessageID"] &&
                [update[@"random_id"]
                    unsignedLongLongValue] ==
                    randomID) {

                messageID = update[@"id"];

                break;
            }
        }

        if (messageID) {

            for (NSDictionary *update in updates) {

                NSDictionary *message =
                    update[@"message"];

                if ([message isKindOfClass:
                    [NSDictionary class]] &&
                    [message[@"id"]
                        isEqual:messageID]) {

                    date = message[@"date"];
                    break;
                }
            }
        }
    }

    if (!messageID ||
        !messageID.unsignedIntValue)
        return nil;

    if (!date)
        date = response[@"date"];

    if (!date) {
        date = @((uint32_t)
            [[NSDate date]
                timeIntervalSince1970]);
    }

    NSDateFormatter *formatter =
        [[NSDateFormatter alloc] init];

    formatter.dateFormat = @"HH:mm";

    NSString *time =
        [formatter stringFromDate:
            [NSDate dateWithTimeIntervalSince1970:
                date.doubleValue]];

    return @{
        @"id": messageID,
        @"text": text,
        @"sender": @"You",
        @"time": time ?: @"",
        @"timestamp": date,
        @"outgoing": @YES,
        @"state": @"sent",
        @"randomID": @(randomID)
    };
}

static bool TGUDecodeBool(const uint8_t *bytes,size_t size,void *ctx){(void)ctx;TLReader r;bool value=false;tl_reader_init(&r,bytes,size);return tl_read_bool(&r,&value)&&value&&!tl_reader_remaining(&r);}
// The dedicated clients never park or persist session state into the shared connection.
static BOOL TGUAccountValid(NSString *slot){return tg_auth_store_matches(slot.UTF8String);}
static bool TGUNetworkContinue(void *opaque){NSProgress *p=(__bridge NSProgress *)opaque;return !p.cancelled;}
static BOOL TGUOpen(TGRPCClient *c,const TGAuthKey *auth,int64_t offset,uint32_t dc){int fd=tg_tcp_connect(tg_auth_dc_host(dc),443,15);if(fd<0)return NO;if(!tg_abridged_start(fd)||!tg_rpc_init(c,fd,auth,offset+TG_RECOVERY_CLOCK_OFFSET)){close(fd);return NO;}return YES;}
// Monotonic clock: independent of user/device wall-clock corrections.
static double TGUMonotonic(void){static mach_timebase_info_data_t tb;static dispatch_once_t once;dispatch_once(&once,^{mach_timebase_info(&tb);});return (double)mach_absolute_time()*tb.numer/tb.denom/1e9;}
static void TGUTuneUploadSocket(int fd){int one=1;setsockopt(fd,IPPROTO_TCP,TCP_NODELAY,&one,sizeof(one));}
static void TGUClose(TGRPCClient *c){int fd=c->fd;tg_rpc_clear(c);if(fd>=0)close(fd);}
typedef char TGURequires64BitOffT[(sizeof(off_t)>=8)?1:-1];
typedef char TGURequiresBoundedUI[(TGU_MAX_FILE<=UINT32_MAX)?1:-1];
static BOOL TGURead(int fd,void *buf,size_t n,off_t offset){size_t done=0;while(done<n){ssize_t k=pread(fd,(uint8_t *)buf+done,n-done,offset+(off_t)done);if(k<0&&errno==EINTR)continue;if(k<=0)return NO;done+=(size_t)k;}return YES;}
static dispatch_queue_t TGUQueue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("tg.upload.coordinator",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_UTILITY,0));});return q;}
static uint64_t TGUStoredID(id value){if([value isKindOfClass:[NSNumber class]])return [value unsignedLongLongValue];if(![value isKindOfClass:[NSString class]])return 0;const char *p=[value UTF8String];if(!p||!*p)return 0;char *end=NULL;unsigned long long result=strtoull(p,&end,10);return end&&!*end?result:0;}
static NSString *TGUCheckpoint(NSProgress *progress){NSString *dir=progress.userInfo[@"TGOutboxDirectory"];if(!dir.length)return nil;NSUInteger index=[progress.userInfo[@"TGOutboxIndex"] unsignedIntegerValue];return [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"parts-%lu.plist",(unsigned long)index]];}
static BOOL TGUCommitMarker(NSProgress *progress){NSString *dir=progress.userInfo[@"TGOutboxDirectory"];if(!dir.length)return YES;NSString *path=[dir stringByAppendingPathComponent:@"commit.flag"];if(![@"Commit started" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil])return NO;int fd=open(path.fileSystemRepresentation,O_RDWR|O_NOFOLLOW);BOOL ok=fd>=0&&fsync(fd)==0;if(fd>=0)close(fd);if(!ok)[[NSFileManager defaultManager] removeItemAtPath:path error:nil];return ok;}
// v0.52.5: bounded, account/auth-key scoped media registry; coordinator queue only.
static NSString *TGUHex(const unsigned char *bytes,NSUInteger n){NSMutableString *hex=[NSMutableString string];for(NSUInteger i=0;i<n;i++)[hex appendFormat:@"%02x",bytes[i]];return hex;}
static NSString *TGURegistryPath(NSString *slot,const TGAuthKey *auth,uint32_t dc){
    NSString *base=[NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES) firstObject];if(!base||!slot.length)return nil;
    NSData *data=[slot dataUsingEncoding:NSUTF8StringEncoding];unsigned char digest[SHA256_DIGEST_LENGTH];SHA256(data.bytes,data.length,digest);
    NSString *dir=[base stringByAppendingPathComponent:@"TelegramLegacy/MediaRegistry-v1"];
    NSFileManager *fm=[NSFileManager defaultManager];if(![fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil])return nil;
    [[NSURL fileURLWithPath:dir isDirectory:YES] setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    return [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@-%@-%u.plist",TGUHex(digest,sizeof(digest)),TGUHex(auth->auth_key_id,8),dc]];
}
static NSString *TGURegistryKey(NSString *fingerprint,BOOL doc,NSString *name,NSDictionary *video){
    if(!fingerprint.length)return nil;
    // Use fixed ordered, typed attributes (no dictionary iteration, caption or peer).
    NSArray *attrs=@[@1,fingerprint,@(doc),doc?name:@"",@(video!=nil),@([video[@"voice"] boolValue]),@([video[@"round"] boolValue]),@([video[@"duration"] doubleValue]),@([video[@"width"] unsignedIntValue]),@([video[@"height"] unsignedIntValue]),[video[@"waveform"] isKindOfClass:[NSData class]]?video[@"waveform"]:[NSData data]];
    NSData *data=[NSPropertyListSerialization dataWithPropertyList:attrs format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];if(!data)return nil;
    unsigned char digest[SHA256_DIGEST_LENGTH];SHA256(data.bytes,data.length,digest);return TGUHex(digest,sizeof(digest));
}
static NSDictionary *TGURegistryReference(NSDictionary *media,BOOL doc){
    if(![media isKindOfClass:[NSDictionary class]]||media[@"ttl_seconds"])return nil;
    NSDictionary *m=media[doc?@"document":@"photo"];if(![m isKindOfClass:[NSDictionary class]])return nil;
    NSData *ref=m[@"file_reference"];uint64_t identifier=TGUStoredID(m[@"id"]),hash=TGUStoredID(m[@"access_hash"]);
    if(!identifier||!hash||![ref isKindOfClass:[NSData class]]||!ref.length||ref.length>2048)return nil;
    return @{@"id":[NSString stringWithFormat:@"%llu",(unsigned long long)identifier],@"access_hash":[NSString stringWithFormat:@"%llu",(unsigned long long)hash],@"file_reference":ref,@"video":@(doc)};
}
static NSDictionary *TGURegistryLookup(NSString *path,NSString *key,BOOL doc){
    if(!path||!key)return nil;NSDictionary *r=[NSDictionary dictionaryWithContentsOfFile:path][key];if(![r isKindOfClass:[NSDictionary class]])return nil;
    NSData *ref=r[@"file_reference"];if(![ref isKindOfClass:[NSData class]]||!ref.length||ref.length>2048||!TGUStoredID(r[@"id"])||!TGUStoredID(r[@"access_hash"])||[r[@"video"] boolValue]!=doc)return nil;return r;
}
// v0.52.6: retain bounded, verified source-message locators in the existing registry.
static NSDictionary *TGUSource(NSDictionary *dialog,NSDictionary *confirmed){
    NSString *key=dialog[@"peerKey"];NSDictionary *peer=dialog[@"peer"];
    if(![key isKindOfClass:[NSString class]]||![peer isKindOfClass:[NSDictionary class]])return nil;
    uint64_t pid=TGUStoredID(peer[@"id"]),hash=TGUStoredID(peer[@"access_hash"]);uint32_t mid=[confirmed[@"id"] unsignedIntValue];
    NSString *kind=[key hasPrefix:@"channel:"]?@"channel":[key hasPrefix:@"chat:"]?@"chat":[key hasPrefix:@"user:"]?@"user":nil;
    if(!kind||!pid||!mid||([kind isEqual:@"channel"]&&!hash))return nil;
    return @{@"kind":kind,@"peer":[NSString stringWithFormat:@"%llu",(unsigned long long)pid],@"hash":[NSString stringWithFormat:@"%llu",(unsigned long long)hash],@"mid":@(mid)};
}
static NSDictionary *TGUWithSource(NSDictionary *ref,NSDictionary *dialog,NSDictionary *confirmed){
    if(!ref)return nil;NSDictionary *source=TGUSource(dialog,confirmed);if(!source)return ref;
    NSMutableDictionary *r=[ref mutableCopy];r[@"sources"]=@[source];return r;
}
static BOOL TGUSameMedia(NSDictionary *a,NSDictionary *b){return TGUStoredID(a[@"id"])&&TGUStoredID(a[@"id"])==TGUStoredID(b[@"id"])&&TGUStoredID(a[@"access_hash"])==TGUStoredID(b[@"access_hash"])&&[a[@"video"] boolValue]==[b[@"video"] boolValue];}
static void TGURegistryWrite(NSString *path,NSString *key,NSDictionary *ref){
    if(!path||!key)return;NSMutableDictionary *entries=[[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy]?:[NSMutableDictionary dictionary];
    if(ref){NSMutableDictionary *value=[ref mutableCopy];NSMutableArray *sources=[NSMutableArray array];NSDictionary *old=entries[key];
        NSArray *lists=@[ref[@"sources"]?:@[],([old isKindOfClass:[NSDictionary class]]&&TGUSameMedia(old,ref))?(old[@"sources"]?:@[]):@[]];
        for(id list in lists)if([list isKindOfClass:[NSArray class]])for(id source in list)if([source isKindOfClass:[NSDictionary class]]&&![sources containsObject:source]&&sources.count<4)[sources addObject:source];
        if(sources.count)value[@"sources"]=sources;else [value removeObjectForKey:@"sources"];
        value[@"used"]=@([[NSDate date] timeIntervalSince1970]);entries[key]=value;}else [entries removeObjectForKey:key];
    while(entries.count>256){NSString *old=nil;double stamp=0;for(NSString *k in entries){double t=[entries[k][@"used"] doubleValue];if(!old||t<stamp){old=k;stamp=t;}}if(!old)break;[entries removeObjectForKey:old];}
    if([entries writeToFile:path atomically:YES])[[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:path error:nil];
}
static NSDictionary *TGURegistryFromSend(NSDictionary *response,NSDictionary *confirmed,BOOL doc){
    if(!confirmed)return nil;if([response[@"_"] isEqual:@"updateShortSentMessage"])return TGURegistryReference(response[@"media"],doc);
    NSArray *updates=response[@"updates"];if([response[@"_"] isEqual:@"updateShort"]&&response[@"update"])updates=@[response[@"update"]];
    NSDictionary *found=nil;for(NSDictionary *u in updates){NSDictionary *m=u[@"message"];if([m isKindOfClass:[NSDictionary class]]&&[m[@"id"] isEqual:confirmed[@"id"]]){NSDictionary *r=TGURegistryReference(m[@"media"],doc);if(r){if(found)return nil;found=r;}}}return found;
}
static BOOL TGUReferenceRejected(TGRPCClient *c){NSString *e=c->last_error[0]?[NSString stringWithUTF8String:c->last_error]:@"";return c->last_error_code==400&&([e isEqual:@"FILE_REFERENCE_INVALID"]||[e isEqual:@"FILE_REFERENCE_EXPIRED"]||([e hasPrefix:@"FILE_REFERENCE_"]&&[e hasSuffix:@"_EXPIRED"]));}
static bool TGUDecodeSourceMessages(const uint8_t *bytes,size_t size,void *ctx){TGSendResult *r=(__bridge TGSendResult *)ctx;TGSchemaDecoder *d=[TGSchemaDecoder new];id o=[d decodeData:[NSData dataWithBytes:bytes length:size] type:@"messages.Messages"];if(![o isKindOfClass:[NSDictionary class]])return false;r.object=o;return true;}
static NSDictionary *TGURefreshReference(NSDictionary *cached,const TGAuthKey *auth,int64_t offset,uint32_t dc,NSString *slot,NSProgress *progress){
    id sources=cached[@"sources"];if(![sources isKindOfClass:[NSArray class]])return nil;NSUInteger attempts=0;
    for(id source in sources){
        if(++attempts>4||progress.cancelled||!TGUAccountValid(slot))break;
        if(![source isKindOfClass:[NSDictionary class]])continue;
        NSString *kind=source[@"kind"];uint64_t pid=TGUStoredID(source[@"peer"]),hash=TGUStoredID(source[@"hash"]);uint32_t mid=[source[@"mid"] unsignedIntValue];
        BOOL channel=[kind isEqual:@"channel"];NSString *peerKind=channel?@"peerChannel":[kind isEqual:@"chat"]?@"peerChat":[kind isEqual:@"user"]?@"peerUser":nil;
        NSString *peerField=channel?@"channel_id":[kind isEqual:@"chat"]?@"chat_id":@"user_id";
        if(!peerKind||!pid||!mid)continue;
        uint8_t body[64];TLWriter w;tl_writer_init(&w,body,sizeof(body));if(!TGUReferenceFetchWire(&w,channel,pid,hash,mid))continue;
        TGRPCClient c={0};c.fd=-1;if(!TGUOpen(&c,auth,offset,dc))continue;
        TGSendResult *result=[TGSendResult new];BOOL ok=tg_rpc_call(&c,body,w.offset,TGUDecodeSourceMessages,(__bridge void *)result);int code=c.last_error_code;TGUClose(&c);
        if(!TGUAccountValid(slot)||progress.cancelled)return nil;if(!ok){if(code==420||code==401||code==0)break;continue;}
        id messages=result.object[@"messages"];if(![messages isKindOfClass:[NSArray class]])continue;
        for(id m in messages){if(![m isKindOfClass:[NSDictionary class]]||[m[@"id"] unsignedIntValue]!=mid)continue;
            NSDictionary *peer=m[@"peer_id"];if(![peer isKindOfClass:[NSDictionary class]]||![peer[@"_"] isEqual:peerKind]||TGUStoredID(peer[peerField])!=pid)continue;
            NSDictionary *fresh=TGURegistryReference(m[@"media"],[cached[@"video"] boolValue]);if(!fresh||!TGUSameMedia(fresh,cached))continue;
            if([fresh[@"file_reference"] isEqual:cached[@"file_reference"]])continue;
            NSMutableDictionary *r=[fresh mutableCopy];r[@"sources"]=@[source];syslog(LOG_NOTICE,"TGMedia526 reference_refresh_success");return r;
        }
    }return nil;
}
static NSDictionary *TGURegistryJobRef(NSDictionary *ref,uint64_t random,NSString *path,NSString *key){NSMutableDictionary *r=[ref mutableCopy];r[@"id"]=@(TGUStoredID(ref[@"id"]));r[@"access_hash"]=@(TGUStoredID(ref[@"access_hash"]));r[@"random"]=@(random);if(path&&key){r[@"registryPath"]=path;r[@"registryKey"]=key;}return r;}
// v0.52.7.1: server limit lookup before a new raw-document transfer.
// No permanent cache: a changed account or subscription cannot inherit Premium rights.
static bool TGUDecodeAppConfig(const uint8_t *bytes,size_t size,void *ctx){
    TGSendResult *result=(__bridge TGSendResult *)ctx;
    TGSchemaDecoder *decoder=[TGSchemaDecoder new];
    id object=[decoder decodeData:[NSData dataWithBytes:bytes length:size] type:@"help.AppConfig"];
    if(![object isKindOfClass:[NSDictionary class]]||![object[@"_"] isEqual:@"help.appConfig"])return false;
    result.object=object;return true;
}
static uint32_t TGUConfigLimit(NSDictionary *response,NSString *key,uint32_t fallback){
    id root=response[@"config"];
    if(![root isKindOfClass:[NSDictionary class]]||![root[@"_"] isEqual:@"jsonObject"]||![root[@"value"] isKindOfClass:[NSArray class]])return fallback;
    for(id entry in root[@"value"]){
        if(![entry isKindOfClass:[NSDictionary class]]||![entry[@"_"] isEqual:@"jsonObjectValue"]||![entry[@"key"] isEqual:key])continue;
        id value=entry[@"value"];
        if(![value isKindOfClass:[NSDictionary class]]||![value[@"_"] isEqual:@"jsonNumber"]||![value[@"value"] isKindOfClass:[NSNumber class]])return fallback;
        return TGUValidatedPartLimit([value[@"value"] doubleValue],fallback);
    }
    return fallback;
}
static uint32_t TGUResolveDocumentLimit(const TGAuthKey *auth,int64_t offset,uint32_t dc,NSString *slot,NSProgress *progress,uint32_t parts){
    if(progress.cancelled||!TGUAccountValid(slot))return 0;
    uint32_t normal=TGU_DEFAULT_PARTS,premium=TGU_PREMIUM_PARTS;BOOL fetched=NO,verifiedPremium=NO;
    TGRPCClient c={0};c.fd=-1;
    tg_tcp_set_continue(TGUNetworkContinue,(__bridge void *)progress);
    if(TGUOpen(&c,auth,offset,dc)){
        uint8_t body[8];TLWriter w;tl_writer_init(&w,body,sizeof(body));
        TGSendResult *result=[TGSendResult new];
        if(tl_write_u32(&w,0x61e3f854u)&&tl_write_u32(&w,0)&&tg_rpc_call_media(&c,body,w.offset,TGUDecodeAppConfig,(__bridge void *)result)){
            normal=TGUConfigLimit(result.object,@"upload_max_fileparts_default",normal);
            premium=TGUConfigLimit(result.object,@"upload_max_fileparts_premium",premium);fetched=YES;
        }
        TGUClose(&c);
    }
    // Only query self when the requested file actually requires Premium.
    if(parts>normal&&parts<=premium&&!progress.cancelled&&TGUAccountValid(slot)){
        TGRPCClient profileClient={0};profileClient.fd=-1;TGUserProfile profile={0};
        if(TGUOpen(&profileClient,auth,offset,dc)){
            verifiedPremium=tg_api_get_self(&profileClient,&profile)&&profile.is_self&&profile.id&&profile.premium;
            TGUClose(&profileClient);
        }
        OPENSSL_cleanse(&profile,sizeof(profile));
    }
    tg_tcp_set_continue(NULL,NULL);
    if(progress.cancelled||!TGUAccountValid(slot))return 0;
    uint32_t limit=TGUAccountPartLimit(normal,premium,verifiedPremium);
    syslog(LOG_NOTICE,"TGUpload571 limits fetched=%d normal=%u premium=%u verified_premium=%d effective=%u",fetched,normal,premium,verifiedPremium,limit);
    return limit;
}
static void TGURun(NSData *jpeg,NSURL *url,NSDictionary *video,BOOL prepare,NSString *caption,NSDictionary *dialog,NSString *slot,NSProgress *progress,void (^status)(NSUInteger,NSUInteger,BOOL),TGSendCompletion completion){
    dispatch_async(TGUQueue(),^{@autoreleasepool{
        __block TGAuthKey auth={0};__block int64_t offset=0;__block uint32_t dc=0;__block BOOL account=NO;
        __block NSString *failure=nil;NSDictionary *confirmed=nil;int file=-1;uint64_t total=jpeg.length;BOOL doc=url!=nil;BOOL rawDocument=doc&&!video&&!prepare;
        NSString *name=doc?url.lastPathComponent:@"photo.jpg";NSData *captionData=[caption dataUsingEncoding:NSUTF8StringEncoding];
        uint64_t ids[2]={0};NSUInteger parts=0;BOOL big=NO;NSMutableString *checksum=[NSMutableString string];
        // Structured failure exits avoid jumping across ARC block lifetimes.
        do {
        // The picker supplies an imported local copy; open once and use positional reads across workers.
        if(doc){struct stat st;file=open(url.path.fileSystemRepresentation,O_RDONLY|O_NOFOLLOW);if(file<0||fstat(file,&st)||!S_ISREG(st.st_mode)||st.st_size<=0||(uint64_t)st.st_size>(rawDocument?TGU_MAX_FILE:TGU_MAX_NATIVE_FILE)){failure=@"File unavailable or exceeds client media limit";break;}total=(uint64_t)st.st_size;}
        if(!total||(!doc&&total>TGU_MAX_PHOTO)||!name.length||[name lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>255||captionData.length>4096){failure=@"Invalid attachment";break;}
        if(RAND_bytes((unsigned char *)ids,sizeof(ids))!=1||!ids[0]||!ids[1]){failure=@"Random ID generation failed";break;}
        parts=TGUFilePartCount(total);if(!parts){failure=@"Invalid part count";break;}big=total>10u*1024u*1024u;
        NSString *checkpoint=TGUCheckpoint(progress);NSString *fingerprint=nil;{SHA256_CTX sha;SHA256_Init(&sha);uint8_t digest[SHA256_DIGEST_LENGTH];if(jpeg)SHA256_Update(&sha,jpeg.bytes,jpeg.length);else{uint8_t *scratch=malloc(256u*1024u);if(!scratch){failure=@"Memory allocation failed";break;}for(uint64_t off=0;off<total;){size_t n=(size_t)MIN((uint64_t)(256u*1024u),total-off);if(progress.cancelled||!TGURead(file,scratch,n,(off_t)off)){failure=@"File fingerprint interrupted";break;}SHA256_Update(&sha,scratch,n);off+=n;}free(scratch);if(failure)break;}SHA256_Final(digest,&sha);NSMutableString *hex=[NSMutableString string];for(unsigned i=0;i<sizeof(digest);i++)[hex appendFormat:@"%02x",digest[i]];fingerprint=hex;}NSDictionary *prior=checkpoint?[NSDictionary dictionaryWithContentsOfFile:checkpoint]:nil;NSMutableArray *acked=[NSMutableArray array];NSTimeInterval now=[[NSDate date] timeIntervalSince1970];
        if(fingerprint&&[prior[@"fingerprint"] isEqual:fingerprint]&&[prior[@"total"] unsignedLongLongValue]==total&&[prior[@"parts"] unsignedIntegerValue]==parts&&[prior[@"dc"] unsignedIntValue]&&TGUStoredID(prior[@"upload"])&&TGUStoredID(prior[@"random"])&&TGUCheckpointAgeValid([prior[@"created"] doubleValue],now)&&TGUCheckpointShapeValid(total,parts,TGU_PART_SIZE)&&[prior[@"acked"] isKindOfClass:[NSArray class]]){ids[0]=TGUStoredID(prior[@"upload"]);ids[1]=TGUStoredID(prior[@"random"]);for(NSNumber *part in prior[@"acked"])if([part isKindOfClass:[NSNumber class]]&&part.unsignedIntegerValue<parts&&![acked containsObject:part])[acked addObject:part];}else prior=nil;
        dispatch_sync(TGNetworkQueue(),^{if(!tg_auth_store_disabled()&&[slot isEqualToString:[NSString stringWithUTF8String:tg_auth_store_slot()]]){dc=tg_auth_home_dc();account=tg_auth_store_load(&auth,&offset)==TG_STORE_OK;}});
        if(!account||!dc){failure=@"Saved session unavailable";break;}
        if(prior&&[prior[@"dc"] unsignedIntValue]!=dc){[acked removeAllObjects];prior=nil;if(RAND_bytes((unsigned char *)ids,sizeof(ids))!=1||!ids[0]||!ids[1]){failure=@"Random ID generation failed";break;}}
        NSString *registryPath=TGURegistryPath(slot,&auth,dc),*registryKey=TGURegistryKey(fingerprint,doc,name,video);
        NSDictionary *cached=TGURegistryLookup(registryPath,registryKey,doc);
        for(NSUInteger attempt=0;cached&&attempt<2&&!progress.cancelled&&TGUAccountValid(slot);attempt++){
            if(prepare){confirmed=TGURegistryJobRef(cached,ids[1],registryPath,registryKey);dispatch_async(dispatch_get_main_queue(),^{if(status)status((NSUInteger)total,(NSUInteger)total,NO);});break;}
            TGRPCClient c={0};c.fd=-1;uint8_t body[8192];TLWriter w;tl_writer_init(&w,body,sizeof(body));uint32_t reply=[dialog[@"tgReplyID"] unsignedIntValue];NSData *ref=cached[@"file_reference"];
            BOOL ok=tl_write_u32(&w,53536639u)&&tl_write_u32(&w,(reply?1u:0u)|([dialog[@"tg97Entities"] count]?8u:0u))&&TGWriteInputPeer(&w,dialog)&&TGUReferencedTail(&w,reply,[dialog[@"tg93Top"] unsignedIntValue],doc,TGUStoredID(cached[@"id"]),TGUStoredID(cached[@"access_hash"]),ref.bytes,ref.length,captionData.bytes,captionData.length,ids[1]);
            if(ok&&[dialog[@"tg97Entities"] count])ok=TG98WriteEntities(&w,dialog[@"tg97Entities"],caption);
            if(!ok){failure=@"Cached media serialization failed";break;}
            if(!TGUOpen(&c,&auth,offset,dc)){failure=@"Cached media connection failed";break;}
            if(progress.cancelled||!TGUAccountValid(slot)||!TGUCommitMarker(progress)){TGUClose(&c);failure=@"Cached media commit cancelled or unavailable";break;}
            dispatch_async(dispatch_get_main_queue(),^{if(status)status((NSUInteger)total,(NSUInteger)total,YES);});TGSendResult *result=[TGSendResult new];
            if(tg_rpc_call(&c,body,w.offset,TGDecodeSendResult,(__bridge void *)result))confirmed=TGConfirmedMessage(result.object,ids[1],caption);
            BOOL rejected=TGUReferenceRejected(&c);if(!confirmed&&!rejected)failure=c.last_error[0]?[NSString stringWithUTF8String:c.last_error]:@"Delivery unconfirmed — check chat before retrying";
            TGUClose(&c);OPENSSL_cleanse(body,sizeof(body));
            if(confirmed){if(TGUAccountValid(slot))TGURegistryWrite(registryPath,registryKey,TGUWithSource(TGURegistryFromSend(result.object,confirmed,doc)?:cached,dialog,confirmed));break;}
            if(!rejected)break;
            // Only explicit server rejection permits fallback; never retry an ambiguous commit.
            NSString *dir=progress.userInfo[@"TGOutboxDirectory"];
            if(dir.length&&![[NSFileManager defaultManager] removeItemAtPath:[dir stringByAppendingPathComponent:@"commit.flag"] error:nil]){failure=@"Cannot clear rejected commit marker";break;}
            NSDictionary *fresh=attempt==0?TGURefreshReference(cached,&auth,offset,dc,slot,progress):nil;
            if(progress.cancelled||!TGUAccountValid(slot)){failure=@"Reference recovery cancelled or account changed";break;}
            if(fresh){TGURegistryWrite(registryPath,registryKey,fresh);cached=fresh;continue;}
            TGURegistryWrite(registryPath,registryKey,nil);cached=nil;
            syslog(LOG_NOTICE,"TGMedia526 reference_fallback_upload");
            dispatch_async(dispatch_get_main_queue(),^{if(status)status(0,(NSUInteger)total,NO);});
        }
        if(confirmed||failure)break;
        if(progress.cancelled||!TGUAccountValid(slot)){failure=@"Upload cancelled or account changed";break;}
        if(rawDocument){uint32_t limit=TGUResolveDocumentLimit(&auth,offset,dc,slot,progress,(uint32_t)parts);
            if(!limit){failure=@"Upload cancelled or account changed";break;}
            if(!TGUFileFitsParts(total,limit)){failure=[NSString stringWithFormat:@"File exceeds verified account limit (%.0f MiB). Premium may be required.",(double)limit*TGU_PART_SIZE/1048576.0];break;}}
        if(!big){unsigned char digest[MD5_DIGEST_LENGTH];if(jpeg)MD5(jpeg.bytes,jpeg.length,digest);else{MD5_CTX md;MD5_Init(&md);uint8_t *buf=malloc(65536);if(!buf){failure=@"Memory allocation failed";break;}for(uint64_t p=0;p<total;){size_t n=(size_t)MIN((uint64_t)65536,total-p);if(progress.cancelled||!TGURead(file,buf,n,(off_t)p)){failure=@"File reading interrupted";break;}MD5_Update(&md,buf,n);p+=n;}free(buf);MD5_Final(digest,&md);if(failure)break;}for(unsigned i=0;i<sizeof(digest);i++)[checksum appendFormat:@"%02x",digest[i]];}
        if(prepare&&prior&&TGUCheckpointAgeValid([prior[@"refCreated"] doubleValue],now)){NSDictionary *ref=prior[@"ref"];NSData *bytes=ref[@"file_reference"];uint64_t identifier=TGUStoredID(ref[@"id"]),hash=TGUStoredID(ref[@"access_hash"]);if([ref isKindOfClass:[NSDictionary class]]&&[bytes isKindOfClass:[NSData class]]&&bytes.length&&bytes.length<=4096&&identifier&&hash&&[ref[@"video"] boolValue]==(video!=nil)){confirmed=@{@"id":@(identifier),@"access_hash":@(hash),@"file_reference":bytes,@"video":@(video!=nil),@"random":@(ids[1])};confirmed=TGURegistryJobRef(confirmed,ids[1],registryPath,registryKey);dispatch_async(dispatch_get_main_queue(),^{if(status)status((NSUInteger)total,(NSUInteger)total,NO);});break;}}
        NSMutableDictionary *record=[@{@"total":@(total),@"parts":@(parts),@"dc":@(dc),@"upload":[NSString stringWithFormat:@"%llu",(unsigned long long)ids[0]],@"random":[NSString stringWithFormat:@"%llu",(unsigned long long)ids[1]],@"created":prior[@"created"]?:@(now),@"acked":acked,@"fingerprint":fingerprint?:@""} mutableCopy];if(checkpoint&&![record writeToFile:checkpoint atomically:YES]){failure=@"Cannot save upload checkpoint";break;}
        {uint64_t uploadID=ids[0];
        // At most six independent, synchronous RPC sessions. Small files avoid excess handshakes.
        NSUInteger lanes=parts>=16?4:(parts>=4?2:1);
        __block NSUInteger activeLimit=MIN(lanes,(NSUInteger)4),previousLimit=activeLimit;
        __block double windowStart=TGUMonotonic(),referenceRate=0;
        __block uint64_t windowBytes=0;__block NSUInteger windowParts=0;
        __block BOOL trial=NO,trialFinished=NO;
        __block double lastAck=windowStart;
        __block NSUInteger activeRPC=0;
        __block double lastReport=windowStart;
        __block uint64_t acknowledged=0,lastPublished=0;__block NSUInteger nextPart=0,completedParts=0;
        __block BOOL checkpointPending=NO;
        __block double lastCheckpoint=TGUMonotonic(),lastProgress=0;
        double uploadStart=TGUMonotonic();
        NSObject *lock=[NSObject new];
        dispatch_queue_t checkpointQueue=dispatch_queue_create("tg.upload.checkpoint",DISPATCH_QUEUE_SERIAL);
        for(NSNumber *part in acked)acknowledged+=TGUCheckpointPartBytes(total,part.unsignedLongLongValue,TGU_PART_SIZE);
        uint64_t initialBytes=acknowledged;lastPublished=acknowledged;
        [progress setUserInfoObject:@(acknowledged) forKey:@"TGResumeAcknowledged"];
        if(acknowledged){NSUInteger sent=(NSUInteger)acknowledged;dispatch_async(dispatch_get_main_queue(),^{if(status)status(sent,(NSUInteger)total,NO);});}
        syslog(LOG_NOTICE,"TGUploadA6X start lanes=%lu parts=%lu bytes=%llu resumed=%llu",(unsigned long)lanes,(unsigned long)parts,(unsigned long long)total,(unsigned long long)initialBytes);
        dispatch_apply(lanes,dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^(size_t lane){@autoreleasepool{
            tg_tcp_set_continue(TGUNetworkContinue,(__bridge void *)progress);
            TGRPCClient c={0};c.fd=-1;uint8_t *body=malloc(TGU_PART_SIZE+64),*chunk=doc?malloc(TGU_PART_SIZE):NULL;
            NSUInteger count=0,retries=0,connections=0;uint64_t bytesSent=0;double readTime=0,encodeTime=0,rpcTime=0,connectTime=0,accountTime=0,workerStart=TGUMonotonic();
            if(!body||(doc&&!chunk)){@synchronized(lock){failure=@"Memory allocation failed";}}
            for(;;){@autoreleasepool{NSUInteger i=0;BOOL have=NO;
                BOOL parked=NO;
                @synchronized(lock){if(!failure&&!progress.cancelled){if(nextPart<parts&&lane>=activeLimit)parked=YES;else while(nextPart<parts){i=nextPart++;if(![acked containsObject:@(i)]){have=YES;break;}}}}
                if(parked){[NSThread sleepForTimeInterval:0.10];continue;}
                if(!have)break;
                double tick=TGUMonotonic();BOOL valid=!progress.cancelled&&TGUAccountValid(slot);double accountElapsed=TGUMonotonic()-tick;accountTime+=accountElapsed;if(accountElapsed>=.25)syslog(LOG_NOTICE,"TGUploadA6X account_wait lane=%lu ms=%.0f",(unsigned long)lane,accountElapsed*1000);
                if(!valid){@synchronized(lock){failure=@"Upload cancelled or account changed";}break;}
                uint64_t start=(uint64_t)i*TGU_PART_SIZE;size_t n=(size_t)MIN((uint64_t)TGU_PART_SIZE,total-start);const void *bytes=doc?chunk:(const uint8_t *)jpeg.bytes+(NSUInteger)start;
                tick=TGUMonotonic();BOOL readOK=!doc||TGURead(file,chunk,n,(off_t)start);readTime+=TGUMonotonic()-tick;
                if(!readOK){@synchronized(lock){failure=@"File read failed";}break;}
                tick=TGUMonotonic();TLWriter w;tl_writer_init(&w,body,TGU_PART_SIZE+64);BOOL encoded=TGUPart(&w,uploadID,(uint32_t)i,(uint32_t)parts,big,bytes,n);encodeTime+=TGUMonotonic()-tick;
                if(!encoded){@synchronized(lock){failure=@"Upload serialization failed";}break;}
                BOOL ok=NO;NSString *error=nil;
                for(unsigned attempt=0;attempt<3;attempt++){
                    if(attempt){retries++;[NSThread sleepForTimeInterval:0.25*attempt];tick=TGUMonotonic();valid=!progress.cancelled&&TGUAccountValid(slot);accountTime+=TGUMonotonic()-tick;if(!valid)break;}
                    if(progress.cancelled)break;
                    if(c.session&&c.session->received_count>=1400)TGUClose(&c);
                    if(!c.session){tick=TGUMonotonic();BOOL opened=TGUOpen(&c,&auth,offset,dc);connectTime+=TGUMonotonic()-tick;if(!opened){error=@"Upload connection failed";continue;}connections++;TGUTuneUploadSocket(c.fd);}
                    tick=TGUMonotonic();@synchronized(lock){activeRPC++;}
                    BOOL accepted=tg_rpc_call_media(&c,body,w.offset,TGUDecodeBool,NULL);double rpcElapsed=TGUMonotonic()-tick;rpcTime+=rpcElapsed;
                    @synchronized(lock){activeRPC--;}
                    if(rpcElapsed>=3.0||!accepted)syslog(LOG_NOTICE,"TGUploadA6X slow lane=%lu part=%lu rpc_ms=%.0f accepted=%d code=%d",(unsigned long)lane,(unsigned long)i,rpcElapsed*1000,accepted,c.last_error_code);
                    if(accepted){ok=YES;break;}error=c.last_error[0]?[NSString stringWithUTF8String:c.last_error]:@"Upload part rejected";BOOL serverError=c.last_error_code!=0;TGUClose(&c);if(serverError)break;
                }
                if(!ok){@synchronized(lock){failure=error?:@"Upload cancelled";}break;}
                count++;bytesSent+=n;
                @synchronized(lock){[acked addObject:@(i)];acknowledged+=n;completedParts++;double stamp=TGUMonotonic();
                    windowBytes+=n;windowParts++;double windowElapsed=stamp-windowStart;
                    if(stamp-lastReport>=3.0){syslog(LOG_NOTICE,"TGUploadA6X window active_limit=%lu inflight=%lu done=%lu rate_KiB_s=%.1f ack_gap_ms=%.0f",(unsigned long)activeLimit,(unsigned long)activeRPC,(unsigned long)completedParts,windowBytes/1024.0/MAX(windowElapsed,.001),(stamp-lastAck)*1000);lastReport=stamp;}
                    lastAck=stamp;
                    if(windowElapsed>=5.0&&windowParts>=4){double rate=windowBytes/1024.0/windowElapsed;
                        // Only trial additional sessions while there is enough unclaimed work.
                        if(!trial&&!trialFinished&&lanes>activeLimit&&parts-nextPart>=16){referenceRate=rate;previousLimit=activeLimit;activeLimit=lanes;trial=YES;syslog(LOG_NOTICE,"TGUploadA6X trial old=%lu new=%lu baseline_KiB_s=%.1f",(unsigned long)previousLimit,(unsigned long)activeLimit,rate);}
                        else if(trial){if(rate<referenceRate*1.10)activeLimit=previousLimit;trial=NO;trialFinished=YES;syslog(LOG_NOTICE,"TGUploadA6X trial_end active=%lu measured_KiB_s=%.1f",(unsigned long)activeLimit,rate);}
                        windowStart=stamp;windowBytes=0;windowParts=0;
                    }
                    if(checkpoint&&!checkpointPending&&stamp-lastCheckpoint>=1.0){
                        NSMutableDictionary *snapshot=[record mutableCopy];snapshot[@"acked"]=[acked copy];checkpointPending=YES;lastCheckpoint=stamp;
                        dispatch_async(checkpointQueue,^{@autoreleasepool{BOOL saved=[snapshot writeToFile:checkpoint atomically:YES];@synchronized(lock){checkpointPending=NO;if(!saved&&!failure)failure=@"Cannot save upload checkpoint";}}});
                    }
                    if(acknowledged==total||(acknowledged>lastPublished&&stamp-lastProgress>=.15)){lastPublished=acknowledged;lastProgress=stamp;NSUInteger sent=(NSUInteger)acknowledged;dispatch_async(dispatch_get_main_queue(),^{if(status)status(sent,(NSUInteger)total,NO);});}
                }
            }}
            syslog(LOG_NOTICE,"TGUploadA6X worker=%lu parts=%lu bytes=%llu retries=%lu connections=%lu elapsed_ms=%.0f read_ms=%.0f serialize_ms=%.0f rpc_ms=%.0f connect_ms=%.0f account_ms=%.0f",(unsigned long)lane,(unsigned long)count,(unsigned long long)bytesSent,(unsigned long)retries,(unsigned long)connections,(TGUMonotonic()-workerStart)*1000,readTime*1000,encodeTime*1000,rpcTime*1000,connectTime*1000,accountTime*1000);
            if(c.session)TGUClose(&c);tg_tcp_set_continue(NULL,NULL);if(body){OPENSSL_cleanse(body,TGU_PART_SIZE+64);free(body);}if(chunk){OPENSSL_cleanse(chunk,TGU_PART_SIZE);free(chunk);}
        }});
        // Drain the single outstanding immutable snapshot before final persistence/commit.
        dispatch_sync(checkpointQueue,^{});
        if(checkpoint&&![record writeToFile:checkpoint atomically:YES])failure=@"Cannot save upload checkpoint";
        if(!failure&&acknowledged!=total)failure=@"Upload incomplete";
        double elapsed=TGUMonotonic()-uploadStart;syslog(LOG_NOTICE,"TGUploadA6X end lanes=%lu parts=%lu new_bytes=%llu elapsed_ms=%.0f throughput_KiB_s=%.1f complete=%d",(unsigned long)lanes,(unsigned long)completedParts,(unsigned long long)(acknowledged-initialBytes),elapsed*1000,elapsed>0?(acknowledged-initialBytes)/1024.0/elapsed:0,failure==nil&&acknowledged==total);
        }
        if(failure)break;if(progress.cancelled||!TGUAccountValid(slot)){failure=@"Upload cancelled or account changed";break;}
        {TGRPCClient c={0};c.fd=-1;uint8_t body[8192];TLWriter w;tl_writer_init(&w,body,sizeof(body));uint32_t reply=[dialog[@"tgReplyID"] unsignedIntValue];TGSendResult *result=[TGSendResult new];
        if(prepare){if(!tl_write_u32(&w,345405816u)||!tl_write_u32(&w,0)||!TGWriteInputPeer(&w,dialog)||!(video?TGUAlbumUploadVideo(&w,ids[0],(uint32_t)parts,big,name.UTF8String,checksum.UTF8String,[video[@"duration"] doubleValue],[video[@"width"] unsignedIntValue],[video[@"height"] unsignedIntValue]):TGUAlbumUploadPhoto(&w,ids[0],(uint32_t)parts,checksum.UTF8String))){failure=@"Album media serialization failed";break;}}else if(!tl_write_u32(&w,53536639u)||!tl_write_u32(&w,(reply?1u:0u)|([dialog[@"tg97Entities"] count]?8u:0u))||!TGWriteInputPeer(&w,dialog)||!([video[@"voice"] boolValue]?(!big&&TGUSendVoiceTailThread(&w,reply,[dialog[@"tg93Top"] unsignedIntValue],ids[0],(uint32_t)parts,name.UTF8String,checksum.UTF8String,ids[1],[video[@"duration"] unsignedIntValue],[video[@"waveform"] bytes],[video[@"waveform"] length])):video?TGUSendVideoTailModeThread(&w,reply,[dialog[@"tg93Top"] unsignedIntValue],ids[0],(uint32_t)parts,big,name.UTF8String,checksum.UTF8String,captionData.bytes,captionData.length,ids[1],[video[@"duration"] doubleValue],[video[@"width"] unsignedIntValue],[video[@"height"] unsignedIntValue],[video[@"round"] boolValue]):TGUSendTailThread(&w,reply,[dialog[@"tg93Top"] unsignedIntValue],ids[0],(uint32_t)parts,doc,big,name.UTF8String,checksum.UTF8String,captionData.bytes,captionData.length,ids[1]))){failure=@"Attachment serialization failed";break;}
        if(!prepare&&[dialog[@"tg97Entities"] count]&&!TG98WriteEntities(&w,dialog[@"tg97Entities"],caption)){failure=@"Invalid caption formatting";break;}
        if(!TGUOpen(&c,&auth,offset,dc)){failure=@"Commit connection failed";break;}
        if(progress.cancelled||!TGUAccountValid(slot)){TGUClose(&c);failure=@"Upload cancelled or account changed";break;}
        if(!prepare&&!TGUCommitMarker(progress)){TGUClose(&c);failure=@"Cannot save commit marker";break;}
        dispatch_async(dispatch_get_main_queue(),^{if(status)status((NSUInteger)total,(NSUInteger)total,!prepare);});
        if(prepare){if(tg_rpc_call(&c,body,w.offset,TGUDecodeMedia,(__bridge void *)result)){NSDictionary *media=result.object[video?@"document":@"photo"];if([media isKindOfClass:[NSDictionary class]]&&[media[@"id"] unsignedLongLongValue]&&[media[@"access_hash"] unsignedLongLongValue]&&[media[@"file_reference"] isKindOfClass:[NSData class]]&&[media[@"file_reference"] length])confirmed=@{@"id":media[@"id"],@"access_hash":media[@"access_hash"],@"file_reference":media[@"file_reference"],@"video":@(video!=nil),@"random":@(ids[1])};}}else if(tg_rpc_call(&c,body,w.offset,TGDecodeSendResult,(__bridge void *)result))confirmed=TGConfirmedMessage(result.object,ids[1],caption);
        if(confirmed&&TGUAccountValid(slot)){NSDictionary *r=prepare?TGURegistryReference(result.object,doc):TGUWithSource(TGURegistryFromSend(result.object,confirmed,doc),dialog,confirmed);if(r){TGURegistryWrite(registryPath,registryKey,r);if(prepare)confirmed=TGURegistryJobRef(r,ids[1],registryPath,registryKey);}}
        if(prepare&&confirmed&&checkpoint){record[@"ref"]=@{@"id":[NSString stringWithFormat:@"%llu",[confirmed[@"id"] unsignedLongLongValue]],@"access_hash":[NSString stringWithFormat:@"%llu",[confirmed[@"access_hash"] unsignedLongLongValue]],@"file_reference":confirmed[@"file_reference"],@"video":confirmed[@"video"]};record[@"refCreated"]=@([[NSDate date] timeIntervalSince1970]);if(![record writeToFile:checkpoint atomically:YES]){confirmed=nil;failure=@"Unable to save prepared album reference";}}
        if(!confirmed&&checkpoint){NSString *rpcError=c.last_error[0]?[NSString stringWithUTF8String:c.last_error]:@"";BOOL missing=c.last_error_code==400&&[rpcError hasPrefix:@"FILE_PART_"];if(prepare||missing)[[NSFileManager defaultManager] removeItemAtPath:checkpoint error:nil];if(missing&&!prepare)[[NSFileManager defaultManager] removeItemAtPath:[progress.userInfo[@"TGOutboxDirectory"] stringByAppendingPathComponent:@"commit.flag"] error:nil];}
        if(!confirmed&&!failure)failure=c.last_error[0]?[NSString stringWithUTF8String:c.last_error]:(prepare?@"Album media preparation failed":@"Delivery unconfirmed — check chat before retrying");
        TGUClose(&c);OPENSSL_cleanse(body,sizeof(body));}
        } while (0);
        if(file>=0)close(file);tg_auth_clear(&auth);if(!TGUAccountValid(slot)){confirmed=nil;failure=@"Account changed — check original chat";}
        dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(confirmed,failure);});
    }});
}

static void TGUCommitAlbum(NSArray *refs,NSUInteger albumBytes,NSString *caption,NSDictionary *dialog,NSString *slot,NSProgress *progress,void (^status)(NSUInteger,NSUInteger,BOOL),TGSendCompletion completion,BOOL allowRetry){dispatch_async(TGUQueue(),^{@autoreleasepool{
    __block TGAuthKey auth={0};__block int64_t offset=0;__block uint32_t dc=0;__block BOOL account=NO;NSString *error=nil;NSDictionary *confirmed=nil;NSArray *retryRefs=nil;TGRPCClient c={0};c.fd=-1;uint8_t *body=malloc(32768);
    do {if(!body){error=@"Album allocation failed";break;}if(progress.cancelled||!TGUAccountValid(slot)){error=@"Album cancelled or account changed";break;}
        TLWriter w;tl_writer_init(&w,body,32768);uint32_t reply=[dialog[@"tgReplyID"] unsignedIntValue];BOOL ok=tl_write_u32(&w,469278068u)&&tl_write_u32(&w,reply?1:0)&&TGWriteInputPeer(&w,dialog)&&TGUAlbumVectorThread(&w,reply,[dialog[@"tg93Top"] unsignedIntValue],(uint32_t)refs.count);
        NSData *text=[caption dataUsingEncoding:NSUTF8StringEncoding];for(NSUInteger i=0;ok&&i<refs.count;i++){NSDictionary *r=refs[i];NSData *ref=r[@"file_reference"];ok=TGUAlbumItemFlags(&w,[r[@"video"] boolValue],[r[@"id"] unsignedLongLongValue],[r[@"access_hash"] unsignedLongLongValue],ref.bytes,ref.length,[r[@"random"] unsignedLongLongValue],i?NULL:text.bytes,i?0:text.length,(!i&&[dialog[@"tg97Entities"] count])?1u:0u);if(ok&&!i&&[dialog[@"tg97Entities"] count])ok=TG98WriteEntities(&w,dialog[@"tg97Entities"],caption);}if(!ok){error=@"Album serialization failed";break;}
        dispatch_sync(TGNetworkQueue(),^{if(!tg_auth_store_disabled()&&[slot isEqualToString:[NSString stringWithUTF8String:tg_auth_store_slot()]]){dc=tg_auth_home_dc();account=tg_auth_store_load(&auth,&offset)==TG_STORE_OK;}});
        if(!account||!dc||!TGUOpen(&c,&auth,offset,dc)){error=@"Album commit connection failed";break;}if(progress.cancelled||!TGUAccountValid(slot)){error=@"Album cancelled or account changed";break;}
        if(!TGUCommitMarker(progress)){error=@"Cannot save album commit marker";break;}dispatch_async(dispatch_get_main_queue(),^{if(status)status(albumBytes,albumBytes,YES);});TGSendResult *result=[TGSendResult new];if(tg_rpc_call(&c,body,w.offset,TGDecodeSendResult,(__bridge void *)result)){NSArray *updates=result.object[@"updates"];NSMutableSet *ids=[NSMutableSet set];for(NSDictionary *u in updates)if([u[@"_"] isEqual:@"updateMessageID"]&&[u[@"id"] unsignedIntValue]&&u[@"random_id"])[ids addObject:@([u[@"random_id"] unsignedLongLongValue])];BOOL all=YES;for(NSDictionary *r in refs)if(![ids containsObject:@([r[@"random"] unsignedLongLongValue])]){all=NO;break;}if(all){confirmed=@{@"albumCount":@(refs.count)};if(TGUAccountValid(slot))for(NSDictionary *r in refs){NSDictionary *message=TGConfirmedMessage(result.object,[r[@"random"] unsignedLongLongValue],@"");NSDictionary *fresh=TGURegistryFromSend(result.object,message,[r[@"video"] boolValue]);if(fresh&&TGUSameMedia(fresh,r))TGURegistryWrite(r[@"registryPath"],r[@"registryKey"],TGUWithSource(fresh,dialog,message));}}}
        if(!confirmed){
            NSString *rpcError=c.last_error[0]?[NSString stringWithUTF8String:c.last_error]:@"";
            BOOL expired=TGUReferenceRejected(&c);error=rpcError.length?rpcError:@"Album delivery unconfirmed — check chat before retrying";
            if(expired){
                // Only a definite RPC rejection allows clearing the commit marker or retrying.
                NSString *dir=progress.userInfo[@"TGOutboxDirectory"];NSFileManager *fm=[NSFileManager new];
                BOOL cleared=!dir.length||[fm removeItemAtPath:[dir stringByAppendingPathComponent:@"commit.flag"] error:nil];
                if(!cleared){error=@"Cannot clear rejected album commit marker";break;}
                if(dir.length)for(NSString *name in [fm contentsOfDirectoryAtPath:dir error:nil])if([name hasPrefix:@"parts-"]&&[name hasSuffix:@".plist"])[fm removeItemAtPath:[dir stringByAppendingPathComponent:name] error:nil];
                // The previous call has definitely failed; close its connection before fetching sources.
                TGUClose(&c);c.session=NULL;
                NSMutableArray *updated=[NSMutableArray arrayWithCapacity:refs.count];BOOL changed=NO;
                for(NSDictionary *r in refs){
                    if(progress.cancelled||!TGUAccountValid(slot))break;
                    NSDictionary *stored=TGURegistryLookup(r[@"registryPath"],r[@"registryKey"],[r[@"video"] boolValue]);
                    if(stored&&!TGUSameMedia(stored,r))stored=nil;
                    NSDictionary *fresh=nil;
                    if(stored&&![stored[@"file_reference"] isEqual:r[@"file_reference"]])fresh=stored;
                    else if(stored)fresh=TGURefreshReference(stored,&auth,offset,dc,slot,progress);
                    if(progress.cancelled||!TGUAccountValid(slot))break;
                    if(fresh&&TGUSameMedia(fresh,r)&&![fresh[@"file_reference"] isEqual:r[@"file_reference"]]){
                        TGURegistryWrite(r[@"registryPath"],r[@"registryKey"],fresh);
                        [updated addObject:TGURegistryJobRef(fresh,TGUStoredID(r[@"random"]),r[@"registryPath"],r[@"registryKey"])];changed=YES;
                    }else{
                        if(stored)TGURegistryWrite(r[@"registryPath"],r[@"registryKey"],nil);
                        [updated addObject:r];
                    }
                }
                if(allowRetry&&changed&&updated.count==refs.count&&!progress.cancelled&&TGUAccountValid(slot))retryRefs=[updated copy];
            }
        }
    }while(0);if(c.session)TGUClose(&c);tg_auth_clear(&auth);if(body){OPENSSL_cleanse(body,32768);free(body);}if(!TGUAccountValid(slot)){confirmed=nil;error=@"Account changed — check original chat";}if(retryRefs&&!progress.cancelled&&TGUAccountValid(slot)){TGUCommitAlbum(retryRefs,albumBytes,caption,dialog,slot,progress,status,completion,NO);return;}dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(confirmed,error);});
}});}
static void TGUAlbumNext(NSArray *items,NSArray *sizes,NSUInteger albumBytes,NSMutableArray *refs,NSString *caption,NSDictionary *dialog,NSString *slot,NSProgress *progress,void (^status)(NSUInteger,NSUInteger,BOOL),TGSendCompletion completion){
    if(progress.cancelled){if(completion)completion(nil,@"Album cancelled");return;}NSUInteger index=refs.count;if(index==items.count){TGUCommitAlbum([refs copy],albumBytes,caption,dialog,slot,progress,status,completion,YES);return;}
    NSUInteger prefix=0;for(NSUInteger i=0;i<index;i++)prefix+=[sizes[i] unsignedIntegerValue];NSUInteger itemBytes=[sizes[index] unsignedIntegerValue];[progress setUserInfoObject:@(index) forKey:@"TGOutboxIndex"];NSDictionary *item=items[index];dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{NSURL *url=item[@"url"];NSDictionary *video=item[@"video"];NSData *jpeg=video?nil:[NSData dataWithContentsOfURL:url];if(!video&&(!jpeg.length||jpeg.length>TGU_MAX_PHOTO||jpeg.length!=itemBytes)){dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(nil,@"Album photo unavailable");});return;}
    TGURun(jpeg,video?url:nil,video,YES,@"",dialog,slot,progress,^(NSUInteger sent,NSUInteger total,BOOL committing){(void)committing;if(status)status((NSUInteger)TGUAlbumProgress(prefix,itemBytes,sent,total),albumBytes,NO);},^(NSDictionary *ref,NSString *error){if(!ref||error){if(completion)completion(nil,error?:@"Album media preparation failed");return;}[refs addObject:ref];TGUAlbumNext(items,sizes,albumBytes,refs,caption,dialog,slot,progress,status,completion);});}});
}

@implementation TGSendService

+ (void)sendText:(NSString *)text
        toDialog:(NSDictionary *)dialog
        randomID:(uint64_t)randomID
      completion:(TGSendCompletion)completion
{
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    NSTimeInterval queued=TGUMonotonic();
    TGNetworkUrgent(^{

        @autoreleasepool {

            NSTimeInterval began=TGUMonotonic(), connected=began, rpc=began, authDone=began, confirmedAt=began;
            TGAuthKey auth = {0};
            TGRPCClient client = {0};

            int fd = -1;
            int64_t offset = 0;

            NSString *error = nil;
            NSDictionary *message = nil;

            NSData *utf8 =
                [text dataUsingEncoding:
                    NSUTF8StringEncoding];

            TGSendResult *result =
                [[TGSendResult alloc] init];

            uint8_t body[8192] = {0};

            TLWriter w;

            if (!TGUAccountValid(slot) || (dialog[@"tg93Slot"] && ![dialog[@"tg93Slot"] isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]]) || !utf8.length ||
                utf8.length > 4096 ||
                !randomID ||
                !dialog) {

                error = @"Invalid message";

                goto cleanup;
            }

            if (tg_auth_store_load(
                &auth, &offset
            ) != TG_STORE_OK) {

                error = @"Saved session unavailable";

                goto cleanup;
            }

            authDone=TGUMonotonic();
            fd = TGSharedConnect(
                tg_auth_dc_host(tg_auth_home_dc()), 443, 15
            );

            if (fd < 0) {

                error = @"Connection failed";

                goto cleanup;
            }

            if (!TGSharedStart(fd) ||
                !TGSharedInit(
                    &client, fd, &auth, offset
                )) {

                error = @"Session initialization failed";

                goto cleanup;
            }

            connected=TGUMonotonic();
            tg_auth_clear(&auth);

            tl_writer_init(
                &w, body, sizeof(body)
            );

            if (!tl_write_u32(
                    &w, TG_SEND_MESSAGE
                ) ||
                !tl_write_u32(&w, TG33SendFlags([dialog[@"tgReplyID"] unsignedIntValue]!=0,[dialog[@"tg97Entities"] count]!=0,[dialog[@"tg23NoWebpage"] boolValue],[dialog[@"tg33Silent"] boolValue])) ||
                !TGWriteInputPeer(&w, dialog) ||
                ([dialog[@"tgReplyID"] unsignedIntValue] && (!tl_write_u32(&w,TG25_REPLY)||!tl_write_u32(&w,[dialog[@"tg93Top"] unsignedIntValue]?1u:0u)||!tl_write_u32(&w,[dialog[@"tgReplyID"] unsignedIntValue])||([dialog[@"tg93Top"] unsignedIntValue]&&!tl_write_u32(&w,[dialog[@"tg93Top"] unsignedIntValue])))) ||
                !tl_write_bytes(
                    &w, utf8.bytes, utf8.length
                ) ||
                !tl_write_u64(&w, randomID)) {

                error = @"Message serialization failed";

                goto cleanup;
            }

            if([dialog[@"tg97Entities"] count]&&!TG98WriteEntities(&w,dialog[@"tg97Entities"],text)){error=@"Invalid formatting range";goto cleanup;}
            rpc=TGUMonotonic();
            NSLog(@"[Send] Sending text message");

            if (!tg_rpc_call(
                &client,
                body,
                w.offset,
                TGDecodeSendResult,
                (__bridge void *)result
            )) {

                if (client.last_error[0]) {

                    error = [NSString
                        stringWithUTF8String:
                            client.last_error];

                } else {

                    error =
                        @"Delivery unconfirmed — refresh history";
                }

                goto cleanup;
            }

            message = TGConfirmedMessage(
                result.object,
                randomID,
                text
            );

            if (!message) {

                error =
                    @"Delivery unconfirmed — refresh history";

                goto cleanup;
            }

            // This is the text-send path, not the shared media confirmation helper.
            // Preserve edit metadata even for unformatted text and replies.
            {
            NSMutableDictionary *editable=[message mutableCopy];
            editable[@"tgPlainEditable"]=@YES;
            editable[@"tgEditSource"]=text;
            editable[@"tg97Entities"]=dialog[@"tg97Entities"]?:@[];
            message=editable;
            }
            NSLog(@"[Send] Server confirmed message");

        cleanup:
            confirmedAt=TGUMonotonic();
            dispatch_async(dispatch_get_main_queue(),^{
                NSLog(@"[Send53] queue=%.0fms auth=%.0fms connect=%.0fms wire=%.0fms ui_wait=%.0fms success=%d",(began-queued)*1000,(authDone-began)*1000,MAX(0,connected-authDone)*1000,MAX(0,confirmedAt-rpc)*1000,(TGUMonotonic()-confirmedAt)*1000,message!=nil);
                if(completion)completion(TGUAccountValid(slot)?message:nil,TGUAccountValid(slot)?error:@"Account changed — check original chat");
            });
            if (client.usable && TGUAccountValid(slot))
                tg_rpc_persist(&client);
            NSLog(@"[Send52] queue=%.0fms setup=%.0fms rpc+confirm=%.0fms success=%d",(began-queued)*1000,(connected-began)*1000,(TGUMonotonic()-rpc)*1000,message!=nil);

            TGSharedClear(&client);
            tg_auth_clear(&auth);

            OPENSSL_cleanse(
                body, sizeof(body)
            );

            if (fd >= 0)
                close(fd);


        }
    });
}

 + (void)sendPhoto:(NSData *)jpeg caption:(NSString *)caption toDialog:(NSDictionary *)dialog slot:(NSString *)slot progress:(NSProgress *)progress status:(void (^)(NSUInteger,NSUInteger,BOOL))status completion:(TGSendCompletion)completion {
    if(!TGAdvancedLayerSupported()||!jpeg.length||jpeg.length>TGU_MAX_PHOTO||!slot.length||!dialog||!progress||[caption lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096){if(completion)completion(nil,@"Invalid photo or unsupported API layer");return;}
    TGURun(jpeg,nil,nil,NO,caption?:@"",dialog,slot,progress,status,completion);
}
+ (void)sendFile:(NSURL *)url caption:(NSString *)caption toDialog:(NSDictionary *)dialog slot:(NSString *)slot progress:(NSProgress *)progress status:(void (^)(NSUInteger,NSUInteger,BOOL))status completion:(TGSendCompletion)completion {
    if(!TGAdvancedLayerSupported()||!url.isFileURL||!slot.length||!dialog||!progress||[caption lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096){if(completion)completion(nil,@"Invalid file or unsupported API layer");return;}
    TGURun(nil,url,nil,NO,caption?:@"",dialog,slot,progress,status,completion);
}
 + (void)sendVideo:(NSURL *)url metadata:(NSDictionary *)metadata caption:(NSString *)caption toDialog:(NSDictionary *)dialog slot:(NSString *)slot progress:(NSProgress *)progress status:(void (^)(NSUInteger,NSUInteger,BOOL))status completion:(TGSendCompletion)completion {
    double duration=[metadata[@"duration"] doubleValue];NSUInteger width=[metadata[@"width"] unsignedIntegerValue],height=[metadata[@"height"] unsignedIntegerValue];
    if([metadata[@"round"] boolValue]&&(!(duration>0&&duration<=60)||width!=height||width>640||caption.length)){if(completion)completion(nil,@"Invalid video note");return;}
    if(!TGAdvancedLayerSupported()||!url.isFileURL||!slot.length||!dialog||!progress||!(duration>0&&duration<=86400)||!width||!height||width>8192||height>8192||[caption lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096){if(completion)completion(nil,@"Invalid video or unsupported API layer");return;}
    TGURun(nil,url,[metadata copy],NO,caption?:@"",dialog,slot,progress,status,completion);
}
+ (void)sendAlbum:(NSArray *)items caption:(NSString *)caption toDialog:(NSDictionary *)dialog slot:(NSString *)slot progress:(NSProgress *)progress status:(void (^)(NSUInteger,NSUInteger,BOOL))status completion:(TGSendCompletion)completion {
    if(!TGAdvancedLayerSupported()||items.count<2||items.count>10||!slot.length||!dialog||!progress||[caption lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096){if(completion)completion(nil,@"Invalid album or unsupported API layer");return;}dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{NSMutableArray *sizes=[NSMutableArray array];uint64_t total=0;for(NSDictionary *item in items){NSURL *url=item[@"url"];NSDictionary *attr=[[NSFileManager defaultManager] attributesOfItemAtPath:url.path error:nil];uint64_t bytes=[attr[NSFileSize] unsignedLongLongValue];if(!url.isFileURL||![attr[NSFileType] isEqual:NSFileTypeRegular]||!bytes||bytes>(item[@"video"]?TGU_MAX_NATIVE_FILE:TGU_MAX_PHOTO)||!TGUFitsQuota(total,bytes,TGU_MAX_JOB)){dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(nil,@"Album unavailable or exceeds 512 MiB");});return;}[sizes addObject:@(bytes)];total+=bytes;}dispatch_async(dispatch_get_main_queue(),^{TGUAlbumNext([items copy],[sizes copy],(NSUInteger)total,[NSMutableArray array],caption?:@"",dialog,slot,progress,status,completion);});});
}
 + (void)sendVoice:(NSURL *)url metadata:(NSDictionary *)metadata toDialog:(NSDictionary *)dialog slot:(NSString *)slot progress:(NSProgress *)progress status:(void (^)(NSUInteger,NSUInteger,BOOL))status completion:(TGSendCompletion)completion {TGURun(nil,url,[metadata copy],NO,@"",dialog,slot,progress,status,completion);}
@end
