#import "TGServiceMessage.h"
#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#import "TGReadRPC53153.h"
#import "TGDialogsService.h"
#import "TGUpdateService.h"
#import "TGSchemaDecoder.h"
#import "TGInputPeer.h"

#include <unistd.h>

#include "auth_store.h"
#include "rpc.h"
#include "tcp.h"
#include "tl.h"
#include "dialogs_generated.h"

@interface TGDialogsResult : NSObject

@property(nonatomic, strong)
    NSDictionary *object;

@property(nonatomic, strong)
    NSString *error;

@end

@implementation TGDialogsResult
@end

static BOOL TGIsType(
    NSDictionary *object,
    NSString *type
)
{
    return [object[@"_"]
        isEqualToString:type];
}

static NSString *TGPeerKey(
    NSDictionary *peer
)
{
    if (TGIsType(peer, @"peerUser"))
        return [NSString stringWithFormat:
            @"user:%@", peer[@"user_id"]];

    if (TGIsType(peer, @"peerChat"))
        return [NSString stringWithFormat:
            @"chat:%@", peer[@"chat_id"]];

    if (TGIsType(peer, @"peerChannel"))
        return [NSString stringWithFormat:
            @"channel:%@", peer[@"channel_id"]];

    return nil;
}

static NSString *TGMessageKey(
    NSDictionary *message
)
{
    NSString *peer =
        TGPeerKey(message[@"peer_id"]);

    NSNumber *messageID = message[@"id"];

    if (!peer || !messageID)
        return nil;

    return [NSString stringWithFormat:
        @"%@:%@", peer, messageID];
}

static bool decode_dialogs(
    const uint8_t *data,
    size_t size,
    void *context
)
{
    TGDialogsResult *result =
        (__bridge TGDialogsResult *)context;

    TGSchemaDecoder *decoder =
        [[TGSchemaDecoder alloc] init];

    NSData *payload =
        [NSData dataWithBytes:data
                       length:size];

    id object =
        [decoder decodeData:payload
                       type:@"messages.Dialogs"];

    if (![object isKindOfClass:
        [NSDictionary class]]) {

        result.error =
            decoder.error ?: @"Decode failed";

        NSLog(@"[Dialogs] %@", result.error);

        return false;
    }

    if (!TGIsType(object, @"messages.dialogs") &&
        !TGIsType(object, @"messages.dialogsSlice")) {

        result.error =
            @"Unsupported dialogs response";

        return false;
    }

    result.object = object;

    NSLog(
        @"[Dialogs] Full TL object decoded: %zu bytes",
        size
    );

    return true;
}

