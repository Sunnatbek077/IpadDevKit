#import "TGInputPeer.h"

#include "peers_generated.h"

BOOL TGWriteInputPeer(
    TLWriter *writer,
    NSDictionary *row
)
{
    if (!row)
        return tl_write_u32(
            writer, TG_PEER_EMPTY
        );

    NSString *key = row[@"peerKey"];
    NSDictionary *peer = row[@"peer"];

    NSNumber *identifier = peer[@"id"];
    NSNumber *hash = peer[@"access_hash"];

    uint64_t peerID =
        [identifier unsignedLongLongValue];

    if ([key hasPrefix:@"user:"]) {

        if ([peer[@"self"] boolValue])
            return tl_write_u32(
                writer, TG_PEER_SELF
            );

        if (!peerID || !hash)
            return NO;

        return
            tl_write_u32(
                writer, TG_PEER_USER
            ) &&
            tl_write_u64(writer, peerID) &&
            tl_write_u64(
                writer,
                [hash unsignedLongLongValue]
            );
    }

    if ([key hasPrefix:@"chat:"]) {

        return peerID != 0 &&
            tl_write_u32(
                writer, TG_PEER_CHAT
            ) &&
            tl_write_u64(writer, peerID);
    }

    if ([key hasPrefix:@"channel:"]) {

        if (!peerID || !hash)
            return NO;

        return
            tl_write_u32(
                writer, TG_PEER_CHANNEL
            ) &&
            tl_write_u64(writer, peerID) &&
            tl_write_u64(
                writer,
                [hash unsignedLongLongValue]
            );
    }

    return NO;
}
