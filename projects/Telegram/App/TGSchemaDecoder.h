#import <Foundation/Foundation.h>

@interface TGSchemaDecoder : NSObject

@property(nonatomic, readonly)
    NSString *error;

- (id)decodeData:(NSData *)data
            type:(NSString *)type;

@end
