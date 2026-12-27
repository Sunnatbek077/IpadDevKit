#import "TGSchemaDecoder.h"

#include "tl.h"

@interface TGSchemaDecoder ()

@property(nonatomic, readwrite)
    NSString *error;

@property(nonatomic, strong)
    NSDictionary *schema;

@property(nonatomic, assign)
    NSUInteger objectCount;

@property(nonatomic, assign)
    NSUInteger objectLimit;

@end

@implementation TGSchemaDecoder

- (instancetype)init
{
    self = [super init];

    if (self) {


        static NSDictionary *sharedSchema;
        static dispatch_once_t once;

        dispatch_once(&once, ^{

            NSString *path =
                [[NSBundle mainBundle]
                    pathForResource:@"TLSchema"
                             ofType:@"json"];

            NSData *data =
                path ? [NSData
                    dataWithContentsOfFile:path] : nil;

            if (data) {
                id candidate =
                    [NSJSONSerialization
                        JSONObjectWithData:data
                        options:0
                        error:nil];
                if ([candidate isKindOfClass:[NSDictionary class]] && [candidate count] == 1573)
                    sharedSchema = candidate;
                else NSLog(@"[Schema225] Invalid constructor table");
            }
        });

        self.schema = sharedSchema;

    }

    return self;
}

- (id)fail:(NSString *)message
{
    if (!self.error)
        self.error = message;

    return nil;
}

- (id)readType:(NSString *)type
        reader:(TLReader *)r
         depth:(NSUInteger)depth
{
    if (depth > 48 ||
        ++self.objectCount > self.objectLimit)
        return [self fail:@"TL complexity limit"];

    if ([type isEqualToString:@"int"] ||
        [type isEqualToString:@"#"]) {

        uint32_t value;

        if (!tl_read_u32(r, &value))
            return [self fail:@"Invalid int"];

        return @(value);
    }

    if ([type isEqualToString:@"long"]) {

        uint64_t value;

        if (!tl_read_u64(r, &value))
            return [self fail:@"Invalid long"];

        return @(value);
    }

    if ([type isEqualToString:@"double"]) {

        uint64_t bits;

        if (!tl_read_u64(r, &bits))
            return [self fail:@"Invalid double"];

        double value;
        memcpy(&value, &bits, 8);

        return @(value);
    }

    if ([type isEqualToString:@"int128"] ||
        [type isEqualToString:@"int256"]) {

        NSUInteger length =
            [type isEqualToString:@"int128"]
            ? 16 : 32;

        uint8_t buffer[32];

        if (!tl_read_raw(r, buffer, length))
            return [self fail:@"Invalid fixed bytes"];

        return [NSData
            dataWithBytes:buffer
                   length:length];
    }

    if ([type isEqualToString:@"string"] ||
        [type isEqualToString:@"bytes"]) {

        const uint8_t *bytes;
        size_t length;

        if (!tl_read_bytes(
            r, &bytes, &length
        ))
            return [self fail:@"Invalid TL bytes"];

        if ([type isEqualToString:@"bytes"])
            return [NSData
                dataWithBytes:bytes
                       length:length];

        NSString *string =
            [[NSString alloc]
                initWithBytes:bytes
                       length:length
                     encoding:NSUTF8StringEncoding];

        return string ?: [self fail:
            @"Invalid UTF-8 string"];
    }

    if ([type isEqualToString:@"true"])
        return @YES;

    if ([type isEqualToString:@"Bool"]) {

        bool value;

        if (!tl_read_bool(r, &value))
            return [self fail:@"Invalid Bool"];

        return @(value);
    }

    if ([type hasPrefix:@"Vector<"] &&
        [type hasSuffix:@">"]) {

        uint32_t count;

        if (!tl_read_vector(r, &count) ||
            count > 10000 ||
            count > tl_reader_remaining(r) / 4)
            return [self fail:@"Invalid vector"];

        NSString *element =
            [type substringWithRange:
                NSMakeRange(
                    7, type.length - 8
                )];

        NSMutableArray *array =
            [NSMutableArray
                arrayWithCapacity:count];

        for (uint32_t i = 0;
             i < count;
             i++) {

            @autoreleasepool {

                id value =
                    [self readType:element
                            reader:r
                             depth:depth + 1];

                if (!value)
                    return nil;

                [array addObject:value];
            }
        }

        return array;
    }

    uint32_t constructor;

    if (!tl_read_u32(r, &constructor))
        return [self fail:@"Missing constructor"];

    NSString *key =
        [NSString stringWithFormat:
            @"%08x", constructor];

    NSDictionary *definition =
        self.schema[key];

    if (!definition) {

        return [self fail:
            [NSString stringWithFormat:
                @"Unknown constructor 0x%@ at %zu",
                key, r->offset - 4]];
    }

    NSString *actualType =
        definition[@"type"];

    if (![type isEqualToString:@"Object"] &&
        ![actualType isEqualToString:type]) {

        return [self fail:
            [NSString stringWithFormat:
                @"Expected %@, received %@",
                type, actualType]];
    }

    NSMutableDictionary *object =
        [NSMutableDictionary dictionary];

    object[@"_"] = definition[@"name"];

    for (NSDictionary *field in
         definition[@"params"]) {

        NSString *name = field[@"name"];
        NSString *fieldType = field[@"type"];

        NSRange optional =
            [fieldType rangeOfString:@"?"];

        if (optional.location != NSNotFound) {

            NSString *condition =
                [fieldType substringToIndex:
                    optional.location];

            NSArray *parts =
                [condition
                    componentsSeparatedByString:@"."];

            if (parts.count != 2)
                return [self fail:
                    @"Invalid flags condition"];

            NSNumber *flags = object[parts[0]];

            if (!flags)
                return [self fail:
                    @"Flags field missing"];

            NSInteger bit =
                [parts[1] integerValue];

            if (bit < 0 || bit > 31)
                return [self fail:
                    @"Invalid flags bit"];

            if (!([flags unsignedIntValue] &
                (1u << bit)))
                continue;

            fieldType =
                [fieldType substringFromIndex:
                    optional.location + 1];
        }

        id value =
            [self readType:fieldType
                    reader:r
                     depth:depth + 1];

        if (!value)
            return nil;

        object[name] = value;
    }

    return object;
}

- (id)decodeData:(NSData *)data
            type:(NSString *)type
{
    self.error = nil;
    self.objectCount = 0;
    BOOL stickerSet=[type isEqual:@"messages.StickerSet"]||[type isEqual:@"messages.AllStickers"]||[type isEqual:@"messages.AvailableReactions"];
    self.objectLimit=stickerSet?350000:100000;

    if (!self.schema)
        return [self fail:@"Schema not loaded"];

    if (data.length > (stickerSet?8:2) * 1024 * 1024)
        return [self fail:@"Object too large"];

    TLReader reader;

    tl_reader_init(
        &reader,
        data.bytes,
        data.length
    );

    id object =
        [self readType:type
                reader:&reader
                 depth:0];

    if (!object)
        return nil;

    if (tl_reader_remaining(&reader) != 0)
        return [self fail:
            @"Unconsumed TL object bytes"];

    return object;
}

@end
