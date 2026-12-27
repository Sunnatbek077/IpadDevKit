#import "TGForumWire.h"
#import "TGBotService.h"
#import "TGAdvancedMessaging.h"
#import "TGServiceMessage.h"
#import "TGAdvancedMessage.h"
#import "TGAdvancedWire.h"
#import "TGDocument.h"
#import "TGAnimatedSticker53145.h"
#import "TGPhotoService.h"
#import "TGSharedConnection.h"
#import "TGHistoryService.h"
#import "TGNetworkQueue.h"
#import "TGReadRPC53153.h"
#import "TGSchemaDecoder.h"
#import "TGUpdateService.h"
#import "TGInputPeer.h"

#include <unistd.h>

#include "auth_store.h"
#include "rpc.h"
#include "tcp.h"
#include "tl.h"
#include "history_generated.h"
#include "TGHistoryWindowWire.h"

@interface TGHistoryResult : NSObject

@property(nonatomic, strong)
    NSDictionary *object;

@property(nonatomic, strong)
    NSString *error;

@end

@implementation TGHistoryResult
@end

static BOOL TG98EditableEntities(NSArray *entities){NSArray *supported=@[@"messageEntityBold",@"messageEntityItalic",@"messageEntityUnderline",@"messageEntityStrike",@"messageEntityCode",@"messageEntityPre",@"messageEntitySpoiler",@"messageEntityTextUrl",@"messageEntityBlockquote",@"messageEntityUrl",@"messageEntityMention",@"messageEntityHashtag"];for(NSDictionary *e in entities){if(![supported containsObject:e[@"_"]]||[e[@"collapsed"] boolValue])return NO;}return YES;}
static bool TGDecodeHistory(
    const uint8_t *bytes,
    size_t size,
    void *context
)
{
    TGHistoryResult *result =
        (__bridge TGHistoryResult *)context;

    TGSchemaDecoder *decoder =
        [[TGSchemaDecoder alloc] init];

    id object =
        [decoder decodeData:
            [NSData dataWithBytes:bytes
                           length:size]
                       type:@"messages.Messages"];

    if (![object isKindOfClass:
        [NSDictionary class]]) {

        result.error =
            decoder.error ?: @"History decoding failed";

        return false;
    }

    if (![object[@"messages"] isKindOfClass:
        [NSArray class]]) {

        result.error =
            @"Unsupported history response";

        return false;
    }

    result.object = object;

    return true;
}

static NSString *TGHistoryPeerKey(
    NSDictionary *peer
)
{
    NSString *type = peer[@"_"];

    if ([type isEqualToString:@"peerUser"])
        return [NSString stringWithFormat:
            @"user:%@", peer[@"user_id"]];

    if ([type isEqualToString:@"peerChat"])
        return [NSString stringWithFormat:
            @"chat:%@", peer[@"chat_id"]];

    if ([type isEqualToString:@"peerChannel"])
        return [NSString stringWithFormat:
            @"channel:%@", peer[@"channel_id"]];

    return nil;
}

