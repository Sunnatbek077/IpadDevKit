#import <UIKit/UIKit.h>
void TG26RPC(NSString *method, NSDictionary *args, NSString *slot, BOOL mutation, void (^done)(id,NSString *));
void TG26RawRPC(NSData *body, NSString *type, NSString *slot, BOOL mutation, void (^done)(id,NSString *));
NSDictionary *TG26Peer(NSDictionary *row);
BOOL TG26OpenLink(UIViewController *owner, NSString *raw);
void TG26Administration(UIViewController *owner, NSDictionary *group, NSString *slot);
void TG26Topics(UIViewController *owner, NSDictionary *group, NSDictionary *topic, NSArray *topics, NSString *slot, void (^refresh)(void));
void TG26Folder(UIViewController *owner, NSDictionary *folder, NSArray *filters, NSString *slot, void (^refresh)(void));
void TG26SavedTags(UIViewController *owner, NSString *slot);
void TG26SavedSource(UIViewController *owner, NSDictionary *row, NSString *slot, void (^refresh)(void));

void TG28ChooseFolderPeers(UIViewController *owner,NSString *slot,NSArray *initial,void (^done)(NSArray *));
void TG28OpenPollVotes(UIViewController *owner,NSDictionary *dialog,uint32_t mid,NSString *slot);
void TG33OpenUnread(UIViewController *,NSDictionary *,BOOL,NSString *);
void TG33OpenActivity(UIViewController *,NSString *);
void TG33OpenDrafts(UIViewController *,NSString *);
void TG33OpenReaders(UIViewController *,NSDictionary *,uint32_t,NSString *);
void TG33OpenReactions(UIViewController *,NSDictionary *,uint32_t,NSString *);
void TG33OpenSavedTagPicker(UIViewController *,NSDictionary *,uint32_t,NSString *);
void TG36OpenForward(UIViewController *,NSDictionary *,NSDictionary *,NSString *);
void TG36OpenInline(UIViewController *,NSDictionary *,NSString *,NSString *,BOOL);
void TG36OpenGIFs(UIViewController *,NSDictionary *,NSString *);
void TG36SaveGIF(UIViewController *,NSDictionary *,NSString *);
void TG36OpenSecurity(UIViewController *,NSString *);
void TG36AcceptLogin(UIViewController *,NSString *);

void TG80OpenCompose(UIViewController *,NSString *,void (^)(NSDictionary *));
void TG80JoinPublic(UIViewController *,NSDictionary *,NSString *);
void TG80MessageInfo(UIViewController *,NSDictionary *,uint32_t,BOOL,NSString *);
void TG80OpenNotifications(UIViewController *,NSString *);

void TG88SuggestedFolders(UIViewController *,NSString *,void (^)(void));
void TG88OpenForumMode(UIViewController *,NSDictionary *,NSString *);

void TG89OpenChatManagement(UIViewController *,NSString *);

void TG91OpenStickerLibrary(UIViewController *,NSString *);
void TG91OpenDialogTools(UIViewController *,NSDictionary *,NSString *,void (^)(void));
void TG91OpenSearchTools(UIViewController *,NSDictionary *,NSString *);
void TG91OpenAttachedStickers(UIViewController *,NSDictionary *,NSString *);

void TG99OpenContacts(UIViewController *,NSString *);
void TG99OpenPrivacy(UIViewController *,NSString *);
void TG99OpenReactions(UIViewController *,NSString *);
void TG99OpenPollOptions(UIViewController *,NSDictionary *,NSNumber *,NSDictionary *,NSString *,void (^)(void));

void TG103OpenSupport(UIViewController *,NSString *);
void TG103OpenProfile(UIViewController *,NSString *);
void TG103OpenSessions(UIViewController *,NSString *);
void TG103OpenPinnedSaved(UIViewController *,NSString *);
void TG103ReportMessage(UIViewController *,NSDictionary *,uint32_t,NSString *);

void TG103BlockReplies(UIViewController *,NSDictionary *,uint32_t,NSString *);

void TG103ReportGroupSpam(UIViewController *,NSDictionary *,NSDictionary *,uint32_t,NSString *);

void TG109OpenStars(UIViewController *,NSString *);
void TG109OpenExport(UIViewController *,NSString *);
void TG109OpenPassport(UIViewController *,NSString *);
void TG109OpenRequestedPeer(UIViewController *,NSDictionary *,uint32_t,NSDictionary *,NSString *);
