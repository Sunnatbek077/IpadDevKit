#import "TGAdvancedMessaging.h"
#import "TGAdvancedMessagingWire.h"
#import "TGAdvancedMessage.h"
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#import "TGSchemaDecoder.h"
#import "TGInputPeer.h"
#include "auth_store.h"
#include "rpc.h"
#include <unistd.h>
#include <openssl/rand.h>
extern void TGUpdatesWake(void);
extern BOOL TG98WriteEntities(TLWriter *,NSArray *,NSString *);
@interface TGAMResult : NSObject
@property(nonatomic,strong) NSDictionary *value;
@property(nonatomic,copy) NSString *type;
@end
@implementation TGAMResult
@end
static bool TGAMDecode(const uint8_t *bytes,size_t size,void *context){TGAMResult *r=(__bridge TGAMResult *)context;id o=[[TGSchemaDecoder new] decodeData:[NSData dataWithBytes:bytes length:size] type:r.type];if(![o isKindOfClass:[NSDictionary class]])return false;r.value=o;return true;}
static BOOL TGAMStringValid(id value,size_t limit){if(![value isKindOfClass:[NSString class]])return NO;const char *s=[value UTF8String];return TGAMTextValid(s,limit)&&strlen(s)==[value lengthOfBytesUsingEncoding:NSUTF8StringEncoding];}
static BOOL TGAMSlot(NSString *slot){return slot.length&&tg_auth_store_matches(slot.UTF8String);}
static NSArray *TGAMUpdates(NSDictionary *value){if([value[@"updates"] isKindOfClass:[NSArray class]])return value[@"updates"];if([value[@"update"] isKindOfClass:[NSDictionary class]])return @[value[@"update"]];return @[];}
static BOOL TGAMConfirmed(NSDictionary *value,NSString *op,uint64_t random,uint32_t date,NSString *peerKey,NSDictionary *params){
    if([op isEqual:@"schedule"]||[op isEqual:@"reschedule"]){for(NSDictionary *u in TGAMUpdates(value)){NSDictionary *m=u[@"message"];if([u[@"_"] isEqual:@"updateNewScheduledMessage"]&&[m[@"id"] unsignedIntValue]&&[m[@"date"] unsignedIntValue]==date&&[TGAdvancedPeerKey(m[@"peer_id"]) isEqual:peerKey]&&([op isEqual:@"reschedule"]?[m[@"id"] isEqual:params[@"id"]]:[m[@"message"] isEqual:params[@"text"]]))return YES;}return NO;}
    if([op isEqual:@"poll"]){for(NSDictionary *u in TGAMUpdates(value))if([u[@"_"] isEqual:@"updateMessageID"]&&[u[@"random_id"] unsignedLongLongValue]==random&&[u[@"id"] unsignedIntValue])return YES;return [value[@"_"] isEqual:@"updateShortSentMessage"]&&[value[@"id"] unsignedIntValue];}
    if([op isEqual:@"vote"]||[op isEqual:@"results"]){for(NSDictionary *u in TGAMUpdates(value))if([u[@"_"] isEqual:@"updateMessagePoll"]&&[u[@"poll_id"] unsignedLongLongValue]&&[u[@"poll_id"] isEqual:params[@"pollID"]]&&(!u[@"peer"]||[TGAdvancedPeerKey(u[@"peer"]) isEqual:peerKey])&&(!u[@"msg_id"]||[u[@"msg_id"] isEqual:params[@"id"]]))return YES;return NO;}
    if([op isEqual:@"delete"]||[op isEqual:@"sendNow"]){for(NSDictionary *u in TGAMUpdates(value))if([u[@"_"] isEqual:@"updateDeleteScheduledMessages"]&&[TGAdvancedPeerKey(u[@"peer"]) isEqual:peerKey]&&[u[@"messages"] containsObject:params[@"id"]])return YES;return NO;}
    return NO;
}
void TGAMRequest(NSDictionary *dialog,NSString *slot,NSString *operation,NSDictionary *parameters,void (^done)(NSDictionary *,NSString *)){
    NSDictionary *target=[dialog copy],*p=[parameters copy];NSString *owner=[slot copy],*op=[operation copy];
    dispatch_block_t work=^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t clock=0;uint64_t random=0;uint32_t date=[p[@"date"] unsignedIntValue],mid=[p[@"id"] unsignedIntValue];uint8_t bytes[32768];TLWriter w;tl_writer_init(&w,bytes,sizeof(bytes));
        TGAMResult *r=[TGAMResult new];r.type=@"Updates";NSString *error=@"Request unconfirmed; refresh before retrying.";BOOL ok=NO;
        if(!TGAMSlot(owner)||!TGAdvancedLayerSupported()||!target[@"peerKey"]){error=@"Account or API layer unavailable";goto cleanup;}
        if([op isEqual:@"schedule"]){
            uint32_t reply=[p[@"replyID"] unsignedIntValue];NSArray *entities=p[@"entities"];NSString *text=p[@"text"];
            uint32_t flags=TG89ScheduleFlags(reply,[p[@"noWebpage"] boolValue],entities.count>0);
            ok=TGAMStringValid(text,4096)&&TGAMDateValid((uint64_t)[[NSDate date] timeIntervalSince1970],date)&&RAND_bytes((unsigned char *)&random,sizeof(random))==1&&random&&tl_write_u32(&w,TGAM_SEND_TEXT)&&tl_write_u32(&w,flags)&&TGWriteInputPeer(&w,target)&&TG89ScheduleReply(&w,reply)&&TG89ScheduleText(&w,text.UTF8String,random)&&(!entities.count||TG98WriteEntities(&w,entities,text))&&tl_write_u32(&w,date);
        }
        else if([op isEqual:@"poll"]){NSArray *answers=p[@"answers"];const char *items[10]={0};if(answers.count<2||answers.count>10){error=@"Invalid poll options";goto cleanup;}for(NSUInteger i=0;i<answers.count;i++){if(!TGAMStringValid(answers[i],100)){error=@"Invalid poll answer";goto cleanup;}items[i]=[answers[i] UTF8String];}ok=TGAMStringValid(p[@"question"],300)&&RAND_bytes((unsigned char *)&random,sizeof(random))==1&&random&&tl_write_u32(&w,TGAM_SEND_MEDIA)&&tl_write_u32(&w,0)&&TGWriteInputPeer(&w,target)&&TGAMPoll(&w,[p[@"question"] UTF8String],items,(uint32_t)answers.count,[p[@"flags"] unsignedIntValue],[p[@"correct"] intValue])&&tl_write_string(&w,"")&&tl_write_u64(&w,random);}
        else if([op isEqual:@"vote"]){NSArray *options=p[@"options"];const void *items[100]={0};size_t sizes[100]={0};if(![options isKindOfClass:[NSArray class]]||options.count>100){error=@"Invalid vote";goto cleanup;}for(NSUInteger i=0;i<options.count;i++){NSData *data=options[i];if(![data isKindOfClass:[NSData class]]){error=@"Invalid vote option";goto cleanup;}items[i]=data.bytes;sizes[i]=data.length;}ok=tl_write_u32(&w,TGAM_VOTE)&&TGWriteInputPeer(&w,target)&&TGAMVoteOptions(&w,mid,items,sizes,(uint32_t)options.count);}
        else if([op isEqual:@"results"]){ok=mid&&mid<=0x7fffffffu&&tl_write_u32(&w,TGAM_POLL_RESULTS)&&TGWriteInputPeer(&w,target)&&tl_write_u32(&w,mid)&&tl_write_u64(&w,0);}
        else if([op isEqual:@"reschedule"]){ok=tl_write_u32(&w,TGAM_EDIT_MESSAGE)&&tl_write_u32(&w,1u<<15)&&TGWriteInputPeer(&w,target)&&TGAMRescheduleTail(&w,mid,(uint64_t)[[NSDate date] timeIntervalSince1970],date);}
        else if([op isEqual:@"history"]){r.type=@"messages.Messages";ok=tl_write_u32(&w,TGAM_SCHEDULE_HISTORY)&&TGWriteInputPeer(&w,target)&&tl_write_u64(&w,0);}
        else if([op isEqual:@"delete"]||[op isEqual:@"sendNow"]){ok=tl_write_u32(&w,[op isEqual:@"delete"]?TGAM_SCHEDULE_DELETE:TGAM_SCHEDULE_SEND)&&TGWriteInputPeer(&w,target)&&TGAMScheduledID(&w,mid);}
        if(!ok){error=@"Invalid request or unsupported value";goto cleanup;}
        if(tg_auth_store_load(&auth,&clock)!=TG_STORE_OK||!TGAMSlot(owner)){error=@"Saved session unavailable";goto cleanup;}
        fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,10);if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,clock)||!TGAMSlot(owner)){error=@"Connection unavailable";goto cleanup;}tg_auth_clear(&auth);
        if([op isEqual:@"schedule"]||[op isEqual:@"reschedule"]){int64_t serverNow=(int64_t)[[NSDate date] timeIntervalSince1970]+client.session->time_offset;if(serverNow<0||!TGAMDateValid((uint64_t)serverNow,date)){error=@"Scheduled date too close or invalid on server clock; no message sent.";goto cleanup;}}
        if(tg_rpc_call(&client,bytes,w.offset,TGAMDecode,(__bridge void *)r)){
            if([op isEqual:@"history"]){if([r.value[@"messages"] isKindOfClass:[NSArray class]])error=nil;}
            else if([op isEqual:@"vote"]&&client.usable&&TGAMSlot(owner)){
                BOOL matched=TGAMConfirmed(r.value,op,random,date,target[@"peerKey"],p);BOOL full=NO;
                if(matched){error=nil;for(NSDictionary *u in TGAMUpdates(r.value))if([u[@"_"] isEqual:@"updateMessagePoll"]&&[u[@"poll_id"] isEqual:p[@"pollID"]]&&![u[@"results"][@"min"] boolValue]&&[u[@"results"][@"results"] isKindOfClass:[NSArray class]])full=YES;}
                if(!full){
                // A decoded Updates reply means the RPC returned, but it may
                // omit the poll delta. Read results once; never repeat the vote.
                TLWriter follow;tl_writer_init(&follow,bytes,sizeof(bytes));
                if(tl_write_u32(&follow,TGAM_POLL_RESULTS)&&TGWriteInputPeer(&follow,target)&&tl_write_u32(&follow,mid)&&tl_write_u64(&follow,0)){
                    TGAMResult *read=[TGAMResult new];read.type=@"Updates";
                    if(tg_rpc_call(&client,bytes,follow.offset,TGAMDecode,(__bridge void *)read)&&TGAMConfirmed(read.value,@"results",0,0,target[@"peerKey"],p)){r.value=read.value;error=nil;}
                }}
            }else if(TGAMConfirmed(r.value,op,random,date,target[@"peerKey"],p))error=nil;
        }else if(client.last_error[0])error=[NSString stringWithUTF8String:client.last_error];
    cleanup:
        if(client.usable&&TGAMSlot(owner))tg_rpc_persist(&client);if(fd>=0){TGSharedClear(&client);close(fd);}tg_auth_clear(&auth);
        dispatch_async(dispatch_get_main_queue(),^{BOOL valid=TGAMSlot(owner);if(done)done(valid&&!error?r.value:nil,valid?error:@"Account changed");if(valid&&![op isEqual:@"history"])TGUpdatesWake();});
    }};
    if([op isEqual:@"history"]||[op isEqual:@"results"])TGNetworkBackground(work);else TGNetworkUrgent(work);
}
NSDictionary *TGAMPollMetadata(id media){
    if(![media isKindOfClass:[NSDictionary class]]||![media[@"_"] isEqual:@"messageMediaPoll"])return @{};
    NSDictionary *poll=media[@"poll"],*results=media[@"results"];if(![poll isKindOfClass:[NSDictionary class]])return @{};NSString *question=poll[@"question"][@"text"];if(![question isKindOfClass:[NSString class]]||!question.length)return @{};
    NSMutableArray *answers=[NSMutableArray new];for(NSDictionary *a in poll[@"answers"]){NSString *text=a[@"text"][@"text"];NSData *option=a[@"option"];if(![text isKindOfClass:[NSString class]]||![option isKindOfClass:[NSData class]]||!option.length||option.length>100)continue;
        NSMutableDictionary *item=[@{@"text":text,@"option":option} mutableCopy];for(NSDictionary *r in results[@"results"])if([option isEqual:r[@"option"]]){if(r[@"voters"])item[@"voters"]=r[@"voters"];if(r[@"chosen"])item[@"chosen"]=r[@"chosen"];if(r[@"correct"])item[@"correct"]=r[@"correct"];break;}[answers addObject:item];if(answers.count>=100)break;}
    if(!answers.count)return @{};BOOL closed=[poll[@"closed"] boolValue]||([poll[@"close_date"] doubleValue]>0&&[poll[@"close_date"] doubleValue]<=[[NSDate date] timeIntervalSince1970]);
    NSMutableDictionary *out=[@{@"id":poll[@"id"]?:@0,@"closeDate":poll[@"close_date"]?:@0,@"question":question,@"answers":answers,@"closed":@(closed),@"multiple":@([poll[@"multiple_choice"] boolValue]),@"quiz":@([poll[@"quiz"] boolValue]),@"restricted":@([poll[@"subscribers_only"] boolValue]||[poll[@"countries_iso2"] count]>0),@"revotingDisabled":@([poll[@"revoting_disabled"] boolValue]),@"creator":@([poll[@"creator"] boolValue]),@"openAnswers":@([poll[@"open_answers"] boolValue]),@"public":@([poll[@"public_voters"] boolValue])} mutableCopy];if(results[@"total_voters"])out[@"total"]=results[@"total_voters"];if([results[@"solution"] isKindOfClass:[NSString class]])out[@"solution"]=results[@"solution"];return out;
}
NSString *TGAMPollSummary(NSDictionary *poll){if(!poll[@"question"])return @"[Poll]";NSMutableString *s=[NSMutableString stringWithFormat:@"%@ · %@\n%@",[poll[@"quiz"] boolValue]?@"Quiz":@"Poll",[poll[@"closed"] boolValue]?@"Closed":([poll[@"public"] boolValue]?@"Public":@"Anonymous"),poll[@"question"]];for(NSDictionary *a in poll[@"answers"]){[s appendFormat:@"\n%@ %@",[a[@"chosen"] boolValue]?@"✓":@"○",a[@"text"]];if(a[@"voters"])[s appendFormat:@" (%@)",a[@"voters"]];if([a[@"correct"] boolValue])[s appendString:@" · Correct"];}if(poll[@"total"])[s appendFormat:@"\n%@ voters",poll[@"total"]];if([poll[@"solution"] length])[s appendFormat:@"\n%@",poll[@"solution"]];return s;}