static NSArray *TGHistoryRows(
    NSDictionary *object
)
{
    NSMutableDictionary *names =
        [NSMutableDictionary dictionary];

    NSMutableDictionary *senderPeers=[NSMutableDictionary dictionary];
    for (NSDictionary *user in object[@"users"]) {

        if (!user[@"id"])
            continue;

        NSString *name =
            [NSString stringWithFormat:
                @"%@ %@",
                user[@"first_name"] ?: @"",
                user[@"last_name"] ?: @""];

        name = [name
            stringByTrimmingCharactersInSet:
                [NSCharacterSet
                    whitespaceCharacterSet]];

        if (!name.length)
            name = user[@"username"] ?: @"User";

        NSString *key =
            [NSString stringWithFormat:
                @"user:%@", user[@"id"]];

        names[key] = name;
        if(user[@"access_hash"]&&![user[@"min"] boolValue]){NSMutableDictionary *peer=[NSMutableDictionary dictionary];for(NSString *field in @[@"_",@"id",@"access_hash",@"photo",@"username",@"first_name",@"last_name",@"status",@"bot",@"self",@"deleted"])if(user[field])peer[field]=user[field];senderPeers[key]=@{@"peerKey":key,@"name":name,@"peer":peer};}
    }

    for (NSDictionary *chat in object[@"chats"]) {

        if (!chat[@"id"])
            continue;

        NSString *prefix =
            [chat[@"_"] hasPrefix:@"channel"]
            ? @"channel" : @"chat";

        NSString *key =
            [NSString stringWithFormat:
                @"%@:%@", prefix, chat[@"id"]];

        names[key] =
            chat[@"title"] ?: @"Chat";
        if(([prefix isEqual:@"chat"]||chat[@"access_hash"])&&![chat[@"min"] boolValue])senderPeers[key]=@{@"peerKey":key,@"name":names[key],@"peer":chat};
    }

    NSDateFormatter *formatter =
        [[NSDateFormatter alloc] init];

    formatter.dateFormat = @"HH:mm";

    NSMutableArray *rows =
        [NSMutableArray array];

    for (NSDictionary *message in
         object[@"messages"]) {

        if (!message[@"id"])
            continue;

        NSString *type = message[@"_"];

        if ([type isEqualToString:@"messageEmpty"])
            continue;

        NSString *text = message[@"message"];

        NSDictionary *media = message[@"media"];

        NSDictionary *poll=TGAMPollMetadata(media);
        if(poll.count)text=TGAMPollSummary(poll);
        if (!text.length) {

            if (media) {

                NSString *mediaType =
                    media[@"_"];

                if ([mediaType isEqualToString:
                    @"messageMediaPhoto"])

                    text = @"[Photo]";

                else if ([mediaType isEqualToString:
                    @"messageMediaDocument"])

                    text = @"[Document / Media]";

                else

                    text = @"[Media attachment]";

            } else if (message[@"action"]) {

                text = TGServiceText(message,names) ?: @"Chat event";

            } else {

                text = @"[Empty message]";
            }
        }

        text =
            [text precomposedStringWithCompatibilityMapping];

        NSString *senderKey =
            TGHistoryPeerKey(message[@"from_id"]);

        BOOL outgoing =
            [message[@"out"] boolValue];

        NSString *sender =
            outgoing
            ? @"You"
            : (senderKey ? names[senderKey] : nil);

        if (!sender.length)
            sender = @"";

        NSTimeInterval timestamp =
            [message[@"date"] doubleValue];

        NSString *time =
            timestamp > 0
            ? [formatter stringFromDate:
                [NSDate dateWithTimeIntervalSince1970:
                    timestamp]]
            : @"";

        NSMutableDictionary *preview=[NSMutableDictionary dictionary];
        NSDictionary *page=[media[@"_"] isEqual:@"messageMediaWebPage"]?media[@"webpage"]:nil;
        if([page isKindOfClass:[NSDictionary class]]&&[page[@"_"] isEqual:@"webPage"]&&[page[@"url"] isKindOfClass:[NSString class]]){
            NSString *url=page[@"url"];NSURL *parsed=[NSURL URLWithString:url];NSString *scheme=[parsed.scheme lowercaseString];
            if(url.length<=4096&&parsed.host.length&&([scheme isEqual:@"https"]||[scheme isEqual:@"http"])){preview[@"url"]=url;
                for(NSArray *pair in @[@[@"site_name",@"site"],@[@"title",@"title"],@[@"description",@"description"]]){NSString *value=page[pair[0]];if([value isKindOfClass:[NSString class]]&&value.length)preview[pair[1]]=[value substringToIndex:MIN(value.length,(NSUInteger)512)];}
                if(!preview[@"site"])preview[@"site"]=parsed.host;if(!preview[@"title"])preview[@"title"]=parsed.host;
                if([page[@"photo"] isKindOfClass:[NSDictionary class]]){NSDictionary *photo=TGPhotoMetadata(@{@"_":@"messageMediaPhoto",@"photo":page[@"photo"]});if(photo)preview[@"photo"]=photo;}
            }
        }
        [rows addObject:@{
            @"id": message[@"id"],
            @"tgService": @(message[@"action"] != nil),
            @"senderKey": senderKey ?: @"",
            @"tgSenderPeer":senderPeers[senderKey?:@""]?:@{},
            @"tgNoForward": @([message[@"noforwards"] boolValue]),
            @"groupedID": [message[@"grouped_id"] isKindOfClass:[NSNumber class]]?message[@"grouped_id"]:@0,
            @"text": text,
            @"tg98Views": message[@"views"]?:@(-1),
            @"tg97Entities": !poll.count&&[message[@"entities"] isKindOfClass:[NSArray class]]?message[@"entities"]:@[],
            @"tgWebPreview":preview,
            @"tgBotMarkup": TGBotMarkup(message[@"reply_markup"]),
            @"tgPoll":poll,
            @"tg93Comments": @([message[@"replies"][@"comments"] boolValue]),
            @"tg93CommentCount": @([message[@"replies"][@"replies"] unsignedIntegerValue]),
            @"tg93DiscussionGroup": message[@"replies"][@"channel_id"] ?: @0,
            @"sender": sender,
            @"time": time,
            @"timestamp": @(timestamp),
            @"outgoing": @(outgoing),
            @"tgMediaUnread": @([message[@"media_unread"] boolValue]),
            @"photo": TGPhotoMetadata(media) ?: @{},
            @"document": TGDocumentMetadata(media) ?: @{},
            @"replyID": message[@"reply_to"][@"reply_to_msg_id"] ?: @0,
            @"forwarded": @(message[@"fwd_from"] != nil),
            @"tgForwardOrigin":senderPeers[TGHistoryPeerKey(message[@"fwd_from"][@"from_id"])?:@""]?:@{},
            @"tgForwardSavedOrigin":senderPeers[TGHistoryPeerKey(message[@"fwd_from"][@"saved_from_peer"])?:@""]?:@{},
            @"tgPlainEditable": @(outgoing&&[type isEqual:@"message"]&&[message[@"message"] isKindOfClass:[NSString class]]&&[message[@"message"] length]>0&&TG98EditableEntities(message[@"entities"])&&!message[@"fwd_from"]&&(!media||[media[@"_"] isEqual:@"messageMediaEmpty"]||[media[@"_"] isEqual:@"messageMediaWebPage"])),
            @"tgEditSource": ([message[@"message"] isKindOfClass:[NSString class]]?message[@"message"]:@""),
            @"tg103LoginCodeSource": @(!outgoing&&[type isEqual:@"message"]&&!message[@"fwd_from"]&&(!media||[media[@"_"] isEqual:@"messageMediaEmpty"])),
        }];
    }

    return rows;
}

