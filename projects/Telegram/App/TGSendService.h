#import <Foundation/Foundation.h>

typedef void (^TGSendCompletion)(
    NSDictionary *message,
    NSString *error
);

@interface TGSendService : NSObject

+ (void)sendText:(NSString *)text
        toDialog:(NSDictionary *)dialog
        randomID:(uint64_t)randomID
      completion:(TGSendCompletion)completion;

// Cancellation is effective before the final sendMedia RPC; the last callback reports confirmed or uncertain delivery.
+ (void)sendPhoto:(NSData *)jpeg caption:(NSString *)caption toDialog:(NSDictionary *)dialog slot:(NSString *)slot progress:(NSProgress *)progress status:(void (^)(NSUInteger,NSUInteger,BOOL))status completion:(TGSendCompletion)completion;
+ (void)sendFile:(NSURL *)url caption:(NSString *)caption toDialog:(NSDictionary *)dialog slot:(NSString *)slot progress:(NSProgress *)progress status:(void (^)(NSUInteger,NSUInteger,BOOL))status completion:(TGSendCompletion)completion;
+ (void)sendVideo:(NSURL *)url metadata:(NSDictionary *)metadata caption:(NSString *)caption toDialog:(NSDictionary *)dialog slot:(NSString *)slot progress:(NSProgress *)progress status:(void (^)(NSUInteger,NSUInteger,BOOL))status completion:(TGSendCompletion)completion;
+ (void)sendAlbum:(NSArray *)items caption:(NSString *)caption toDialog:(NSDictionary *)dialog slot:(NSString *)slot progress:(NSProgress *)progress status:(void (^)(NSUInteger,NSUInteger,BOOL))status completion:(TGSendCompletion)completion;
+ (void)sendVoice:(NSURL *)url metadata:(NSDictionary *)metadata toDialog:(NSDictionary *)dialog slot:(NSString *)slot progress:(NSProgress *)progress status:(void (^)(NSUInteger,NSUInteger,BOOL))status completion:(TGSendCompletion)completion;
@end
