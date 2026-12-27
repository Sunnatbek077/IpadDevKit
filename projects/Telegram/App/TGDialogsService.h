#import <Foundation/Foundation.h>

typedef void (^TGDialogsPageCompletion)(
    NSArray *rows,
    NSDictionary *nextCursor,
    BOOL hasMore,
    NSUInteger total,
    NSString *error
);

@interface TGDialogsService : NSObject

+ (void)fetchPageAfter:
    (NSDictionary *)cursor
    folder:(NSInteger)folder
    completion:(TGDialogsPageCompletion)completion;

+ (void)fetchPageAfter:(NSDictionary *)cursor folder:(NSInteger)folder
    limit:(NSUInteger)limit completion:(TGDialogsPageCompletion)completion;

+ (void)fetchVisiblePageAfter:(NSDictionary *)cursor folder:(NSInteger)folder completion:(TGDialogsPageCompletion)completion;
@end
