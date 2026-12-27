#import "TG83MediaDisk.h"
#import "TGAnimatedSticker53145.h"
#import "TGAppearance.h"
#import "TGPickerGIF53141.h"
#import "TGStorageController.h"
#import "TGDocument.h"
#include "auth_store.h"
#include <stdint.h>
#include <limits.h>
#include <sys/stat.h>
#include <errno.h>

static NSString *const PendingKey= @"TG36.PendingCacheClear";
static NSArray *Kinds(void){return @[@"Photos",@"ChatAvatars",@"Documents",@"Temporary media",@"Message history",@"GIFs & animated stickers",@"Decoded animations"];}
static NSString *Slot(void){const char *s=tg_auth_store_slot();return s?[NSString stringWithUTF8String:s]:nil;}
static NSString *Owner(void){
    TGAuthKey a={0};int64_t offset=0;
    if(tg_auth_store_load(&a,&offset)!=TG_STORE_OK){tg_auth_clear(&a);return nil;}
    NSMutableString *s=[NSMutableString string];for(unsigned i=0;i<8;i++)[s appendFormat:@"%02x",(unsigned)a.auth_key_id[i]];tg_auth_clear(&a);return s;
}
static BOOL ValidSlot(NSString *s){return [s isEqualToString:@"production.dc2.v1"]||([s hasPrefix:@"account."]&&[[NSUUID alloc] initWithUUIDString:[s substringFromIndex:8]]!=nil);}
static BOOL ValidOwner(NSString *s){return s.length==16&&[s rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdef"] invertedSet]].location==NSNotFound;}
static NSArray *Paths(NSString *slot,NSString *owner){
    if(!ValidSlot(slot)||!ValidOwner(owner))return nil;
    NSString *cache=[NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES) firstObject];
    NSString *support=[NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES) firstObject];
    if(!cache.length||!support.length||!NSTemporaryDirectory().length)return nil;
    NSString *root=[cache stringByAppendingPathComponent:@"TelegramLegacy"];
    NSString *history=[[support stringByAppendingPathComponent:@"TelegramLegacy/History"] stringByAppendingPathComponent:[owner stringByAppendingString:@".sqlite"]];
    return @[[root stringByAppendingPathComponent:[@"Photos" stringByAppendingPathComponent:owner]], [root stringByAppendingPathComponent:[@"ChatAvatars" stringByAppendingPathComponent:slot]], [root stringByAppendingPathComponent:[@"Documents" stringByAppendingPathComponent:owner]], [[NSTemporaryDirectory() stringByAppendingPathComponent:@"TelegramLegacyAccounts"] stringByAppendingPathComponent:slot],history,[[root stringByAppendingPathComponent:[@"Picker" stringByAppendingPathComponent:slot]] stringByAppendingPathComponent:@"GIF"],[root stringByAppendingPathComponent:@"TGS58"]];
}
// Do not follow symlinks within app-owned cache trees. The sandbox root itself
// may have an OS-managed alias (e.g. /var -> /private/var).
static BOOL SafePath(NSString *path){
    NSString *p=path;
    while(p.length>1){
        struct stat st;if(lstat(p.fileSystemRepresentation,&st)==0){if(S_ISLNK(st.st_mode))return NO;}else if(errno!=ENOENT)return NO;
        NSString *name=p.lastPathComponent;if([name isEqual:@"TelegramLegacy"]||[name isEqual:@"TelegramLegacyAccounts"])return YES;
        NSString *parent=p.stringByDeletingLastPathComponent;if([parent isEqual:p])break;p=parent;
    }return NO;
}
static unsigned long long TGStoragePathByteCount(NSString *path){
    if(!SafePath(path))return 0;NSFileManager *fm=[NSFileManager defaultManager];NSDictionary *a=[fm attributesOfItemAtPath:path error:NULL];
    if([a[NSFileType] isEqual:NSFileTypeRegular])return [a fileSize];
    if(![a[NSFileType] isEqual:NSFileTypeDirectory])return 0;
    unsigned long long sum=0;NSDirectoryEnumerator *en=[fm enumeratorAtPath:path];NSString *rel;
    while((rel=[en nextObject])){@autoreleasepool{NSDictionary *f=[fm attributesOfItemAtPath:[path stringByAppendingPathComponent:rel] error:NULL];if([f[NSFileType] isEqual:NSFileTypeSymbolicLink]){[en skipDescendants];continue;}if([f[NSFileType] isEqual:NSFileTypeRegular]){unsigned long long n=[f fileSize];sum=ULLONG_MAX-sum<n?ULLONG_MAX:sum+n;}}}return sum;
}
// Animation files use a slot-prefixed basename, including the legacy shared
// raster directory. Never enumerate or delete another account's raster.
static BOOL TG83AnimationName(NSString *name,NSString *slot,BOOL raster,BOOL completedOnly){
    if(![name hasPrefix:[slot stringByAppendingString:@"-"]])return NO;
    NSString *ext=name.pathExtension.lowercaseString;
    if(raster)return [ext isEqual:@"rgba"];
    if(!completedOnly&&[ext isEqual:@"part"])ext=[name stringByDeletingPathExtension].pathExtension.lowercaseString;
    return [@[@"tgs",@"webm",@"gif",@"mp4"] containsObject:ext];
}
static unsigned long long TG83AnimationStorage(NSString *dir,NSString *slot,BOOL raster,BOOL clear){
    if(!SafePath(dir))return clear?1:0;NSFileManager *fm=[NSFileManager defaultManager];unsigned long long sum=0;
    struct stat rootStat;if(lstat(dir.fileSystemRepresentation,&rootStat)!=0)return clear&&errno!=ENOENT?1:0;if(!S_ISDIR(rootStat.st_mode))return clear?1:0;
    NSArray *names=[fm contentsOfDirectoryAtPath:dir error:NULL];if(!names)return clear?1:0;
    for(NSString *name in names){
        if(!TG83AnimationName(name,slot,raster,clear))continue;
        NSString *path=[dir stringByAppendingPathComponent:name];struct stat st;
        if(lstat(path.fileSystemRepresentation,&st)!=0||!S_ISREG(st.st_mode))continue;
        if(clear){if(![fm removeItemAtPath:path error:NULL])sum++;}else sum+=(unsigned long long)st.st_size;
    }return sum;
}
static NSString *Bytes(unsigned long long n){return [NSByteCountFormatter stringFromByteCount:(long long)MIN(n,(unsigned long long)LLONG_MAX) countStyle:NSByteCountFormatterCountStyleFile];}
static NSString *PreviewKey(BOOL video){NSString *slot=Slot();if(!ValidSlot(slot))return nil;return [NSString stringWithFormat:@"TG36.AutoPreview.%@.%@",slot,video?@"video":@"photo"];}
BOOL TGStorageAutoPreviewEnabled(BOOL video){NSString *key=PreviewKey(video);if(!key)return YES;id value=[[NSUserDefaults standardUserDefaults] objectForKey:key];return value?[value boolValue]:YES;}
static BOOL RemoveCachePath(NSString *path){
    if(!SafePath(path))return NO;NSFileManager *fm=[NSFileManager defaultManager];NSError *error=nil;
    if([fm removeItemAtPath:path error:&error])return YES;
    return [error.domain isEqual:NSCocoaErrorDomain]&&(error.code==NSFileNoSuchFileError||error.code==NSFileReadNoSuchFileError);
}
// Every document has its own directory. Leave any resumable partial file and
// ledger intact, including orphaned ledger files; no current jobs exist yet.
static BOOL ClearCompletedDocuments(NSString *root){
    if(!SafePath(root))return NO;struct stat st;if(lstat(root.fileSystemRepresentation,&st)!=0)return errno==ENOENT;if(!S_ISDIR(st.st_mode))return NO;
    NSFileManager *fm=[NSFileManager defaultManager];NSArray *children=[fm contentsOfDirectoryAtPath:root error:NULL];if(!children)return NO;BOOL ok=YES;
    for(NSString *name in children){@autoreleasepool{NSString *dir=[root stringByAppendingPathComponent:name];if(!SafePath(dir)){ok=NO;continue;}struct stat child;if(lstat(dir.fileSystemRepresentation,&child)!=0){if(errno!=ENOENT)ok=NO;continue;}if(!S_ISDIR(child.st_mode))continue;BOOL partial=NO;
        for(NSString *suffix in @[@".part",@".part.prefix",@".part.prefix.tmp"]){NSString *path=[dir stringByAppendingPathComponent:suffix];struct stat part;if(lstat(path.fileSystemRepresentation,&part)==0||errno!=ENOENT){partial=YES;break;}}
        if(!partial&&!RemoveCachePath(dir))ok=NO;
    }}return ok;
}
static NSDictionary *Pending(void){return [[NSUserDefaults standardUserDefaults] dictionaryForKey:PendingKey]?:@{};}
static dispatch_queue_t StorageQueue(void){static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("legacy.storage",DISPATCH_QUEUE_SERIAL);});return q;}
void TGStorageApplyPending(void (^completion)(void)){
    NSString *slot=Slot();NSDictionary *job=slot?Pending()[slot]:nil;if(![job isKindOfClass:[NSDictionary class]]){if(completion)completion();return;}
    NSString *owner=Owner();NSArray *paths=Paths(slot,owner);NSArray *indices=job[@"categories"];
    if(!paths||![owner isEqual:job[@"owner"]]||![indices isKindOfClass:[NSArray class]]){if(completion)completion();return;}
    dispatch_async(StorageQueue(),^{@autoreleasepool{
        NSMutableArray *failed=[NSMutableArray array];
        for(id item in indices){if(![item isKindOfClass:[NSNumber class]])continue;NSInteger i=[item integerValue];if(i<0||i>=7||i==4)continue;NSString *path=paths[i];
            BOOL ok=i>=5?TG83AnimationStorage(path,slot,i==6,YES)==0:(i==2?ClearCompletedDocuments(path):RemoveCachePath(path));
            if(!ok){[failed addObject:item];NSLog(@"[Storage] Clear failed for category %ld",(long)i);}
        }
        dispatch_async(dispatch_get_main_queue(),^{NSUserDefaults *d=[NSUserDefaults standardUserDefaults];NSMutableDictionary *all=[Pending() mutableCopy];if([all[slot] isEqual:job]){if(failed.count)all[slot]=@{@"owner":owner,@"categories":failed};else [all removeObjectForKey:slot];[d setObject:all forKey:PendingKey];[d synchronize];}if(completion)completion();});
    }});
}
@interface TGStorageController ()
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,copy) NSString *owner;
@property(nonatomic,strong) NSArray *sizes;
@property(nonatomic,strong) NSNumber *freeBytes;
@property(nonatomic,strong) NSNumber *totalBytes;
@property(nonatomic) NSUInteger scanGeneration;
@end
@implementation TGStorageController
- (void)tgApplyAppearance{TGThemeApplyChrome(self);TGThemeTable(self.tableView);[self.tableView reloadData];}
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)tableView:(UITableView *)t willDisplayFooterView:(UIView *)v forSection:(NSInteger)s{TGThemeHeader(v);}
- (void)viewDidLoad{[super viewDidLoad];self.title=@"Data and Storage";self.tableView.rowHeight=48;self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];[self tgApplyAppearance];[self refresh];}
- (void)refresh{
    NSUInteger generation=++self.scanGeneration;self.slot=Slot();self.owner=Owner();NSArray *paths=Paths(self.slot,self.owner);self.sizes=nil;self.freeBytes=nil;self.totalBytes=nil;[self.tableView reloadData];if(!paths)return;
    __weak TGStorageController *weakSelf=self;NSString *slot=self.slot,*owner=self.owner;
    dispatch_async(StorageQueue(),^{@autoreleasepool{NSMutableArray *sizes=[NSMutableArray array];for(NSString *p in paths){NSUInteger i=sizes.count;unsigned long long n=i>=5?TG83AnimationStorage(p,slot,i==6,NO):TGStoragePathByteCount(p);if([p isEqual:paths[4]])n+=TGStoragePathByteCount([p stringByAppendingString:@"-wal"])+TGStoragePathByteCount([p stringByAppendingString:@"-shm"]);[sizes addObject:@(n)];}NSDictionary *disk=[[NSFileManager defaultManager] attributesOfFileSystemForPath:NSHomeDirectory() error:NULL];dispatch_async(dispatch_get_main_queue(),^{TGStorageController *s=weakSelf;if(!s||generation!=s.scanGeneration||![Slot() isEqual:slot]||tg_auth_store_disabled()||![s.owner isEqual:owner])return;s.sizes=sizes;s.freeBytes=disk[NSFileSystemFreeSize];s.totalBytes=disk[NSFileSystemSize];[s.tableView reloadData];});}});
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView{return 4;}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{return section==0?3:section==1?7:section==2?8:6;}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section{return @[@"Device storage",@"Current account cache",@"Clear cache",@"Downloads"][section];}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section{
    if(section==1)return @"Disk usage only. Message history is retained for offline access. Other accounts are excluded.";
    if(section==2)return @"Cleaning runs the next time Telegram Legacy is fully closed and reopened, before playback and downloads start. Unfinished document downloads and offline message history are retained. Cloud messages and Keychain are not deleted. Animation partial files are retained.";
    if(section==3)return @"Preview switches affect new automatic chat preview requests; already loaded RAM images and explicit photo/video opening remain available. GIF autoplay controls looping in the picker and chat; tap a stopped GIF to play it. Worker settings apply to the next file. Preview cache budget applies as files are written; downloaded documents and history are excluded.";return nil;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)p{
    UITableViewCell *c=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];TGThemeCell(c);c.selectionStyle=UITableViewCellSelectionStyleNone;
    if(p.section==0){c.textLabel.text=@[@"Free space",@"Device capacity",@"Account cache"][p.row];unsigned long long sum=0;for(NSNumber *n in self.sizes)sum+=n.unsignedLongLongValue;NSNumber *n=p.row==0?self.freeBytes:p.row==1?self.totalBytes:self.sizes?@(sum):nil;c.detailTextLabel.text=n?Bytes(n.unsignedLongLongValue):@"—";}
    else if(p.section==1){c.textLabel.text=Kinds()[p.row];c.detailTextLabel.text=self.sizes?Bytes([self.sizes[p.row] unsignedLongLongValue]):@"—";}
    else if(p.section==2){c.textLabel.text=@[@"Clear photos",@"Clear avatars",@"Clear completed documents",@"Clear temporary media",@"Clear preview cache",@"Cancel scheduled cleanup",@"Clear animated media",@"Clear decoded animations"][p.row];NSDictionary *job=self.slot?Pending()[self.slot]:nil;BOOL pending=[job[@"owner"] isEqual:self.owner]&&[job[@"categories"] count]>0;BOOL enabled=self.owner.length&&(p.row!=5||job!=nil);c.textLabel.textColor=enabled?(p.row==5?TGThemeColor(@"accent"):TGThemeColor(@"danger")):TGThemeColor(@"secondary");c.selectionStyle=enabled?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;if(pending&&((p.row<4&&[job[@"categories"] containsObject:@(p.row)])||(p.row>=6&&[job[@"categories"] containsObject:@(p.row-1)])))c.detailTextLabel.text=@"Scheduled";if(pending&&p.row==4)c.detailTextLabel.text=@"Pending";}
    else if(p.row==0){c.textLabel.text=@"Download Engine";c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;c.selectionStyle=UITableViewCellSelectionStyleDefault;}
    else if(p.row==5){c.textLabel.text=@"Preview cache budget";c.detailTextLabel.text=@[@"192 MiB",@"256 MiB",@"368 MiB"][TG83DiskMode()];c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;c.selectionStyle=UITableViewCellSelectionStyleDefault;}
    else if(p.row==4){c.textLabel.text=@"Autoplay animated stickers";UISwitch *toggle=[UISwitch new];toggle.on=TG45StickerAutoplay();[toggle addTarget:self action:@selector(tg45AutoplayChanged:) forControlEvents:UIControlEventValueChanged];c.accessoryView=toggle;}
    else if(p.row==3){c.textLabel.text=@"Autoplay GIFs";UISwitch *toggle=[UISwitch new];toggle.on=TG43GIFAutoplayEnabled();[toggle addTarget:self action:@selector(tg43AutoplayChanged:) forControlEvents:UIControlEventValueChanged];c.accessoryView=toggle;}
    else{BOOL video=p.row==2;c.textLabel.text=video?@"Auto-load video previews":@"Auto-load photo previews";UISwitch *toggle=[UISwitch new];toggle.tag=video?2:1;toggle.on=TGStorageAutoPreviewEnabled(video);toggle.enabled=self.owner.length>0;[toggle addTarget:self action:@selector(previewChanged:) forControlEvents:UIControlEventValueChanged];c.accessoryView=toggle;}return c;
}
- (void)tg45AutoplayChanged:(UISwitch *)sender{TG45SetStickerAutoplay(sender.on);}
- (void)tg43AutoplayChanged:(UISwitch *)sender{TG43GIFSetAutoplay(sender.on);}
- (void)previewChanged:(UISwitch *)sender{if(![Slot() isEqual:self.slot]||tg_auth_store_disabled()||!self.owner.length)return;NSString *key=PreviewKey(sender.tag==2);if(key){[[NSUserDefaults standardUserDefaults] setBool:sender.on forKey:key];[[NSUserDefaults standardUserDefaults] synchronize];}}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)p{
    [tableView deselectRowAtIndexPath:p animated:YES];if(p.section==3){if(p.row==0)TGDownloadSettings(self);else if(p.row==5){
        UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Preview cache budget" message:@"Per-account photo, avatar and animated source ceilings plus shared device raster pool. Applies on subsequent cache writes." preferredStyle:UIAlertControllerStyleAlert];
        __weak TGStorageController *weakSelf=self;
        NSArray *names=@[@"192 MiB — Compact",@"256 MiB — Balanced",@"368 MiB — Original"];
        for(NSInteger i=0;i<3;i++)[a addAction:[UIAlertAction actionWithTitle:names[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){TG83SetDiskMode(i);[weakSelf.tableView reloadData];}]];
        [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
    }return;}if(p.section!=2||!self.owner.length||![Slot() isEqual:self.slot]||tg_auth_store_disabled())return;
    NSString *slot=self.slot,*owner=self.owner;NSUserDefaults *d=[NSUserDefaults standardUserDefaults];
    if(p.row==5){NSMutableDictionary *all=[Pending() mutableCopy];[all removeObjectForKey:slot];[d setObject:all forKey:PendingKey];[d synchronize];[tableView reloadData];return;}
    NSArray *chosen=p.row==4?@[@0,@1,@5,@6]:@[@(p.row>=6?p.row-1:p.row)];NSString *message=p.row==2?@"Completed local downloads will be removed on the next cold launch. Incomplete downloads and their resume data are kept. Cloud files can be downloaded again.":@"Selected local cache will be removed on the next cold launch. Your cloud data is retained.";
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Schedule cache cleanup?" message:message preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak TGStorageController *weakSelf=self;[a addAction:[UIAlertAction actionWithTitle:@"Schedule" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){if(![Slot() isEqual:slot]||tg_auth_store_disabled()||![Owner() isEqual:owner])return;NSMutableDictionary *all=[Pending() mutableCopy];NSDictionary *old=all[slot];NSMutableOrderedSet *set=[NSMutableOrderedSet orderedSet];if([old[@"owner"] isEqual:owner])[set addObjectsFromArray:old[@"categories"]];[set addObjectsFromArray:chosen];all[slot]=@{@"owner":owner,@"categories":set.array};[d setObject:all forKey:PendingKey];[d synchronize];[weakSelf.tableView reloadData];}]];[self presentViewController:a animated:YES completion:nil];
}
@end