// All helpers execute on the existing serial RPC queue.
static NSString *TG26Name(NSDictionary *peer, NSDictionary *names) {
    NSString *key=TGHistoryPeerKey(peer);
    return key ? names[key] : nil;
}
static NSString *TG26Preview(NSDictionary *message) {
    NSString *text=message[@"message"];
    if(text.length)return text;
    NSDictionary *media=message[@"media"];
    if([media[@"_"] isEqual:@"messageMediaPoll"])return @"Poll / quiz";
    NSDictionary *doc=TGDocumentMetadata(media);
    if([doc[@"tgRoundVideo"] boolValue])return @"Video message";
    if([doc[@"tgStaticSticker"] boolValue]||TG45AnimatedSticker(doc))return @"Sticker";
    if(doc.count)return doc[@"name"];
    if([media[@"_"] isEqual:@"messageMediaPhoto"])return @"Photo";
    if(media)return @"Media attachment";
    if(message[@"action"])return TGServiceText(message,@{}) ?: @"Chat event";
    return @"Message";
}
static NSString *TG26Short(NSString *text) {
    if(text.length<=160)return text?:@"";
    NSRange range=[text rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,160)];
    return [[text substringWithRange:range] stringByAppendingString:@"…"];
}
static void TG26AddNames(NSDictionary *object, NSMutableDictionary *names) {
    for(NSDictionary *u in object[@"users"]) {
        if(!u[@"id"])continue;
        NSString *name=[[NSString stringWithFormat:@"%@ %@",u[@"first_name"]?:@"",u[@"last_name"]?:@""] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if(!name.length)name=u[@"username"];
        if(name.length)names[[NSString stringWithFormat:@"user:%@",u[@"id"]]]=name;
    }
    for(NSDictionary *c in object[@"chats"]) {
        if(!c[@"id"]||![c[@"title"] length])continue;
        names[[NSString stringWithFormat:@"%@:%@",[c[@"_"] hasPrefix:@"channel"]?@"channel":@"chat",c[@"id"]]]=c[@"title"];
    }
}
static NSArray *TG26Enrich(NSArray *rows, NSDictionary *object, NSDictionary *dialog, TGRPCClient *client) {
    NSMutableDictionary *names=[NSMutableDictionary dictionary];TG26AddNames(object,names);
    NSMutableDictionary *raw=[NSMutableDictionary dictionary];
    for(NSDictionary *m in object[@"messages"])if(m[@"id"])raw[m[@"id"]]=m;
    NSString *peerKey=dialog[@"peerKey"];
    (void)client;
    NSMutableArray *output=[NSMutableArray arrayWithCapacity:rows.count];
    for(NSDictionary *row in rows) {
        NSMutableDictionary *r=[row mutableCopy];NSDictionary *m=raw[row[@"id"]];
        for(NSDictionary *a in m[@"media"][@"document"][@"attributes"]?:@[])if([a[@"_"] isEqual:@"documentAttributeAnimated"])r[@"tg36Animated"]=@YES;
        r[@"tgPinned"]=@([m[@"pinned"] boolValue]);r[@"tgReactable"]=@([m[@"_"] isEqual:@"message"]||[m[@"reactions_are_possible"] boolValue]);
        r[@"tgReactionListVisible"]=@([m[@"reactions"][@"can_see_list"] boolValue]);
        NSArray *reactions=TGAdvancedReactionRows(m[@"reactions"]);if(reactions.count)r[@"tgReactions"]=reactions;
        if([m[@"reactions"][@"min"] boolValue])r[@"tgReactionMin"]=@YES;
        NSString *author=TG26Name(m[@"from_id"],names)?:m[@"post_author"];
        if(!author.length){if([row[@"outgoing"] boolValue])author=@"You";else if([peerKey hasPrefix:@"user:"]||(!m[@"from_id"]&&[peerKey hasPrefix:@"channel:"]))author=dialog[@"name"];}
        if(author.length)r[@"authorName"]=author;
        NSDictionary *f=m[@"fwd_from"];
        if(f.count) {
            NSString *name=f[@"from_name"]?:TG26Name(f[@"from_id"],names);
            if(!name.length&&f[@"post_author"])name=f[@"post_author"];
            r[@"forwardName"]=name.length?name:@"Original sender unavailable";
            if(f[@"date"])r[@"forwardDate"]=f[@"date"];
            if(f[@"channel_post"])r[@"forwardPostID"]=f[@"channel_post"];
            NSString *key=TGHistoryPeerKey(f[@"from_id"]);if(key)r[@"forwardPeerKey"]=key;
            NSString *saved=TGHistoryPeerKey(f[@"saved_from_peer"]);if(saved&&[f[@"saved_from_msg_id"] unsignedIntValue]){r[@"tgForwardSavedKey"]=saved;r[@"tgForwardSavedID"]=f[@"saved_from_msg_id"];}
        }
        NSDictionary *reply=m[@"reply_to"];NSNumber *mid=reply[@"reply_to_msg_id"];
        if(mid.unsignedIntValue) {
            NSString *other=TGHistoryPeerKey(reply[@"reply_to_peer_id"]);
            // Preserve explicit peer identity; IDs alone are not globally unique.
            if(other.length)r[@"replyPeerKey"]=other;
            NSDictionary *original=(!other||[other isEqual:peerKey])?raw[mid]:nil;
            if([original[@"_"] isEqual:@"messageEmpty"])original=nil;
            NSString *name=TG26Name(original[@"from_id"],names)?:original[@"post_author"];
            if(!name.length&&original){if([original[@"out"] boolValue])name=@"You";else if([peerKey hasPrefix:@"user:"]||(!original[@"from_id"]&&[peerKey hasPrefix:@"channel:"]))name=dialog[@"name"];}
            if(!name.length)name=reply[@"reply_from"][@"from_name"]?:TG26Name(reply[@"reply_from"][@"from_id"],names)?:TG26Name(reply[@"reply_to_peer_id"],names);
            NSString *text=reply[@"quote_text"];
            if(!text.length&&original)text=TG26Preview(original);
            if(!text.length&&reply[@"reply_media"])text=TG26Preview(@{@"media":reply[@"reply_media"]});
            r[@"replyName"]=name.length?name:@"Reply";
            r[@"replyPreview"]=text.length?TG26Short(text):@"Original message unavailable";
        }
        [output addObject:r];
    }
    return output;
}

NSArray *TGForumHistoryRows(NSDictionary *response, NSDictionary *dialog, uint32_t topic, uint32_t before) {
    if(!topic||![dialog[@"peerKey"] hasPrefix:@"channel:"]||![dialog[@"peer"][@"forum"] boolValue])return @[];
    uint64_t group=[dialog[@"peer"][@"id"] unsignedLongLongValue];if(!group)return @[];
    NSMutableArray *safe=[NSMutableArray new];
    for(NSDictionary *m in response[@"messages"]){
        uint32_t mid=[m[@"id"] unsignedIntValue];
        if(!mid||(before&&mid>=before)||[m[@"peer_id"][@"channel_id"] unsignedLongLongValue]!=group||[m[@"_"] isEqual:@"messageEmpty"])continue;
        // getReplies supplies the topic scope; additionally reject an explicit different top ID.
        uint32_t top=[m[@"reply_to"][@"reply_to_top_id"] unsignedIntValue];
        if(!TGForumAcceptMessage(topic,mid,before,top,[m[@"reply_to"][@"reply_to_msg_id"] unsignedIntValue],[m[@"reply_to"][@"forum_topic"] boolValue]))continue;
        [safe addObject:m];
    }
    NSMutableDictionary *filtered=[response mutableCopy];filtered[@"messages"]=safe;
    NSArray *enriched=TG26Enrich(TGHistoryRows(filtered),filtered,dialog,NULL);
    NSMutableArray *rows=[NSMutableArray new];
    for(NSDictionary *r in enriched){NSMutableDictionary *row=[r mutableCopy];row[@"tgGroupPresentation"]=@YES;
        // Shared thread UI: unsupported bot and nested discussion actions remain hidden.
        [row removeObjectsForKeys:@[@"tgBotMarkup",@"tg93Comments",@"tg93DiscussionGroup"]];
        if([row[@"replyID"] unsignedIntValue]==topic&&(![row[@"replyPeerKey"] length]||[row[@"replyPeerKey"] isEqual:dialog[@"peerKey"]]))[row removeObjectsForKeys:@[@"replyID",@"replyPeerKey",@"replyName",@"replyPreview"]];
        [rows addObject:row];
    }
    return rows;
}

@interface TGHistoryService ()
+ (void)fetchDialog:(NSDictionary *)dialog beforeID:(uint32_t)messageID pinned:(BOOL)pinned addOffset:(int32_t)addOffset limit:(uint32_t)limit minID:(uint32_t)minID completion:(TGHistoryCompletion)completion;
+ (void)fetchDialog:(NSDictionary *)dialog beforeID:(uint32_t)messageID pinned:(BOOL)pinned addOffset:(int32_t)addOffset limit:(uint32_t)limit minID:(uint32_t)minID query:(NSString *)query filter:(uint32_t)filter searchCompletion:(void (^)(NSArray *, BOOL, NSUInteger, NSString *))searchCompletion completion:(TGHistoryCompletion)completion;
+ (void)fetchDialog:(NSDictionary *)dialog beforeID:(uint32_t)messageID pinned:(BOOL)pinned addOffset:(int32_t)addOffset limit:(uint32_t)limit minID:(uint32_t)minID query:(NSString *)query filter:(uint32_t)filter foreground:(BOOL)foreground attempt:(NSUInteger)attempt searchCompletion:(void (^)(NSArray *, BOOL, NSUInteger, NSString *))searchCompletion completion:(TGHistoryCompletion)completion;
@end

static bool TG93DecodeDiscussion(const uint8_t *bytes,size_t size,void *context){
    TGHistoryResult *r=(__bridge TGHistoryResult *)context;TGSchemaDecoder *d=[TGSchemaDecoder new];id obj=[d decodeData:[NSData dataWithBytes:bytes length:size] type:@"messages.DiscussionMessage"];
    if(![obj isKindOfClass:[NSDictionary class]]||![obj[@"messages"] isKindOfClass:[NSArray class]]){r.error=d.error?:@"Invalid discussion response";return false;}r.object=obj;return true;
}
// Explicit thread-only RPC; never falls back to ordinary group history.
static void TG93Request(NSDictionary *dialog,uint32_t mid,uint32_t before,BOOL resolve,void (^done)(NSDictionary *,NSString *)){
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];TGNetworkBackground(^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t offset=0;NSString *error=nil;TGHistoryResult *result=[TGHistoryResult new];uint8_t body[256];TLWriter w;tl_writer_init(&w,body,sizeof(body));
        if(!mid||tg_auth_store_disabled()||!TGAdvancedLayerSupported()||![slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]]){error=@"Account or API layer unavailable";goto cleanup;}
        if(!tl_write_u32(&w,resolve?1147761405u:584962828u)||!TGWriteInputPeer(&w,dialog)||!tl_write_u32(&w,mid)||(!resolve&&(!tl_write_u32(&w,before)||!tl_write_u32(&w,0)||!tl_write_u32(&w,0)||!tl_write_u32(&w,before?30:20)||!tl_write_u32(&w,0)||!tl_write_u32(&w,0)||!tl_write_u64(&w,0)))){error=@"Invalid discussion request";goto cleanup;}
        if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){error=@"Session unavailable";goto cleanup;}
        fd=TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset)||tg_auth_store_disabled()||![slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]]){error=@"Discussion connection failed";goto cleanup;}tg_auth_clear(&auth);
        if(!TG53ReadRPC(&client,body,w.offset,resolve?TG93DecodeDiscussion:TGDecodeHistory,(__bridge void *)result)){error=result.error?: (client.last_error[0]?[NSString stringWithUTF8String:client.last_error]:@"Discussion RPC failed");goto cleanup;}tg_rpc_persist(&client);
        cleanup: TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);
        dispatch_async(dispatch_get_main_queue(),^{if(tg_auth_store_matches(slot.UTF8String)){if(!error&&!resolve&&[result.object[@"_"] isEqual:@"messages.channelMessages"])TGUpdatesObserveChannel(dialog,result.object[@"pts"]);if(done)done(result.object,error);}});
    }});
}
@implementation TGHistoryService
+ (void)resolveDiscussion:(NSDictionary *)channel post:(uint32_t)post group:(uint64_t)group completion:(void (^)(NSDictionary *,uint32_t,NSString *))completion {
    TG93Request(channel,post,0,YES,^(NSDictionary *obj,NSString *error){
        if(error){completion(nil,0,error);return;}
        NSDictionary *peer=nil;uint32_t root=0;uint64_t channelID=[channel[@"peer"][@"id"] unsignedLongLongValue];
        // Public comment links may not include the linked-group ID. Derive it
        // only from a uniquely verified forwarded root in the server response.
        uint64_t linked=group;
        for(NSDictionary *msg in obj[@"messages"]){NSDictionary *f=msg[@"fwd_from"];uint64_t candidate=[msg[@"peer_id"][@"channel_id"] unsignedLongLongValue];uint32_t mid=[msg[@"id"] unsignedIntValue];
            if(!candidate||candidate==channelID||!mid||(group&&candidate!=group)||[f[@"channel_post"] unsignedIntValue]!=post||[f[@"from_id"][@"channel_id"] unsignedLongLongValue]!=channelID)continue;
            if(root&&(linked!=candidate||root!=mid)){completion(nil,0,@"Ambiguous discussion root");return;}linked=candidate;root=mid;}
        for(NSDictionary *chat in obj[@"chats"])if([chat[@"id"] unsignedLongLongValue]==linked&&[chat[@"_"] isEqual:@"channel"]&&[chat[@"megagroup"] boolValue]&&chat[@"access_hash"]){peer=chat;break;}
        if(!peer||!root||!linked||linked==channelID){completion(nil,0,@"Discussion root could not be verified");return;}
        completion(@{@"peerKey":[NSString stringWithFormat:@"channel:%llu",(unsigned long long)linked],@"peer":peer,@"kind":@"Group",@"name":peer[@"title"]?:@"Discussion"},root,nil);
    });
}
+ (void)fetchDiscussion:(NSDictionary *)dialog root:(uint32_t)root before:(uint32_t)before completion:(TGHistoryCompletion)completion {
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];TG93Request(dialog,root,before,NO,^(NSDictionary *obj,NSString *error){if(error){completion(nil,NO,error);return;}dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{if([dialog[@"tgForumThread"] boolValue]){NSArray *rows=TGForumHistoryRows(obj,dialog,root,before);BOOL more=[obj[@"messages"] count]>=(before?30:20)&&rows.count>0;dispatch_async(dispatch_get_main_queue(),^{if(!tg_auth_store_disabled()&&[slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]])completion(rows,more,nil);});return;}NSMutableArray *safe=[NSMutableArray new];uint64_t group=[dialog[@"peer"][@"id"] unsignedLongLongValue];
        for(NSDictionary *msg in obj[@"messages"]){uint32_t mid=[msg[@"id"] unsignedIntValue];NSDictionary *reply=msg[@"reply_to"];if(mid>root&&(!before||mid<before)&&[msg[@"peer_id"][@"channel_id"] unsignedLongLongValue]==group&&([reply[@"reply_to_top_id"] unsignedIntValue]==root||[reply[@"reply_to_msg_id"] unsignedIntValue]==root))[safe addObject:msg];}
        NSMutableDictionary *filtered=[obj mutableCopy];filtered[@"messages"]=safe;NSArray *enriched=TG26Enrich(TGHistoryRows(filtered),filtered,dialog,NULL);NSMutableArray *rows=[NSMutableArray arrayWithCapacity:enriched.count];for(NSDictionary *row in enriched){NSMutableDictionary *r=[row mutableCopy];if([r[@"replyID"] unsignedIntValue]==root&&(![r[@"replyPeerKey"] length]||[r[@"replyPeerKey"] isEqual:dialog[@"peerKey"]])){[r removeObjectsForKeys:@[@"replyID",@"replyPeerKey",@"replyName",@"replyPreview"]];}[rows addObject:r];}BOOL more=[obj[@"messages"] count]>=(before?30:20)&&safe.count>0;dispatch_async(dispatch_get_main_queue(),^{if([slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]])completion(rows,more,nil);});}});
    });
}


