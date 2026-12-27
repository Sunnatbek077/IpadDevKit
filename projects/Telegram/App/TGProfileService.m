#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#import "TGProfileService.h"
#import "TGChatAvatarService.h"

#include <unistd.h>
#include <stdlib.h>
#include <string.h>

#include "auth_store.h"
#include "rpc.h"
#include "profile_api.h"
#include "media_api.h"
#include "tcp.h"

#import <ImageIO/ImageIO.h>

static NSString *TGString(const char *value)
{
    if (!value || !value[0])
        return @"";

    NSString *s =
        [NSString stringWithUTF8String:value];

    return s ? s : @"";
}

@implementation TGProfileService

+ (void)fetchProfile:
    (TGProfileCompletion)completion
{
    NSString *slot=[NSString stringWithUTF8String:tg_auth_store_slot()];
    TGNetworkUrgent(
        ^{
            @autoreleasepool {

                TGAuthKey auth = {0};
                TGRPCClient client = {0};
                TGUserProfile profile = {0};

                int64_t offset = 0;
                int fd = -1;

                NSDictionary *result = nil;
                UIImage *avatar = nil;
                NSString *error = nil;

                if (tg_auth_store_disabled() || ![slot isEqualToString:[NSString stringWithUTF8String:tg_auth_store_slot()]] || tg_auth_store_load(
                    &auth, &offset
                ) != TG_STORE_OK) {

                    error = @"Saved session unavailable";
                    goto cleanup;
                }

                fd = TGSharedConnect(
                    tg_auth_dc_host(tg_auth_home_dc()), 443, 15
                );

                if (fd < 0) {
                    error = @"Connection failed";
                    goto cleanup;
                }

                if (!TGSharedStart(fd) ||
                    !TGSharedInit(
                        &client,
                        fd,
                        &auth,
                        offset
                    )) {

                    error = @"MTProto initialization failed";
                    goto cleanup;
                }

                tg_auth_clear(&auth);

                if (!tg_api_get_self(
                    &client, &profile
                )) {

                    error = client.last_error[0]
                        ? TGString(client.last_error)
                        : @"Profile request failed";

                    goto cleanup;
                }

                result = @{
                    @"id": @(profile.id),
                    @"firstName":
                        TGString(profile.first_name),
                    @"lastName":
                        TGString(profile.last_name),
                    @"username":
                        TGString(profile.username),
                    @"premium":
                        @(profile.premium),
                    @"verified":
                        @(profile.verified),
                    @"hasPhoto":
                        @(profile.has_photo),
                    @"photoID": @(profile.photo_id),
                    @"photoDC":
                        @(profile.photo_dc)
                };

                NSLog(
                    @"[TelegramLegacy] Real profile loaded"
                );

                if (client.usable && !tg_auth_store_disabled() && [slot isEqualToString:[NSString stringWithUTF8String:tg_auth_store_slot()]])
                    tg_rpc_persist(&client);

                if (avatar)
                    NSLog(
                        @"[TelegramLegacy] Real avatar decoded"
                    );

            cleanup:

                TGSharedClear(&client);
                tg_auth_clear(&auth);

                if (fd >= 0)
                    close(fd);

                dispatch_async(
                    dispatch_get_main_queue(),
                    ^{
                        if (tg_auth_store_disabled() || ![slot isEqualToString:[NSString stringWithUTF8String:tg_auth_store_slot()]]) {if(completion)completion(nil,nil,@"Account changed.");return;}
                        if (completion)
                            completion(
                                result,
                                avatar,
                                error
                            );
                    }
                );
            }
        }
    );
}

@end
