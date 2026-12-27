#import "TGMediaDC.h"
#import "TGNetworkQueue.h"
#import "TGReadRPC53153.h"
#import <QuartzCore/QuartzCore.h>
#import "TGSharedConnection.h"
#import "TGSchemaDecoder.h"
#import <Security/Security.h>
#include "TGDCProtocol.h"
#include "TGDCHandshake.h"
#include "auth_store.h"
#include "tcp.h"
#include "tl.h"
#include <openssl/sha.h>
#include <openssl/crypto.h>
#include <unistd.h>
#include <string.h>
#include <time.h>
#include <stdio.h>
#ifndef TG_RECOVERY_CLOCK_OFFSET
#define TG_RECOVERY_CLOCK_OFFSET 0
#endif
#include <sys/socket.h>

static TGDCConfig config;
static uint8_t owner[8];
static BOOL ownerValid;
static NSString *secondaryAccount;
static NSString *detachedRegularAccount;
static TGRPCClient parkedDocument;
static NSString *parkedAccount;
static CFTimeInterval parkedAt;
static NSUInteger parkedGeneration;
static void DropDocument(void){if(parkedDocument.session){int fd=parkedDocument.fd;tg_rpc_clear(&parkedDocument);if(fd>=0)close(fd);}parkedAccount=nil;parkedGeneration++;}

// Race TCP only. Never initialize MTProto or send authorization on losing sockets.
static NSString *RouteKey(uint32_t dc,BOOL media){if(!strcmp(tg_auth_store_slot(),"production.dc2.v1"))return [NSString stringWithFormat:@"TGMediaRoute.%u.%u",dc,(unsigned)media];return [NSString stringWithFormat:@"TG35.Route.%s.endpoint.%u.%u",tg_auth_store_slot(),dc,(unsigned)media];}
static NSString *EndpointKey(const TGDCEndpoint *e){return [NSString stringWithFormat:@"%s:%u",e->ip,e->port];}
static NSString *PreferredEndpoint(uint32_t dc,BOOL media){return [[NSUserDefaults standardUserDefaults] stringForKey:RouteKey(dc,media)];}
static int RaceConnect(const TGDCConfig *cfg,uint32_t dc,BOOL media,int timeout,NSString *preferred,NSString **winnerKey){
    NSMutableArray *routes=[NSMutableArray new];
    for(size_t i=0;i<cfg->count&&i<TG_DC_MAX_OPTIONS;i++){
        const TGDCEndpoint *e=&cfg->endpoints[i];
        if(e->dc!=dc||((e->flags&2u)!=0)!=media)continue;
        NSValue *v=[NSValue valueWithBytes:e objCType:@encode(TGDCEndpoint)];
        if([EndpointKey(e) isEqualToString:preferred])[routes insertObject:v atIndex:0];else [routes addObject:v];
    }
    for(NSUInteger start=0;start<routes.count;start+=4){
        NSUInteger count=MIN((NSUInteger)4,routes.count-start);
        NSObject *lock=[NSObject new];dispatch_semaphore_t signal=dispatch_semaphore_create(0);
        __block int winner=-1;__block BOOL closed=NO;__block NSUInteger pending=count;__block NSString *chosen=nil;
        for(NSUInteger i=0;i<count;i++){
            TGDCEndpoint e={0};[routes[start+i] getValue:&e];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)i*200*NSEC_PER_MSEC),dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{
                @autoreleasepool{
                    @synchronized(lock){if(closed||winner>=0){if(--pending==0)dispatch_semaphore_signal(signal);return;}}
                    int fd=tg_tcp_connect(e.ip,(uint16_t)e.port,timeout);
                    @synchronized(lock){
                        if(fd>=0&&!closed&&winner<0){winner=fd;chosen=EndpointKey(&e);fd=-1;dispatch_semaphore_signal(signal);}
                        if(--pending==0)dispatch_semaphore_signal(signal);
                    }
                    if(fd>=0)close(fd);
                }
            });
        }
        dispatch_semaphore_wait(signal,dispatch_time(DISPATCH_TIME_NOW,(int64_t)(timeout+2)*NSEC_PER_SEC));
        int fd=-1;NSString *key=nil;
        @synchronized(lock){closed=YES;fd=winner;winner=-1;key=chosen;}
        if(fd>=0){if(tg_abridged_start(fd)){if(winnerKey)*winnerKey=key;return fd;}close(fd);}
    }
    return -1;
}
static NSString *ClassKey(uint32_t dc){if(!strcmp(tg_auth_store_slot(),"production.dc2.v1"))return [NSString stringWithFormat:@"TGMediaRegularUntil.%u",dc];return [NSString stringWithFormat:@"TG35.Route.%s.regular.%u",tg_auth_store_slot(),dc];}
static BOOL PreferRegular(uint32_t dc){return [[NSUserDefaults standardUserDefaults] doubleForKey:ClassKey(dc)]>[NSDate date].timeIntervalSince1970;}
static void RememberClass(uint32_t dc,BOOL media){[[NSUserDefaults standardUserDefaults] setDouble:media?0:[NSDate date].timeIntervalSince1970+600 forKey:ClassKey(dc)];}