+ (void)fetchDiscussionReplyRows:(NSDictionary *)dialog ids:(NSArray *)ids completion:(TGHistoryCompletion)completion {
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];NSArray *requested=[ids copy];TGNetworkBackground(^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t offset=0;NSString *error=nil;NSArray *rows=nil;TGHistoryResult *result=[TGHistoryResult new];uint8_t body[512];TLWriter w;tl_writer_init(&w,body,sizeof(body));uint64_t group=[dialog[@"peer"][@"id"] unsignedLongLongValue];
        if(!requested.count||requested.count>30||!group||!dialog[@"peer"][@"access_hash"]||![dialog[@"peer"][@"megagroup"] boolValue]||!TGAdvancedLayerSupported()||![slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]]){error=@"Reply lookup unavailable";goto cleanup;}
        if(!tl_write_u32(&w,(uint32_t)-1383294429)||!tl_write_u32(&w,(uint32_t)-212145112)||!tl_write_u64(&w,group)||!tl_write_u64(&w,[dialog[@"peer"][@"access_hash"] unsignedLongLongValue])||!tl_write_u32(&w,0x1cb5c415u)||!tl_write_u32(&w,(uint32_t)requested.count)){error=@"Invalid reply lookup";goto cleanup;}
        for(NSNumber *mid in requested)if(!mid.unsignedIntValue||!tl_write_u32(&w,(uint32_t)-1502174430)||!tl_write_u32(&w,mid.unsignedIntValue)){error=@"Invalid reply ID";goto cleanup;}
        if(tg_auth_store_load(&auth,&offset)!=TG_STORE_OK){error=@"Session unavailable";goto cleanup;}
        fd=TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,offset)){error=@"Reply connection failed";goto cleanup;}tg_auth_clear(&auth);
        if(!TG53ReadRPC(&client,body,w.offset,TGDecodeHistory,(__bridge void *)result)){error=result.error?:@"Reply lookup failed";goto cleanup;}tg_rpc_persist(&client);
        {NSMutableArray *safe=[NSMutableArray new];NSSet *wanted=[NSSet setWithArray:requested];for(NSDictionary *msg in result.object[@"messages"])if([wanted containsObject:msg[@"id"]]&&[msg[@"peer_id"][@"channel_id"] unsignedLongLongValue]==group&&![msg[@"_"] isEqual:@"messageEmpty"])[safe addObject:msg];NSMutableDictionary *filtered=[result.object mutableCopy];filtered[@"messages"]=safe;rows=TG26Enrich(TGHistoryRows(filtered),filtered,dialog,NULL);}
        cleanup: TGSharedClear(&client);tg_auth_clear(&auth);if(fd>=0)close(fd);dispatch_async(dispatch_get_main_queue(),^{if(completion&&[slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]])completion(rows,NO,error);});
    }});
}

