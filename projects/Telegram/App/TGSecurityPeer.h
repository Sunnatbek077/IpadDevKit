#ifndef TG_SECURITY_PEER_H
#define TG_SECURITY_PEER_H
#import <Foundation/Foundation.h>
#import "TGSchemaDecoder.h"
#import "TGSharedConnection.h"
#include "tl.h"
static inline NSString *TGSecurityUsername(NSString *raw){
 NSString *s=[raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
 if([s hasPrefix:@"@"])s=[s substringFromIndex:1];
 if(s.length<1||s.length>32)return nil;
 NSCharacterSet *allowed=[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"];
 return [s rangeOfCharacterFromSet:[allowed invertedSet]].location==NSNotFound?s:nil;
}
static bool TGSecurityPeerDecode(const uint8_t *data,size_t size,void *ctx){
 id obj=[[TGSchemaDecoder new] decodeData:[NSData dataWithBytes:data length:size] type:@"contacts.ResolvedPeer"];
 if(![obj isKindOfClass:[NSDictionary class]]||![obj[@"_"] isEqual:@"contacts.resolvedPeer"])return false;
 NSDictionary *peer=obj[@"peer"];if(![peer isKindOfClass:[NSDictionary class]]||![peer[@"_"] isEqual:@"peerUser"])return false;
 NSNumber *ident=peer[@"user_id"];if(![ident isKindOfClass:[NSNumber class]]||![ident unsignedLongLongValue])return false;
 for(NSDictionary *u in obj[@"users"]){if([u[@"_"] isEqual:@"user"]&&[u[@"id"] isEqual:ident]&&![u[@"min"] boolValue]&&![u[@"self"] boolValue]&&![u[@"deleted"] boolValue]&&[u[@"access_hash"] isKindOfClass:[NSNumber class]]){[(__bridge NSMutableDictionary *)ctx addEntriesFromDictionary:u];return true;}}
 return false;
}
static inline BOOL TGSecurityResolve(TGRPCClient *client,NSString *username,NSMutableDictionary *user){
 uint8_t req[64];TLWriter w;tl_writer_init(&w,req,sizeof(req));
 return TGSecurityUsername(username)&&tl_write_u32(&w,0x725afbbcu)&&tl_write_u32(&w,0)&&tl_write_string(&w,[username UTF8String])&&tg_rpc_call(client,req,w.offset,TGSecurityPeerDecode,(__bridge void *)user);
}
#endif