static NSDictionary *Query(NSString *account){
    return @{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
             (__bridge id)kSecAttrService:@"com.telegramlegacy.mtproto.media",
             (__bridge id)kSecAttrAccount:account,
             (__bridge id)kSecAttrAccessGroup:@"com.telegramlegacy"};
}
static BOOL ValidKey(const TGAuthKey *a){
    uint8_t hash[20];BOOL ok=SHA1(a->auth_key,256,hash)&&!CRYPTO_memcmp(hash,a->aux_hash,8)&&!CRYPTO_memcmp(hash+12,a->auth_key_id,8);OPENSSL_cleanse(hash,sizeof(hash));return ok;
}
static NSString *Account(uint32_t dc,BOOL media,const uint8_t *idbytes){
    NSMutableString *hex=[NSMutableString string];for(unsigned i=0;i<8;i++)[hex appendFormat:@"%02x",(unsigned)idbytes[i]];
    return [NSString stringWithFormat:@"production.%@.dc%u.%@.v1",hex,dc,media?@"media":@"regular"];
}
static TGStoreResult Load(NSString *account,TGAuthKey *a){
    NSMutableDictionary *q=[Query(account) mutableCopy];q[(__bridge id)kSecReturnData]=@YES;q[(__bridge id)kSecMatchLimit]=(__bridge id)kSecMatchLimitOne;
    CFTypeRef raw=NULL;OSStatus status=SecItemCopyMatching((__bridge CFDictionaryRef)q,&raw);
    BOOL ok=NO;tg_auth_clear(a);
    if(status==errSecSuccess&&raw&&CFGetTypeID(raw)==CFDataGetTypeID()){
        CFDataRef d=(CFDataRef)raw;
        if(CFDataGetLength(d)==280){const uint8_t *p=CFDataGetBytePtr(d);memcpy(a->auth_key,p,256);memcpy(a->auth_key_id,p+256,8);memcpy(a->aux_hash,p+264,8);memcpy(a->server_salt,p+272,8);ok=ValidKey(a);}
    }
    if(raw)CFRelease(raw);if(!ok)tg_auth_clear(a);return ok?TG_STORE_OK:(status==errSecItemNotFound?TG_STORE_NOT_FOUND:TG_STORE_ERROR);
}
static NSObject *TG104MediaKeyLock(void){static NSObject *lock;static dispatch_once_t once;dispatch_once(&once,^{lock=[NSObject new];});return lock;}
static NSMutableSet *TG104RetiredMediaOwners;
void TGMediaDCRetireOwner(NSString *oldOwner){
    @synchronized(TG104MediaKeyLock()){
        if(!TG104RetiredMediaOwners)TG104RetiredMediaOwners=[NSMutableSet new];
        [TG104RetiredMediaOwners addObject:[NSString stringWithFormat:@"production.%@.",oldOwner]];
    }
}
static BOOL Save(NSString *account,const TGAuthKey *a){
    @synchronized(TG104MediaKeyLock()){
    for(NSString *prefix in TG104RetiredMediaOwners)if([account hasPrefix:prefix])return NO;
    if(tg_auth_store_disabled()||!account||!ValidKey(a))return NO;
    TGAuthKey mainAuth={0};int64_t offset=0;
    BOOL valid=tg_auth_store_load(&mainAuth,&offset)==TG_STORE_OK;
    NSString *hex=valid?Account(1,YES,mainAuth.auth_key_id):nil;
    tg_auth_clear(&mainAuth);
    if(!hex||hex.length<28||![account hasPrefix:[hex substringToIndex:28]]||tg_auth_store_disabled())return NO;
    uint8_t bytes[280];memcpy(bytes,a->auth_key,256);memcpy(bytes+256,a->auth_key_id,8);memcpy(bytes+264,a->aux_hash,8);memcpy(bytes+272,a->server_salt,8);
    CFDataRef data=CFDataCreate(kCFAllocatorDefault,bytes,sizeof(bytes));
    if(!data){OPENSSL_cleanse(bytes,sizeof(bytes));return NO;}
    NSDictionary *q=Query(account);
    NSDictionary *attrs=@{(__bridge id)kSecValueData:(__bridge id)data,(__bridge id)kSecAttrAccessible:(__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly};
    OSStatus status=SecItemUpdate((__bridge CFDictionaryRef)q,(__bridge CFDictionaryRef)attrs);
    if(status==errSecItemNotFound){NSMutableDictionary *add=[q mutableCopy];[add addEntriesFromDictionary:attrs];status=SecItemAdd((__bridge CFDictionaryRef)add,NULL);}
    CFRelease(data);OPENSSL_cleanse(bytes,sizeof(bytes));return status==errSecSuccess;
    }
}
static bool DecodeConfig(const uint8_t *data,size_t size,void *ctx){return tg_dc_decode_config_prefix(data,size,ctx);}
static bool DecodeExport(const uint8_t *data,size_t size,void *ctx){return tg_dc_decode_export(data,size,ctx);}
static bool DecodeImport(const uint8_t *data,size_t size,void *ctx){
    (void)ctx;TGSchemaDecoder *decoder=[TGSchemaDecoder new];id obj=[decoder decodeData:[NSData dataWithBytes:data length:size] type:@"auth.Authorization"];
    return [obj isKindOfClass:[NSDictionary class]]&&[obj[@"_"] isEqual:@"auth.authorization"]&&[obj[@"user"] isKindOfClass:[NSDictionary class]]&&[obj[@"user"][@"id"] unsignedLongLongValue]!=0;
}
static BOOL MainCall(const TGAuthKey *auth,int64_t offset,const void *body,size_t len,TGRPCDecoder decoder,void *ctx,BOOL readOnly){
    TGRPCClient client={0};int fd=readOnly?TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15):TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);BOOL ok=NO;
    if(fd<0)return NO;
    if(TGSharedStart(fd)&&TGSharedInit(&client,fd,auth,offset))ok=(readOnly?TG53ReadRPC:tg_rpc_call)(&client,body,len,decoder,ctx);
    if(client.usable)tg_rpc_persist(&client);
    TGSharedClear(&client);close(fd);return ok;
}
static BOOL OpenMedia(uint32_t dc,TGRPCClient *client,BOOL document,BOOL preferMedia){
    if(!client)return NO;
    memset(client,0,sizeof(*client));client->fd=-1;
    if(dc==tg_auth_home_dc()||!dc||dc>1000||secondaryAccount){snprintf(client->last_error,sizeof(client->last_error),"DC%u invalid or busy",dc);return NO;}
    memset(client,0,sizeof(*client));client->fd=-1;
    TGAuthKey main={0},secondary={0};int64_t mainOffset=0,offset=TG_RECOVERY_CLOCK_OFFSET;int fd=-1;BOOL ok=NO,cached=NO;
    TGDCExportedAuth token={0};uint8_t body[TG_DC_MAX_TOKEN+64];size_t len=0;
    NSString *account=nil;NSString *chosenEndpoint=nil;CFTimeInterval connectStart=0;const TGDCEndpoint *endpoint=NULL;
    const char *stage="main authorization";char detail[128]={0};
    if(tg_auth_store_load(&main,&mainOffset)!=TG_STORE_OK)goto done;
    if(!ownerValid||CRYPTO_memcmp(owner,main.auth_key_id,8)){memset(&config,0,sizeof(config));memcpy(owner,main.auth_key_id,8);ownerValid=YES;DropDocument();}
    stage="DC config";
    if(!config.count||config.this_dc!=tg_auth_home_dc()||config.expires<=(uint64_t)time(NULL)){
        memset(&config,0,sizeof(config));if(!tg_dc_write_config(body,sizeof(body),&len)||!MainCall(&main,mainOffset,body,len,DecodeConfig,&config,YES)||config.this_dc!=tg_auth_home_dc())goto done;
    }
    stage="endpoint unavailable";
    endpoint=tg_dc_select_endpoint(&config,dc,preferMedia);
    if(document&&preferMedia&&endpoint&&!(endpoint->flags&2u))endpoint=NULL;
    if(!endpoint&&!document)endpoint=tg_dc_select_endpoint(&config,dc,true);
    if(!endpoint)goto done;
    BOOL media=(endpoint->flags&2u)!=0;account=Account(dc,media,main.auth_key_id);
    if(!media&&[detachedRegularAccount isEqualToString:account]){stage="regular session busy";goto done;}
    if(!document&&parkedDocument.session&&[parkedAccount isEqualToString:account])DropDocument();
    if(document&&parkedDocument.session){
        if(parkedDocument.usable&&[parkedAccount isEqualToString:account]&&parkedDocument.session->received_count<1400&&CACurrentMediaTime()-parkedAt<45){
            *client=parkedDocument;memset(&parkedDocument,0,sizeof(parkedDocument));parkedAccount=nil;parkedGeneration++;secondaryAccount=account;ok=YES;goto done;
        }
        DropDocument();
    }
    stage="secondary key load";
    TGStoreResult loaded=Load(account,&secondary);
    if(loaded==TG_STORE_ERROR){NSLog(@"[MediaDC] Secondary Keychain load failed");goto done;}
    cached=loaded==TG_STORE_OK;
    stage="TCP connect";
    connectStart=CACurrentMediaTime();
    fd=RaceConnect(&config,dc,media,8,PreferredEndpoint(dc,media),&chosenEndpoint);
    NSLog(@"[MediaDC] DC%u connect_ms=%.1f route=%@",dc,(CACurrentMediaTime()-connectStart)*1000,chosenEndpoint?:@"none");
    if(fd<0)goto done;
    if(!cached){
        NSLog(@"[MediaDC] Handshake DC%u",dc);
        stage="DH handshake";
        if(!tg_dc_handshake(fd,media?-(int32_t)dc:(int32_t)dc,&secondary,&offset))goto done;
    }
    stage="session init";
    if(!tg_rpc_init(client,fd,&secondary,offset))goto done;
    if(!cached){
        stage="auth.exportAuthorization";
        if(!tg_dc_write_export(dc,body,sizeof(body),&len)||!MainCall(&main,mainOffset,body,len,DecodeExport,&token,NO))goto done;
        stage="auth.importAuthorization";
        if(!tg_dc_write_import(&token,body,sizeof(body),&len)||!tg_rpc_call(client,body,len,DecodeImport,NULL))goto done;
        stage="secondary key save";
        if(!Save(account,&client->session->auth)){NSLog(@"[MediaDC] Secondary Keychain save failed");goto done;}
        NSLog(@"[MediaDC] DC%u authorization imported",dc);
    }else NSLog(@"[MediaDC] DC%u cached authorization",dc);
    if(chosenEndpoint)[[NSUserDefaults standardUserDefaults] setObject:chosenEndpoint forKey:RouteKey(dc,media)];
    if(document)RememberClass(dc,media);
    secondaryAccount=account;ok=YES;
done:
    if(!ok){
        if(client->last_error[0])snprintf(detail,sizeof(detail),"%.120s",client->last_error);
        if(client->session)tg_rpc_clear(client);if(fd>=0)close(fd);client->fd=-1;
        snprintf(client->last_error,sizeof(client->last_error),"DC%u %s: %s%s%s",dc,preferMedia?"media":"regular",stage,detail[0]?" / ":"",detail);
        NSLog(@"[MediaDC] %s",client->last_error);
    }
    tg_auth_clear(&main);tg_auth_clear(&secondary);tg_dc_clear_export(&token);OPENSSL_cleanse(body,sizeof(body));return ok;
}
BOOL TGMediaDCOpen(uint32_t dc,TGRPCClient *client){return OpenMedia(dc,client,NO,NO);}
BOOL TGMediaDCOpenDocument(uint32_t dc,TGRPCClient *client){
    if(ownerValid&&parkedDocument.session&&[parkedAccount isEqualToString:Account(dc,NO,owner)]&&CACurrentMediaTime()-parkedAt<45){
        if(OpenMedia(dc,client,YES,NO))return YES;
        return NO;
    }
    BOOL regularFirst=PreferRegular(dc);
    if(OpenMedia(dc,client,YES,!regularFirst))return YES;
    if(!client||strstr(client->last_error,"AUTH_KEY_")||strstr(client->last_error,"FLOOD_")||strstr(client->last_error,"USER_DEACTIVATED"))return NO;
    if(!strstr(client->last_error,"TCP connect")&&!strstr(client->last_error,"DH handshake")&&!strstr(client->last_error,"auth.importAuthorization")&&!strstr(client->last_error,"endpoint unavailable"))return NO;
    char first[256];snprintf(first,sizeof(first),"%s",client->last_error);
    if(OpenMedia(dc,client,YES,regularFirst))return YES;
    NSLog(@"[MediaDC] first route: %s; fallback: %s",first,client->last_error);
    return NO;
}
void TGMediaDCParkDocument(TGRPCClient *client){
    if(!client||!secondaryAccount||!client->session||!client->usable||!client->initialized||client->session->received_count>=1400){TGMediaDCClose(client,NO);return;}
    DropDocument();Save(secondaryAccount,&client->session->auth);parkedDocument=*client;parkedAccount=secondaryAccount;secondaryAccount=nil;parkedAt=CACurrentMediaTime();memset(client,0,sizeof(*client));client->fd=-1;
    NSUInteger generation=++parkedGeneration;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,45ll*NSEC_PER_SEC),TGNetworkQueue(),^{if(generation==parkedGeneration)DropDocument();});
}
void TGMediaDCClose(TGRPCClient *client,BOOL invalidate){
    if(!client||!secondaryAccount)return;
    int fd=client->fd;
    if(invalidate){if([parkedAccount isEqual:secondaryAccount])DropDocument();SecItemDelete((__bridge CFDictionaryRef)Query(secondaryAccount));}
    else if(client->usable&&client->session)Save(secondaryAccount,&client->session->auth);
    tg_rpc_clear(client);if(fd>=0)close(fd);secondaryAccount=nil;
}

