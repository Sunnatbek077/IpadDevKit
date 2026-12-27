#import <Foundation/Foundation.h>

typedef void (^TGHistoryCompletion)(
    NSArray *messages,
    BOOL hasMore,
    NSString *error
);

// Pure presentation conversion of a verified, topic-scoped server response.
NSArray *TGForumHistoryRows(NSDictionary *response, NSDictionary *dialog, uint32_t topic, uint32_t before);

@interface TGHistoryService : NSObject

+ (void)fetchDialog:(NSDictionary *)dialog
           beforeID:(uint32_t)messageID
         completion:(TGHistoryCompletion)completion;

+ (void)fetchVisibleDialog:(NSDictionary *)dialog beforeID:(uint32_t)messageID completion:(TGHistoryCompletion)completion;

+ (void)fetchPinned:(NSDictionary *)dialog beforeID:(uint32_t)messageID completion:(TGHistoryCompletion)completion;

// Positive message IDs, server-side random access. Completion is on main queue.
+ (void)fetchAround:(NSDictionary *)dialog messageID:(uint32_t)messageID completion:(TGHistoryCompletion)completion;
+ (void)fetchNewer:(NSDictionary *)dialog afterID:(uint32_t)messageID completion:(TGHistoryCompletion)completion;

+ (void)searchDialog:(NSDictionary *)dialog query:(NSString *)query beforeID:(uint32_t)before completion:(void (^)(NSArray *, BOOL, NSUInteger, NSString *))completion;

+ (void)sharedMedia:(NSDictionary *)dialog category:(NSUInteger)category beforeID:(uint32_t)before completion:(TGHistoryCompletion)completion;
+ (void)resolveDiscussion:(NSDictionary *)channel post:(uint32_t)post group:(uint64_t)group completion:(void (^)(NSDictionary *,uint32_t,NSString *))completion;
+ (void)fetchDiscussion:(NSDictionary *)dialog root:(uint32_t)root before:(uint32_t)before completion:(TGHistoryCompletion)completion;
+ (void)fetchDiscussionReplyRows:(NSDictionary *)dialog ids:(NSArray *)ids completion:(TGHistoryCompletion)completion;
@end