+ (void)fetchDialog:(NSDictionary *)dialog beforeID:(uint32_t)messageID completion:(TGHistoryCompletion)completion {
    [self fetchDialog:dialog beforeID:messageID pinned:NO addOffset:0 limit:20 minID:0 completion:completion];
}
+ (void)fetchVisibleDialog:(NSDictionary *)dialog beforeID:(uint32_t)messageID completion:(TGHistoryCompletion)completion {
    [self fetchDialog:dialog beforeID:messageID pinned:NO addOffset:0 limit:20 minID:0 query:nil filter:0 foreground:YES attempt:0 searchCompletion:nil completion:completion];
}
+ (void)fetchPinned:(NSDictionary *)dialog beforeID:(uint32_t)messageID completion:(TGHistoryCompletion)completion {
    [self fetchDialog:dialog beforeID:messageID pinned:YES addOffset:0 limit:40 minID:0 completion:completion];
}
+ (void)fetchAround:(NSDictionary *)dialog messageID:(uint32_t)messageID completion:(TGHistoryCompletion)completion {
    if(!messageID){if(completion)completion(nil,NO,@"Invalid message ID");return;}
    [self fetchDialog:dialog beforeID:messageID pinned:NO addOffset:-21 limit:41 minID:0 completion:completion];
}
+ (void)fetchNewer:(NSDictionary *)dialog afterID:(uint32_t)messageID completion:(TGHistoryCompletion)completion {
    if(!messageID){if(completion)completion(nil,NO,@"Invalid message ID");return;}
    // The inclusive offset consumes one item (the anchor); filter it after slicing.
    [self fetchDialog:dialog beforeID:messageID pinned:NO addOffset:-21 limit:21 minID:messageID completion:completion];
}
+ (void)fetchDialog:(NSDictionary *)dialog beforeID:(uint32_t)messageID pinned:(BOOL)pinned addOffset:(int32_t)addOffset limit:(uint32_t)limit minID:(uint32_t)minID completion:(TGHistoryCompletion)completion
{ [self fetchDialog:dialog beforeID:messageID pinned:pinned addOffset:addOffset limit:limit minID:minID query:nil filter:0 searchCompletion:nil completion:completion]; }
+ (void)searchDialog:(NSDictionary *)dialog query:(NSString *)query beforeID:(uint32_t)before completion:(void (^)(NSArray *, BOOL, NSUInteger, NSString *))completion {
    if(!query.length || [query lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>512){if(completion)completion(nil,NO,0,@"Invalid search query");return;}
    [self fetchDialog:dialog beforeID:before pinned:NO addOffset:0 limit:30 minID:0 query:[query copy] filter:0 searchCompletion:completion completion:nil];
}
 + (void)sharedMedia:(NSDictionary *)dialog category:(NSUInteger)category beforeID:(uint32_t)before completion:(TGHistoryCompletion)completion {
    static const uint32_t filters[]={0x56e9f0e4u,0x9eddf188u,0x7ef0dd87u,0x3751b49eu,0x50f5c392u};
    if(category>=5){if(completion)completion(nil,NO,@"Invalid category");return;}
    [self fetchDialog:dialog beforeID:before pinned:NO addOffset:0 limit:30 minID:0 query:@"" filter:filters[category] foreground:YES attempt:0 searchCompletion:^(NSArray *rows,BOOL more,NSUInteger total,NSString *error){(void)total;if(completion)completion(rows,more,error);} completion:nil];
}
+ (void)fetchDialog:(NSDictionary *)dialog beforeID:(uint32_t)messageID pinned:(BOOL)pinned addOffset:(int32_t)addOffset limit:(uint32_t)limit minID:(uint32_t)minID query:(NSString *)query filter:(uint32_t)filter searchCompletion:(void (^)(NSArray *, BOOL, NSUInteger, NSString *))searchCompletion completion:(TGHistoryCompletion)completion
{
    [self fetchDialog:dialog beforeID:messageID pinned:pinned addOffset:addOffset limit:limit minID:minID query:query filter:filter foreground:(query!=nil) attempt:0 searchCompletion:searchCompletion completion:completion];
}
+ (void)fetchDialog:(NSDictionary *)dialog beforeID:(uint32_t)messageID pinned:(BOOL)pinned addOffset:(int32_t)addOffset limit:(uint32_t)limit minID:(uint32_t)minID query:(NSString *)query filter:(uint32_t)filter foreground:(BOOL)foreground attempt:(NSUInteger)attempt searchCompletion:(void (^)(NSArray *, BOOL, NSUInteger, NSString *))searchCompletion completion:(TGHistoryCompletion)completion
{
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    dispatch_block_t work=^{
            @autoreleasepool {

                TGAuthKey auth = {0};
                TGRPCClient client = {0};

                int fd = -1;
                int64_t offset = 0;

                NSArray *messages = nil;
                NSString *error = nil;

                BOOL hasMore = NO;

                TGHistoryResult *result =
                    [[TGHistoryResult alloc] init];

                uint8_t body[768];
                NSData *queryBytes=[query dataUsingEncoding:NSUTF8StringEncoding];
                NSUInteger total=0;

                TLWriter w;

                if(!tg_auth_store_matches(slot.UTF8String)||((pinned||query)&&!TGAdvancedLayerSupported())){error=@"Account or API layer unavailable";goto cleanup;}
                if (tg_auth_store_load(
                    &auth, &offset
                ) != TG_STORE_OK) {

                    error = @"Session unavailable";
                    goto cleanup;
                }

                fd = foreground?TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,8):TG53ReadConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);

                if (fd < 0) {

                    error = @"Connection failed";
                    goto cleanup;
                }

                if (!TGSharedStart(fd) ||
                    !TGSharedInit(
                        &client, fd, &auth, offset
                    )) {

                    error = @"MTProto initialization failed";
                    goto cleanup;
                }

                tg_auth_clear(&auth);

                tl_writer_init(
                    &w, body, sizeof(body)
                );

                if (query) {
                    if(!TGAPinnedSearchHead(&w)||!TGWriteInputPeer(&w,dialog)||!tl_write_bytes(&w,queryBytes.bytes,queryBytes.length)||!tl_write_u32(&w,filter?:0x57e2f66cu)||!tl_write_u32(&w,0)||!tl_write_u32(&w,0)||!tl_write_u32(&w,messageID)||!tl_write_u32(&w,0)||!tl_write_u32(&w,limit)||!tl_write_u32(&w,0)||!tl_write_u32(&w,0)||!tl_write_u64(&w,0)){error=@"Invalid search request";goto cleanup;}
                } else if (pinned) {
                    if(!TGAPinnedSearchHead(&w)||!TGWriteInputPeer(&w,dialog)||!TGAPinnedSearchTail(&w,messageID,40)){error=@"Invalid pinned search peer";goto cleanup;}
                } else if (!tl_write_u32(
                        &w, TG_GET_HISTORY
                    ) ||
                    !TGWriteInputPeer(
                        &w, dialog
                    ) ||
                    !TGHistoryWindowTail(&w,messageID,addOffset,limit,minID)) {

                    error = @"Invalid conversation peer";

                    goto cleanup;
                }

                if (!(foreground?tg_rpc_call(&client,body,w.offset,TGDecodeHistory,(__bridge void *)result):TG53ReadRPC(&client,body,w.offset,TGDecodeHistory,(__bridge void *)result))) {

                    error = result.error;

                    if (!error &&
                        client.last_error[0]) {

                        error = [NSString
                            stringWithUTF8String:
                                client.last_error];
                    }

                    if (!error)
                        error = @"History RPC failed";

                    goto cleanup;
                }

                messages =
                    (pinned||filter)?TGHistoryRows(result.object):TG26Enrich(TGHistoryRows(result.object),result.object,dialog,&client);

                hasMore =
                    [result.object[@"messages"]
                        count] >= (minID?20:limit);

                total=result.object[@"count"]?[result.object[@"count"] unsignedIntegerValue]:messages.count;
                tg_rpc_persist(&client);

                NSLog(
                    @"[History] Loaded %lu messages",
                    (unsigned long)messages.count
                );

            cleanup:

                TGSharedClear(&client);
                tg_auth_clear(&auth);

                if (fd >= 0)
                    close(fd);

                dispatch_async(
                    dispatch_get_main_queue(),
                    ^{
                        if(!tg_auth_store_matches(slot.UTF8String))return;
                        BOOL transient=[error hasPrefix:@"TCP"]||[error isEqual:@"Connection failed"]||[error isEqual:@"MTProto initialization failed"]||[error hasPrefix:@"Read yielded"];
                        if(foreground&&attempt==0&&transient){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,300*NSEC_PER_MSEC),dispatch_get_main_queue(),^{if(tg_auth_store_matches(slot.UTF8String))[self fetchDialog:dialog beforeID:messageID pinned:pinned addOffset:addOffset limit:limit minID:minID query:query filter:filter foreground:YES attempt:1 searchCompletion:searchCompletion completion:completion];});return;}
                        if(!error&&tg_auth_store_matches(slot.UTF8String)&&[result.object[@"_"] isEqual:@"messages.channelMessages"])TGUpdatesObserveChannel(dialog,result.object[@"pts"]);
                        if(searchCompletion && [slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]]) searchCompletion(messages,hasMore,total,error);
                        if (completion && [slot isEqual:[NSString stringWithUTF8String:tg_auth_store_slot()]])
                            completion(
                                messages,
                                hasMore,
                                error
                            );
                    }
                );
            }
        };
    if(foreground)TGNetworkUrgent(work);else TGNetworkBackground(work);
}

@end