// Poll IDs are server-wide. Preserve personal chosen/correct flags on min updates only.
NSDictionary *TGAMPollApplyEvent(NSDictionary *old,NSDictionary *event){
    if(![event[@"_"] isEqual:@"updateMessagePoll"]||![old[@"id"] unsignedLongLongValue]||![old[@"id"] isEqual:event[@"poll_id"]])return old;
    NSDictionary *results=event[@"results"];if(![results isKindOfClass:[NSDictionary class]])return old;
    BOOL minimal=[results[@"min"] boolValue]||![results[@"results"] isKindOfClass:[NSArray class]];NSDictionary *fresh=nil;if([event[@"poll"] isKindOfClass:[NSDictionary class]])fresh=TGAMPollMetadata(@{@"_":@"messageMediaPoll",@"poll":event[@"poll"],@"results":results});
    if(fresh.count&&![fresh[@"id"] isEqual:old[@"id"]])return old;
    NSMutableDictionary *out=[(fresh.count?fresh:old) mutableCopy];NSMutableArray *answers=[NSMutableArray new];
    for(NSDictionary *a in out[@"answers"]){NSMutableDictionary *row=[a mutableCopy];NSDictionary *previous=nil,*received=nil;for(NSDictionary *o in old[@"answers"])if([o[@"option"] isEqual:a[@"option"]]){previous=o;break;}for(NSDictionary *o in results[@"results"])if([o[@"option"] isEqual:a[@"option"]]){received=o;break;}
        [row removeObjectsForKeys:@[@"chosen",@"correct",@"voters"]];if(received[@"voters"])row[@"voters"]=received[@"voters"];else if(minimal&&previous[@"voters"])row[@"voters"]=previous[@"voters"];
        for(NSString *key in @[@"chosen",@"correct"]){id v=minimal?(received[key]?:previous[key]):received[key];if(v)row[key]=v;}[answers addObject:row];}
    out[@"answers"]=answers; if(results[@"total_voters"])out[@"total"]=results[@"total_voters"];else if(!minimal)[out removeObjectForKey:@"total"];
    if([results[@"solution"] isKindOfClass:[NSString class]])out[@"solution"]=results[@"solution"];else if(minimal&&old[@"solution"])out[@"solution"]=old[@"solution"];else if(!minimal)[out removeObjectForKey:@"solution"];
    return [out copy];
}
