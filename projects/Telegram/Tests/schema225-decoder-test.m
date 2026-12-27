#import <Foundation/Foundation.h>
#import "TGSchemaDecoder.h"
#include <stdio.h>
static NSData *Hex(NSString *s){
    NSMutableData *data=[NSMutableData dataWithLength:s.length/2];uint8_t *b=data.mutableBytes;
    for(NSUInteger i=0;i<data.length;i++){unsigned n=0;sscanf([[s substringWithRange:NSMakeRange(i*2,2)] UTF8String],"%2x",&n);b[i]=(uint8_t)n;}
    return data;
}
int main(int argc,const char **argv){@autoreleasepool{
    if(argc!=2)return 2;
    NSArray *fixtures=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:[NSString stringWithUTF8String:argv[1]]] options:0 error:NULL];
    NSMutableSet *seen=[NSMutableSet new];
    TGSchemaDecoder *decoder=[TGSchemaDecoder new];
    for(NSDictionary *f in fixtures){@autoreleasepool{
        NSData *bytes=Hex(f[@"hex"]);
        id obj=[decoder decodeData:bytes type:f[@"type"]];
        id actual=[obj isKindOfClass:[NSDictionary class]]?obj[@"_"]:obj;
        if(![actual isEqual:f[@"expected"]]){
            NSLog(@"FAIL %@ full=%@: %@",f[@"name"],f[@"full"],decoder.error);return 1;
        }
        // Every fixture must reject a trailing byte.
        NSMutableData *bad=[bytes mutableCopy];uint8_t zero=0;[bad appendBytes:&zero length:1];
        if([decoder decodeData:bad type:f[@"type"]]){NSLog(@"FAIL trailing bytes %@",f[@"name"]);return 1;}
        [seen addObject:f[@"name"]];
    }}
    if(seen.count!=1573)return 1;
    NSLog(@"Layer 225 runtime decoder: PASS (%lu samples, %lu constructors)",(unsigned long)fixtures.count,(unsigned long)seen.count);
    return 0;
}}