NSString *TGMediaDCDetachDocument(void){NSString *account=secondaryAccount;if(account&&[account rangeOfString:@".regular."].location!=NSNotFound)detachedRegularAccount=account;secondaryAccount=nil;return account;}
void TGMediaDCReleaseDocument(TGRPCClient *client,NSString *account,BOOL reusable){
    if([detachedRegularAccount isEqualToString:account])detachedRegularAccount=nil;
    TGAuthKey main={0},current={0};int64_t offset=0;
    BOOL valid=account&&client->session&&!secondaryAccount&&ownerValid&&tg_auth_store_load(&main,&offset)==TG_STORE_OK&&!CRYPTO_memcmp(owner,main.auth_key_id,8)&&Load(account,&current)==TG_STORE_OK&&!CRYPTO_memcmp(current.auth_key_id,client->session->auth.auth_key_id,8);
    tg_auth_clear(&main);tg_auth_clear(&current);
    if(valid&&reusable){secondaryAccount=account;TGMediaDCParkDocument(client);return;}
    if(valid&&client->usable)Save(account,&client->session->auth);
    int fd=client->fd;tg_rpc_clear(client);if(fd>=0)close(fd);
}

// Parallel downloads MUST use a media_only endpoint, never a new main session.
// On the shared queue only take an authenticated config/key snapshot. Socket
// connect and session initialization happen on the calling document worker.
static BOOL OpenDedicatedMedia(uint32_t dc,TGRPCClient *client,BOOL refreshHome){
    if(!client||!dc||dc>TG_DC_MAX_ID)return NO;
    __block TGAuthKey auth={0};__block TGDCConfig snapshot={0};__block NSString *preferred=nil;__block int64_t clockOffset=0;__block BOOL prepared=NO;
    TG53BackgroundSync(^{
        TGAuthKey main={0};int64_t offset=0;
        if(tg_auth_store_load(&main,&offset)!=TG_STORE_OK){tg_auth_clear(&main);return;}
        if(!ownerValid||CRYPTO_memcmp(owner,main.auth_key_id,8)){
            if(!refreshHome){tg_auth_clear(&main);return;}
            memset(&config,0,sizeof(config));memcpy(owner,main.auth_key_id,8);ownerValid=YES;DropDocument();
        }
        if(!config.count||config.this_dc!=tg_auth_home_dc()||config.expires<=(uint64_t)time(NULL)){
            if(!refreshHome){tg_auth_clear(&main);return;}
            uint8_t body[64];size_t n=0;TGDCConfig fresh={0};
            if(!tg_dc_write_config(body,sizeof(body),&n)||!MainCall(&main,offset,body,n,DecodeConfig,&fresh,YES)||fresh.this_dc!=tg_auth_home_dc()){tg_auth_clear(&main);return;}
            config=fresh;
        }
        const TGDCEndpoint *endpoint=tg_dc_select_endpoint(&config,dc,true);
        // tg_dc_select_endpoint(true) has an ordinary-endpoint fallback: reject it explicitly.
        if(endpoint&&(endpoint->flags&2u)){
            snapshot=config;preferred=PreferredEndpoint(dc,YES);
            if(dc==tg_auth_home_dc()){auth=main;clockOffset=offset?offset:TG_RECOVERY_CLOCK_OFFSET;prepared=YES;}
            else{prepared=Load(Account(dc,YES,main.auth_key_id),&auth)==TG_STORE_OK;clockOffset=TG_RECOVERY_CLOCK_OFFSET;}
        }
        tg_auth_clear(&main);
    });
    memset(client,0,sizeof(*client));client->fd=-1;
    if(!prepared){tg_auth_clear(&auth);return NO;}
    int fd=RaceConnect(&snapshot,dc,YES,15,preferred,NULL);
    BOOL ok=fd>=0&&tg_rpc_init(client,fd,&auth,clockOffset);
    tg_auth_clear(&auth);
    if(!ok){tg_rpc_clear(client);if(fd>=0)close(fd);return NO;}
    int receiveBuffer=0;socklen_t length=sizeof(receiveBuffer);
    if(getsockopt(fd,SOL_SOCKET,SO_RCVBUF,&receiveBuffer,&length)<0)receiveBuffer=0;
    NSLog(@"[MediaStable] dedicated media_only DC%u SO_RCVBUF=%d",dc,receiveBuffer);
    return YES;
}
BOOL TGMediaDCOpenHomeDocument(TGRPCClient *client){return OpenDedicatedMedia(tg_auth_home_dc(),client,YES);}
BOOL TGMediaDCOpenParallel(uint32_t dc,TGRPCClient *client){return OpenDedicatedMedia(dc,client,NO);}