static NSArray *TGCreateRows(
    NSDictionary *object
)
{
    NSMutableDictionary *peers =
        [NSMutableDictionary dictionary];

    NSMutableDictionary *messages =
        [NSMutableDictionary dictionary];

    for (NSDictionary *user in object[@"users"]) {

        NSNumber *uid = user[@"id"];

        if (!uid)
            continue;

        NSString *key =
            [NSString stringWithFormat:
                @"user:%@", uid];

        peers[key] = user;
    }

    for (NSDictionary *chat in object[@"chats"]) {

        NSNumber *cid = chat[@"id"];

        if (!cid)
            continue;

        NSString *constructor = chat[@"_"];

        NSString *prefix =
            [constructor hasPrefix:@"channel"]
            ? @"channel" : @"chat";

        NSString *key =
            [NSString stringWithFormat:
                @"%@:%@", prefix, cid];

        peers[key] = chat;
    }

    NSMutableDictionary *serviceNames=[NSMutableDictionary dictionary];
    for (NSString *peerKey in peers) {
        NSDictionary *p=peers[peerKey];
        NSString *n=p[@"title"] ?: [[NSString stringWithFormat:@"%@ %@",p[@"first_name"]?:@"",p[@"last_name"]?:@""] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (!n.length) n=p[@"username"];
        if (n.length) serviceNames[peerKey]=n;
    }
    for (NSDictionary *message in
         object[@"messages"]) {

        NSString *key =
            TGMessageKey(message);

        if (key)
            messages[key] = message;
    }

    NSMutableArray *rows =
        [NSMutableArray array];

    NSDateFormatter *formatter =
        [[NSDateFormatter alloc] init];

    formatter.dateFormat = @"HH:mm";


    for (NSDictionary *dialog in
         object[@"dialogs"]) {

        if (!TGIsType(dialog, @"dialog"))
            continue;

        NSString *key =
            TGPeerKey(dialog[@"peer"]);

        if (!key)
            continue;

        NSDictionary *peer = peers[key];

        NSString *name = nil;
        NSString *kind = @"Private chat";

        if ([key hasPrefix:@"user:"]) {

            if ([peer[@"self"] boolValue]) {

                name = @"Saved Messages";

            } else {

                name = [NSString stringWithFormat:
                    @"%@ %@",
                    peer[@"first_name"] ?: @"",
                    peer[@"last_name"] ?: @""];

                name = [name
                    stringByTrimmingCharactersInSet:
                        [NSCharacterSet
                            whitespaceCharacterSet]];

                if (!name.length)
                    name = peer[@"username"];

                if ([peer[@"bot"] boolValue])
                    kind = @"Bot";
            }

        } else {

            name = peer[@"title"];

            kind = [key hasPrefix:@"channel:"]
                ? @"Channel" : @"Group";

            if ([peer[@"megagroup"] boolValue])
                kind = @"Group";
        }

        if (!name.length)
            name = @"Unknown chat";

        NSString *messageKey =
            [NSString stringWithFormat:
                @"%@:%@",
                key,
                dialog[@"top_message"] ?: @0];

        NSDictionary *last =
            messages[messageKey];

        NSString *preview = last[@"message"];

        if (!preview.length) {

            if (last[@"media"])
                preview = @"Media attachment";

            else if (last[@"action"])
                preview = TGServiceText(last,serviceNames) ?: @"Chat event";

            else
                preview = @"No text preview";
        }


        NSString *displayName =
            [name
                precomposedStringWithCompatibilityMapping];

        NSString *displayPreview =
            [preview
                precomposedStringWithCompatibilityMapping];

        NSString *initial = @"?";

        if (displayName.length) {

            NSRange range =
                [displayName
                    rangeOfComposedCharacterSequenceAtIndex:0];

            initial =
                [[displayName
                    substringWithRange:range]
                        uppercaseString];
        }

        NSTimeInterval timestamp =
            [last[@"date"] doubleValue];

        NSString *displayTime =
            timestamp > 0
            ? [formatter stringFromDate:
                [NSDate dateWithTimeIntervalSince1970:
                    timestamp]]
            : @"";

        NSUInteger unread =
            [dialog[@"unread_count"]
                unsignedIntegerValue];

        NSString *unreadText =
            unread
            ? [NSString stringWithFormat:
                @"%lu", (unsigned long)unread]
            : @"";

        [rows addObject:@{
            @"name": name,
            @"displayName": displayName,
            @"displayPreview": displayPreview,
            @"displayTime": displayTime,
            @"initial": initial,
            @"unreadText": unreadText,
            @"tgChannelPTS": dialog[@"pts"] ?: @0,
            @"readInbox": dialog[@"read_inbox_max_id"] ?: @0,
            @"readOutbox": dialog[@"read_outbox_max_id"] ?: @0,

            @"kind": kind,
            @"preview": preview,
            @"tgUnreadMentions": dialog[@"unread_mentions_count"] ?: @0,
            @"tgUnreadReactions": dialog[@"unread_reactions_count"] ?: @0,
            @"unread":
                dialog[@"unread_count"] ?: @0,
            @"date":
                last[@"date"] ?: @0,
            @"peerKey": key,
            @"topMessage":
                dialog[@"top_message"] ?: @0,
            @"peer":
                peer ?: @{},
            @"pinned":
                dialog[@"pinned"] ?: @NO,
            @"tgFolderNotify": dialog[@"notify_settings"] ?: @{},
            @"tgFolderUnreadMark": dialog[@"unread_mark"] ?: @NO,
            @"tgFolderArchive": dialog[@"folder_id"] ?: @0,
        }];
    }

    return rows;
}

@implementation TGDialogsService

+ (void)fetchPageAfter:
    (NSDictionary *)cursor
    folder:(NSInteger)folder
    completion:(TGDialogsPageCompletion)completion
{
    const char *raw=tg_auth_store_slot();NSString *slot=raw?[NSString stringWithUTF8String:raw]:nil;
    [self fetchPageAfter:cursor folder:folder limit:20 completion:^(NSArray *rows,NSDictionary *next,BOOL more,NSUInteger total,NSString *error){
        if(slot.length&&tg_auth_store_matches(slot.UTF8String)&&!tg_auth_store_disabled()&&completion)completion(rows,next,more,total,error);
    }];
}

+ (void)fetchPageAfter:(NSDictionary *)cursor folder:(NSInteger)folder
    limit:(NSUInteger)limit completion:(TGDialogsPageCompletion)completion
{
    [self tg105FetchPage:cursor folder:folder limit:limit foreground:NO attempt:0 completion:completion];
}
+ (void)fetchVisiblePageAfter:(NSDictionary *)cursor folder:(NSInteger)folder completion:(TGDialogsPageCompletion)completion {
    [self tg105FetchPage:cursor folder:folder limit:20 foreground:YES attempt:0 completion:completion];
}
+ (void)tg105FetchPage:(NSDictionary *)cursor folder:(NSInteger)folder limit:(NSUInteger)limit foreground:(BOOL)foreground attempt:(NSUInteger)attempt completion:(TGDialogsPageCompletion)completion
{
    const char *rawSlot=tg_auth_store_slot();
    NSString *syncSlot=rawSlot?[NSString stringWithUTF8String:rawSlot]:nil;
    if(!syncSlot.length||tg_auth_store_disabled()){if(completion)completion(nil,nil,NO,0,@"Account unavailable");return;}
    limit=MAX(1,MIN(100,limit));
    dispatch_block_t work=^{
            @autoreleasepool {

                TGAuthKey auth = {0};
                TGRPCClient client = {0};

                int fd = -1;
                int64_t offset = 0;

                NSArray *rows = nil;
                NSString *error = nil;

                TGDialogsResult *result =
                    [[TGDialogsResult alloc] init];

                uint8_t body[128];

                NSDictionary *nextCursor = nil;
                NSArray *rawDialogs = nil;
                BOOL hasMore = NO;
                NSUInteger serverTotal = 0;

                TLWriter writer;

                if (!tg_auth_store_matches(syncSlot.UTF8String)||tg_auth_store_disabled()){
                    error=@"Account changed";goto cleanup;
                }
                if (tg_auth_store_load(
                    &auth, &offset
                ) != TG_STORE_OK) {

                    error = @"Saved session unavailable";
                    goto cleanup;
                }

                fd = foreground?TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15):TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);

                if (fd < 0) {

                    error = @"TCP connection failed";
                    goto cleanup;
                }

                if (!TGSharedStart(fd) ||
                    !TGSharedInit(
                        &client, fd, &auth, offset
                    )) {

                    error = @"Session initialization failed";
                    goto cleanup;
                }

                tg_auth_clear(&auth);

                tl_writer_init(
                    &writer, body, sizeof(body)
                );


                uint32_t flags = 2u;

                if (cursor)
                    flags |= 1u;

                if (!tl_write_u32(
                        &writer, TG_GET_DIALOGS
                    ) ||
                    !tl_write_u32(&writer, flags) ||
                    !tl_write_u32(
                        &writer, (uint32_t)folder
                    ) ||
                    !tl_write_u32(
                        &writer,
                        [cursor[@"date"] unsignedIntValue]
                    ) ||
                    !tl_write_u32(
                        &writer,
                        [cursor[@"topMessage"]
                            unsignedIntValue]
                    ) ||
                    !TGWriteInputPeer(
                        &writer, cursor
                    ) ||
                    !tl_write_u32(&writer, (uint32_t)limit) ||
                    !tl_write_u64(&writer, 0)) {

                    error = @"Pagination request invalid";
                    goto cleanup;
                }

                if(!tg_auth_store_matches(syncSlot.UTF8String)||tg_auth_store_disabled()){error=@"Account changed";goto cleanup;}
                NSLog(
                    @"[Pagination] Folder=%ld page=%@",
                    (long)folder,
                    cursor ? @"next" : @"first"
                );

                if (!(foreground?tg_rpc_call(&client,body,writer.offset,decode_dialogs,(__bridge void *)result):
                    TG53ReadRPC(&client,body,writer.offset,decode_dialogs,(__bridge void *)result))) {

                    if (result.error)
                        error = result.error;

                    else if (client.last_error[0])
                        error = [NSString
                            stringWithUTF8String:
                                client.last_error];

                    else
                        error = @"Dialog RPC failed";

                    goto cleanup;
                }


                rows = TGCreateRows(
                    result.object
                );
                {
                    NSMutableArray *tagged=[NSMutableArray arrayWithCapacity:rows.count];
                    for(NSDictionary *row in rows){NSMutableDictionary *copy=[row mutableCopy];copy[@"tgFolderArchive"]=@(folder==1);[tagged addObject:copy];}
                    rows=tagged;
                }

                rawDialogs =
                    result.object[@"dialogs"];

                BOOL sliced =
                    TGIsType(
                        result.object,
                        @"messages.dialogsSlice"
                    );

                serverTotal =
                    [result.object[@"count"]
                        unsignedIntegerValue];

                if (!sliced)
                    serverTotal = rows.count;

                hasMore =
                    sliced && rawDialogs.count > 0;

                if (hasMore) {

                    for (NSDictionary *row in
                         [rows reverseObjectEnumerator]) {

                        if ([row[@"pinned"] boolValue])
                            continue;

                        if (![row[@"date"] unsignedIntValue] ||
                            ![row[@"topMessage"]
                                unsignedIntValue])
                            continue;

                        uint8_t peerBuffer[64];
                        TLWriter peerWriter;

                        tl_writer_init(
                            &peerWriter,
                            peerBuffer,
                            sizeof(peerBuffer)
                        );

                        if (!TGWriteInputPeer(
                            &peerWriter, row
                        ))
                            continue;

                        nextCursor = @{
                            @"peerKey": row[@"peerKey"],
                            @"peer": row[@"peer"],
                            @"date": row[@"date"],
                            @"topMessage": row[@"topMessage"]
                        };

                        break;
                    }

                    if (!nextCursor) {

                        error =
                            @"No valid pagination cursor";

                        goto cleanup;
                    }

                    if ([nextCursor isEqual:cursor]) {

                        error =
                            @"Pagination cursor did not advance";

                        goto cleanup;
                    }
                }

                NSLog(
                    @"[Pagination] Loaded=%lu total=%lu more=%@",
                    (unsigned long)rows.count,
                    (unsigned long)serverTotal,
                    hasMore ? @"YES" : @"NO"
                );


                if(tg_auth_store_matches(syncSlot.UTF8String)&&!tg_auth_store_disabled())tg_rpc_persist(&client);

                NSLog(
                    @"[Dialogs] Loaded %lu real chats",
                    (unsigned long)rows.count
                );

            cleanup:

                TGSharedClear(&client);
                tg_auth_clear(&auth);

                if (fd >= 0)
                    close(fd);

                dispatch_async(
                    dispatch_get_main_queue(),
                    ^{
                        if(!tg_auth_store_matches(syncSlot.UTF8String)||tg_auth_store_disabled()){if(completion)completion(nil,nil,NO,0,@"Account changed");return;}
                        BOOL transient=[error hasPrefix:@"TCP"]||[error isEqualToString:@"Session initialization failed"];
                        if(foreground&&attempt==0&&transient&&!tg_auth_store_disabled()){
                            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350ll*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                                if(!tg_auth_store_matches(syncSlot.UTF8String)||tg_auth_store_disabled()){if(completion)completion(nil,nil,NO,0,@"Account changed");return;}
                                [self tg105FetchPage:cursor folder:folder limit:limit foreground:YES attempt:1 completion:completion];
                            });return;
                        }
                        if(!error&&rows)TGUpdatesObserveDialogs(rows);
                        if (completion)
                            completion(
                                rows,
                                nextCursor,
                                hasMore,
                                serverTotal,
                                error
                            );
                    }
                );
            }
        };
    if(foreground)TGNetworkUrgent(work);else TGNetworkBackground(work);
}

@end
