#import <Foundation/Foundation.h>

// Shared history/dialog presentation. Keep unknown actions readable without
// inventing their meaning or retaining the complete wire object in the cache.
static inline NSString *TGServicePeerKey(NSDictionary *peer) {
    if (![peer isKindOfClass:[NSDictionary class]]) return nil;
    for (NSString *kind in @[@"user", @"chat", @"channel"]) {
        NSNumber *value=peer[[kind stringByAppendingString:@"_id"]];
        if ([value isKindOfClass:[NSNumber class]]) return [NSString stringWithFormat:@"%@:%@",kind,value];
    }
    return nil;
}
static inline NSString *TGServiceText(NSDictionary *message, NSDictionary *names) {
    NSDictionary *action=message[@"action"];
    if (![action isKindOfClass:[NSDictionary class]]) return nil;
    NSString *type=action[@"_"], *key=TGServicePeerKey(message[@"from_id"]);
    NSString *actor=(key?names[key]:nil) ?: ([message[@"out"] boolValue]?@"You":@"A member");
    NSString *title=[action[@"title"] isKindOfClass:[NSString class]]?action[@"title"]:@"";
    if ([type isEqual:@"messageActionChatAddUser"]) {
        NSMutableArray *members=[NSMutableArray array];
        NSArray *users=action[@"users"];
        if ([users isKindOfClass:[NSArray class]]) for (NSNumber *uid in users) {
            NSString *target=[NSString stringWithFormat:@"user:%@",uid];
            if (users.count==1 && [target isEqual:key]) return [actor stringByAppendingString:@" joined the group"];
            [members addObject:names[target]?:@"a member"];
        }
        return [NSString stringWithFormat:@"%@ added %@",actor,members.count?[members componentsJoinedByString:@", "]:@"a member"];
    }
    if ([type isEqual:@"messageActionChatDeleteUser"]) {
        NSString *target=[NSString stringWithFormat:@"user:%@",action[@"user_id"]];
        if ([target isEqual:key]) return [actor stringByAppendingString:@" left the group"];
        return [NSString stringWithFormat:@"%@ removed %@",actor,names[target]?:@"a member"];
    }
    if ([type isEqual:@"messageActionChatJoinedByLink"] || [type isEqual:@"messageActionChatJoinedByRequest"]) return [actor stringByAppendingString:@" joined the group"];
    if ([type isEqual:@"messageActionChatCreate"]) return [NSString stringWithFormat:@"%@ created the group %@",actor,title];
    if ([type isEqual:@"messageActionChannelCreate"]) return [NSString stringWithFormat:@"Channel created: %@",title];
    if ([type isEqual:@"messageActionChatEditTitle"]) return [NSString stringWithFormat:@"%@ changed the title to %@",actor,title];
    if ([type isEqual:@"messageActionChatEditPhoto"]) return [actor stringByAppendingString:@" changed the chat photo"];
    if ([type isEqual:@"messageActionChatDeletePhoto"]) return [actor stringByAppendingString:@" removed the chat photo"];
    if ([type isEqual:@"messageActionPinMessage"]) return [actor stringByAppendingString:@" pinned a message"];
    if ([type isEqual:@"messageActionHistoryClear"]) return @"Chat history cleared";
    if ([type isEqual:@"messageActionPhoneCall"]) return [NSString stringWithFormat:@"%@ call",[action[@"video"] boolValue]?@"Video":@"Voice"];
    if ([type isEqual:@"messageActionChatMigrateTo"] || [type isEqual:@"messageActionChannelMigrateFrom"]) return @"Group upgraded";
    if ([type isEqual:@"messageActionTopicCreate"]) return [NSString stringWithFormat:@"%@ created topic %@",actor,title];
    if ([type isEqual:@"messageActionTopicEdit"]) return [actor stringByAppendingString:@" updated a topic"];
    if ([type isEqual:@"messageActionSetChatWallPaper"]) return [actor stringByAppendingString:@" changed the wallpaper"];
    return @"Chat event";
}
static inline BOOL TGIsServiceRow(NSDictionary *row) {
    return [row[@"tgService"] boolValue] || (!row[@"tgService"] && [row[@"text"] isEqual:@"[Service message]"]);
}
