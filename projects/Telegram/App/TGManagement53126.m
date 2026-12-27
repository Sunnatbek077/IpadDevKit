#import "TGMessageCell.h"
#import <CoreLocation/CoreLocation.h>
#include <math.h>
#import "TGStickerPanel.h"
#import "TGPhotoService.h"
#import "TGAvatarRenderer.h"
#import "TGChatAvatarService.h"
#import "TGManagement53126.h"
#import "TGAppDelegate.h"
#import "TGUpdateService.h"
#import "TG81Form.h"
#import "TG82Icon.h"
#import "TG82ChatPhoto.h"
#import "TGManagement53126Methods.h"
#import "TGChatManagement53119.h"
#import "TGAppearance.h"
#import "TGConversationController.h"
#import "TGHistoryService.h"
#import "TGForum.h"
#import "TGPeerProfile.h"
#include <string.h>
#include <stdint.h>
#import "TGLocalCache.h"
#import "TGAdvancedMessage.h"
#import "TGOrganization.h"
#include "tl.h"
#include <stdlib.h>
#include "TGLoginSRP.h"
#include <openssl/rand.h>
#include <openssl/sha.h>
#include <openssl/crypto.h>
#import "TGPrivacyCache.h"
#import "TGDocument.h"
#import "TGUploadManager.h"

static NSDictionary *Obj(NSString *name){return @{@"_":name};}
static NSArray *Arr(id x){return [x isKindOfClass:[NSArray class]]?x:@[];}
static NSDictionary *Methods(void){static NSDictionary *d;static dispatch_once_t once;dispatch_once(&once,^{d=[NSJSONSerialization JSONObjectWithData:[@TG26_METHODS_JSON dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];});return d;}
static NSDictionary *Constructors(void){static NSDictionary *d;static dispatch_once_t once;dispatch_once(&once,^{NSString *path=[[NSBundle mainBundle] pathForResource:@"TLSchema" ofType:@"json"];NSData *data=path?[NSData dataWithContentsOfFile:path]:nil;NSDictionary *raw=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;NSMutableDictionary *m=[NSMutableDictionary new];for(NSString *key in raw){NSMutableDictionary *v=[raw[key] mutableCopy];unsigned int cid=0;[[NSScanner scannerWithString:key] scanHexInt:&cid];v[@"id"]=@(cid);if(v[@"name"])m[v[@"name"]]=v;}d=[m copy];});return d;}
static BOOL Write(TLWriter *,NSString *,id,NSUInteger);
static NSArray *Optional(NSString *t){return [t componentsSeparatedByString:@"?"];}
static BOOL Present(id v,NSString *t){return v&&v!=[NSNull null]&&(![t isEqual:@"true"]||[v boolValue]);}
static BOOL Encode(TLWriter *w,NSDictionary *def,NSDictionary *args,NSUInteger depth){
 if(depth>32||!def||![args isKindOfClass:[NSDictionary class]]||!tl_write_u32(w,[def[@"id"] unsignedIntValue]))return NO;
 NSMutableDictionary *flags=[NSMutableDictionary new];
 for(NSDictionary *f in def[@"params"]){NSArray *o=Optional(f[@"type"]);if(o.count==2){NSArray *b=[o[0] componentsSeparatedByString:@"."];if(Present(args[f[@"name"]],o[1]))flags[b[0]]=@([flags[b[0]] unsignedIntValue]|(1u<<[b[1] intValue]));}}
 for(NSDictionary *f in def[@"params"]){NSString *t=f[@"type"],*n=f[@"name"];id v=args[n];if([t isEqual:@"#"]){if(!tl_write_u32(w,[flags[n] unsignedIntValue]))return NO;continue;}NSArray *o=Optional(t);if(o.count==2){NSArray *b=[o[0] componentsSeparatedByString:@"."];if(!([flags[b[0]] unsignedIntValue]&(1u<<[b[1] intValue])))continue;t=o[1];}if(!Write(w,t,v,depth+1))return NO;}
 return !w->error;
}
static BOOL Write(TLWriter *w,NSString *t,id v,NSUInteger depth){
 if(depth>32||!v||v==[NSNull null])return NO;
 if([t isEqual:@"true"])return [v isKindOfClass:[NSNumber class]]&&[v boolValue];
 if([t isEqual:@"int"]||[t isEqual:@"long"]||[t isEqual:@"Bool"]||[t isEqual:@"double"]){if(![v isKindOfClass:[NSNumber class]])return NO;if([t isEqual:@"int"])return tl_write_u32(w,[v unsignedIntValue]);if([t isEqual:@"long"])return tl_write_u64(w,[v unsignedLongLongValue]);if([t isEqual:@"Bool"])return tl_write_bool(w,[v boolValue]);double d=[v doubleValue];uint64_t bits;memcpy(&bits,&d,8);return tl_write_u64(w,bits);}
 if([t isEqual:@"string"]||[t isEqual:@"bytes"]){NSData *d=[t isEqual:@"string"]&&[v isKindOfClass:[NSString class]]?[v dataUsingEncoding:NSUTF8StringEncoding]:([t isEqual:@"bytes"]&&[v isKindOfClass:[NSData class]]?v:nil);return d&&tl_write_bytes(w,d.bytes,d.length);}
 if([t hasPrefix:@"Vector<"]){if(![v isKindOfClass:[NSArray class]]||[v count]>10000||!tl_write_vector(w,(uint32_t)[v count]))return NO;NSString *e=[t substringWithRange:NSMakeRange(7,t.length-8)];for(id x in v)if(!Write(w,e,x,depth+1))return NO;return YES;}
 if(![v isKindOfClass:[NSDictionary class]])return NO;NSDictionary *def=Constructors()[v[@"_"]?:@""];return [def[@"type"] isEqual:t]&&Encode(w,def,v,depth+1);
}
void TG26RPC(NSString *method,NSDictionary *args,NSString *slot,BOOL mutation,void (^done)(id,NSString *)){
 // Parse the large constructor table and serialize off the UI thread.
 static dispatch_queue_t encoder;static dispatch_once_t once;dispatch_once(&once,^{encoder=dispatch_queue_create("legacy.management.encode",DISPATCH_QUEUE_SERIAL);});
 NSDictionary *snapshot=[args copy];dispatch_async(encoder,^{@autoreleasepool{
    NSDictionary *def=Methods()[method];NSMutableData *data=[NSMutableData dataWithLength:256*1024];TLWriter w;tl_writer_init(&w,data.mutableBytes,data.length);
    if(!Encode(&w,def,snapshot,0)){dispatch_async(dispatch_get_main_queue(),^{if(done)done(nil,@"Invalid Layer 225 request");});return;}data.length=w.offset;TG26RawRPC(data,def[@"type"],slot,mutation,done);
 }});
}
NSDictionary *TG26Peer(NSDictionary *r){NSDictionary *p=r[@"peer"];NSString *k=r[@"peerKey"];if([p[@"min"] boolValue])return nil;if([p[@"self"] boolValue])return Obj(@"inputPeerSelf");if(![p[@"id"] unsignedLongLongValue])return nil;if([k hasPrefix:@"chat:"])return @{@"_":@"inputPeerChat",@"chat_id":p[@"id"]};if(!p[@"access_hash"])return nil;if([k hasPrefix:@"user:"])return @{@"_":@"inputPeerUser",@"user_id":p[@"id"],@"access_hash":p[@"access_hash"]};if([k hasPrefix:@"channel:"])return @{@"_":@"inputPeerChannel",@"channel_id":p[@"id"],@"access_hash":p[@"access_hash"]};return nil;}
static NSDictionary *Row(NSDictionary *p){NSString *k=p[@"_"];if(![@[@"user",@"chat",@"channel"] containsObject:k]||!p[@"id"])return nil;NSString *name=p[@"title"]?:[[NSString stringWithFormat:@"%@ %@",p[@"first_name"]?:@"",p[@"last_name"]?:@""] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];return @{@"peer":p,@"peerKey":[NSString stringWithFormat:@"%@:%@",k,p[@"id"]],@"name":name.length?name:k};}
static NSDictionary *Map(NSDictionary *res){NSMutableDictionary *m=[NSMutableDictionary new];for(NSString *key in @[@"users",@"chats"])for(NSDictionary *p in Arr(res[key])){NSDictionary *r=Row(p);if(r)m[r[@"peerKey"]]=r;}return m;}
static NSDictionary *User(NSDictionary *r){NSDictionary *p=TG26Peer(r);return [p[@"_"] isEqual:@"inputPeerUser"]?@{@"_":@"inputUser",@"user_id":p[@"user_id"],@"access_hash":p[@"access_hash"]}:nil;}
static NSDictionary *Channel(NSDictionary *r){NSDictionary *p=TG26Peer(r);return [p[@"_"] isEqual:@"inputPeerChannel"]?@{@"_":@"inputChannel",@"channel_id":p[@"channel_id"],@"access_hash":p[@"access_hash"]}:nil;}
static BOOL Visible(UIViewController *c,NSString *slot){return c&&c.view.window&&TGCMSlotValid(slot)&&(!c.navigationController||c.navigationController.topViewController==c)&&!c.presentedViewController;}
static void Error(UIViewController *c,NSString *s){if(c.view.window&&!c.presentedViewController)TGCMShowError(c,s);}
static uint64_t Random(void){uint64_t x;arc4random_buf(&x,sizeof(x));return x?:1;}
static void After(UIViewController *c,void (^block)(void)){dispatch_async(dispatch_get_main_queue(),^{if(c.presentedViewController)[c dismissViewControllerAnimated:NO completion:block];else block();});}
static void Ask(UIViewController *c,NSString *title,NSString *message,BOOL danger,void (^yes)(void)){
 if(c.presentedViewController)return;UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Continue" style:danger?UIAlertActionStyleDestructive:UIAlertActionStyleDefault handler:^(UIAlertAction *x){(void)x;After(c,yes);}]];[c presentViewController:a animated:TGThemeMotion() completion:nil];
}
static void Input(UIViewController *c,NSString *title,NSString *value,void (^done)(NSString *)){
    NSString *slot=TGCMCurrentSlot();if(!Visible(c,slot))return;
    if(c.navigationController){TG81Form *f=[TG81Form new];f.kind=TG82GenericInput;f.customTitle=title;f.initialValue=value;f.slot=slot;
        if([title isEqual:@"New phone number"]){f.inputLabel=@"NEW PHONE NUMBER";f.inputPlaceholder=@"+998…";f.inputHint=@"Enter the international number you control.";f.inputAction=@"Next";f.inputMaxLength=16;f.inputRequiresValue=YES;}
        else if([title isEqual:@"Verification code"]){f.inputLabel=@"VERIFICATION CODE";f.inputPlaceholder=@"Code";f.inputAction=@"Verify";f.inputMaxLength=16;f.inputRequiresValue=YES;}
        else if([title hasPrefix:@"Birthday"]||[title hasPrefix:@"Suggest birthday"]){f.inputLabel=@"DATE";f.inputPlaceholder=@"DD-MM or DD-MM-YYYY";f.inputHint=@"Year is optional.";f.inputAction=@"Save";f.inputMaxLength=10;f.inputRequiresValue=YES;}
        else if([title isEqual:@"Contact note"]){f.inputLabel=@"PRIVATE NOTE";f.inputPlaceholder=@"Write a note";f.inputHint=@"Only you can see this note.";f.inputMaxLength=512;}
        else if([title isEqual:@"Report details"]){f.inputLabel=@"DETAILS";f.inputPlaceholder=@"Describe the issue";f.inputMaxLength=1024;f.inputAction=@"Continue";}
        else if([title isEqual:@"Web page URL"]){f.inputLabel=@"WEB ADDRESS";f.inputPlaceholder=@"https://…";f.inputMaxLength=4096;f.inputRequiresValue=YES;f.inputAction=@"Open";}
        else if([title isEqual:@"Sticker pack title"]){f.inputLabel=@"PACK NAME";f.inputPlaceholder=@"Enter pack name";f.inputHint=@"Choose a name for your sticker collection.";f.inputAction=@"Next";f.inputMaxLength=64;f.inputRequiresValue=YES;}
        else if([title isEqual:@"Pack short name"]){f.inputLabel=@"PUBLIC PACK ADDRESS";f.inputPlaceholder=@"pack_name";f.inputHint=@"Letters, numbers and underscores. Availability is checked before creation.";f.inputAction=@"Next";f.inputMaxLength=64;f.inputRequiresValue=YES;}
        else if([title isEqual:@"Sticker emoji"]){f.inputLabel=@"ASSOCIATED EMOJI";f.inputPlaceholder=@"Enter an emoji";f.inputHint=@"Choose the emoji that describes this sticker.";f.inputAction=@"Choose File";f.inputMaxLength=64;f.inputRequiresValue=YES;}
        else if([title isEqual:@"Search public posts"]||[title isEqual:@"Public hashtag"]||[title isEqual:@"Search sent media"]){f.inputLabel=@"SEARCH";f.inputPlaceholder=title;f.inputAction=@"Search";f.inputMaxLength=256;}
__weak UIViewController *w=c;
        f.submit=^(TG81Form *ed,NSString *text,NSString *about,BOOL group){(void)about;(void)group;UIViewController *owner=w;if(!owner||!Visible(ed,slot))return;[ed.navigationController popViewControllerAnimated:NO];dispatch_async(dispatch_get_main_queue(),^{if(Visible(owner,slot)&&done)done(text);});};
        [c.navigationController pushViewController:f animated:TGThemeMotion()];return;}
    // Non-navigation presentation only.
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.text=value;TGThemeField(f);}];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){(void)x;NSString *v=[a.textFields.firstObject text]?:@"";After(c,^{if(TGCMSlotValid(slot)&&done)done(v);});}]];[c presentViewController:a animated:TGThemeMotion() completion:nil];
}
static UIImage *TG27SmallAvatar(NSDictionary *row){
 NSString *name=row[@"name"]?:@"?";NSString *initial=name.length?[name substringWithRange:[name rangeOfComposedCharacterSequenceAtIndex:0]]:@"?";UIImage *source=[TGChatAvatarService cachedAvatarForRow:row]?:TGAvatarImage(initial,row[@"peerKey"]?:name);if(!source)return nil;
 static NSCache *cache;static dispatch_once_t once;dispatch_once(&once,^{cache=[NSCache new];cache.countLimit=160;});UIImage *image=[cache objectForKey:source];if(image)return image;UIGraphicsBeginImageContextWithOptions(CGSizeMake(36,36),NO,0);[source drawInRect:CGRectMake(0,0,36,36)];image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();if(image)[cache setObject:image forKey:source];return image;
}
static UIImage *TG92Artwork(UIImage *source){
    if(!source||source.size.width<=0||source.size.height<=0)return nil;
    static NSCache *cache;static dispatch_once_t once;dispatch_once(&once,^{cache=[NSCache new];cache.countLimit=128;cache.totalCostLimit=4*1024*1024;});
    UIImage *hit=[cache objectForKey:source];if(hit)return hit;CGFloat scale=MIN(44/source.size.width,44/source.size.height);CGSize size=CGSizeMake(source.size.width*scale,source.size.height*scale);
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(46,46),NO,0);[source drawInRect:CGRectMake((46-size.width)/2,(46-size.height)/2,size.width,size.height)];hit=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();if(hit)[cache setObject:hit forKey:source cost:46*46*16+(source.CGImage?CGImageGetBytesPerRow(source.CGImage)*CGImageGetHeight(source.CGImage):0)];return hit;
}
static UIImage *TG81RowIcon(NSString *symbol){
    if(!symbol.length)return nil;static NSCache *icons;static dispatch_once_t once;dispatch_once(&once,^{icons=[NSCache new];icons.countLimit=64;});
    NSString *key=[NSString stringWithFormat:@"%lu:%@",(unsigned long)TGThemeRevision(),symbol];UIImage *image=[icons objectForKey:key];if(image)return image;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(34,34),NO,0);
    [TGThemeColor(@"accent") setFill];[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(1,1,32,32) cornerRadius:9] fill];
    [TG82Icon(symbol,[UIColor whiteColor],22) drawInRect:CGRectMake(6,6,22,22)];
    image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();if(image)[icons setObject:image forKey:key];return image;
}
@interface TG26List:UITableViewController <UISearchBarDelegate,UIDocumentPickerDelegate>
@property(nonatomic,strong) UISearchBar *peerSearch;
@property(nonatomic,copy) void (^tg91FilePicked)(NSURL *);
@property(nonatomic,strong) NSMutableDictionary *tg92PackPhotos;
@property(nonatomic,strong) NSMutableSet *tg92PackAttempted;
@property(nonatomic) BOOL tg92PackBusy;
@property(nonatomic) BOOL tg92SearchAll;
- (void)tg92SchedulePackCovers;

@property(nonatomic,strong) NSArray *filteredItems;
- (void)tg27ReloadItems;
- (void)tg27EnablePeerSearch;
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,strong) NSMutableArray *items;
@property(nonatomic) BOOL busy,appeared;
@property(nonatomic,copy) void (^pending)(void);
@property(nonatomic,copy) void (^refreshOnReturn)(void);
@property(nonatomic) BOOL needsRefresh;
@property(nonatomic) BOOL tg81Inline;
@property(nonatomic,copy) void (^tg81Action)(void);
- (void)tg81Status:(NSString *)message working:(BOOL)working error:(BOOL)error;
- (void)tg81Commit;
- (void)tg81Toggle:(UISwitch *)control;

@end
@implementation TG26List
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentAtURL:(NSURL *)url{
    (void)controller;void (^picked)(NSURL *)=self.tg91FilePicked;self.tg91FilePicked=nil;if(!picked||!url)return;
    __weak TG26List *weak=self;After(self,^{if(Visible(weak,weak.slot))picked(url);});
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller{(void)controller;self.tg91FilePicked=nil;}
- (void)viewDidLoad{[super viewDidLoad];TGThemeTable(self.tableView);TGThemeApplyChrome(self);self.tableView.rowHeight=54;self.tableView.tableFooterView=[UIView new];}
- (void)tg81Toggle:(UISwitch *)control{NSArray *rows=[self tg27VisibleItems];if(control.tag<0||(NSUInteger)control.tag>=rows.count)return;NSDictionary *r=rows[control.tag];BOOL old=[r[@"toggle"] boolValue];[control setOn:old animated:NO];if(self.busy||!Visible(self,self.slot))return;void (^run)(void)=r[@"run"];if(run)run();}
- (void)tg81Commit{if(!self.busy&&Visible(self,self.slot)&&self.tg81Action)self.tg81Action();}
- (void)tg81Status:(NSString *)message working:(BOOL)working error:(BOOL)error{
    if(!self.tg81Inline)return;
    if(!message.length){self.tableView.tableFooterView=[UIView new];return;}
    CGFloat width=MAX(160,self.tableView.bounds.size.width); UIView *footer=[[UIView alloc]initWithFrame:CGRectMake(0,0,width,80)];
    UILabel *label=[[UILabel alloc]initWithFrame:CGRectMake(working?44:16,12,width-(working?60:32),56)];label.autoresizingMask=UIViewAutoresizingFlexibleWidth;label.numberOfLines=0;label.font=[UIFont systemFontOfSize:14];label.textColor=TGThemeColor(error?@"danger":@"secondary");label.text=message;[label sizeToFit];[footer addSubview:label];
    if(working){UIActivityIndicatorView *spin=[[UIActivityIndicatorView alloc]initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];spin.color=TGThemeColor(@"secondary");spin.frame=CGRectMake(16,12,20,20);[spin startAnimating];[footer addSubview:spin];}
    CGRect frame=footer.frame;frame.size.height=MAX(52,CGRectGetMaxY(label.frame)+16);footer.frame=frame;self.tableView.tableFooterView=footer;
}
- (void)tgApplyAppearance{TGThemeTable(self.tableView);TGThemeApplyChrome(self);[self.tableView reloadData];}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];[self tgApplyAppearance];}

- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];self.appeared=YES;void (^pending)(void)=self.pending;self.pending=nil;if(pending)pending();else if(self.needsRefresh&&self.refreshOnReturn){self.needsRefresh=NO;self.refreshOnReturn();}[self tg92SchedulePackCovers];}
- (void)viewWillDisappear:(BOOL)animated{self.appeared=NO;[super viewWillDisappear:animated];}
- (NSArray *)tg27VisibleItems{return self.peerSearch?(self.filteredItems?:@[]):self.items;}
- (void)tg27EnablePeerSearch{self.peerSearch=[[UISearchBar alloc]initWithFrame:CGRectMake(0,0,self.tableView.bounds.size.width,52)];self.peerSearch.placeholder=self.tg92SearchAll?@"Search packs":@"Search chats";self.peerSearch.delegate=self;self.peerSearch.autocapitalizationType=UITextAutocapitalizationTypeNone;TGThemeSearch(self.peerSearch);self.tableView.tableHeaderView=self.peerSearch;[self tg27ReloadItems];}
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text{(void)bar;(void)text;[self tg27ReloadItems];}
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar{[bar resignFirstResponder];}
- (void)tg27ReloadItems{if(self.peerSearch){NSString *q=[self.peerSearch.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];NSMutableArray *a=[NSMutableArray new];for(NSDictionary *r in self.items){NSDictionary *peer=r[@"peerRow"];NSString *name=r[@"title"]?:@"",*username=peer[@"peer"][@"username"]?:@"";if((!peer&&!self.tg92SearchAll)||!q.length||[name rangeOfString:q options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound||[username rangeOfString:q options:NSCaseInsensitiveSearch].location!=NSNotFound||[r[@"detail"] rangeOfString:q options:NSCaseInsensitiveSearch].location!=NSNotFound)[a addObject:r];}self.filteredItems=a;}[self.tableView reloadData];}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{(void)t;(void)s;return TGCMSlotValid(self.slot)?[self tg27VisibleItems].count:0;}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{UITableViewCell *c=[t dequeueReusableCellWithIdentifier:@"manage"];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"manage"];TGThemeCell(c);NSDictionary *r=[self tg27VisibleItems][p.row];c.textLabel.text=r[@"title"];c.detailTextLabel.text=r[@"detail"];c.imageView.image=nil;c.accessoryView=nil;c.imageView.layer.cornerRadius=0;c.imageView.contentMode=UIViewContentModeScaleAspectFit;c.selectionStyle=r[@"run"]?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;c.accessibilityHint=nil;NSDictionary *peer=r[@"peerRow"];if(peer){c.imageView.image=TG27SmallAvatar(peer);c.imageView.layer.cornerRadius=18;c.imageView.clipsToBounds=YES;c.accessoryType=[r[@"detail"] isEqual:@"Selected"]?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;}else {c.accessoryType=r[@"run"]?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;if(r[@"symbol"])c.imageView.image=TG81RowIcon(r[@"symbol"]);if([r[@"danger"] boolValue])c.textLabel.textColor=TGThemeColor(@"danger");}
    if(r[@"toggle"]){UISwitch *sw=[UISwitch new];sw.on=[r[@"toggle"] boolValue];sw.onTintColor=TGThemeColor(@"accent");sw.tag=p.row;sw.accessibilityLabel=r[@"title"];[sw addTarget:self action:@selector(tg81Toggle:) forControlEvents:UIControlEventValueChanged];c.accessoryType=UITableViewCellAccessoryNone;c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}
    if([r[@"checked"] boolValue])c.accessoryType=UITableViewCellAccessoryCheckmark;
    NSDictionary *pack=r[@"tg92Pack"],*photo=r[@"tg92Photo"];
    if(pack){NSString *key=[pack[@"id"] description]?:pack[@"short_name"];photo=self.tg92PackPhotos[key]?:photo;}
    if(pack||photo||r[@"tg92Sticker"]){c.imageView.image=TG92Artwork(TG81RowIcon(@"sticker"));c.imageView.contentMode=UIViewContentModeScaleAspectFit;c.accessoryType=r[@"run"]?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;
        UIImage *image=photo?(TGPhotoCached(photo,NO)?:TGPhotoPickerPlaceholder(photo)):nil;if(image)c.imageView.image=TG92Artwork(image);
    }
    if(peer&&!r[@"toggle"]&&![r[@"detail"] isEqual:@"Selected"]&&[r[@"tg92PeerLink"] boolValue])c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    if(r[@"tg99Reaction"]){UIImageView *preview=TG69NewReactionPreview(r[@"tg99Reaction"]);preview.tag=53199;c.accessoryView=preview;c.accessoryType=UITableViewCellAccessoryNone;}
    return c;}
- (void)tg92LoadPhoto:(NSDictionary *)photo cell:(UITableViewCell *)cell row:(NSDictionary *)row {
    if(!photo||!cell||!TGCMSlotValid(self.slot))return;__weak TG26List *w=self;__weak UITableViewCell *wc=cell;
    void (^apply)(UIImage *,NSString *)=^(UIImage *image,NSString *error){(void)error;TG26List *owner=w;UITableViewCell *target=wc;if(!image||!target||!Visible(owner,owner.slot))return;NSIndexPath *p=[owner.tableView indexPathForCell:target];NSArray *rows=[owner tg27VisibleItems];if(p&&p.row<rows.count&&rows[p.row]==row){target.imageView.image=TG92Artwork(image);[target setNeedsLayout];}};
    TGPhotoFetch(photo,NO,apply);
}
- (void)tableView:(UITableView *)t willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)p{
    NSArray *rows=[self tg27VisibleItems];if(p.row>=rows.count)return;NSDictionary *row=rows[p.row],*pack=row[@"tg92Pack"],*photo=row[@"tg92Photo"];
    if(pack){NSString *key=[pack[@"id"] description]?:pack[@"short_name"];photo=self.tg92PackPhotos[key]?:photo;}
    [self tg92LoadPhoto:photo cell:cell row:row];
    if([row[@"tg92PeerLink"] boolValue]){NSDictionary *peer=row[@"peerRow"];if(peer&&![TGChatAvatarService cachedAvatarForRow:peer]){
        __weak TG26List *w=self;__weak UITableViewCell *wc=cell;[TGChatAvatarService fetchAvatarForRow:peer completion:^(UIImage *image){TG26List *owner=w;UITableViewCell *target=wc;if(!image||!target||!Visible(owner,owner.slot))return;NSIndexPath *idx=[owner.tableView indexPathForCell:target];NSArray *a=[owner tg27VisibleItems];if(idx&&idx.row<a.count&&a[idx.row]==row){target.imageView.image=TG27SmallAvatar(peer);[target setNeedsLayout];}}];
    }}
    if(pack){__weak TG26List *w=self;dispatch_async(dispatch_get_main_queue(),^{[w tg92SchedulePackCovers];});}
}
- (void)tg92SchedulePackCovers{
    if(self.tg92PackBusy||!self.appeared||!Visible(self,self.slot))return;
    if(!self.tg92PackPhotos)self.tg92PackPhotos=[NSMutableDictionary new];if(!self.tg92PackAttempted)self.tg92PackAttempted=[NSMutableSet new];
    NSArray *rows=[self tg27VisibleItems];for(NSIndexPath *p in self.tableView.indexPathsForVisibleRows){
        if(p.row>=rows.count)continue;NSDictionary *row=rows[p.row],*pack=row[@"tg92Pack"];if(!pack)continue;
        NSString *key=[pack[@"id"] description]?:pack[@"short_name"];if(!key.length||[row[@"tg92Photo"][@"file_reference"] length]||self.tg92PackPhotos[key]||[self.tg92PackAttempted containsObject:key]||self.tg92PackAttempted.count>=256)continue;
        NSDictionary *input=pack[@"access_hash"]&&pack[@"id"]?@{@"_":@"inputStickerSetID",@"id":pack[@"id"],@"access_hash":pack[@"access_hash"]}:nil;if(!input)continue;
        [self.tg92PackAttempted addObject:key];self.tg92PackBusy=YES;__weak TG26List *w=self;
        TG26RPC(@"messages.getStickerSet",@{@"stickerset":input,@"hash":@0},self.slot,NO,^(NSDictionary *v,NSString *error){TG26List *c=w;if(!c)return;c.tg92PackBusy=NO;if(!Visible(c,c.slot))return;
            if(!error){for(NSDictionary *doc in Arr(v[@"documents"])){NSDictionary *photo=TG92StickerPreviewPhoto(doc,v[@"set"]?:pack);if(!photo)continue;c.tg92PackPhotos[key]=photo;for(NSIndexPath *idx in c.tableView.indexPathsForVisibleRows){NSArray *visible=[c tg27VisibleItems];if(idx.row<visible.count&&visible[idx.row]==row)[c tg92LoadPhoto:photo cell:[c.tableView cellForRowAtIndexPath:idx] row:row];}break;}}
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,250*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[w tg92SchedulePackCovers];});
        });break;
    }
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{[t deselectRowAtIndexPath:p animated:YES];if(self.busy||!Visible(self,self.slot))return;NSArray *visible=[self tg27VisibleItems];if(p.row>=visible.count)return;void (^run)(void)=visible[p.row][@"run"];if(run)run();}
@end
static TG26List *List(UIViewController *owner,NSString *title,NSString *slot){if(!Visible(owner,slot)||!owner.navigationController)return nil;TG26List *c=[[TG26List alloc]initWithStyle:UITableViewStyleGrouped];c.title=title;c.slot=slot;c.items=[NSMutableArray new];[owner.navigationController pushViewController:c animated:TGThemeMotion()];return c;}
static void Add(TG26List *c,NSString *title,NSString *detail,void (^run)(void)){NSMutableDictionary *r=[@{@"title":title?:@"", @"detail":detail?:@""} mutableCopy];if(run)r[@"run"]=[run copy];[c.items addObject:r];}
static void TG92Attach(TG26List *c,NSString *key,id value){if(!c.items.count||!value)return;NSMutableDictionary *r=[c.items.lastObject mutableCopy];r[key]=value;c.items[c.items.count-1]=r;}
static void TG92PackRow(TG26List *c,NSDictionary *pack){
    TG92Attach(c,@"tg92Pack",pack);TG92Attach(c,@"tg92Photo",TG92StickerPackPreviewPhoto(pack));
}
static void TG81Add(TG26List *c,NSString *symbol,NSString *title,NSString *detail,BOOL danger,void (^run)(void)){if(!c)return;Add(c,title,detail,run);NSMutableDictionary *row=[c.items.lastObject mutableCopy];if(symbol)row[@"symbol"]=symbol;if(danger)row[@"danger"]=@YES;c.items[c.items.count-1]=row;}
static void TG81Mark(TG26List *c){c.tg81Inline=YES;c.tableView.rowHeight=62;}
static void TG81SetDetail(TG26List *c,NSString *title,NSString *text){for(NSUInteger i=0;i<c.items.count;i++){if([c.items[i][@"title"] isEqual:title]){NSMutableDictionary *r=[c.items[i] mutableCopy];r[@"detail"]=text?:@"";c.items[i]=r;[c tg27ReloadItems];return;}}}
static void Reload(TG26List *c){if(c.isViewLoaded)[c tg27ReloadItems];}
static void Call(TG26List *c,NSString *method,NSDictionary *args,BOOL mutation,void (^done)(id)){
 if(!c||!TGCMSlotValid(c.slot)||c.busy)return;if(!c.appeared&&c.navigationController.topViewController==c){__weak TG26List *pendingOwner=c;c.pending=^{Call(pendingOwner,method,args,mutation,done);};return;}if(!Visible(c,c.slot))return;c.busy=YES;[c tg81Status:mutation?@"Saving…":@"Loading…" working:YES error:NO];__weak TG26List *weak=c;TG26RPC(method,args,c.slot,mutation,^(id result,NSString *err){TG26List *s=weak;s.busy=NO;if(!Visible(s,s.slot))return;[s tg81Status:nil working:NO error:NO];if(err){if(s.tg81Inline)[s tg81Status:err working:NO error:YES];else Error(s,err);return;}if(done)done(result);});
}
static void TG28RefreshAfterMutation(TG26List *c){
    // Go back to the closest server-backed list, not stale action snapshots.
    if(c.refreshOnReturn){c.refreshOnReturn();return;}
    UINavigationController *nav=c.navigationController;
    for(UIViewController *v in [nav.viewControllers reverseObjectEnumerator]){
        if(![v isKindOfClass:[TG26List class]]||v==c)continue;
        TG26List *list=(TG26List *)v;if(!list.refreshOnReturn)continue;list.needsRefresh=YES;[nav popToViewController:list animated:TGThemeMotion()];return;
    }
    Error(c,@"Saved. Reopen this screen to refresh server state.");
}
static void Mut(TG26List *c,NSString *method,NSDictionary *args,void (^refresh)(void)){Call(c,method,args,YES,^(id x){(void)x;if(refresh)refresh();else TG28RefreshAfterMutation(c);});}
static void Rights(UIViewController *owner,NSString *slot,NSString *title,NSDictionary *initial,NSArray *keys,void (^save)(TG26List *,NSDictionary *)){
 TG26List *c=List(owner,title,slot);if(!c)return;NSMutableDictionary *r=[initial mutableCopy];__weak TG26List *weak=c;
 for(NSString *key in keys){NSUInteger idx=c.items.count;Add(c,[[key stringByReplacingOccurrencesOfString:@"_" withString:@" "] capitalizedString],[r[key] boolValue]?@"On":@"Off",^{TG26List *s=weak;r[key]=@(![r[key] boolValue]);NSMutableDictionary *item=[s.items[idx] mutableCopy];item[@"detail"]=[r[key] boolValue]?@"On":@"Off";s.items[idx]=item;Reload(s);});}Add(c,@"Save changes",nil,^{TG26List *s=weak;if(s)save(s,[r copy]);});Reload(c);
}
static NSArray *AdminKeys(void){return @[@"change_info",@"post_messages",@"edit_messages",@"delete_messages",@"ban_users",@"invite_users",@"pin_messages",@"add_admins",@"anonymous",@"manage_call",@"manage_topics",@"post_stories",@"edit_stories",@"delete_stories",@"manage_direct_messages",@"manage_ranks"];}
static NSArray *BanKeys(void){return @[@"view_messages",@"send_messages",@"send_media",@"send_stickers",@"send_gifs",@"send_games",@"send_inline",@"embed_links",@"send_polls",@"change_info",@"invite_users",@"pin_messages",@"manage_topics",@"send_photos",@"send_videos",@"send_roundvideos",@"send_audios",@"send_voices",@"send_docs",@"send_plain",@"edit_rank",@"send_reactions"];}
static void TG88MemberTools(TG26List *,NSDictionary *,NSDictionary *,NSDictionary *);
static void TG88GroupTools(TG26List *,NSDictionary *);
static void TG88ForumSwitch(TG26List *,NSDictionary *);
static void TG88SecurityTools(TG26List *,NSDictionary *);
static void MemberActions(UIViewController *owner,NSDictionary *group,NSDictionary *member,NSDictionary *rec,NSString *slot){
 NSDictionary *u=User(member),*p=TG26Peer(member),*ch=Channel(group);if(!u||!p||[rec[@"_"] hasSuffix:@"Creator"]||[member[@"peer"][@"self"] boolValue])return;
 TG26List *c=List(owner,member[@"name"],slot);if(!c)return;__weak TG26List *weak=c;NSDictionary *g=group[@"peer"];BOOL creator=[g[@"creator"] boolValue],admin=[rec[@"_"] hasSuffix:@"Admin"];TG88MemberTools(c,group,member,rec);
 if(ch){TG81Mark(c);TG81Add(c,@"info",@"Membership details",@"Tap to load",NO,^{Call(weak,@"channels.getParticipant",@{@"channel":ch,@"participant":p},NO,^(NSDictionary *v){NSString *role=v[@"participant"][@"_"];TG81SetDetail(weak,@"Membership details",[role hasSuffix:@"Creator"]?@"Owner":[role hasSuffix:@"Admin"]?@"Administrator":[role hasSuffix:@"Banned"]?@"Restricted":[role hasSuffix:@"Left"]?@"Left":@"Participant");});});}
 if(creator||[g[@"admin_rights"][@"add_admins"] boolValue]){
 Add(c,admin?@"Edit administrator":@"Promote administrator",nil,^{TG26List *s=weak;if(!ch){Ask(s,@"Promote administrator?",nil,NO,^{Mut(s,@"messages.editChatAdmin",@{@"chat_id":g[@"id"],@"user_id":u,@"is_admin":@YES},nil);});return;}
 Rights(s,slot,@"Administrator rights",rec[@"admin_rights"]?:Obj(@"chatAdminRights"),AdminKeys(),^(TG26List *ed,NSDictionary *r){Mut(ed,@"channels.editAdmin",@{@"channel":ch,@"user_id":u,@"admin_rights":r,@"rank":rec[@"rank"]?:@""},nil);});});
 if(admin)Add(c,@"Remove administrator",nil,^{TG26List *s=weak;Ask(s,@"Remove administrator?",nil,YES,^{if(ch)Mut(s,@"channels.editAdmin",@{@"channel":ch,@"user_id":u,@"admin_rights":Obj(@"chatAdminRights"),@"rank":@""},nil);else Mut(s,@"messages.editChatAdmin",@{@"chat_id":g[@"id"],@"user_id":u,@"is_admin":@NO},nil);});});
 }
 if(ch&&!admin&&(creator||[g[@"admin_rights"][@"ban_users"] boolValue])){
 Add(c,@"Restrict permissions",@"On means forbidden",^{TG26List *s=weak;Rights(s,slot,@"Forbidden actions",rec[@"banned_rights"]?:@{@"_":@"chatBannedRights",@"until_date":@0},BanKeys(),^(TG26List *ed,NSDictionary *r){Mut(ed,@"channels.editBanned",@{@"channel":ch,@"participant":p,@"banned_rights":r},nil);});});
 Add(c,@"Ban member",nil,^{TG26List *s=weak;Ask(s,@"Ban this member?",nil,YES,^{Mut(s,@"channels.editBanned",@{@"channel":ch,@"participant":p,@"banned_rights":@{@"_":@"chatBannedRights",@"view_messages":@YES,@"until_date":@0}},nil);});});
 Add(c,@"Remove restrictions / unban",nil,^{TG26List *s=weak;Ask(s,@"Remove all restrictions?",nil,NO,^{Mut(s,@"channels.editBanned",@{@"channel":ch,@"participant":p,@"banned_rights":@{@"_":@"chatBannedRights",@"until_date":@0}},nil);});});
 }Reload(c);
}
static void MemberPage(TG26List *c,NSDictionary *group,NSDictionary *filter,NSUInteger offset){
 NSDictionary *ch=Channel(group);NSString *slot=c.slot;__weak TG26List *weak=c;
 Call(c,ch?@"channels.getParticipants":@"messages.getFullChat",ch?@{@"channel":ch,@"filter":filter,@"offset":@(offset),@"limit":@100,@"hash":@0}:@{@"chat_id":group[@"peer"][@"id"]},NO,^(NSDictionary *result){
 TG26List *s=weak;if(!s)return;if(!offset)[s.items removeAllObjects];else if(s.items.count)[s.items removeLastObject];NSDictionary *map=Map(result);NSArray *records=Arr(ch?result[@"participants"]:result[@"full_chat"][@"participants"][@"participants"]);
 for(NSDictionary *rec in records){NSString *key=rec[@"user_id"]?[NSString stringWithFormat:@"user:%@",rec[@"user_id"]]:TGAdvancedPeerKey(rec[@"peer"]);NSDictionary *r=key?map[key]:nil;if(!r||!User(r))continue;NSString *role=[rec[@"_"] hasSuffix:@"Admin"]?@"Administrator":([rec[@"_"] hasSuffix:@"Creator"]?@"Owner":([rec[@"_"] hasSuffix:@"Banned"]?@"Restricted":@"Member"));Add(s,r[@"name"],role,^{MemberActions(weak,group,r,rec,slot);});}
 if(ch&&records.count==100&&offset+records.count<[result[@"count"] unsignedIntegerValue]&&offset<10000)Add(s,@"Load more",nil,^{MemberPage(weak,group,filter,offset+records.count);});Reload(s);
 });
}
static void Members(UIViewController *c,NSDictionary *group,NSDictionary *filter,NSString *title,NSString *slot){TG26List *list=List(c,title,slot);if(list){__weak TG26List *weak=list;list.refreshOnReturn=^{MemberPage(weak,group,filter,0);};MemberPage(list,group,filter,0);}}
static void TG99ChatReactionPolicy(TG26List *,NSDictionary *);
static void TG99ReactionActions(TG26List *,NSDictionary *,NSDictionary *,uint32_t);
static void TG99ReactionNotifications(TG26List *);
static void TG99InviteArchive(TG26List *,NSDictionary *,NSDictionary *,BOOL);
static void TG99AdminInvites(TG26List *,NSDictionary *);
static void TG99GroupJoinPolicy(TG26List *,NSDictionary *);
static void TG99UnreadPolls(TG26List *,NSDictionary *,NSNumber *);
static void TG99ContactPeerTools(TG26List *,NSDictionary *);
static void InviteOptions(TG26List *owner,NSDictionary *peer,NSDictionary *invite){
 NSString *link=invite[@"link"];if(!link.length)return;TG26List *c=List(owner,@"Invite link",owner.slot);if(!c)return;__weak TG26List *weak=c;
 Add(c,@"Copy link",link,^{[UIPasteboard generalPasteboard].string=link;});Add(c,@"Edit title",invite[@"title"],^{TG26List *s=weak;Input(s,@"Link title",invite[@"title"],^(NSString *v){Mut(s,@"messages.editExportedChatInvite",@{@"peer":peer,@"link":link,@"title":v},nil);});});
 Add(c,@"Set usage limit",@"0 = unlimited",^{TG26List *s=weak;Input(s,@"Usage limit",@"0",^(NSString *v){if(!v.length||[v rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location!=NSNotFound||v.longLongValue<0||v.longLongValue>100000){Error(s,@"Invalid limit");return;}Mut(s,@"messages.editExportedChatInvite",@{@"peer":peer,@"link":link,@"usage_limit":@([v intValue])},nil);});});
 Add(c,@"Set expiry",@"Hours from now; 0 = unlimited",^{TG26List *s=weak;Input(s,@"Hours",@"24",^(NSString *v){NSInteger h=v.integerValue;if(!v.length||[v rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location!=NSNotFound||h<0||h>8760){Error(s,@"Invalid expiry");return;}Mut(s,@"messages.editExportedChatInvite",@{@"peer":peer,@"link":link,@"expire_date":@(h?((uint32_t)[[NSDate date] timeIntervalSince1970]+h*3600):0)},nil);});});
 Add(c,@"Toggle approval requirement",nil,^{TG26List *s=weak;Mut(s,@"messages.editExportedChatInvite",@{@"peer":peer,@"link":link,@"request_needed":@(![invite[@"request_needed"] boolValue])},nil);});
 Add(c,@"Revoke link",nil,^{TG26List *s=weak;Ask(s,@"Revoke invite link?",@"Anyone using this link will no longer be able to join.",YES,^{Mut(s,@"messages.editExportedChatInvite",@{@"peer":peer,@"link":link,@"revoked":@YES},^{TG28RefreshAfterMutation(s);});});});Reload(c);
}
static void Invites(TG26List *c,NSDictionary *peer){
 __weak TG26List *weak=c;c.refreshOnReturn=^{Invites(weak,peer);};Call(c,@"messages.getExportedChatInvites",@{@"peer":peer,@"admin_id":Obj(@"inputUserSelf"),@"limit":@100},NO,^(NSDictionary *v){
 TG26List *s=weak;[s.items removeAllObjects];
 TG81Mark(s);TG81Add(s,@"link",@"Create invite link",@"Generate a new link",NO,^{TG26List *ed=weak;Call(ed,@"messages.exportChatInvite",@{@"peer":peer},YES,^(NSDictionary *invite){if([invite[@"link"] length])InviteOptions(ed,peer,invite);else [ed tg81Status:@"Invite link unavailable." working:NO error:YES];});});
 Add(s,@"Revoked links",nil,^{TG26List *d=List(weak,@"Revoked links",weak.slot);TG81Mark(d);TG99InviteArchive(d,peer,Obj(@"inputUserSelf"),YES);});
 Add(s,@"Invite administrators",nil,^{TG26List *d=List(weak,@"Invite administrators",weak.slot);TG81Mark(d);TG99AdminInvites(d,peer);});
 Add(s,@"Refresh",nil,^{Invites(weak,peer);});for(NSDictionary *i in Arr(v[@"invites"]))if(i[@"link"])Add(s,i[@"title"]?:@"Invite link",i[@"link"],^{InviteOptions(weak,peer,i);});Reload(s);
 });
}
static void TG28JoinRequests(TG26List *s,NSDictionary *peer,NSString *slot){
 __weak TG26List *ws=s;s.refreshOnReturn=^{TG28JoinRequests(ws,peer,slot);};
 Call(s,@"messages.getChatInviteImporters",@{@"peer":peer,@"requested":@YES,@"offset_date":@0,@"offset_user":Obj(@"inputUserEmpty"),@"limit":@100},NO,^(NSDictionary *v){
    TG26List *list=ws;if(!list)return;[list.items removeAllObjects];NSDictionary *map=Map(v);
    for(NSDictionary *i in Arr(v[@"importers"])){NSDictionary *r=map[[NSString stringWithFormat:@"user:%@",i[@"user_id"]]];NSDictionary *u=User(r);if(!u)continue;
        Add(list,r[@"name"],@"Review request",^{TG26List *ed=List(ws,r[@"name"],slot);__weak TG26List *we=ed;
          Add(ed,@"Approve",nil,^{Mut(we,@"messages.hideChatJoinRequest",@{@"peer":peer,@"user_id":u,@"approved":@YES},nil);});
          Add(ed,@"Decline",nil,^{TG26List *x=we;Ask(x,@"Decline request?",nil,YES,^{Mut(x,@"messages.hideChatJoinRequest",@{@"peer":peer,@"user_id":u},nil);});});Reload(ed);
        });}
    if([v[@"count"] intValue]>0){
        for(NSNumber *approved in @[@YES,@NO]){
            NSString *title=approved.boolValue?@"Approve all requests":@"Decline all requests";
            TG81Add(list,approved.boolValue?@"group":@"delete",title,nil,!approved.boolValue,^{Ask(ws,title,@"Applies to all pending requests in this chat.",!approved.boolValue,^{Mut(ws,@"messages.hideAllChatJoinRequests",@{@"peer":peer,@"approved":approved},^{TG28JoinRequests(ws,peer,slot);});});});
        }
    }
    if(!list.items.count)Add(list,@"No pending requests",nil,nil);Reload(list);
 });
}
static void TG80GroupTools(TG26List *c,NSDictionary *group);
void TG26Administration(UIViewController *owner,NSDictionary *group,NSString *slot){
 NSDictionary *peer=TG26Peer(group),*g=group[@"peer"];if(!peer)return;TG26List *c=List(owner,@"Administration",slot);if(!c)return;TG81Mark(c);__weak TG26List *weak=c;BOOL ch=Channel(group)!=nil,creator=[g[@"creator"] boolValue];
 Add(c,@"Participants",nil,^{Members(weak,group,Obj(@"channelParticipantsRecent"),@"Participants",slot);});
 if(ch){Add(c,@"Administrators",nil,^{Members(weak,group,Obj(@"channelParticipantsAdmins"),@"Administrators",slot);});Add(c,@"Search participants",nil,^{TG26List *s=weak;Input(s,@"Search members",@"",^(NSString *q){Members(s,group,@{@"_":@"channelParticipantsSearch",@"q":q},@"Search results",slot);});});if(creator||[g[@"admin_rights"][@"ban_users"] boolValue]){Add(c,@"Restricted users",nil,^{Members(weak,group,@{@"_":@"channelParticipantsBanned",@"q":@""},@"Restricted",slot);});Add(c,@"Banned users",nil,^{Members(weak,group,@{@"_":@"channelParticipantsKicked",@"q":@""},@"Banned",slot);});}}
 if(creator||[g[@"admin_rights"][@"ban_users"] boolValue])Add(c,@"Default permissions",@"On means forbidden",^{TG26List *s=weak;NSDictionary *rights=g[@"default_banned_rights"]?:@{@"_":@"chatBannedRights",@"until_date":@0};NSMutableArray *keys=[BanKeys() mutableCopy];[keys removeObject:@"view_messages"];Rights(s,slot,@"Forbidden actions",rights,keys,^(TG26List *ed,NSDictionary *r){Mut(ed,@"messages.editChatDefaultBannedRights",@{@"peer":peer,@"banned_rights":r},nil);});});
 if(creator||[g[@"admin_rights"][@"invite_users"] boolValue]){
 Add(c,@"Invite links",nil,^{TG26List *s=List(weak,@"Invite links",slot);if(s)Invites(s,peer);});
 Add(c,@"Join requests",nil,^{TG26List *s=List(weak,@"Join requests",slot);if(!s)return;TG28JoinRequests(s,peer,slot);});
 }if(creator||[g[@"admin_rights"][@"change_info"] boolValue])Add(c,@"Allowed reactions",nil,^{TG26List *d=List(weak,@"Allowed reactions",slot);TG81Mark(d);TG99ChatReactionPolicy(d,group);});if(ch&&[g[@"megagroup"] boolValue]&&(creator||[g[@"admin_rights"][@"invite_users"] boolValue]))Add(c,@"Joining policy",nil,^{TG26List *d=List(weak,@"Joining policy",slot);TG81Mark(d);TG99GroupJoinPolicy(d,group);});TG80GroupTools(c,group);TG88GroupTools(c,group);Reload(c);
}
static void Finish(TG26List *c,void (^refresh)(void)){if(c.navigationController.topViewController==c)[c.navigationController popViewControllerAnimated:TGThemeMotion()];if(refresh)refresh();}
static void DeleteTopic(TG26List *c,NSDictionary *args,NSUInteger attempt,void (^refresh)(void)){
 Call(c,@"messages.deleteTopicHistory",args,YES,^(NSDictionary *v){if([v[@"offset"] unsignedIntValue]&&attempt<30){DeleteTopic(c,args,attempt+1,refresh);return;}if([v[@"offset"] unsignedIntValue])Error(c,@"Partial deletion; refresh and continue.");else Finish(c,refresh);});
}
void TG26Topics(UIViewController *owner,NSDictionary *group,NSDictionary *topic,NSArray *topics,NSString *slot,void (^refresh)(void)){
 NSDictionary *p=TG26Peer(group);if(!p)return;TG26List *c=List(owner,topic?topic[@"title"]:@"Topics",slot);if(!c)return;__weak TG26List *weak=c;
 if(!topic){TG88ForumSwitch(c,group);Add(c,@"New topic",nil,^{TG26List *s=weak;Input(s,@"Topic name",@"",^(NSString *v){if(!v.length||v.length>128){Error(s,@"Enter a topic name");return;}Mut(s,@"messages.createForumTopic",@{@"peer":p,@"title":v,@"random_id":@(Random())},^{Finish(s,refresh);});});});}
 else{NSNumber *tid=topic[@"id"];if(!tid)return;
 Add(c,@"Rename topic",nil,^{TG26List *s=weak;Input(s,@"Topic name",topic[@"title"],^(NSString *v){if(!v.length||v.length>128){Error(s,@"Invalid title");return;}Mut(s,@"messages.editForumTopic",@{@"peer":p,@"topic_id":tid,@"title":v},^{Finish(s,refresh);});});});
 Add(c,[topic[@"closed"] boolValue]?@"Reopen topic":@"Close topic",nil,^{TG26List *s=weak;Mut(s,@"messages.editForumTopic",@{@"peer":p,@"topic_id":tid,@"closed":@(![topic[@"closed"] boolValue])},^{Finish(s,refresh);});});
 Add(c,[topic[@"pinned"] boolValue]?@"Unpin topic":@"Pin topic",nil,^{TG26List *s=weak;Mut(s,@"messages.updatePinnedForumTopic",@{@"peer":p,@"topic_id":tid,@"pinned":@(![topic[@"pinned"] boolValue])},^{Finish(s,refresh);});});
 if([topic[@"pinned"] boolValue]&&topics.count){NSMutableArray *order=[NSMutableArray arrayWithObject:tid];for(NSDictionary *t in topics)if([t[@"pinned"] boolValue]&&![t[@"id"] isEqual:tid])[order addObject:t[@"id"]];Add(c,@"Move pin to top",nil,^{TG26List *s=weak;Mut(s,@"messages.reorderPinnedForumTopics",@{@"peer":p,@"order":order},^{Finish(s,refresh);});});}
 if([tid intValue]==1)Add(c,[topic[@"hidden"] boolValue]?@"Show General":@"Hide General",nil,^{TG26List *s=weak;Mut(s,@"messages.editForumTopic",@{@"peer":p,@"topic_id":tid,@"hidden":@(![topic[@"hidden"] boolValue])},^{Finish(s,refresh);});});
 else Add(c,@"Delete topic",nil,^{TG26List *s=weak;Ask(s,@"Delete topic and its messages?",@"This cannot be undone.",YES,^{DeleteTopic(s,@{@"peer":p,@"top_msg_id":tid},0,refresh);});});
 }Reload(c);
}
static NSDictionary *Chatlist(NSDictionary *f){return @{@"_":@"inputChatlistDialogFilter",@"filter_id":f[@"id"]};}
static NSString *Slug(NSString *url){NSURL *u=[NSURL URLWithString:url];NSArray *p=u.pathComponents;return p.count==3&&[p[1] isEqual:@"addlist"]?p[2]:nil;}
static NSArray *ResultPeers(NSDictionary *result,NSArray *peers){NSDictionary *map=Map(result);NSMutableArray *out=[NSMutableArray new];for(NSDictionary *p in peers){NSString *k=TGAdvancedPeerKey(p);NSDictionary *r=k?map[k]:nil;if(r&&TG26Peer(r))[out addObject:r];}return out;}
static void PickPeers(UIViewController *owner,NSString *title,NSString *slot,NSArray *rows,NSArray *initial,void (^done)(TG26List *,NSArray *)){
 TG26List *c=List(owner,title,slot);if(!c)return;[c tg27EnablePeerSearch];__weak TG26List *weak=c;NSMutableArray *selected=[initial mutableCopy]?:[NSMutableArray new];
 NSMutableSet *seen=[NSMutableSet new];for(NSDictionary *row in rows){NSDictionary *p=TG26Peer(row);if(!p||[seen containsObject:p])continue;[seen addObject:p];NSUInteger idx=c.items.count;BOOL selectedNow=[selected containsObject:p];Add(c,row[@"name"],selectedNow?@"Selected":@"",^{TG26List *s=weak;if([selected containsObject:p])[selected removeObject:p];else [selected addObject:p];NSMutableDictionary *r=[s.items[idx] mutableCopy];r[@"detail"]=[selected containsObject:p]?@"Selected":@"";s.items[idx]=r;Reload(s);});NSMutableDictionary *item=[c.items[idx] mutableCopy];item[@"peerRow"]=row;c.items[idx]=item;}
 Add(c,@"Continue",nil,^{TG26List *s=weak;if(s)done(s,[selected copy]);});Reload(c);
}
void TG28ChooseFolderPeers(UIViewController *owner,NSString *slot,NSArray *initial,void (^done)(NSArray *)){
 __weak UIViewController *weak=owner;TGCacheRead(@"dialogs:known",^(NSArray *rows){UIViewController *c=weak;if(!Visible(c,slot))return;
    if(!rows.count){Error(c,@"No cached chats yet. Refresh Chats first.");return;}
    PickPeers(c,@"Included chats",slot,rows,initial?:@[],^(TG26List *picker,NSArray *chosen){UIViewController *target=weak;if(!target||!TGCMSlotValid(slot))return;[picker.navigationController popToViewController:target animated:TGThemeMotion()];if(done)done(chosen);});
 });
}
static void SharedJoin(UIViewController *owner,NSString *slug,NSString *slot){
 TG26List *c=List(owner,@"Shared folder",slot);if(!c)return;__weak TG26List *weak=c;
 Call(c,@"chatlists.checkChatlistInvite",@{@"slug":slug},NO,^(NSDictionary *r){TG26List *s=weak;NSArray *peers=Arr(r[@"missing_peers"]?:r[@"peers"]);NSArray *rows=ResultPeers(r,peers);if(r[@"title"][@"text"])s.title=r[@"title"][@"text"];NSMutableArray *initial=[NSMutableArray new];for(NSDictionary *row in rows)[initial addObject:TG26Peer(row)];Add(s,@"Review chats",[NSString stringWithFormat:@"%lu available",(unsigned long)rows.count],^{PickPeers(weak,@"Choose chats",slot,rows,initial,^(TG26List *ed,NSArray *chosen){Ask(ed,@"Join shared folder?",@"Selected chats will be added to your account.",NO,^{Mut(ed,@"chatlists.joinChatlistInvite",@{@"slug":slug,@"peers":chosen},^{[ed.navigationController popToViewController:weak animated:TGThemeMotion()];[[NSNotificationCenter defaultCenter] postNotificationName:TG27FoldersChanged object:slot];Error(weak,@"Folder joined.");});});});});Reload(s);});
}
static NSArray *FolderPeers(NSDictionary *f){NSMutableArray *a=[NSMutableArray new];for(NSDictionary *p in Arr(f[@"include_peers"]))if([p[@"_"] isEqual:@"inputPeerChannel"]||[p[@"_"] isEqual:@"inputPeerChat"])[a addObject:p];return a;}
static void SharedInvites(TG26List *c,NSDictionary *f){
 NSDictionary *cl=Chatlist(f);__weak TG26List *weak=c;c.refreshOnReturn=^{SharedInvites(weak,f);};Call(c,@"chatlists.getExportedInvites",@{@"chatlist":cl},NO,^(NSDictionary *v){TG26List *s=weak;[s.items removeAllObjects];
 Add(s,@"Export new link",nil,^{TG26List *ed=weak;Input(ed,@"Invite title",@"",^(NSString *title){NSArray *peers=FolderPeers(f);if(!peers.count){Error(ed,@"Add explicit group or channel peers first");return;}Ask(ed,@"Share folder?",@"The link will contain the folder’s explicit group and channel peers.",NO,^{Call(ed,@"chatlists.exportChatlistInvite",@{@"chatlist":cl,@"title":title,@"peers":peers},YES,^(NSDictionary *r){NSString *url=r[@"invite"][@"url"];if(url.length)[UIPasteboard generalPasteboard].string=url;SharedInvites(ed,f);Error(ed,url?:@"Invite created");});});});});
 for(NSDictionary *i in Arr(v[@"invites"])){NSString *url=i[@"url"],*slug=Slug(url);if(!slug.length)continue;Add(s,i[@"title"]?:@"Shared link",url,^{TG26List *ed=List(weak,@"Shared invite",weak.slot);__weak TG26List *we=ed;Add(ed,@"Copy link",url,^{[UIPasteboard generalPasteboard].string=url;});Add(ed,@"Rename invite",nil,^{TG26List *x=we;Input(x,@"Title",i[@"title"],^(NSString *title){Mut(x,@"chatlists.editExportedInvite",@{@"chatlist":cl,@"slug":slug,@"title":title},nil);});});Add(ed,@"Replace shared chats",@"Use explicit folder groups and channels",^{TG26List *x=we;NSArray *peers=FolderPeers(f);if(!peers.count){Error(x,@"No explicit group or channel peers");return;}Ask(x,@"Replace invite chats?",nil,NO,^{Mut(x,@"chatlists.editExportedInvite",@{@"chatlist":cl,@"slug":slug,@"peers":peers},nil);});});Add(ed,@"Delete invite",nil,^{TG26List *x=we;Ask(x,@"Delete shared link?",nil,YES,^{Mut(x,@"chatlists.deleteExportedInvite",@{@"chatlist":cl,@"slug":slug},^{TG28RefreshAfterMutation(x);});});});Reload(ed);});}Reload(s);
 });
}
static void SharedUpdates(TG26List *c,NSDictionary *f){
 NSDictionary *cl=Chatlist(f);NSString *slot=c.slot;__weak TG26List *weak=c;c.refreshOnReturn=^{SharedUpdates(weak,f);};
 Call(c,@"chatlists.getChatlistUpdates",@{@"chatlist":cl},NO,^(NSDictionary *r){TG26List *s=weak;NSArray *rows=ResultPeers(r,Arr(r[@"missing_peers"]));NSMutableArray *selected=[NSMutableArray new];for(NSDictionary *row in rows)[selected addObject:TG26Peer(row)];[s.items removeAllObjects];Add(s,@"Review new chats",[NSString stringWithFormat:@"%lu available",(unsigned long)rows.count],^{PickPeers(weak,@"Choose new chats",slot,rows,selected,^(TG26List *ed,NSArray *chosen){Ask(ed,@"Add selected chats?",nil,NO,^{Mut(ed,@"chatlists.joinChatlistUpdates",@{@"chatlist":cl,@"peers":chosen},^{Finish(ed,nil);});});});});Add(s,@"Dismiss update",nil,^{Mut(weak,@"chatlists.hideChatlistUpdates",@{@"chatlist":cl},nil);});Reload(s);});
}
static void SaveFolder(TG26List *c,NSDictionary *f,void (^refresh)(void)){Mut(c,@"messages.updateDialogFilter",@{@"id":f[@"id"],@"filter":f},^{UINavigationController *nav=c.navigationController;for(UIViewController *v in [nav.viewControllers reverseObjectEnumerator])if(![v isKindOfClass:[TG26List class]]){[nav popToViewController:v animated:TGThemeMotion()];break;}if(refresh)refresh();});}
static void FolderMembership(TG26List *c,NSDictionary *f,NSString *field,void (^refresh)(void)){
 NSString *slot=c.slot;__weak TG26List *weak=c;TGCacheRead(@"dialogs:known",^(NSArray *rows){TG26List *s=weak;if(!Visible(s,slot))return;PickPeers(s,@"Choose chats",slot,rows,Arr(f[field]),^(TG26List *ed,NSArray *chosen){NSMutableDictionary *next=[f mutableCopy];next[field]=chosen;
 if([field isEqual:@"include_peers"]){NSMutableArray *pins=[NSMutableArray new];for(id p in Arr(f[@"pinned_peers"]))if([chosen containsObject:p]||![Arr(f[@"include_peers"]) containsObject:p])[pins addObject:p];next[@"pinned_peers"]=pins;}
 SaveFolder(ed,next,refresh);});});
}
void TG26Folder(UIViewController *owner,NSDictionary *folder,NSArray *filters,NSString *slot,void (^refresh)(void)){
 TG26List *c=List(owner,TGOFolderTitle(folder),slot);if(!c)return;__weak TG26List *weak=c;BOOL shared=[folder[@"_"] isEqual:@"dialogFilterChatlist"];
 Add(c,@"Rename folder",nil,^{TG26List *s=weak;Input(s,@"Folder name",TGOFolderTitle(folder),^(NSString *v){if(!v.length||v.length>12){Error(s,@"Enter 1–12 characters");return;}NSMutableDictionary *f=[folder mutableCopy];f[@"title"]=@{@"_":@"textWithEntities",@"text":v,@"entities":@[]};SaveFolder(s,f,refresh);});});
 Add(c,@"Included chats",[NSString stringWithFormat:@"%lu selected",(unsigned long)[folder[@"include_peers"] count]],^{FolderMembership(weak,folder,@"include_peers",refresh);});
 if(!shared){Add(c,@"Excluded chats",[NSString stringWithFormat:@"%lu selected",(unsigned long)[folder[@"exclude_peers"] count]],^{FolderMembership(weak,folder,@"exclude_peers",refresh);});Add(c,@"Categories and exclusions",nil,^{Rights(weak,slot,@"Folder filters",folder,@[@"contacts",@"non_contacts",@"groups",@"broadcasts",@"bots",@"exclude_muted",@"exclude_read",@"exclude_archived"],^(TG26List *ed,NSDictionary *f){SaveFolder(ed,f,refresh);});});}
 Add(c,@"Move folder to top",nil,^{TG26List *s=weak;NSMutableArray *order=[NSMutableArray new];for(NSDictionary *f in filters)if([f[@"_"] isEqual:@"dialogFilterDefault"])[order addObject:@0];[order addObject:folder[@"id"]];for(NSDictionary *f in filters)if(f[@"id"]&&![f[@"id"] isEqual:folder[@"id"]])[order addObject:f[@"id"]];Mut(s,@"messages.updateDialogFiltersOrder",@{@"order":order},^{Finish(s,refresh);});});
 if(shared){Add(c,@"Shared invite links",nil,^{TG26List *s=List(weak,@"Shared invite links",slot);if(s)SharedInvites(s,folder);});Add(c,@"Folder updates",nil,^{TG26List *s=List(weak,@"Folder updates",slot);if(s)SharedUpdates(s,folder);});Add(c,@"Leave shared folder",@"Keep existing chats",^{TG26List *s=weak;Call(s,@"chatlists.getLeaveChatlistSuggestions",@{@"chatlist":Chatlist(folder)},NO,^(id v){NSMutableSet *keys=[NSMutableSet new];for(NSDictionary *p in Arr(v)){NSString *k=TGAdvancedPeerKey(p);if(k)[keys addObject:k];}TGCacheRead(@"dialogs:known",^(NSArray *cached){if(!Visible(s,slot))return;NSMutableArray *rows=[NSMutableArray new];for(NSDictionary *r in cached)if([keys containsObject:r[@"peerKey"]]&&TG26Peer(r))[rows addObject:r];PickPeers(s,@"Chats to leave (optional)",slot,rows,@[],^(TG26List *ed,NSArray *chosen){Ask(ed,@"Leave shared folder?",@"Only selected chats will also be left.",YES,^{Mut(ed,@"chatlists.leaveChatlist",@{@"chatlist":Chatlist(folder),@"peers":chosen},^{Finish(ed,refresh);});});});});});});}
 else {Add(c,@"Export shared folder link",nil,^{TG26List *s=weak;NSArray *peers=FolderPeers(folder);if(!peers.count){Error(s,@"Add explicit group or channel peers first");return;}Ask(s,@"Export folder?",@"Only explicit group and channel peers can be shared.",NO,^{Input(s,@"Invite title",@"",^(NSString *title){Call(s,@"chatlists.exportChatlistInvite",@{@"chatlist":Chatlist(folder),@"title":title,@"peers":peers},YES,^(NSDictionary *r){NSString *url=r[@"invite"][@"url"];if(url.length)[UIPasteboard generalPasteboard].string=url;[[NSNotificationCenter defaultCenter] postNotificationName:TG27FoldersChanged object:slot];Error(s,url?:@"Invite created");});});});});
 Add(c,@"Delete folder",nil,^{TG26List *s=weak;Ask(s,@"Delete folder?",@"Chats are not deleted.",YES,^{Mut(s,@"messages.updateDialogFilter",@{@"id":folder[@"id"]},^{Finish(s,refresh);});});});}Reload(c);
}
static void OpenRow(UIViewController *c,NSDictionary *row,uint32_t mid){if(!row||!c.navigationController)return;UIViewController *next=(!mid&&TGForumIsDialog(row))?TGForumOpen(row):(!mid&&[row[@"peerKey"] hasPrefix:@"user:"]&&![row[@"peer"][@"bot"] boolValue]&&! [row[@"peer"][@"self"] boolValue])?[[TGPeerProfile alloc]initWithDialog:row jump:nil]:[[TGConversationController alloc]initWithDialog:row];if(mid&&[next isKindOfClass:[TGConversationController class]])[(TGConversationController *)next tgOpenSearchMessageID:mid];[c.navigationController pushViewController:next animated:TGThemeMotion()];}

static void TagMessages(TG26List *c,NSDictionary *tag,uint32_t offset){
 NSDictionary *reaction=tag[@"reaction"];__weak TG26List *weak=c;Call(c,@"messages.search",@{@"peer":Obj(@"inputPeerSelf"),@"q":@"",@"saved_reaction":@[reaction],@"filter":Obj(@"inputMessagesFilterEmpty"),@"min_date":@0,@"max_date":@0,@"offset_id":@(offset),@"add_offset":@0,@"limit":@50,@"max_id":@0,@"min_id":@0,@"hash":@0},NO,^(NSDictionary *r){TG26List *s=weak;if(offset&&s.items.count)[s.items removeLastObject];NSDictionary *selfRow=nil;for(NSDictionary *u in Arr(r[@"users"]))if([u[@"self"] boolValue]){selfRow=Row(u);break;}NSArray *messages=Arr(r[@"messages"]);for(NSDictionary *m in messages){if(![m[@"_"] isEqual:@"message"])continue;NSNumber *mid=m[@"id"];NSDictionary *row=selfRow;Add(s,[m[@"message"] length]?m[@"message"]:@"Media attachment",nil,^{if(row)OpenRow(weak,row,mid.unsignedIntValue);else {TG26List *view=weak;TGCacheRead(@"dialogs:known",^(NSArray *rows){if(!Visible(view,view.slot))return;for(NSDictionary *candidate in rows)if([candidate[@"peer"][@"self"] boolValue]){OpenRow(view,candidate,mid.unsignedIntValue);return;}Error(view,@"Saved Messages peer unavailable");});}});}uint32_t last=[messages.lastObject[@"id"] unsignedIntValue];if(messages.count==50&&last&&last!=offset)Add(s,@"Load more",nil,^{TagMessages(weak,tag,last);});Reload(s);});
}
void TG26SavedTags(UIViewController *owner,NSString *slot){
 TG26List *c=List(owner,@"Saved tags",slot);if(!c)return;__weak TG26List *weak=c;Call(c,@"messages.getSavedReactionTags",@{@"hash":@0},NO,^(NSDictionary *v){TG26List *s=weak;for(NSDictionary *tag in Arr(v[@"tags"])){NSDictionary *r=tag[@"reaction"];NSString *name=tag[@"title"]?:r[@"emoticon"]?:@"Custom reaction";Add(s,name,[NSString stringWithFormat:@"%@ messages",tag[@"count"]?:@0],^{TG26List *ed=List(weak,name,slot);__weak TG26List *we=ed;Add(ed,@"Show tagged messages",nil,^{TG26List *m=List(we,name,slot);if(m)TagMessages(m,tag,0);});Add(ed,@"Rename tag",nil,^{TG26List *x=we;Input(x,@"Tag title",tag[@"title"],^(NSString *title){Mut(x,@"messages.updateSavedReactionTag",@{@"reaction":r,@"title":title},nil);});});Reload(ed);});}Reload(s);});
}
static void TG28PollVotesPage(TG26List *c,NSDictionary *peer,NSNumber *mid,NSString *offset){
 __weak TG26List *weak=c;NSMutableDictionary *args=[@{@"peer":peer,@"id":mid,@"limit":@50} mutableCopy];if(offset.length)args[@"offset"]=offset;
 Call(c,@"messages.getPollVotes",args,NO,^(NSDictionary *v){TG26List *s=weak;if(!s)return;if(!offset.length)[s.items removeAllObjects];else if(s.items.count)[s.items removeLastObject];
    NSDictionary *map=Map(v);for(NSDictionary *vote in Arr(v[@"votes"])){NSString *key=TGAdvancedPeerKey(vote[@"peer"]);NSDictionary *row=key?map[key]:nil;if(row)Add(s,row[@"name"],nil,nil);}
    NSString *next=v[@"next_offset"];if(next.length&&![next isEqual:offset])Add(s,@"Load more",nil,^{TG28PollVotesPage(weak,peer,mid,next);});if(!s.items.count)Add(s,@"No visible voters",nil,nil);Reload(s);
 });
}
void TG28OpenPollVotes(UIViewController *owner,NSDictionary *dialog,uint32_t mid,NSString *slot){
 NSDictionary *peer=TG26Peer(dialog);if(!peer||!mid)return;TG26List *c=List(owner,@"Poll voters",slot);if(c)TG28PollVotesPage(c,peer,@(mid),nil);
}
static uint32_t MessageID(NSString *s){if(!s.length||s.length>10||[s rangeOfCharacterFromSet:[[NSCharacterSet decimalDigitCharacterSet] invertedSet]].location!=NSNotFound)return 0;long long x=s.longLongValue;return x>0&&x<=INT32_MAX?(uint32_t)x:0;}
static BOOL Token(NSString *s){return s.length&&s.length<=256&&[s rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-"] invertedSet]].location==NSNotFound;}
static void RouteRow(UIViewController *c,NSDictionary *r,uint32_t topic,uint32_t mid,NSString *slot){
 if(!Visible(c,slot)||!TG26Peer(r)){Error(c,@"Chat is unavailable");return;}
 if(topic){NSDictionary *p=TG26Peer(r);__weak UIViewController *weak=c;TG26RPC(@"messages.getForumTopicsByID",@{@"peer":p,@"topics":@[@(topic)]},slot,NO,^(NSDictionary *v,NSString *err){UIViewController *s=weak;if(!Visible(s,slot))return;for(NSDictionary *t in Arr(v[@"topics"]))if([t[@"id"] unsignedIntValue]==topic&&[t[@"_"] isEqual:@"forumTopic"]){UIViewController *next=TGSharedOpenForumSearchResult(r,t,mid);if(next)[s.navigationController pushViewController:next animated:TGThemeMotion()];return;}Error(s,err?:@"Topic unavailable");});return;}OpenRow(c,r,mid);
}
// 0.53.1.80: user-confirmed group creation and management, exact Layer 225 RPCs.
static NSString *TG80Text(NSString *s){return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];}
static NSArray *TG80Users(NSArray *peers){
    NSMutableArray *users=[NSMutableArray new];for(NSDictionary *p in peers)if([p[@"_"] isEqual:@"inputPeerUser"]&&[p[@"user_id"] unsignedLongLongValue]&&p[@"access_hash"])[users addObject:@{@"_":@"inputUser",@"user_id":p[@"user_id"],@"access_hash":p[@"access_hash"]}];return users;
}
static void TG81ChooseMembers(UIViewController *owner,NSString *slot,NSArray *rows,NSString *actionTitle,BOOL single,BOOL allowEmpty,void (^done)(TG26List *,NSArray *)){
    TG26List *c=List(owner,@"Choose members",slot);if(!c)return;TG81Mark(c);[c tg27EnablePeerSearch];c.peerSearch.placeholder=@"Search contacts";
    __weak TG26List *w=c;NSMutableArray *chosen=[NSMutableArray new];NSMutableSet *seen=[NSMutableSet new];
    c.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:actionTitle style:UIBarButtonItemStyleDone target:c action:@selector(tg81Commit)];c.navigationItem.rightBarButtonItem.enabled=allowEmpty;
    c.tg81Action=^{TG26List *ed=w;if((allowEmpty||chosen.count)&&ed)done(ed,TG80Users(chosen));};
    for(NSDictionary *row in rows){NSDictionary *peer=TG26Peer(row);if(!User(row)||[seen containsObject:peer])continue;[seen addObject:peer];NSUInteger index=c.items.count;
        Add(c,row[@"name"],nil,^{TG26List *ed=w;if(!ed||!ed.tg81Action)return;BOOL selected=[chosen containsObject:peer];NSArray *before=[chosen copy];if(selected)[chosen removeObject:peer];else{if(single)[chosen removeAllObjects];[chosen addObject:peer];}
            NSMutableSet *changed=[NSMutableSet setWithObject:peer];if(single)[changed addObjectsFromArray:before];NSMutableArray *filtered=[ed.filteredItems mutableCopy];NSMutableArray *paths=[NSMutableArray new];
            for(NSUInteger i=0;i<ed.items.count;i++){NSDictionary *item=ed.items[i];NSDictionary *p=TG26Peer(item[@"peerRow"]);if(!p||![changed containsObject:p])continue;NSString *detail=[chosen containsObject:p]?@"Selected":@"";if([item[@"detail"] isEqual:detail])continue;NSMutableDictionary *next=[item mutableCopy];next[@"detail"]=detail;ed.items[i]=next;NSUInteger r=[filtered indexOfObjectIdenticalTo:item];if(r!=NSNotFound&&filtered){filtered[r]=next;[paths addObject:[NSIndexPath indexPathForRow:r inSection:0]];}}
            ed.filteredItems=filtered;ed.navigationItem.rightBarButtonItem.enabled=allowEmpty||chosen.count>0;[ed tg81Status:[NSString stringWithFormat:@"%lu selected",(unsigned long)chosen.count] working:NO error:NO];if(paths.count)[ed.tableView reloadRowsAtIndexPaths:paths withRowAnimation:UITableViewRowAnimationNone];(void)index;
        });NSMutableDictionary *item=[c.items.lastObject mutableCopy];item[@"peerRow"]=row;c.items[c.items.count-1]=item;}
    if(!c.items.count)[c tg81Status:@"No eligible contacts. Add a contact first." working:NO error:NO];else [c tg81Status:single?@"Choose one contact.":allowEmpty?@"Select contacts or create without inviting anyone.":@"Choose one or more contacts." working:NO error:NO];Reload(c);
}
static NSArray *TG81ContactRows(NSDictionary *v){NSMutableArray *rows=[NSMutableArray new];for(NSDictionary *u in Arr(v[@"users"])){NSDictionary *r=Row(u);if(r&&User(r)&&![u[@"self"] boolValue]&&![u[@"deleted"] boolValue])[rows addObject:r];}return rows;}
static void TG80ChooseUsers(TG26List *c,BOOL single,void (^done)(TG26List *,NSArray *)){
    __weak TG26List *w=c;Call(c,@"contacts.getContacts",@{@"hash":@0},NO,^(NSDictionary *v){TG26List *ed=w;if(ed)TG81ChooseMembers(ed,ed.slot,TG81ContactRows(v),@"Invite",single,NO,done);});
}
static TG81Form *TG81OpenForm(UIViewController *owner,NSString *slot,TG81FormKind kind,NSString *value){
    if(!Visible(owner,slot)||!owner.navigationController)return nil;TG81Form *f=[TG81Form new];f.slot=slot;f.kind=kind;f.initialValue=value;[owner.navigationController pushViewController:f animated:TGThemeMotion()];return f;
}
static NSDictionary *TG82UpdatedRow(NSDictionary *result,NSDictionary *original){
    NSDictionary *updates=[result[@"updates"] isKindOfClass:[NSDictionary class]]?result[@"updates"]:result;
    for(NSDictionary *raw in Arr(updates[@"chats"])){NSDictionary *row=Row(raw);if([row[@"peerKey"] isEqual:original[@"peerKey"]]&&TG26Peer(row))return row;}return original;
}
static void TG82ApplyPhoto(NSDictionary *row,NSData *jpeg,NSString *slot,void (^progress)(NSUInteger),void (^done)(NSDictionary *,NSString *)){
    NSDictionary *ch=Channel(row),*peer=TG26Peer(row);if(!peer||!TGCMSlotValid(slot)){if(done)done(nil,@"Chat or account unavailable.");return;}
    TG82UploadChatPhoto(jpeg,slot,progress,^(NSDictionary *photo,NSString *error){
        if(error||!photo){if(done)done(nil,error?:@"Photo upload not confirmed.");return;}
        TG26RPC(ch?@"channels.editPhoto":@"messages.editChatPhoto",ch?@{@"channel":ch,@"photo":photo}:@{@"chat_id":row[@"peer"][@"id"],@"photo":photo},slot,YES,^(NSDictionary *result,NSString *e){if(done)done(e?nil:TG82UpdatedRow(result,row),e);});
    });
}
static void TG82SetUsername(NSDictionary *row,NSString *name,NSString *slot,void (^done)(id,NSString *)){
    NSDictionary *ch=Channel(row);if(!ch||!TGCMSlotValid(slot)){if(done)done(nil,@"Channel unavailable.");return;} NSString *old=row[@"peer"][@"username"]?:@"";if([old caseInsensitiveCompare:name?:@""]==NSOrderedSame){if(done)done(@YES,nil);return;}
    void (^update)(void)=^{if(!TGCMSlotValid(slot)){if(done)done(nil,@"Account changed.");return;}TG26RPC(@"channels.updateUsername",@{@"channel":ch,@"username":name?:@""},slot,YES,done);};
    if(!name.length){update();return;}
    TG26RPC(@"channels.checkUsername",@{@"channel":ch,@"username":name},slot,NO,^(id available,NSString *error){if(error||![available boolValue]){if(done)done(nil,error?:@"Username unavailable.");return;}update();});
}
@interface TG82SetupList:TG26List
@property(nonatomic,strong) NSDictionary *confirmedRow;
@property(nonatomic,copy) NSData *pendingPhoto;
@property(nonatomic,copy) NSArray *pendingUsers;
@property(nonatomic,copy) NSString *pendingAbout,*pendingUsername,*notice,*inviteLink;
@property(nonatomic,copy) void (^route)(NSDictionary *);
@property(nonatomic,weak) UIViewController *origin;
@property(nonatomic) BOOL started,finished,linkUnconfirmed;
- (void)runRemaining;
- (void)rebuild;
- (void)openConfirmed;
@end
@implementation TG82SetupList
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];if(!self.started){self.started=YES;[self rebuild];[self runRemaining];}}
- (void)rebuild{
    [self.items removeAllObjects];__weak TG82SetupList *w=self;
    Add(self,self.confirmedRow[@"name"],@"Created on the server",nil);NSMutableDictionary *r=[self.items.lastObject mutableCopy];r[@"peerRow"]=self.confirmedRow;self.items[self.items.count-1]=r;
    if(self.pendingPhoto.length)TG81Add(self,@"camera",@"Finish photo upload",@"Retry only this setup step",NO,^{[w runRemaining];});
    if(self.pendingAbout.length)TG81Add(self,@"edit",@"Save description",@"Pending",NO,^{[w runRemaining];});
    if(self.pendingUsername.length)TG81Add(self,@"link",@"Public address",self.pendingUsername,NO,^{TG82SetupList *l=w;if(!l)return;TG81Form *f=TG81OpenForm(l,l.slot,TG82EditUsername,l.pendingUsername);f.submit=^(TG81Form *ed,NSString *n,NSString *a,BOOL g){(void)n;(void)a;(void)g;TG82SetupList *s=w;if(!s)return;s.pendingUsername=ed.publicUsername;s.started=YES;[ed.navigationController popViewControllerAnimated:TGThemeMotion()];[s rebuild];[s tg81Status:@"Tap Retry remaining setup to apply the address." working:NO error:NO];};});
    if(self.pendingUsers.count)TG81Add(self,@"invite",@"Invite members",@"Pending invitations",NO,^{[w runRemaining];});
    if(self.pendingPhoto.length||self.pendingAbout.length||self.pendingUsername.length||self.pendingUsers.count)TG81Add(self,@"refresh",@"Retry remaining setup",@"Does not create another chat",NO,^{[w runRemaining];});
    if(self.inviteLink.length)TG81Add(self,@"link",@"Copy invite link",self.inviteLink,NO,^{UIPasteboard.generalPasteboard.string=w.inviteLink;[w tg81Status:@"Invite link copied." working:NO error:NO];});
    else {void (^action)(void)=nil;if(!self.linkUnconfirmed)action=^{TG82SetupList *l=w;if(!l||l.busy||!Visible(l,l.slot))return;l.busy=YES;l.linkUnconfirmed=YES;[l tg81Status:@"Creating invite link…" working:YES error:NO];TG26RPC(@"messages.exportChatInvite",@{@"peer":TG26Peer(l.confirmedRow)},l.slot,YES,^(NSDictionary *v,NSString *e){TG82SetupList *s=w;if(!s)return;s.busy=NO;if(!e)s.inviteLink=v[@"link"];[s rebuild];[s tg81Status:e?:s.inviteLink.length?@"Invite link created.":@"Invite link not found in response." working:NO error:e!=nil||!s.inviteLink.length];});};TG81Add(self,@"link",@"Invite link",self.linkUnconfirmed?@"Refresh in Administration before creating another link.":@"Create a new invite link",NO,action);}
    TG81Add(self,@"message",@"Open conversation",nil,NO,^{[w openConfirmed];});Reload(self);
}
- (void)openConfirmed{
    if(self.busy||!Visible(self,self.slot)||!TG26Peer(self.confirmedRow))return;self.finished=YES;
    NSDictionary *row=self.confirmedRow;UIViewController *origin=self.origin;void (^route)(NSDictionary *)=self.route;
    if(route&&origin&&[self.navigationController.viewControllers containsObject:origin]){
        [self.navigationController popToViewController:origin animated:NO];if(TGCMSlotValid(self.slot))route(row);
    }else RouteRow(self,row,0,0,self.slot);
}
- (void)failed:(NSString *)error{
    self.busy=NO;self.navigationItem.hidesBackButton=NO;[self rebuild];[self tg81Status:[NSString stringWithFormat:@"%@ Chat already exists; retry setup or open it.",error?:@"Setup not confirmed."] working:NO error:YES];
}
- (void)runRemaining{
    if(self.busy||self.finished||!Visible(self,self.slot))return;
    NSString *slot=self.slot;__weak TG82SetupList *w=self;self.busy=YES;self.navigationItem.hidesBackButton=YES;
    if(self.pendingAbout.length){[self tg81Status:@"Saving description…" working:YES error:NO];TG26RPC(@"messages.editChatAbout",@{@"peer":TG26Peer(self.confirmedRow),@"about":self.pendingAbout},slot,YES,^(id v,NSString *e){(void)v;TG82SetupList *l=w;if(!l)return;if(e){[l failed:e];return;}l.pendingAbout=nil;l.busy=NO;l.navigationItem.hidesBackButton=NO;[l rebuild];[l runRemaining];});return;}
    if(self.pendingPhoto.length){[self tg81Status:@"Uploading photo…" working:YES error:NO];TG82ApplyPhoto(self.confirmedRow,self.pendingPhoto,slot,^(NSUInteger pct){[w tg81Status:[NSString stringWithFormat:@"Uploading photo… %lu%%",(unsigned long)pct] working:YES error:NO];},^(NSDictionary *row,NSString *e){TG82SetupList *l=w;if(!l)return;if(e||!row){[l failed:e];return;}l.confirmedRow=row;l.pendingPhoto=nil;l.busy=NO;l.navigationItem.hidesBackButton=NO;[l rebuild];[l runRemaining];});return;}
    if(self.pendingUsername.length){[self tg81Status:@"Checking public address…" working:YES error:NO];NSString *name=self.pendingUsername;TG82SetUsername(self.confirmedRow,name,slot,^(id v,NSString *e){(void)v;TG82SetupList *l=w;if(!l)return;if(e){[l failed:e];return;}NSMutableDictionary *row=[l.confirmedRow mutableCopy],*peer=[row[@"peer"] mutableCopy];peer[@"username"]=name;row[@"peer"]=peer;l.confirmedRow=row;l.pendingUsername=nil;l.busy=NO;l.navigationItem.hidesBackButton=NO;[l rebuild];[l runRemaining];});return;}
    if(self.pendingUsers.count){[self tg81Status:@"Inviting members…" working:YES error:NO];TG26RPC(@"channels.inviteToChannel",@{@"channel":Channel(self.confirmedRow),@"users":self.pendingUsers},slot,YES,^(NSDictionary *v,NSString *e){TG82SetupList *l=w;if(!l)return;if(e){[l failed:e];return;}NSUInteger missing=Arr(v[@"missing_invitees"]).count;l.pendingUsers=nil;if(missing)l.notice=[NSString stringWithFormat:@"Chat created. %lu invitations were not confirmed.",(unsigned long)missing];l.busy=NO;l.navigationItem.hidesBackButton=NO;[l rebuild];[l runRemaining];});return;}
    // Refresh exact peer metadata after all mutations, including avatar identity.
    NSDictionary *ch=Channel(self.confirmedRow);[self tg81Status:@"Refreshing conversation…" working:YES error:NO];
    TG26RPC(ch?@"channels.getFullChannel":@"messages.getFullChat",ch?@{@"channel":ch}:@{@"chat_id":self.confirmedRow[@"peer"][@"id"]},slot,NO,^(NSDictionary *v,NSString *e){
        TG82SetupList *l=w;if(!l)return;l.busy=NO;l.navigationItem.hidesBackButton=NO;if(!Visible(l,slot))return;
        if(!e){l.confirmedRow=TG82UpdatedRow(v,l.confirmedRow);NSDictionary *inv=v[@"full_chat"][@"exported_invite"];if([inv isKindOfClass:[NSDictionary class]])l.inviteLink=inv[@"link"];}
        [l rebuild];if(l.notice.length){[l tg81Status:l.notice working:NO error:NO];return;}if(e){[l tg81Status:@"Chat created. Metadata could not be refreshed; open conversation." working:NO error:YES];return;}[l openConfirmed];
    });
}
@end
static void TG82Created(UIViewController *owner,NSDictionary *result,NSString *title,NSString *slot,BOOL channel,NSData *photo,NSString *about,NSString *username,NSArray *inviteUsers,UIViewController *origin,void (^route)(NSDictionary *)){
    NSDictionary *updates=[result[@"updates"] isKindOfClass:[NSDictionary class]]?result[@"updates"]:result;NSMutableArray *newChats=[NSMutableArray new];
    for(NSDictionary *raw in Arr(updates[@"chats"])){NSDictionary *row=Row(raw);BOOL kind=channel?[raw[@"_"] isEqual:@"channel"]:[raw[@"_"] isEqual:@"chat"];if(kind&&row&&TG26Peer(row)&&[raw[@"creator"] boolValue]&&[raw[@"title"] isEqual:title])[newChats addObject:row];}
    NSUInteger missing=Arr(result[@"missing_invitees"]).count;
    if(newChats.count!=1){NSString *message=@"Creation acknowledged; exact new chat could not be identified. Return to Chats to refresh. Do not create it again.";if([owner isKindOfClass:[TG81Form class]])[(TG81Form *)owner finishSubmission:message];else [(TG26List *)owner tg81Status:message working:NO error:YES];return;}
    if(!Visible(owner,slot)||!owner.navigationController)return;TG82SetupList *setup=[[TG82SetupList alloc]initWithStyle:UITableViewStyleGrouped];setup.title=@"Chat setup";setup.slot=slot;setup.items=[NSMutableArray new];setup.tg81Inline=YES;setup.confirmedRow=newChats.firstObject;setup.pendingPhoto=photo;setup.pendingAbout=about;setup.pendingUsername=username;setup.pendingUsers=inviteUsers;setup.route=route;setup.origin=origin;if(missing)setup.notice=[NSString stringWithFormat:@"Chat created. %lu invitations were not confirmed.",(unsigned long)missing];
    [owner.navigationController pushViewController:setup animated:TGThemeMotion()];TG81Mark(setup);
}
static void TG82SendChannelCreate(UIViewController *screen,TG81Form *form,NSString *title,NSString *about,BOOL supergroup,NSArray *inviteUsers,UIViewController *origin,void (^route)(NSDictionary *)){
    NSString *slot=form.slot,*username=form.publicUsername;NSData *photo=form.photoData;__weak TG81Form *w=form;__weak UIViewController *wo=origin;__weak UIViewController *ws=screen;
    if([screen isKindOfClass:[TG81Form class]])[form setWorking:YES message:@"Creating…"];else{TG26List *l=(TG26List *)screen;l.busy=YES;l.navigationItem.hidesBackButton=YES;l.navigationItem.rightBarButtonItem.enabled=NO;[l tg81Status:@"Creating…" working:YES error:NO];}
    TG26RPC(@"channels.createChannel",@{@"broadcast":@(!supergroup),@"megagroup":@(supergroup),@"title":title,@"about":about},slot,YES,^(NSDictionary *v,NSString *e){UIViewController *c=ws;TG81Form *f=w;if(!c||!f)return;[f setWorking:NO message:nil];if(![c isKindOfClass:[TG81Form class]]){TG26List *l=(TG26List *)c;l.busy=NO;l.navigationItem.hidesBackButton=NO;l.navigationItem.rightBarButtonItem.enabled=NO;l.tg81Action=nil;}
        if(!Visible(c,slot))return;if(e){[f lockSubmission:[e stringByAppendingString:@" Refresh Chats before creating again."]];if(c!=f)[(TG26List *)c tg81Status:@"Creation not confirmed. Refresh Chats before trying again." working:NO error:YES];return;}
        [f finishSubmission:@"Chat created. Finishing setup."];TG82Created(c,v,title,slot,YES,photo,nil,username,inviteUsers,wo,route);
    });
}
static void TG81CreateChannel(TG81Form *form,NSString *title,NSString *about,BOOL supergroup,UIViewController *origin,void (^route)(NSDictionary *)){
    if(!form.inviteMembersNow){TG82SendChannelCreate(form,form,title,about,supergroup,nil,origin,route);return;}
    NSString *slot=form.slot;[form setWorking:YES message:@"Loading contacts…"];__weak TG81Form *w=form;__weak UIViewController *wo=origin;
    TG26RPC(@"contacts.getContacts",@{@"hash":@0},slot,NO,^(NSDictionary *v,NSString *e){TG81Form *f=w;if(!f)return;[f setWorking:NO message:nil];if(!Visible(f,slot))return;if(e){[f showProblem:e];return;}TG81ChooseMembers(f,slot,TG81ContactRows(v),@"Create",NO,YES,^(TG26List *ed,NSArray *users){TG81Form *source=w;if(source)TG82SendChannelCreate(ed,source,title,about,supergroup,users,wo,route);});});
}
static void TG81CreateBasic(TG81Form *form,NSString *title,NSString *about,UIViewController *origin,void (^route)(NSDictionary *)){
    NSString *slot=form.slot;NSData *photo=form.photoData;[form setWorking:YES message:@"Loading contacts…"];__weak TG81Form *w=form;__weak UIViewController *wo=origin;
    TG26RPC(@"contacts.getContacts",@{@"hash":@0},slot,NO,^(NSDictionary *v,NSString *e){TG81Form *f=w;if(!f)return;[f setWorking:NO message:nil];if(!Visible(f,slot))return;if(e){[f showProblem:e];return;}
        TG81ChooseMembers(f,slot,TG81ContactRows(v),@"Create",NO,NO,^(TG26List *ed,NSArray *users){if(!users.count||ed.busy)return;ed.busy=YES;ed.navigationItem.rightBarButtonItem.enabled=NO;ed.navigationItem.hidesBackButton=YES;[ed tg81Status:@"Creating group…" working:YES error:NO];__weak TG26List *we=ed;
            TG26RPC(@"messages.createChat",@{@"users":users,@"title":title},slot,YES,^(NSDictionary *r,NSString *error){TG26List *l=we;if(!l)return;l.busy=NO;l.navigationItem.hidesBackButton=NO;l.tg81Action=nil;l.navigationItem.rightBarButtonItem.enabled=NO;[l tg81Status:nil working:NO error:NO];if(!Visible(l,slot))return;
                [w finishSubmission:@"Creation was requested. Return to Chats before trying again."];if(error){[l tg81Status:[error stringByAppendingString:@" Refresh Chats before trying again."] working:NO error:YES];return;}TG82Created(l,r,title,slot,NO,photo,about,nil,nil,wo,route);
            });});});
}
void TG80OpenCompose(UIViewController *owner,NSString *slot,void (^contact)(NSDictionary *)){
    TG26List *c=List(owner,@"New conversation",slot);if(!c){TGCMOpenContacts(owner,slot,contact);return;}TG81Mark(c);__weak TG26List *w=c;__weak UIViewController *origin=owner;
    TG81Add(c,@"message",@"New message",@"Find a contact",NO,^{TG26List *s=w;if(s)TGCMOpenContacts(s,slot,contact);});
    TG81Add(c,@"group",@"New group",@"Create a group or supergroup",NO,^{TG81Form *f=TG81OpenForm(w,slot,TG81NewGroup,nil);f.submit=^(TG81Form *form,NSString *title,NSString *about,BOOL supergroup){if(supergroup)TG81CreateChannel(form,title,about,YES,origin,contact);else TG81CreateBasic(form,title,about,origin,contact);};});
    TG81Add(c,@"channel",@"New channel",@"Broadcast messages to subscribers",NO,^{TG81Form *f=TG81OpenForm(w,slot,TG81NewChannel,nil);f.submit=^(TG81Form *form,NSString *title,NSString *about,BOOL supergroup){(void)supergroup;TG81CreateChannel(form,title,about,NO,origin,contact);};});
    Reload(c);
}
static void TG81EditGroupField(TG26List *owner,NSDictionary *group,BOOL about,NSString *value){
    NSString *slot=owner.slot;NSDictionary *ch=Channel(group),*peer=TG26Peer(group),*g=group[@"peer"];TG81Form *f=TG81OpenForm(owner,slot,about?TG81EditDescription:TG81EditTitle,value);__weak TG26List *w=owner;
    f.submit=^(TG81Form *form,NSString *name,NSString *description,BOOL supergroup){(void)supergroup;[form setWorking:YES message:@"Saving…"];__weak TG81Form *wf=form;
        NSString *method=about?@"messages.editChatAbout":ch?@"channels.editTitle":@"messages.editChatTitle";NSDictionary *args=about?@{@"peer":peer,@"about":description}:ch?@{@"channel":ch,@"title":name}:@{@"chat_id":g[@"id"],@"title":name};
        TG26RPC(method,args,slot,YES,^(id r,NSString *e){(void)r;TG81Form *ed=wf;if(!ed)return;[ed setWorking:NO message:nil];if(!Visible(ed,slot))return;if(e){[ed showProblem:e];return;}TG26List *list=w;if(!list)return;if(!about)TG81SetDetail(list,@"Edit title",name);[ed.navigationController popViewControllerAnimated:TGThemeMotion()];[list tg81Status:@"Changes saved." working:NO error:NO];});
    };
}
static void TG82OpenEditPhoto(UIViewController *owner,NSDictionary *group,NSString *slot){
    TG81Form *f=TG81OpenForm(owner,slot,TG82EditPhoto,nil);__weak UIViewController *w=owner;
    f.submit=^(TG81Form *form,NSString *name,NSString *desc,BOOL supergroup){(void)name;(void)desc;(void)supergroup;[form setWorking:YES message:@"Uploading photo…"];__weak TG81Form *wf=form;
        TG82ApplyPhoto(group,form.photoData,slot,^(NSUInteger percent){[wf setWorking:YES message:[NSString stringWithFormat:@"Uploading photo… %lu%%",(unsigned long)percent]];},^(NSDictionary *row,NSString *e){TG81Form *ed=wf;if(!ed)return;[ed setWorking:NO message:nil];if(!Visible(ed,slot))return;if(e||!row){[ed showProblem:e?:@"Photo update unconfirmed."];return;}[ed finishSubmission:@"Photo saved."];[ed.navigationController popViewControllerAnimated:TGThemeMotion()];if([w isKindOfClass:[TG26List class]])[(TG26List *)w tg81Status:@"Photo saved. Reopen chat to refresh." working:NO error:NO];});
    };
}
static void TG82EditPublicAddress(TG26List *owner,NSDictionary *group,NSString *slot){
    TG81Form *f=TG81OpenForm(owner,slot,TG82EditUsername,group[@"peer"][@"username"]);__weak TG26List *w=owner;
    f.submit=^(TG81Form *form,NSString *n,NSString *desc,BOOL supergroup){(void)n;(void)desc;(void)supergroup;NSString *username=form.publicUsername;__weak TG81Form *wf=form;[form setWorking:YES message:@"Updating address…"];
        TG82SetUsername(group,username,slot,^(id v,NSString *error){(void)v;TG81Form *ed=wf;if(!ed)return;[ed setWorking:NO message:nil];if(!Visible(ed,slot))return;if(error){[ed showProblem:error];return;}[ed finishSubmission:@"Address saved."];[ed.navigationController popViewControllerAnimated:TGThemeMotion()];TG81SetDetail(w,@"Chat visibility",username.length?[NSString stringWithFormat:@"@%@",username]:@"Private");[w tg81Status:@"Address saved." working:NO error:NO];});
    };
}
static void TG100EmojiPhoto(TG26List *,NSDictionary *);
static void TG80GroupTools(TG26List *c,NSDictionary *group){
    NSDictionary *g=group[@"peer"],*ch=Channel(group),*peer=TG26Peer(group);NSString *slot=c.slot;__weak TG26List *w=c;
    BOOL creator=[g[@"creator"] boolValue],info=creator||[g[@"admin_rights"][@"change_info"] boolValue],invite=creator||[g[@"admin_rights"][@"invite_users"] boolValue];
    if(!ch&&!creator){info=![g[@"default_banned_rights"][@"change_info"] boolValue];invite=![g[@"default_banned_rights"][@"invite_users"] boolValue];}
    if(info){
        TG81Add(c,@"camera",@"Edit photo",@"Choose a photo or take one",NO,^{TG82OpenEditPhoto(w,group,slot);});
        TG81Add(c,@"camera",@"Emoji photo",nil,NO,^{TG100EmojiPhoto(w,group);});
        if([g[@"photo"][@"_"] isEqual:@"chatPhoto"]){TG81Add(c,@"remove",@"Remove photo",nil,YES,^{Ask(w,@"Remove chat photo?",nil,YES,^{Call(w,ch?@"channels.editPhoto":@"messages.editChatPhoto",ch?@{@"channel":ch,@"photo":Obj(@"inputChatPhotoEmpty")}:@{@"chat_id":g[@"id"],@"photo":Obj(@"inputChatPhotoEmpty")},YES,^(id v){(void)v;[w tg81Status:@"Photo removed. Reopen chat to refresh." working:NO error:NO];});});});}
        TG81Add(c,@"edit",@"Edit title",group[@"name"],NO,^{TG81EditGroupField(w,group,NO,group[@"name"]);});
        TG81Add(c,@"list",@"Edit description",nil,NO,^{Call(w,ch?@"channels.getFullChannel":@"messages.getFullChat",ch?@{@"channel":ch}:@{@"chat_id":g[@"id"]},NO,^(NSDictionary *v){NSDictionary *full=v[@"full_chat"];if(![full isKindOfClass:[NSDictionary class]]){[w tg81Status:@"Could not load description." working:NO error:YES];return;}TG81EditGroupField(w,group,YES,full[@"about"]?:@"");});});
    }
    if(ch&&creator)TG81Add(c,@"lock",@"Chat visibility",[g[@"username"] length]?[NSString stringWithFormat:@"@%@",g[@"username"]]:@"Private",NO,^{Call(w,@"channels.getFullChannel",@{@"channel":ch},NO,^(NSDictionary *v){TG82EditPublicAddress(w,TG82UpdatedRow(v,group),slot);});});
    if(!ch&&creator)TG81Add(c,@"group",@"Convert to supergroup",@"Permanent migration",YES,^{Ask(w,@"Convert to supergroup?",@"This changes the group type on the server and cannot be undone.",YES,^{Call(w,@"messages.migrateChat",@{@"chat_id":g[@"id"]},YES,^(NSDictionary *v){TG26List *l=w;NSNumber *target=nil;for(NSDictionary *raw in Arr(v[@"chats"]))if([raw[@"_"] isEqual:@"chat"]&&[raw[@"id"] isEqual:g[@"id"]])target=raw[@"migrated_to"][@"channel_id"];if(target)for(NSDictionary *raw in Arr(v[@"chats"]))if([raw[@"_"] isEqual:@"channel"]&&[raw[@"id"] isEqual:target]&&TG26Peer(Row(raw))){RouteRow(l,Row(raw),0,0,slot);return;}[l tg81Status:@"Migration confirmed. Reopen Chats to find the supergroup." working:NO error:NO];});});});
    if(invite)TG81Add(c,@"invite",@"Invite members",nil,NO,^{TG80ChooseUsers(w,!ch,^(TG26List *ed,NSArray *users){if(!users.count||(!ch&&users.count!=1))return;
        Call(ed,ch?@"channels.inviteToChannel":@"messages.addChatUser",ch?@{@"channel":ch,@"users":users}:@{@"chat_id":g[@"id"],@"user_id":users.firstObject,@"fwd_limit":@0},YES,^(NSDictionary *v){NSUInteger n=Arr(v[@"missing_invitees"]).count;ed.tg81Action=nil;ed.navigationItem.rightBarButtonItem.enabled=NO;[ed tg81Status:n?@"Some invitations could not be sent.":@"Invitation confirmed." working:NO error:n>0];});
    });});
    if(ch&&(creator||g[@"admin_rights"]))TG81Add(c,@"list",@"Recent admin activity",@"Latest 50 events",NO,^{TG26List *ed=List(w,@"Admin activity",slot);TG81Mark(ed);__weak TG26List *we=ed;Call(ed,@"channels.getAdminLog",@{@"channel":ch,@"q":@"",@"max_id":@0,@"min_id":@0,@"limit":@50},NO,^(NSDictionary *v){TG26List *l=we;NSDictionary *peers=Map(v);NSDateFormatter *date=[NSDateFormatter new];date.dateStyle=NSDateFormatterShortStyle;date.timeStyle=NSDateFormatterShortStyle;for(NSDictionary *event in Arr(v[@"events"])){NSDictionary *u=peers[[NSString stringWithFormat:@"user:%@",event[@"user_id"]]];NSString *action=event[@"action"][@"_"];NSString *label=[action hasPrefix:@"channelAdminLogEventAction"]?[action substringFromIndex:[@"channelAdminLogEventAction" length]]:action;TG81Add(l,@"activity",label?:@"Activity", [NSString stringWithFormat:@"%@ · %@",u[@"name"]?:@"Administrator",[date stringFromDate:[NSDate dateWithTimeIntervalSince1970:[event[@"date"] doubleValue]]]],NO,nil);}if(!l.items.count)[l tg81Status:@"No recent events." working:NO error:NO];Reload(l);});});
    if(ch&&creator&&[g[@"megagroup"] boolValue]){
        TG81Add(c,@"clock",@"Slow mode",@"Message sending interval",NO,^{TG26List *ed=List(w,@"Slow mode",slot);TG81Mark(ed);__weak TG26List *we=ed;
            Call(ed,@"channels.getFullChannel",@{@"channel":ch},NO,^(NSDictionary *v){TG26List *l=we;if(!l)return;NSDictionary *full=v[@"full_chat"];if(![full isKindOfClass:[NSDictionary class]]){[l tg81Status:@"Current slow mode unavailable." working:NO error:YES];return;}NSNumber *current=full[@"slowmode_seconds"]?:@0;
                for(NSNumber *n in @[@0,@10,@30,@60,@300,@900,@3600]){NSString *label=n.intValue?[NSString stringWithFormat:@"%@ seconds",n]:@"Off";TG81Add(l,nil,label,nil,NO,^{Call(we,@"channels.toggleSlowMode",@{@"channel":ch,@"seconds":n},YES,^(id result){(void)result;TG26List *a=we;for(NSUInteger i=0;i<a.items.count;i++){NSMutableDictionary *row=[a.items[i] mutableCopy];row[@"checked"]=@([row[@"title"] isEqual:label]);a.items[i]=row;}Reload(a);[a tg81Status:@"Slow mode updated." working:NO error:NO];});});NSMutableDictionary *row=[l.items.lastObject mutableCopy];row[@"checked"]=@([current isEqual:n]);l.items[l.items.count-1]=row;}Reload(l);
            });});
        TG81Add(c,@"topic",[g[@"forum"] boolValue]?@"Disable forum":@"Enable forum",@"Organize the group into topics",NO,^{Ask(w,@"Change forum mode?",@"This changes the group structure.",YES,^{Mut(w,@"channels.toggleForum",@{@"channel":ch,@"enabled":@(![g[@"forum"] boolValue]),@"tabs":@NO},^{TG26List *l=w;for(NSUInteger i=0;i<l.items.count;i++){NSDictionary *item=l.items[i];if([item[@"title"] isEqual:@"Enable forum"]||[item[@"title"] isEqual:@"Disable forum"]){NSMutableDictionary *r=[item mutableCopy];[r removeObjectForKey:@"run"];r[@"detail"]=@"Updated. Reopen Administration to change again.";l.items[i]=r;break;}}Reload(l);[l tg81Status:@"Forum mode updated." working:NO error:NO];});});});
    }
}
void TG80JoinPublic(UIViewController *owner,NSDictionary *dialog,NSString *slot){
    NSDictionary *ch=Channel(dialog);if(!ch||![dialog[@"peer"][@"left"] boolValue]||![dialog[@"peer"][@"username"] length]||!Visible(owner,slot))return;
    TG26List *screen=List(owner,@"Join public chat",slot);if(!screen)return;TG81Mark(screen);__weak TG26List *w=screen;
    Add(screen,dialog[@"name"],[NSString stringWithFormat:@"@%@",dialog[@"peer"][@"username"]],nil);NSMutableDictionary *row=[screen.items.lastObject mutableCopy];row[@"peerRow"]=dialog;screen.items[screen.items.count-1]=row;
    screen.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Join" style:UIBarButtonItemStyleDone target:screen action:@selector(tg81Commit)];
    screen.tg81Action=^{TG26List *c=w;if(!c||c.busy||!Visible(c,slot))return;c.busy=YES;c.navigationItem.rightBarButtonItem.enabled=NO;[c tg81Status:@"Joining…" working:YES error:NO];
        TG26RPC(@"channels.joinChannel",@{@"channel":ch},slot,YES,^(NSDictionary *v,NSString *e){TG26List *l=w;if(!l)return;l.busy=NO;if(!Visible(l,slot))return;if(e){BOOL requested=[e isEqual:@"INVITE_REQUEST_SENT"];[l tg81Status:requested?@"Join request submitted.":e working:NO error:!requested];l.tg81Action=nil;return;}l.tg81Action=nil;
            for(NSDictionary *raw in Arr(v[@"chats"])){NSDictionary *r=Row(raw);if([r[@"peerKey"] isEqual:dialog[@"peerKey"]]&&![raw[@"left"] boolValue]){[l tg81Status:@"Joined." working:NO error:NO];RouteRow(l,r,0,0,slot);return;}}[l tg81Status:@"Join acknowledged. Return to Chats to refresh membership." working:NO error:NO];
        });};
    [screen tg81Status:@"Join this public chat using your current account." working:NO error:NO];Reload(screen);
}
static void TG100PaidScreen(TG26List *,NSDictionary *,uint32_t);
static void TG109Revenue(TG26List *,NSDictionary *);
static void TG109MonoTopics(TG26List *,NSDictionary *);
static void TG109RecentLinks(TG26List *);
void TG80MessageInfo(UIViewController *owner,NSDictionary *dialog,uint32_t mid,BOOL outgoing,NSString *slot){
    NSDictionary *peer=TG26Peer(dialog),*ch=Channel(dialog);if(!peer||!mid)return;TG26List *c=List(owner,@"Message information",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    if(ch){TG81Add(c,@"link",@"Copy message link",@"Copy to clipboard",NO,^{Call(w,@"channels.exportMessageLink",@{@"channel":ch,@"id":@(mid)},NO,^(NSDictionary *v){NSString *link=v[@"link"];if(link.length){[UIPasteboard generalPasteboard].string=link;TG81SetDetail(w,@"Copy message link",@"Copied");}else [w tg81Status:@"Link unavailable." working:NO error:YES];});});
        TG81Add(c,@"eye",@"Views",@"Tap to load",NO,^{Call(w,@"messages.getMessagesViews",@{@"peer":peer,@"id":@[@(mid)],@"increment":@NO},NO,^(NSDictionary *v){NSDictionary *first=Arr(v[@"views"]).firstObject;NSNumber *views=first[@"views"];TG81SetDetail(w,@"Views",views?[NSString stringWithFormat:@"%@ views",views]:@"Unavailable");});});}
    if(ch&&[dialog[@"peer"][@"monoforum"] boolValue]&&([dialog[@"peer"][@"creator"] boolValue]||[dialog[@"peer"][@"admin_rights"] isKindOfClass:[NSDictionary class]]))
        Add(c,@"Original admin author",nil,^{Call(w,@"channels.getMessageAuthor",@{@"channel":ch,@"id":@(mid)},NO,^(NSDictionary *v){NSDictionary *r=Row(v);TG81SetDetail(w,@"Original admin author",r[@"name"]?:@"Unavailable");});});
    if(ch&&[dialog[@"peer"][@"broadcast"] boolValue])Add(c,@"Star reactions",@"Send Stars or change reaction privacy",^{TG100PaidScreen(w,dialog,mid);});
    if(outgoing&&[dialog[@"peerKey"] hasPrefix:@"user:"]&&![dialog[@"peer"][@"self"] boolValue])TG81Add(c,@"clock",@"Read date",@"Tap to load",NO,^{Call(w,@"messages.getOutboxReadDate",@{@"peer":peer,@"msg_id":@(mid)},NO,^(NSDictionary *v){NSNumber *n=v[@"date"];if(!n){TG81SetDetail(w,@"Read date",@"Unavailable");return;}NSDateFormatter *f=[NSDateFormatter new];f.dateStyle=NSDateFormatterMediumStyle;f.timeStyle=NSDateFormatterMediumStyle;TG81SetDetail(w,@"Read date",[f stringFromDate:[NSDate dateWithTimeIntervalSince1970:n.doubleValue]]);});});
    if(!c.items.count)[c tg81Status:@"No additional information available." working:NO error:NO];Reload(c);
}
static void RouteComment(UIViewController *owner,NSDictionary *channel,uint32_t post,uint32_t comment,NSString *slot){
 if(!Visible(owner,slot)||!post||!comment||![channel[@"peerKey"] hasPrefix:@"channel:"]||![channel[@"peer"][@"broadcast"] boolValue]){Error(owner,@"Invalid channel comment link");return;}
 __weak UIViewController *weak=owner;[TGHistoryService resolveDiscussion:channel post:post group:0 completion:^(NSDictionary *group,uint32_t root,NSString *error){UIViewController *c=weak;if(!Visible(c,slot))return;if(error||!group||!root){Error(c,error?:@"Discussion unavailable");return;}
 UIViewController *next=TG28OpenDiscussionResult(channel,group,post,root,comment);if(next)[c.navigationController pushViewController:next animated:TGThemeMotion()];
 }];
}
static void InviteLink(UIViewController *owner,NSString *hash,NSString *slot){
 __weak UIViewController *weak=owner;TG26RPC(@"messages.checkChatInvite",@{@"hash":hash},slot,NO,^(NSDictionary *v,NSString *err){UIViewController *c=weak;if(!Visible(c,slot))return;if(err){Error(c,err);return;}if([v[@"_"] isEqual:@"chatInviteAlready"]){RouteRow(c,Row(v[@"chat"]),0,0,slot);return;}if(v[@"subscription_pricing"]){Error(c,@"Paid invitations are not supported");return;}NSString *title=v[@"title"]?:v[@"chat"][@"title"]?:@"Group or channel";Ask(c,[NSString stringWithFormat:@"Join %@?",title],@"Your account will join or request access to this chat.",NO,^{if(!Visible(c,slot))return;TG26RPC(@"messages.importChatInvite",@{@"hash":hash},slot,YES,^(NSDictionary *r,NSString *e){if(!Visible(c,slot))return;if(e){Error(c,[e isEqual:@"INVITE_REQUEST_SENT"]?@"Join request sent":e);return;}NSArray *chats=Arr(r[@"chats"]);if(chats.count==1)RouteRow(c,Row(chats[0]),0,0,slot);else Error(c,@"Invitation accepted. Refresh chats.");});});});
}
static void StickerLink(UIViewController *owner,NSString *name,NSString *slot){
 NSDictionary *set=@{@"_":@"inputStickerSetShortName",@"short_name":name};__weak UIViewController *weak=owner;TG26RPC(@"messages.getStickerSet",@{@"stickerset":set,@"hash":@0},slot,NO,^(NSDictionary *r,NSString *err){UIViewController *c=weak;if(!Visible(c,slot))return;if(err){Error(c,err);return;}Ask(c,r[@"set"][@"title"]?:@"Sticker pack",@"Install this sticker pack?",NO,^{if(!Visible(c,slot))return;TGStickerInstallVerified(@{@"shortLookup":name},slot,^(NSDictionary *installed,NSString *e){if(Visible(c,slot))Error(c,e?: (installed?@"Sticker pack installed":@"Installation not confirmed"));});});});
}
static void TG103DeepLink(UIViewController *,NSString *,NSString *);
static void TG103SavedTools(TG26List *,NSDictionary *,NSDictionary *,void (^)(void));
static void TG103PeerTools(TG26List *,NSDictionary *);
static void TG100PhoneConfirmation(UIViewController *,NSString *,NSString *,NSString *);
BOOL TG26OpenLink(UIViewController *owner,NSString *raw){
 if(![raw isKindOfClass:[NSString class]]||!raw.length||raw.length>4096)return NO;
 NSString *lower=raw.lowercaseString;if([lower hasPrefix:@"t.me/"]||[lower hasPrefix:@"telegram.me/"]||[lower hasPrefix:@"www.t.me/"])raw=[@"https://" stringByAppendingString:raw];NSURLComponents *u=[NSURLComponents componentsWithString:raw];NSString *host=u.host.lowercaseString;BOOL tg=[u.scheme.lowercaseString isEqual:@"tg"];if(!tg&&![@[@"t.me",@"telegram.me",@"www.t.me",@"www.telegram.me"] containsObject:host?:@""])return NO;
 NSString *slot=TGCMCurrentSlot();if(!Visible(owner,slot))return YES;
 if(u.user.length||u.password.length||u.port||(!tg&&![@[@"https",@"http"] containsObject:u.scheme.lowercaseString?:@""])){Error(owner,@"Invalid Telegram link");return YES;}
 NSMutableDictionary *q=[NSMutableDictionary new];for(NSURLQueryItem *i in u.queryItems)if(i.name&&!q[i.name])q[i.name]=i.value?:@"";
 NSMutableArray *parts=[NSMutableArray new];for(NSString *p in [u.path componentsSeparatedByString:@"/"])if(p.length)[parts addObject:p];
 if((tg&&[host isEqual:@"confirmphone"]&&!u.path.length)||(!tg&&[u.path isEqual:@"/confirmphone"])){TG100PhoneConfirmation(owner,slot,q[@"phone"],q[@"hash"]);return YES;}
 if(tg&&host.length&&Token(host)&&!u.query.length&&!u.path.length&&![@[@"resolve",@"join",@"addlist",@"addstickers",@"login",@"confirmphone",@"proxy",@"socks"] containsObject:host]){TG103DeepLink(owner,slot,host);return YES;}
 if(tg){[parts removeAllObjects];if([host isEqual:@"resolve"]&&q[@"domain"]){[parts addObject:q[@"domain"]];if(q[@"post"])[parts addObject:q[@"post"]];}else if([host isEqual:@"join"]&&q[@"invite"])[parts addObjectsFromArray:@[@"joinchat",q[@"invite"]]];else if([host isEqual:@"addlist"]&&q[@"slug"])[parts addObjectsFromArray:@[@"addlist",q[@"slug"]]];else if([host isEqual:@"addstickers"]&&q[@"set"])[parts addObjectsFromArray:@[@"addstickers",q[@"set"]]];}
 if([parts.firstObject isEqual:@"s"])[parts removeObjectAtIndex:0];
 NSString *name=parts.firstObject?:@"",*low=name.lowercaseString;
 if([name hasPrefix:@"+"]&&parts.count==1&&Token([name substringFromIndex:1])){InviteLink(owner,[name substringFromIndex:1],slot);return YES;}
 if([low isEqual:@"joinchat"]&&parts.count==2&&Token(parts[1])){InviteLink(owner,parts[1],slot);return YES;}
 if([low isEqual:@"addlist"]&&parts.count==2&&Token(parts[1])){SharedJoin(owner,parts[1],slot);return YES;}
 if([low isEqual:@"addstickers"]&&parts.count==2&&Token(parts[1])){StickerLink(owner,parts[1],slot);return YES;}
 uint32_t comment=MessageID(q[@"comment"]);if(q[@"comment"]&&!comment){Error(owner,@"Invalid comment link");return YES;}
 if([low isEqual:@"c"]&&(parts.count==3||parts.count==4)){
 NSString *cid=parts[1];uint32_t mid=MessageID(parts.lastObject),topic=parts.count==4?MessageID(parts[2]):MessageID(q[@"thread"]);if(!mid||!cid.length||cid.length>19||[cid rangeOfCharacterFromSet:[[NSCharacterSet decimalDigitCharacterSet] invertedSet]].location!=NSNotFound){Error(owner,@"Invalid private post link");return YES;}NSString *key=[@"channel:" stringByAppendingString:cid];__weak UIViewController *weak=owner;TGCacheRead(@"dialogs:known",^(NSArray *rows){UIViewController *c=weak;if(!Visible(c,slot))return;for(NSDictionary *r in rows)if([r[@"peerKey"] isEqual:key]&&TG26Peer(r)){if(comment)RouteComment(c,r,mid,comment,slot);else RouteRow(c,r,topic,mid,slot);return;}Error(c,@"Private chat not available in this account");});return YES;}
 if(!Token(name)||name.length>32||[name containsString:@"-"]||parts.count>3||[@[@"joinchat",@"addlist",@"addstickers",@"addemoji",@"share",@"proxy",@"socks",@"login",@"iv",@"boost",@"confirmphone",@"c",@"s",@"invoice",@"giftcode",@"premium_offer",@"contact",@"m",@"nft",@"setlanguage",@"addtheme",@"bg"] containsObject:low]||q[@"startapp"]||q[@"startgroup"]){Error(owner,@"This Telegram link type is not supported");return YES;}
 uint32_t mid=parts.count>1?MessageID(parts.lastObject):0,topic=parts.count==3?MessageID(parts[1]):MessageID(q[@"thread"]);if((parts.count>1&&!mid)||(parts.count==3&&!topic)){Error(owner,@"Invalid Telegram message link");return YES;}
 __weak UIViewController *weak=owner;TG26RPC(@"contacts.resolveUsername",@{@"username":name},slot,NO,^(NSDictionary *v,NSString *err){UIViewController *c=weak;if(!Visible(c,slot))return;NSString *key=TGAdvancedPeerKey(v[@"peer"]);NSDictionary *r=key?Map(v)[key]:nil;if(err||!r){Error(c,err?:@"Username unavailable");return;}NSString *start=q[@"start"];if(start){NSDictionary *user=User(r),*p=TG26Peer(r);if(!user||!p||![r[@"peer"][@"bot"] boolValue]||!Token(start)||start.length>64){Error(c,@"Invalid bot start link");return;}Ask(c,[NSString stringWithFormat:@"Start %@?",r[@"name"]],@"Send the start parameter to this bot.",NO,^{if(!Visible(c,slot))return;TG26RPC(@"messages.startBot",@{@"bot":user,@"peer":p,@"random_id":@(Random()),@"start_param":start},slot,YES,^(id x,NSString *e){(void)x;if(!Visible(c,slot))return;if(e)Error(c,e);else RouteRow(c,r,0,0,slot);});});return;}if(comment)RouteComment(c,r,mid,comment,slot);else RouteRow(c,r,topic,mid,slot);});return YES;
}

void TG26SavedSource(UIViewController *owner,NSDictionary *row,NSString *slot,void (^refresh)(void)){
 NSDictionary *peer=TG26Peer(row);if(!peer)return;TG26List *c=List(owner,row[@"name"]?:@"Saved source",slot);if(!c)return;__weak TG26List *weak=c;BOOL pinned=[row[@"pinned"] boolValue];Add(c,pinned?@"Unpin saved source":@"Pin saved source",nil,^{TG26List *s=weak;Mut(s,@"messages.toggleSavedDialogPin",@{@"peer":@{@"_":@"inputDialogPeer",@"peer":peer},@"pinned":@(!pinned)},^{Finish(s,refresh);});});TG81Mark(c);TG103SavedTools(c,row,peer,refresh);Reload(c);
}

// Layer 225 activity, draft navigation and message details. No RPC is issued while constructing a context menu.
static NSString *TG33ReactionName(NSDictionary *r){return r[@"emoticon"]?:([r[@"_"] isEqual:@"reactionCustomEmoji"]?[NSString stringWithFormat:@"Custom emoji %@",r[@"document_id"]]:@"Reaction");}
static NSString *TG33MessageText(NSDictionary *m){NSString *s=m[@"message"];return s.length?s:@"Media attachment";}
static void TG33UnreadPage(TG26List *c,NSDictionary *d,BOOL reactions,uint32_t offset,NSMutableSet *seen);
static void TG33ReadPage(TG26List *c,NSDictionary *d,BOOL reactions,NSUInteger remaining){
 __weak TG26List *w=c;Call(c,reactions?@"messages.readReactions":@"messages.readMentions",@{@"peer":TG26Peer(d)},YES,^(NSDictionary *r){
 TG26List *s=w;if(![r[@"_"] isEqual:@"messages.affectedHistory"]){Error(s,@"Unexpected read response");return;}
 if([r[@"offset"] intValue]>0){if(remaining>1)TG33ReadPage(s,d,reactions,remaining-1);else Error(s,@"More unread activity remains. Refresh before continuing.");return;}
 TG33UnreadPage(s,d,reactions,0,[NSMutableSet new]);});
}
static void TG33UnreadPage(TG26List *c,NSDictionary *d,BOOL reactions,uint32_t offset,NSMutableSet *seen){
 __weak TG26List *w=c;Call(c,reactions?@"messages.getUnreadReactions":@"messages.getUnreadMentions",@{@"peer":TG26Peer(d),@"offset_id":@(offset),@"add_offset":@0,@"limit":@50,@"max_id":@0,@"min_id":@0},NO,^(NSDictionary *r){
 TG26List *s=w;if(!offset){[s.items removeAllObjects];[seen removeAllObjects];Add(s,@"Mark all as read",nil,^{Ask(w,@"Mark activity as read?",@"Only this chat's selected activity type will be marked read.",NO,^{TG33ReadPage(w,d,reactions,8);});});}else if(s.items.count)[s.items removeLastObject];
 NSArray *messages=Arr(r[@"messages"]);uint32_t next=0;
 for(NSDictionary *m in messages){uint32_t mid=[m[@"id"] unsignedIntValue];if(!mid||mid>INT32_MAX||![TGAdvancedPeerKey(m[@"peer_id"]) isEqual:d[@"peerKey"]])continue;if(!offset||mid<offset)next=next?MIN(next,mid):mid;if([seen containsObject:@(mid)]||![m[@"_"] isEqual:@"message"])continue;[seen addObject:@(mid)];uint32_t topic=[m[@"reply_to"][@"forum_topic"] boolValue]?[m[@"reply_to"][@"reply_to_top_id"] unsignedIntValue]:0;if(!topic&&[m[@"reply_to"][@"forum_topic"] boolValue])topic=[m[@"reply_to"][@"reply_to_msg_id"] unsignedIntValue];Add(s,TG33MessageText(m),nil,^{RouteRow(w,d,topic,mid,w.slot);});}
 if(!seen.count)Add(s,@"No unread activity returned",nil,nil);
 if(messages.count>=50&&next&&(!offset||next<offset))Add(s,@"Load more",nil,^{TG33UnreadPage(w,d,reactions,next,seen);});Reload(s);});
}
void TG33OpenUnread(UIViewController *owner,NSDictionary *d,BOOL reactions,NSString *slot){
 if(!TG26Peer(d))return;TG26List *c=List(owner,reactions?@"Unread reactions":@"Unread mentions",slot);if(c)TG33UnreadPage(c,d,reactions,0,[NSMutableSet new]);
}
void TG33OpenActivity(UIViewController *owner,NSString *slot){
 TG26List *c=List(owner,@"Unread activity",slot);if(!c)return;__weak TG26List *w=c;
 TGCacheRead(@"dialogs:known",^(NSArray *rows){TG26List *s=w;if(!s||!TGCMSlotValid(slot)||s.navigationController.topViewController!=s)return;
 for(NSDictionary *d in rows){if(!TG26Peer(d))continue;NSUInteger a=[d[@"tgUnreadMentions"] unsignedIntegerValue],b=[d[@"tgUnreadReactions"] unsignedIntegerValue];if(!a&&!b)continue;Add(s,d[@"name"],[NSString stringWithFormat:@"%lu mentions · %lu reactions",(unsigned long)a,(unsigned long)b],^{TG26List *detail=List(w,d[@"name"],slot);__weak TG26List *wd=detail;Add(detail,@"Unread mentions",nil,^{TG33OpenUnread(wd,d,NO,slot);});Add(detail,@"Unread reactions",nil,^{TG33OpenUnread(wd,d,YES,slot);});Reload(detail);});}
 if(!s.items.count)Add(s,@"No activity in cached chats",@"Refresh Chats for current counts",nil);Reload(s);});
}
static NSString *TG33Date(NSNumber *n){return n.doubleValue?[NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:n.doubleValue] dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle]:@"";}
void TG33OpenReaders(UIViewController *owner,NSDictionary *d,uint32_t mid,NSString *slot){
 if(!mid||!TG26Peer(d))return;TG26List *c=List(owner,@"Read by",slot);if(!c)return;__weak TG26List *w=c;
 Call(c,@"messages.getMessageReadParticipants",@{@"peer":TG26Peer(d),@"msg_id":@(mid)},NO,^(id r){
 TGCacheRead(@"dialogs:known",^(NSArray *known){TG26List *s=w;if(!Visible(s,slot))return;NSMutableDictionary *names=[NSMutableDictionary new];for(NSDictionary *row in known)if(row[@"peerKey"]&&row[@"name"])names[row[@"peerKey"]]=row[@"name"];
 for(NSDictionary *p in Arr(r)){if(!p[@"user_id"])continue;NSString *key=[NSString stringWithFormat:@"user:%@",p[@"user_id"]];Add(s,names[key]?:[NSString stringWithFormat:@"User %@",p[@"user_id"]],TG33Date(p[@"date"]),nil);}if(!s.items.count)Add(s,@"No read receipts returned",nil,nil);Reload(s);});});
}
static void TG33ReactionPage(TG26List *c,NSDictionary *d,uint32_t mid,NSString *offset,NSMutableSet *seen){
 NSMutableDictionary *args=[@{@"peer":TG26Peer(d),@"id":@(mid),@"limit":@50} mutableCopy];if(offset.length)args[@"offset"]=offset;__weak TG26List *w=c;
 Call(c,@"messages.getMessageReactionsList",args,NO,^(NSDictionary *r){TG26List *s=w;if(offset.length&&s.items.count)[s.items removeLastObject];NSDictionary *peers=Map(r);
 for(NSDictionary *p in Arr(r[@"reactions"])){NSString *key=TGAdvancedPeerKey(p[@"peer_id"]);NSDictionary *reaction=p[@"reaction"];if(!key||!reaction)continue;NSString *name=TG33ReactionName(reaction),*unique=[NSString stringWithFormat:@"%@:%@",key,name];if([seen containsObject:unique])continue;[seen addObject:unique];NSDictionary *participant=peers[key];void (^action)(void)=nil;if(TG26Peer(participant))action=^{TG99ReactionActions(w,d,participant,mid);};Add(s,participant[@"name"]?:key,TG33Date(p[@"date"]),action);TG92Attach(s,@"tg99Reaction",reaction[@"document_id"]?:reaction[@"emoticon"]);}
 NSString *next=r[@"next_offset"];if(next.length&&![next isEqual:offset]&&![seen containsObject:@[@"offset",next]]){[seen addObject:@[@"offset",next]];Add(s,@"Load more",nil,^{TG33ReactionPage(w,d,mid,next,seen);});}if(!s.items.count)Add(s,@"No reactions returned",nil,nil);Reload(s);});
}
void TG33OpenReactions(UIViewController *owner,NSDictionary *d,uint32_t mid,NSString *slot){
 if(!mid||!TG26Peer(d))return;TG26List *c=List(owner,@"Reactions",slot);if(c){TG81Mark(c);__weak TG26List *w=c;c.refreshOnReturn=^{[w.items removeAllObjects];TG33ReactionPage(w,d,mid,nil,[NSMutableSet new]);};TG33ReactionPage(c,d,mid,nil,[NSMutableSet new]);}
}
void TG33OpenDrafts(UIViewController *owner,NSString *slot){
 TG26List *c=List(owner,@"Cloud drafts",slot);if(!c)return;__weak TG26List *w=c;
 Call(c,@"messages.getAllDrafts",@{},NO,^(NSDictionary *r){TG26List *s=w;NSDictionary *peers=Map(r);NSArray *events=r[@"update"]?@[r[@"update"]]:Arr(r[@"updates"]);NSMutableSet *seen=[NSMutableSet new];
 for(NSDictionary *e in events){if(![e[@"_"] isEqual:@"updateDraftMessage"]||e[@"saved_peer_id"])continue;NSDictionary *draft=e[@"draft"];if(![draft[@"_"] isEqual:@"draftMessage"]||![draft[@"message"] length])continue;NSDictionary *d=peers[TGAdvancedPeerKey(e[@"peer"])?:@""];if(!TG26Peer(d))continue;uint32_t topic=[e[@"top_msg_id"] unsignedIntValue];NSString *key=[NSString stringWithFormat:@"%@:%u",d[@"peerKey"],topic];if([seen containsObject:key])continue;[seen addObject:key];
 Add(s,topic?[NSString stringWithFormat:@"%@ · Topic %u",d[@"name"],topic]:d[@"name"],draft[@"message"],^{TG26List *v=w;if(topic){RouteRow(v,d,topic,0,slot);return;}if(Visible(v,slot))[v.navigationController pushViewController:[[TGConversationController alloc]initWithDialog:d] animated:TGThemeMotion()];});}
 if(!s.items.count)Add(s,@"No supported cloud drafts returned",nil,nil);TG81Mark(s);TG81Add(s,@"remove",@"Clear all cloud drafts",@"Delete server drafts on all devices",YES,^{Ask(w,@"Clear every cloud draft?",@"This affects all connected devices.",YES,^{Mut(w,@"messages.clearAllDrafts",@{},^{[w.items removeAllObjects];Add(w,@"Server drafts cleared",nil,nil);Reload(w);});});});Reload(s);});
}
static BOOL TG33TagSupported(NSDictionary *r){return ([r[@"_"] isEqual:@"reactionEmoji"]&&[r[@"emoticon"] length])||([r[@"_"] isEqual:@"reactionCustomEmoji"]&&[r[@"document_id"] unsignedLongLongValue]);}
static void TG33ToggleTag(TG26List *c,NSDictionary *d,uint32_t mid,NSDictionary *tag){
 __weak TG26List *w=c;Call(c,@"messages.getMessages",@{@"id":@[@{@"_":@"inputMessageID",@"id":@(mid)}]},NO,^(NSDictionary *v){TG26List *s=w;NSDictionary *message=nil;for(NSDictionary *m in Arr(v[@"messages"]))if([m[@"id"] unsignedIntValue]==mid&&[m[@"_"] isEqual:@"message"]&&[TGAdvancedPeerKey(m[@"peer_id"]) isEqual:d[@"peerKey"]]){message=m;break;}
 if(!message){Error(s,@"Saved message unavailable");return;}NSDictionary *r=message[@"reactions"];if([r[@"min"] boolValue]||(r&&![r[@"reactions_as_tags"] boolValue]&&[r[@"results"] count])){Error(s,@"Complete tag state unavailable");return;}
 NSMutableArray *chosen=[NSMutableArray new];BOOL remove=NO;NSArray *ordered=[Arr(r[@"results"]) sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [(a[@"chosen_order"]?:@0) compare:(b[@"chosen_order"]?:@0)];}];
 for(NSDictionary *entry in ordered){if(!entry[@"chosen_order"])continue;NSDictionary *old=entry[@"reaction"];if(!TG33TagSupported(old)){Error(s,@"Unsupported existing tag; no changes sent");return;}if([old isEqual:tag])remove=YES;else if(![chosen containsObject:old])[chosen addObject:old];}
 if(!remove)[chosen addObject:tag];Call(s,@"messages.sendReaction",@{@"peer":Obj(@"inputPeerSelf"),@"msg_id":@(mid),@"reaction":chosen},YES,^(id result){(void)result;Error(w,remove?@"Tag removed":@"Tag added");});});
}
void TG33OpenSavedTagPicker(UIViewController *owner,NSDictionary *d,uint32_t mid,NSString *slot){
 if(!mid||![d[@"peer"][@"self"] boolValue])return;TG26List *c=List(owner,@"Toggle saved tag",slot);if(!c)return;__weak TG26List *w=c;
 Call(c,@"messages.getSavedReactionTags",@{@"hash":@0},NO,^(NSDictionary *r){TG26List *s=w;NSMutableArray *tags=[NSMutableArray new];for(NSDictionary *t in Arr(r[@"tags"])){NSDictionary *tag=t[@"reaction"];if(!TG33TagSupported(tag)||[tags containsObject:tag])continue;[tags addObject:tag];Add(s,t[@"title"]?:TG33ReactionName(tag),TG33ReactionName(tag),^{TG33ToggleTag(w,d,mid,tag);});}
 Reload(s);Call(s,@"messages.getDefaultTagReactions",@{@"hash":@0},NO,^(NSDictionary *recommended){TG26List *owner=w;for(NSDictionary *tag in Arr(recommended[@"reactions"])){if(!TG33TagSupported(tag)||[tags containsObject:tag])continue;[tags addObject:tag];Add(owner,TG33ReactionName(tag),@"Recommended tag",^{TG33ToggleTag(w,d,mid,tag);});}Reload(owner);});});
}

// Forward navigation uses real peer identities only. Never resolve a hidden name as a username.
void TG36OpenForward(UIViewController *owner,NSDictionary *dialog,NSDictionary *row,NSString *slot){
 if(!Visible(owner,slot))return;BOOL saved=[dialog[@"peer"][@"self"] boolValue]&&[row[@"tgForwardSavedKey"] length]&&[row[@"tgForwardSavedID"] unsignedIntValue];
 NSString *key=saved?row[@"tgForwardSavedKey"]:row[@"forwardPeerKey"];if(!key.length)return;
 uint32_t mid=saved?[row[@"tgForwardSavedID"] unsignedIntValue]:([key hasPrefix:@"channel:"]?[row[@"forwardPostID"] unsignedIntValue]:0);
 NSDictionary *peer=saved?row[@"tgForwardSavedOrigin"]:row[@"tgForwardOrigin"];
 if([key isEqual:dialog[@"peerKey"]])peer=dialog;
 if([peer[@"peerKey"] isEqual:key]&&TG26Peer(peer)){OpenRow(owner,peer,mid);return;}
 __weak UIViewController *w=owner;TGCacheRead(@"dialogs:known",^(NSArray *rows){UIViewController *c=w;if(!Visible(c,slot))return;for(NSDictionary *d in rows)if([d[@"peerKey"] isEqual:key]&&TG26Peer(d)){OpenRow(c,d,mid);return;}NSDictionary *context=TG26Peer(dialog);NSNumber *source=row[@"id"];NSArray *parts=[key componentsSeparatedByString:@":"];uint64_t pid=parts.count==2?[parts[1] longLongValue]:0;if(!context||![source unsignedIntValue]||!pid){Error(c,@"Original chat unavailable");return;}
 BOOL channel=[key hasPrefix:@"channel:"],user=[key hasPrefix:@"user:"];
 if(!channel&&!user){Error(c,@"Original chat unavailable");return;}
 NSDictionary *arg=channel?@{@"_":@"inputChannelFromMessage",@"peer":context,@"msg_id":source,@"channel_id":@(pid)}:@{@"_":@"inputUserFromMessage",@"peer":context,@"msg_id":source,@"user_id":@(pid)};
 TG26RPC(channel?@"channels.getChannels":@"users.getUsers",@{@"id":@[arg]},slot,NO,^(id result,NSString *err){UIViewController *v=w;if(!Visible(v,slot))return;NSArray *peers=channel?Arr(result[@"chats"]):Arr(result);for(NSDictionary *raw in peers){NSDictionary *d=Row(raw);if([d[@"peerKey"] isEqual:key]&&TG26Peer(d)){OpenRow(v,d,mid);return;}}Error(v,err?:@"Original chat unavailable or access denied");});});
}
static NSDictionary *TG36Doc(NSDictionary *d){
 if(![d[@"id"] unsignedLongLongValue]||![d[@"access_hash"] unsignedLongLongValue]||![d[@"file_reference"] isKindOfClass:[NSData class]])return nil;
 return @{@"_":@"inputDocument",@"id":d[@"id"],@"access_hash":d[@"access_hash"],@"file_reference":d[@"file_reference"]};
}
static void TG36InlinePage(TG26List *c,NSDictionary *d,NSDictionary *bot,NSString *query,NSString *offset,NSMutableSet *offsets,NSUInteger pages){
 __weak TG26List *w=c;Call(c,@"messages.getInlineBotResults",@{@"bot":bot,@"peer":TG26Peer(d),@"query":query,@"offset":offset?:@""},NO,^(NSDictionary *v){
 TG26List *s=w;if(!offset.length)[s.items removeAllObjects];else if(s.items.count)[s.items removeLastObject];
 NSNumber *qid=v[@"query_id"];if(!qid){Error(s,@"Invalid bot response");return;}
 for(NSDictionary *result in Arr(v[@"results"])){NSString *rid=result[@"id"];if(!rid.length)continue;NSString *title=result[@"title"]?:result[@"type"]?:@"Inline result";NSString *detail=result[@"description"]?:result[@"send_message"][@"message"]?:result[@"type"];
 Add(s,title,detail,^{TG26List *x=w;Ask(x,@"Send inline result?",title,NO,^{if(!Visible(x,x.slot)||!TGForwardWritable(d,[NSSet setWithObject:@"send_inline"]))return;Call(x,@"messages.sendInlineBotResult",@{@"peer":TG26Peer(d),@"random_id":@(Random()),@"query_id":qid,@"id":rid},YES,^(id reply){(void)reply;[w.navigationController popViewControllerAnimated:TGThemeMotion()];});});});}
 NSString *next=v[@"next_offset"];if(next.length&&pages<10&&![offsets containsObject:next]){[offsets addObject:next];Add(s,@"Load more",nil,^{TG36InlinePage(w,d,bot,query,next,offsets,pages+1);});}
 if(!s.items.count)Add(s,@"No results",nil,nil);Reload(s);});
}
void TG36OpenInline(UIViewController *owner,NSDictionary *d,NSString *slot,NSString *initial,BOOL gif){
 if(!Visible(owner,slot)||!TG26Peer(d)||!TGForwardWritable(d,[NSSet setWithObject:gif?@"send_gifs":@"send_inline"]))return;TG26List *c=List(owner,gif?@"GIF search":@"Inline bot",slot);if(!c)return;__weak TG26List *w=c;
 Add(c,@"Search",gif?@"GIF keywords":@"@botname query",^{TG26List *s=w;Input(s,gif?@"GIF search":@"Inline bot query",gif?@"":([initial hasPrefix:@"@"]?initial:@""),^(NSString *value){
 NSString *name=@"gif",*query=value?:@"";if(!gif){NSString *trim=[query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];NSRange space=[trim rangeOfCharacterFromSet:[NSCharacterSet whitespaceCharacterSet]];name=space.location==NSNotFound?trim:[trim substringToIndex:space.location];query=space.location==NSNotFound?@"":[trim substringFromIndex:space.location+1];if([name hasPrefix:@"@"])name=[name substringFromIndex:1];}
 if(!name.length||name.length>64||[name rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"] invertedSet]].location!=NSNotFound||[query lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>512){Error(s,@"Invalid bot name or query");return;}
 Call(s,@"contacts.resolveUsername",@{@"username":name},NO,^(NSDictionary *r){NSDictionary *row=Map(r)[TGAdvancedPeerKey(r[@"peer"])?:@""];NSDictionary *bot=User(row);if(!bot||![row[@"peer"][@"bot"] boolValue]||!row[@"peer"][@"bot_inline_placeholder"]||[row[@"peer"][@"bot_inline_geo"] boolValue]){Error(w,@"Inline bot unavailable or requires location");return;}TG36InlinePage(w,d,bot,query,nil,[NSMutableSet new],0);});});});Reload(c);
}
void TG36SaveGIF(UIViewController *owner,NSDictionary *doc,NSString *slot){
 NSDictionary *input=TG36Doc(doc);if(!input||!Visible(owner,slot))return;__weak UIViewController *w=owner;TG26RPC(@"messages.saveGif",@{@"id":input,@"unsave":@NO},slot,YES,^(id r,NSString *e){if(Visible(w,slot))Error(w,e?:([r boolValue]?@"GIF saved":@"Server did not confirm"));});
}
static void TG36GIFList(TG26List *c,NSDictionary *dialog){
 __weak TG26List *w=c;Call(c,@"messages.getSavedGifs",@{@"hash":@0},NO,^(NSDictionary *r){TG26List *s=w;[s.items removeAllObjects];for(NSDictionary *raw in Arr(r[@"gifs"])){NSDictionary *input=TG36Doc(raw);if(!input)continue;NSDictionary *d=TGDocumentMetadata(@{@"document":raw});NSString *title=d[@"name"]?:@"GIF";Add(s,title,nil,^{TG26List *x=List(w,title,w.slot);__weak TG26List *wx=x;Add(x,@"Send GIF",nil,^{Ask(wx,@"Send GIF?",nil,NO,^{if(!TGForwardWritable(dialog,[NSSet setWithObject:@"send_gifs"])){Error(wx,@"GIF sending not permitted");return;}Call(wx,@"messages.sendMedia",@{@"peer":TG26Peer(dialog),@"media":@{@"_":@"inputMediaDocument",@"id":input},@"message":@"",@"random_id":@(Random())},YES,^(id v){(void)v;[wx.navigationController popToViewController:w animated:TGThemeMotion()];});});});Add(x,@"Remove from saved GIFs",nil,^{Ask(wx,@"Remove GIF?",nil,YES,^{Call(wx,@"messages.saveGif",@{@"id":input,@"unsave":@YES},YES,^(id v){(void)v;w.needsRefresh=YES;[wx.navigationController popViewControllerAnimated:TGThemeMotion()];});});});Reload(x);});}if(!s.items.count)Add(s,@"No saved GIFs",nil,nil);Reload(s);});
}
void TG36OpenGIFs(UIViewController *owner,NSDictionary *d,NSString *slot){if(!TG26Peer(d))return;TG26List *c=List(owner,@"Saved GIFs",slot);if(c){__weak TG26List *w=c;c.refreshOnReturn=^{TG36GIFList(w,d);};TG36GIFList(c,d);}}

static BOOL TG36Algo(NSDictionary *a){return [a[@"_"] isEqual:@"passwordKdfAlgoSHA256SHA256PBKDF2HMACSHA512iter100000SHA256ModPow"]&&[a[@"salt1"] isKindOfClass:[NSData class]]&&[a[@"salt2"] isKindOfClass:[NSData class]]&&[a[@"p"] isKindOfClass:[NSData class]];}
static void TG36SecurityLoad(TG26List *c);
static void TG36PasswordSubmit(TG26List *c,NSDictionary *state,NSMutableData *old,NSMutableData *fresh,NSString *hint,NSString *email,BOOL remove){
 NSString *slot=c.slot;__weak TG26List *w=c;if(!Visible(c,slot)){if(old.length)OPENSSL_cleanse(old.mutableBytes,old.length);if(fresh.length)OPENSSL_cleanse(fresh.mutableBytes,fresh.length);return;}c.busy=YES;
 dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{
 NSMutableDictionary *settings=[@{@"_":@"account.passwordInputSettings"} mutableCopy];NSDictionary *proof=Obj(@"inputCheckPasswordEmpty");BOOL ok=YES;
 if([state[@"has_password"] boolValue]){NSDictionary *a=state[@"current_algo"];NSData *s1=a[@"salt1"],*s2=a[@"salt2"],*p=a[@"p"],*b=state[@"srp_B"];uint8_t A[256],M[32];ok=TG36Algo(a)&&[b isKindOfClass:[NSData class]]&&state[@"srp_id"]&&TGLoginSRP(old.bytes,old.length,s1.bytes,s1.length,s2.bytes,s2.length,[a[@"g"] unsignedIntValue],p.bytes,p.length,b.bytes,b.length,A,M);if(ok)proof=@{@"_":@"inputCheckPasswordSRP",@"srp_id":state[@"srp_id"],@"A":[NSData dataWithBytes:A length:256],@"M1":[NSData dataWithBytes:M length:32]};OPENSSL_cleanse(A,256);OPENSSL_cleanse(M,32);}
 if(ok&&(remove||fresh.length)){NSDictionary *algo=state[@"new_algo"];ok=TG36Algo(algo);if(ok){NSMutableDictionary *a=[algo mutableCopy];NSData *s1=a[@"salt1"],*s2=a[@"salt2"],*p=a[@"p"];NSMutableData *salt=[s1 mutableCopy];uint8_t rnd[32],verifier[256];ok=RAND_bytes(rnd,32)==1;if(ok){[salt appendBytes:rnd length:32];a[@"salt1"]=salt;ok=remove||TG36PasswordVerifier(fresh.bytes,fresh.length,salt.bytes,salt.length,s2.bytes,s2.length,[a[@"g"] unsignedIntValue],p.bytes,p.length,verifier);}if(ok){settings[@"new_algo"]=a;settings[@"new_password_hash"]=remove?[NSData data]:[NSData dataWithBytes:verifier length:256];settings[@"hint"]=remove?@"":hint?:@"";}OPENSSL_cleanse(rnd,32);OPENSSL_cleanse(verifier,256);}}
 if(email.length)settings[@"email"]=email;
 if(old.length)OPENSSL_cleanse(old.mutableBytes,old.length);if(fresh.length)OPENSSL_cleanse(fresh.mutableBytes,fresh.length);
 dispatch_async(dispatch_get_main_queue(),^{TG26List *s=w;s.busy=NO;if(!Visible(s,slot))return;if(!ok){Error(s,@"Password algorithm or SRP parameters unsupported");return;}
 s.busy=YES;TG26RPC(@"account.updatePasswordSettings",@{@"password":proof,@"new_settings":settings},slot,YES,^(id value,NSString *e){TG26List *v=w;v.busy=NO;if(!Visible(v,slot))return;if(e.length&&[e rangeOfString:@"EMAIL_UNCONFIRMED"].location!=NSNotFound){TG36SecurityLoad(v);return;}if(e){Error(v,e);return;}if([value boolValue])TG36SecurityLoad(v);else Error(v,@"Password change not confirmed");});});
 }});
}
static void TG36PasswordForm(TG26List *c,NSDictionary *state,BOOL remove,BOOL emailOnly){
 if(!Visible(c,c.slot))return;if([state[@"has_secure_values"] boolValue]){Error(c,@"Telegram Passport data is present. This build cannot safely migrate it; use a supported client.");return;}
 BOOL has=[state[@"has_password"] boolValue];if((remove||emailOnly)&&!has)return;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:remove?@"Disable two-step verification?":emailOnly?@"Update recovery email":has?@"Change password":@"Set password" message:remove?@"This reduces account protection. Enter the current password to confirm.":@"Passwords are used only to generate the SRP proof. Keep recovery access available." preferredStyle:UIAlertControllerStyleAlert];
 if(has)[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.secureTextEntry=YES;f.placeholder=@"Current password";f.autocorrectionType=UITextAutocorrectionTypeNo;}];
 if(!remove&&!emailOnly){for(NSString *label in @[@"New password",@"Confirm new password"])[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.secureTextEntry=YES;f.placeholder=label;f.autocorrectionType=UITextAutocorrectionTypeNo;}];[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"Password hint (optional)";}];}
 if(!remove)[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=emailOnly?@"New recovery email":@"Recovery email (optional)";f.keyboardType=UIKeyboardTypeEmailAddress;f.autocapitalizationType=UITextAutocapitalizationTypeNone;f.autocorrectionType=UITextAutocorrectionTypeNo;}];
 __weak TG26List *w=c;__weak UIAlertController *wa=a;[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 [a addAction:[UIAlertAction actionWithTitle:remove?@"Disable":@"Continue" style:remove?UIAlertActionStyleDestructive:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSArray *fields=wa.textFields;NSUInteger i=0;NSString *old=has?[fields[i++] text]:@"",*fresh=@"",*confirm=@"",*hint=@"",*email=@"";
 if(!remove&&!emailOnly){fresh=[fields[i++] text];confirm=[fields[i++] text];hint=[fields[i++] text]?:@"";}if(!remove)email=[fields[i++] text]?:@"";
 if((has&&!old.length)||(!remove&&!emailOnly&&(!fresh.length||![fresh isEqual:confirm]||[hint isEqual:fresh]))||(emailOnly&&!email.length)||[fresh lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096||[old lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>4096){for(UITextField *f in fields)f.text=@"";After(w,^{Error(w,@"Password fields are invalid or do not match");});return;}
 NSMutableData *op=[[old dataUsingEncoding:NSUTF8StringEncoding] mutableCopy],*np=[[fresh dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];for(UITextField *f in fields)f.text=@"";
 After(w,^{TG36PasswordSubmit(w,state,op,np,hint,email,remove);});}]];
 [c presentViewController:a animated:TGThemeMotion() completion:nil];
}
static void TG36SecurityLoad(TG26List *c){
 __weak TG26List *w=c;Call(c,@"account.getPassword",@{},NO,^(NSDictionary *state){TG26List *s=w;[s.items removeAllObjects];BOOL has=[state[@"has_password"] boolValue];Add(s,@"Two-step verification",has?@"Enabled":@"Disabled",nil);
 Add(s,has?@"Change password":@"Set password",nil,^{Call(w,@"account.getPassword",@{},NO,^(NSDictionary *r){TG36PasswordForm(w,r,NO,NO);});});
 if(has){Add(s,@"Update recovery email",[state[@"has_recovery"] boolValue]?@"Configured":@"Not configured",^{Call(w,@"account.getPassword",@{},NO,^(NSDictionary *r){TG36PasswordForm(w,r,NO,YES);});});Add(s,@"Disable two-step verification",nil,^{Call(w,@"account.getPassword",@{},NO,^(NSDictionary *r){TG36PasswordForm(w,r,YES,NO);});});}
 if([state[@"email_unconfirmed_pattern"] length]){Add(s,@"Confirm recovery email",state[@"email_unconfirmed_pattern"],^{Input(w,@"Email verification code",@"",^(NSString *code){if(code.length)Mut(w,@"account.confirmPasswordEmail",@{@"code":code},^{TG36SecurityLoad(w);});});});Add(s,@"Resend email code",nil,^{Mut(w,@"account.resendPasswordEmail",@{},^{TG36SecurityLoad(w);});});TG81Add(s,@"remove",@"Cancel pending email confirmation",nil,YES,^{Ask(w,@"Cancel pending email confirmation?",nil,NO,^{Mut(w,@"account.cancelPasswordEmail",@{},^{TG36SecurityLoad(w);});});});}
 TG88SecurityTools(s,state);Add(s,@"Refresh",nil,^{TG36SecurityLoad(w);});Reload(s);});
}
static void TG80NotificationLoad(TG26List *c,NSString *kind){
    __weak TG26List *w=c;NSDictionary *peer=Obj(kind);
    Call(c,@"account.getNotifySettings",@{@"peer":peer},NO,^(NSDictionary *v){TG26List *s=w;if(!s)return;[s.items removeAllObjects];NSNumber *until=v[@"mute_until"];BOOL muted=until.doubleValue>[[NSDate date] timeIntervalSince1970];
        TG81Add(s,@"bell",@"Notifications",muted?@"Muted on the server":@"Enabled on the server",NO,^{NSMutableDictionary *settings=[@{@"_":@"inputPeerNotifySettings",@"mute_until":muted?@0:@2147483647} mutableCopy];if(v[@"show_previews"])settings[@"show_previews"]=v[@"show_previews"];if(v[@"silent"])settings[@"silent"]=v[@"silent"];if(v[@"ios_sound"])settings[@"sound"]=v[@"ios_sound"];if(v[@"stories_muted"])settings[@"stories_muted"]=v[@"stories_muted"];if(v[@"stories_hide_sender"])settings[@"stories_hide_sender"]=v[@"stories_hide_sender"];if(v[@"stories_ios_sound"])settings[@"stories_sound"]=v[@"stories_ios_sound"];
            Mut(w,@"account.updateNotifySettings",@{@"peer":peer,@"settings":settings},^{TG80NotificationLoad(w,kind);});});
        NSMutableDictionary *row=[s.items.lastObject mutableCopy];row[@"toggle"]=@(!muted);s.items[s.items.count-1]=row;
        TG81Add(s,@"refresh",@"Refresh",nil,NO,^{TG80NotificationLoad(w,kind);});Reload(s);
        [s tg81Status:@"Server settings also apply to other connected devices. This client does not register for push notifications." working:NO error:NO];
    });
}
static void TG99ContactNotification(TG26List *);
void TG80OpenNotifications(UIViewController *owner,NSString *slot){
    TG26List *c=List(owner,@"Notifications",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Add(c,@"Background sync",TG100BackgroundEnabled(slot)?@"On · opportunistic, no APNS":@"Off · no APNS",^{BOOL enabled=!TG100BackgroundEnabled(slot);TG100SetBackgroundEnabled(slot,enabled);TG81SetDetail(w,@"Background sync",enabled?@"On · opportunistic, no APNS":@"Off · no APNS");});
    NSArray *titles=@[@"Private chats",@"Groups",@"Channels"],*kinds=@[@"inputNotifyUsers",@"inputNotifyChats",@"inputNotifyBroadcasts"],*icons=@[@"message",@"group",@"channel"];
    for(NSUInteger i=0;i<titles.count;i++){NSString *kind=kinds[i],*title=titles[i];TG81Add(c,icons[i],title,@"Notification settings",NO,^{TG26List *s=List(w,title,slot);TG81Mark(s);if(s){__weak TG26List *ws=s;TG81Add(s,@"refresh",@"Refresh",nil,NO,^{TG80NotificationLoad(ws,kind);});Reload(s);TG80NotificationLoad(s,kind);}});}
    TG81Add(c,@"list",@"Notification exceptions",@"Chats with custom settings",NO,^{TG26List *ed=List(w,@"Notification exceptions",slot);TG81Mark(ed);__weak TG26List *we=ed;Call(ed,@"account.getNotifyExceptions",@{},NO,^(NSDictionary *v){TG26List *l=we;NSDictionary *map=Map(v);for(NSDictionary *e in Arr(v[@"updates"])){if(![e[@"_"] isEqual:@"updateNotifySettings"])continue;NSDictionary *p=e[@"peer"][@"peer"];NSString *key=TGAdvancedPeerKey(p);NSDictionary *row=key?map[key]:nil;if(!row)continue;BOOL muted=[e[@"notify_settings"][@"mute_until"] doubleValue]>[[NSDate date] timeIntervalSince1970];Add(l,row[@"name"],muted?@"Muted":@"Custom settings",nil);NSMutableDictionary *item=[l.items.lastObject mutableCopy];item[@"peerRow"]=row;l.items[l.items.count-1]=item;}if(!l.items.count)[l tg81Status:@"No visible exceptions returned." working:NO error:NO];Reload(l);});});
    TG81Add(c,@"message",@"Reaction notifications",nil,NO,^{TG26List *d=List(w,@"Reaction notifications",slot);TG81Mark(d);__weak TG26List *wd=d;d.refreshOnReturn=^{TG99ReactionNotifications(wd);};TG99ReactionNotifications(d);});
    TG81Add(c,@"group",@"Contact joined Telegram",nil,NO,^{TG26List *d=List(w,@"Contact notifications",slot);TG81Mark(d);TG99ContactNotification(d);});
    TG81Add(c,@"refresh",@"Reset notification settings",@"Remove server notification overrides",YES,^{Ask(w,@"Reset all notification settings?",@"All server notification overrides will be reset.",YES,^{Mut(w,@"account.resetNotifySettings",@{},^{[w tg81Status:@"Server settings reset." working:NO error:NO];});});});Reload(c);
}
void TG36OpenSecurity(UIViewController *owner,NSString *slot){TG26List *c=List(owner,@"Two-Step Verification",slot);TG81Mark(c);if(c)TG36SecurityLoad(c);}
void TG36AcceptLogin(UIViewController *owner,NSString *slot){
 if(!Visible(owner,slot))return;__weak UIViewController *w=owner;
 Input(owner,@"Link a device: paste your own tg://login link",@"",^(NSString *value){
 if(!Visible(w,slot))return;NSString *prefix=@"tg://login?token=";if(![value hasPrefix:prefix]||value.length>1024){Error(w,@"Invalid login QR link");return;}
 NSString *encoded=[value substringFromIndex:prefix.length];if(!encoded.length||[encoded rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"] invertedSet]].location!=NSNotFound||encoded.length%4==1){Error(w,@"Invalid login token");return;}
 NSMutableString *b64=[[[encoded stringByReplacingOccurrencesOfString:@"-" withString:@"+"] stringByReplacingOccurrencesOfString:@"_" withString:@"/"] mutableCopy];while(b64.length%4)[b64 appendString:@"="];NSData *token=[[NSData alloc]initWithBase64EncodedString:b64 options:0];if(!token.length||token.length>512){Error(w,@"Invalid login token");return;}
 Ask(w,@"Authorize another device?",@"Only continue if you personally generated this login QR on your own device. This grants access to your Telegram account.",YES,^{if(!Visible(w,slot))return;TG26RPC(@"auth.acceptLoginToken",@{@"token":token},slot,YES,^(NSDictionary *r,NSString *e){if(Visible(w,slot))Error(w,e?:[NSString stringWithFormat:@"Device authorized: %@. Review Active Sessions.",r[@"device_model"]?:@"Unknown"]);});});
 });
}

// 0.53.1.88: Layer 225 completion. All writes are server-confirmed.
static void TG88Write(TG26List *c,NSString *method,NSDictionary *args,BOOL boolean,void (^done)(void)){
    Call(c,method,args,YES,^(id v){
        if(boolean&&(![v isKindOfClass:[NSNumber class]]||![v boolValue])){[c tg81Status:@"Server rejected the change." working:NO error:YES];return;}
        if(done)done();else [c tg81Status:@"Saved on server." working:NO error:NO];
    });
}
static void TG88Password(TG26List *c,void (^done)(TG26List *,NSDictionary *)){
    __weak TG26List *w=c;NSString *slot=c.slot;
    Call(c,@"account.getPassword",@{},NO,^(NSDictionary *state){
        TG26List *s=w;if(!Visible(s,slot))return;
        if(![state[@"has_password"] boolValue]){Error(s,@"Enable two-step verification first.");return;}
        NSDictionary *a=state[@"current_algo"];NSData *b=state[@"srp_B"];
        if(!TG36Algo(a)||![b isKindOfClass:[NSData class]]||!state[@"srp_id"]){Error(s,@"Unsupported password parameters.");return;}
        UIAlertController *form=[UIAlertController alertControllerWithTitle:@"Verify password" message:@"Enter your current two-step verification password." preferredStyle:UIAlertControllerStyleAlert];
        [form addTextFieldWithConfigurationHandler:^(UITextField *f){f.secureTextEntry=YES;f.autocorrectionType=UITextAutocorrectionTypeNo;TGThemeField(f);}];
        __weak UIAlertController *wf=form;
        [form addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [form addAction:[UIAlertAction actionWithTitle:@"Verify" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
            (void)action;NSMutableData *pw=[[wf.textFields.firstObject.text dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];wf.textFields.firstObject.text=@"";
            After(w,^{TG26List *l=w;if(!Visible(l,slot)||l.busy||!pw.length){if(pw.length)OPENSSL_cleanse(pw.mutableBytes,pw.length);return;}
                l.busy=YES;[l tg81Status:@"Verifying…" working:YES error:NO];
                dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{
                    NSData *s1=a[@"salt1"],*s2=a[@"salt2"],*p=a[@"p"];uint8_t A[256],M[32];
                    BOOL ok=TGLoginSRP(pw.bytes,pw.length,s1.bytes,s1.length,s2.bytes,s2.length,[a[@"g"] unsignedIntValue],p.bytes,p.length,b.bytes,b.length,A,M);
                    OPENSSL_cleanse(pw.mutableBytes,pw.length);
                    NSDictionary *proof=ok?@{@"_":@"inputCheckPasswordSRP",@"srp_id":state[@"srp_id"],@"A":[NSData dataWithBytes:A length:256],@"M1":[NSData dataWithBytes:M length:32]}:nil;
                    OPENSSL_cleanse(A,256);OPENSSL_cleanse(M,32);
                    dispatch_async(dispatch_get_main_queue(),^{TG26List *v=w;v.busy=NO;if(!Visible(v,slot))return;[v tg81Status:nil working:NO error:NO];if(proof)done(v,proof);else Error(v,@"Unable to verify password.");});
                }});
            });
        }]];
        [s presentViewController:form animated:TGThemeMotion() completion:nil];
    });
}
static void TG88SecurityTools(TG26List *c,NSDictionary *state){
    __weak TG26List *w=c;
    if([state[@"has_password"] boolValue])Add(c,@"Recovery email details",nil,^{TG88Password(w,^(TG26List *s,NSDictionary *proof){
        Call(s,@"account.getPasswordSettings",@{@"password":proof},NO,^(NSDictionary *v){
            NSString *email=[v[@"email"] isKindOfClass:[NSString class]]?v[@"email"]:nil;
            TG81SetDetail(w,@"Recovery email details",email.length?email:@"Not configured");
        });
    });});
    if([state[@"has_password"] boolValue]&&![state[@"has_secure_values"] boolValue])TG81Add(c,@"lock",@"Reset forgotten password",@"Telegram may require a waiting period",YES,^{
        Ask(w,@"Request password reset?",@"This starts or completes Telegram’s password reset process. Set a new two-step password afterward. No reset is attempted if Passport secure values are present.",YES,^{
            Call(w,@"account.getPassword",@{},NO,^(NSDictionary *fresh){
                if(![fresh[@"has_password"] boolValue]||[fresh[@"has_secure_values"] boolValue]){[w tg81Status:@"Password reset not available safely." working:NO error:YES];return;}
                Call(w,@"account.resetPassword",@{},YES,^(NSDictionary *v){
                    NSString *kind=v[@"_"];if([kind isEqual:@"account.resetPasswordOk"]){TG36SecurityLoad(w);return;}
                    NSNumber *date=v[@"until_date"]?:v[@"retry_date"];
                    if(date.unsignedIntValue)[w tg81Status:[NSString stringWithFormat:@"Next reset attempt: %@",TG33Date(date)] working:NO error:NO];
                    else [w tg81Status:@"Reset status unavailable." working:NO error:YES];
                });
            });
        });
    });
    if([state[@"pending_reset_date"] unsignedIntValue])TG81Add(c,@"lock",@"Cancel password reset",@"Keep your current password",YES,^{
        Ask(w,@"Cancel password reset?",@"The pending reset request will be declined.",YES,^{TG88Write(w,@"account.declinePasswordReset",@{},YES,^{TG36SecurityLoad(w);});});
    });
}
static void TG88DeleteHistory(TG26List *c,NSDictionary *args,NSUInteger n){
    Call(c,@"channels.deleteParticipantHistory",args,YES,^(NSDictionary *v){
        if(![v[@"_"] isEqual:@"messages.affectedHistory"]){Error(c,@"Unexpected server response.");return;}
        if([v[@"offset"] unsignedIntValue]){if(n<29)TG88DeleteHistory(c,args,n+1);else Error(c,@"Partial deletion. Tap again to continue.");}
        else [c tg81Status:@"Member history deleted." working:NO error:NO];
    });
}
static void TG88MemberTools(TG26List *c,NSDictionary *group,NSDictionary *member,NSDictionary *rec){
    NSDictionary *g=group[@"peer"],*ch=Channel(group),*u=User(member),*p=TG26Peer(member),*peer=TG26Peer(group);
    if(!u||!p||!peer||[member[@"peer"][@"self"] boolValue]||[rec[@"_"] hasSuffix:@"Creator"])return;
    __weak TG26List *w=c;
    if(ch&&([g[@"creator"] boolValue]||[g[@"admin_rights"][@"delete_messages"] boolValue]))TG81Add(c,@"remove",@"Delete member's messages",nil,YES,^{
        Ask(w,@"Delete all messages from this member?",@"This removes their history from the group for everyone.",YES,^{TG88DeleteHistory(w,@{@"channel":ch,@"participant":p},0);});
    });
    if([g[@"creator"] boolValue]&&![member[@"peer"][@"bot"] boolValue])TG81Add(c,@"lock",@"Transfer ownership",nil,YES,^{
        Ask(w,@"Transfer ownership?",[NSString stringWithFormat:@"%@ will become the owner. You will lose owner privileges.",member[@"name"]],YES,^{
            TG88Password(w,^(TG26List *s,NSDictionary *proof){TG88Write(s,@"messages.editChatCreator",@{@"peer":peer,@"user_id":u,@"password":proof},NO,^{TG28RefreshAfterMutation(w);});});
        });
    });
}
void TG88SuggestedFolders(UIViewController *owner,NSString *slot,void (^refresh)(void)){
    TG26List *c=List(owner,@"Suggested folders",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Call(c,@"messages.getSuggestedDialogFilters",@{},NO,^(NSArray *v){
        TG26List *s=w;
        for(NSDictionary *suggestion in Arr(v)){
            NSDictionary *filter=suggestion[@"filter"];if(![filter[@"_"] isEqual:@"dialogFilter"])continue;NSString *title=filter[@"title"][@"text"];if(!title.length)continue;
            Add(s,title,suggestion[@"description"],^{
                Ask(w,@"Add this folder?",title,NO,^{Call(w,@"messages.getDialogFilters",@{},NO,^(NSDictionary *current){
                    if(![current[@"filters"] isKindOfClass:[NSArray class]]){Error(w,@"Unable to verify folder IDs.");return;}
                    NSMutableSet *ids=[NSMutableSet new];for(NSDictionary *f in current[@"filters"])if(f[@"id"])[ids addObject:f[@"id"]];
                    NSUInteger fid=2;while(fid<=255&&[ids containsObject:@(fid)])fid++;
                    if(fid>255){Error(w,@"No available folder ID.");return;}
                    NSMutableDictionary *f=[filter mutableCopy];f[@"id"]=@(fid);
                    TG88Write(w,@"messages.updateDialogFilter",@{@"id":@(fid),@"filter":f},YES,^{Finish(w,refresh);});
                });});
            });
        }
        if(!s.items.count)Add(s,@"No suggested folders",nil,nil);Reload(s);
    });
}
void TG88OpenForumMode(UIViewController *owner,NSDictionary *group,NSString *slot){
    NSDictionary *ch=Channel(group);if(!ch)return;TG26List *ed=List(owner,@"Forum view",slot);if(!ed)return;TG81Mark(ed);__weak TG26List *we=ed;
    Call(ed,@"channels.getFullChannel",@{@"channel":ch},NO,^(NSDictionary *v){
        if(![v[@"full_chat"][@"_"] isEqual:@"channelFull"]){Error(we,@"Forum settings unavailable.");return;}
        BOOL enabled=[v[@"full_chat"][@"view_forum_as_messages"] boolValue];TG88RememberForumMode(group,we.slot,enabled);
        for(NSNumber *mode in @[@NO,@YES]){
            BOOL all=mode.boolValue;Add(we,all?@"All messages":@"Topics",enabled==all?@"Current view":nil,^{
                void (^route)(void)=^{TG26List *l=we;if(!Visible(l,l.slot))return;TG88RememberForumMode(group,l.slot,all);UIViewController *next=all?[[TGConversationController alloc]initWithDialog:group]:TGForumOpen(group);UINavigationController *nav=l.navigationController;if(next&&nav){NSMutableArray *stack=[nav.viewControllers mutableCopy];[stack removeLastObject];if(stack.count&&([stack.lastObject isKindOfClass:[TGConversationController class]]||[NSStringFromClass([stack.lastObject class]) isEqual:@"TGForumController"]))[stack removeLastObject];[stack addObject:next];[nav setViewControllers:stack animated:TGThemeMotion()];}};
                if(enabled==all)route();else TG88Write(we,@"channels.toggleViewForumAsMessages",@{@"channel":ch,@"enabled":mode},NO,route);
            });
        }Reload(we);
    });
}
static void TG88ForumSwitch(TG26List *c,NSDictionary *group){if(!Channel(group))return;__weak TG26List *w=c;Add(c,@"Forum view",@"Topics or all messages",^{TG88OpenForumMode(w,group,w.slot);});}
static void TG88GroupLoad(TG26List *,NSDictionary *);
static void TG88GroupWrite(TG26List *c,NSDictionary *group,NSString *method,NSDictionary *args,BOOL boolean){
    __weak TG26List *w=c;TG88Write(c,method,args,boolean,^{TG88GroupLoad(w,group);});
}
static void TG88ChatList(TG26List *owner,NSString *title,NSString *method,NSDictionary *args){
    TG26List *c=List(owner,title,owner.slot);if(!c)return;TG81Mark(c);[c tg27EnablePeerSearch];__weak TG26List *w=c;
    Call(c,method,args,NO,^(NSDictionary *v){
        TG26List *s=w;for(NSDictionary *raw in Arr(v[@"chats"])){NSDictionary *r=Row(raw);if(!r)continue;if(TG26Peer(r)){NSString *address=[raw[@"username"] length]?[@"@" stringByAppendingString:raw[@"username"]]:([raw[@"megagroup"] boolValue]?@"Group":@"Channel");Add(s,r[@"name"],address,^{OpenRow(w,r,0);});TG92Attach(s,@"peerRow",r);TG92Attach(s,@"tg92PeerLink",@YES);}else Add(s,r[@"name"],@"Unavailable",nil);}
        if(!s.items.count)Add(s,@"No chats",nil,nil);Reload(s);
    });
}
static void TG88Discussion(TG26List *c,NSDictionary *group,NSDictionary *full){
    NSDictionary *ch=Channel(group);TG26List *ed=List(c,@"Discussion group",c.slot);if(!ed||!ch)return;TG81Mark(ed);__weak TG26List *w=ed;
    Call(ed,@"channels.getGroupsForDiscussion",@{},NO,^(NSDictionary *v){
        if([full[@"linked_chat_id"] unsignedLongLongValue])TG81Add(w,@"remove",@"Unlink discussion group",nil,YES,^{Ask(w,@"Unlink discussion group?",nil,YES,^{TG88Write(w,@"channels.setDiscussionGroup",@{@"broadcast":ch,@"group":Obj(@"inputChannelEmpty")},YES,^{c.needsRefresh=YES;Finish(w,nil);});});});
        for(NSDictionary *raw in Arr(v[@"chats"])){NSDictionary *r=Row(raw),*target=Channel(r);if(!target||![raw[@"megagroup"] boolValue])continue;
            Add(w,r[@"name"],[raw[@"id"] isEqual:full[@"linked_chat_id"]]?@"Currently linked":nil,^{Ask(w,@"Link discussion group?",r[@"name"],NO,^{TG88Write(w,@"channels.setDiscussionGroup",@{@"broadcast":ch,@"group":target},YES,^{c.needsRefresh=YES;Finish(w,nil);});});});
        }if(!w.items.count)Add(w,@"No eligible groups",nil,nil);Reload(w);
    });
}
static void TG88Pack(TG26List *c,NSDictionary *group,NSDictionary *full,BOOL emoji){
    NSString *method=emoji?@"channels.setEmojiStickers":@"channels.setStickers";
    NSString *current=full[emoji?@"emojiset":@"stickerset"][@"short_name"];NSDictionary *ch=Channel(group);
    __weak TG26List *w=c;
    Input(c,emoji?@"Emoji pack short name":@"Sticker pack short name",current?:@"",^(NSString *value){
        NSString *name=[value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        NSString *prefix=emoji?@"https://t.me/addemoji/":@"https://t.me/addstickers/";if([name hasPrefix:prefix])name=[name substringFromIndex:prefix.length];
        NSCharacterSet *invalid=[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"] invertedSet];
        if(name.length>128||[name rangeOfCharacterFromSet:invalid].location!=NSNotFound){Error(w,@"Enter a valid pack short name.");return;}
        NSDictionary *set=name.length?@{@"_":@"inputStickerSetShortName",@"short_name":name}:Obj(@"inputStickerSetEmpty");
        Ask(w,name.length?@"Set group pack?":@"Remove group pack?",name.length?name:nil,!name.length,^{TG88GroupWrite(w,group,method,@{@"channel":ch,@"stickerset":set},YES);});
    });
}
static BOOL TG88Coordinate(NSString *s,double limit,double *v){
    NSScanner *scan=[NSScanner scannerWithString:s];scan.locale=@{NSLocaleDecimalSeparator:@"."};return [scan scanDouble:v]&&scan.isAtEnd&&isfinite(*v)&&fabs(*v)<=limit;
}
static void TG88Location(TG26List *c,NSDictionary *group,NSDictionary *full){
    NSDictionary *loc=full[@"location"],*point=loc[@"geo_point"],*ch=Channel(group);__weak TG26List *w=c;
    Input(c,@"Location address",loc[@"address"]?:@"",^(NSString *address){
        if(!address.length){Error(w,@"Enter an address.");return;}
        Input(w,@"Latitude (-90 to 90)",point[@"lat"]?[point[@"lat"] stringValue]:@"",^(NSString *lat){double x;if(!TG88Coordinate(lat,90,&x)){Error(w,@"Invalid latitude.");return;}
            Input(w,@"Longitude (-180 to 180)",point[@"long"]?[point[@"long"] stringValue]:@"",^(NSString *lon){double y;if(!TG88Coordinate(lon,180,&y)){Error(w,@"Invalid longitude.");return;}
                Ask(w,@"Update group location?",address,NO,^{TG88GroupWrite(w,group,@"channels.editLocation",@{@"channel":ch,@"geo_point":@{@"_":@"inputGeoPoint",@"lat":@(x),@"long":@(y)},@"address":address},YES);});
            });
        });
    });
}
static void TG88GroupRows(TG26List *c,NSDictionary *group,NSDictionary *full){
    NSDictionary *g=group[@"peer"],*ch=Channel(group),*peer=TG26Peer(group);if(!peer)return;__weak TG26List *w=c;
    BOOL creator=[g[@"creator"] boolValue],info=creator||[g[@"admin_rights"][@"change_info"] boolValue],ban=creator||[g[@"admin_rights"][@"ban_users"] boolValue],mega=[g[@"megagroup"] boolValue],broadcast=[g[@"broadcast"] boolValue];
    Add(c,@"Chat details",group[@"name"],nil);
    if(creator)Add(c,@"Ownership succession",@"Preview only",^{Call(w,@"messages.getFutureChatCreatorAfterLeave",@{@"peer":peer},NO,^(NSDictionary *v){NSDictionary *r=Row(v);TG81SetDetail(w,@"Ownership succession",r[@"name"]?:@"No successor returned");});});
    if(ch){
        if(mega&&creator&&![g[@"gigagroup"] boolValue])TG81Add(c,@"group",@"Convert to broadcast group",@"Permanent conversion",YES,^{Ask(w,@"Convert to broadcast group?",@"Only administrators will be able to send messages. This cannot be undone.",YES,^{TG88GroupWrite(w,group,@"channels.convertToGigagroup",@{@"channel":ch},NO);});});
        if(mega&&ban){BOOL hidden=[full[@"participants_hidden"] boolValue];Add(c,@"Member visibility",hidden?@"Hidden":@"Visible",^{TG88GroupWrite(w,group,@"channels.toggleParticipantsHidden",@{@"channel":ch,@"enabled":@(!hidden)},NO);});}
        if(mega&&info){BOOL hidden=[full[@"hidden_prehistory"] boolValue];Add(c,@"History for new members",hidden?@"Hidden":@"Visible",^{Ask(w,@"Change history visibility?",nil,NO,^{TG88GroupWrite(w,group,@"channels.togglePreHistoryHidden",@{@"channel":ch,@"enabled":@(!hidden)},NO);});});}
        if(mega&&[full[@"can_set_stickers"] boolValue])Add(c,@"Group sticker pack",full[@"stickerset"][@"title"]?:@"None",^{TG88Pack(w,group,full,NO);});
        if(mega&&info)Add(c,@"Group emoji pack",full[@"emojiset"][@"title"]?:@"None",^{TG88Pack(w,group,full,YES);});
        if([full[@"can_set_location"] boolValue])Add(c,@"Group location",full[@"location"][@"address"],^{TG88Location(w,group,full);});
        if(broadcast&&info){
            Add(c,@"Discussion group",[full[@"linked_chat_id"] unsignedLongLongValue]?@"Linked":@"Not linked",^{TG88Discussion(w,group,full);});
            Add(c,@"Message signatures",[g[@"signature_profiles"] boolValue]?@"Profiles":[g[@"signatures"] boolValue]?@"Signatures":@"Off",^{
                TG26List *ed=List(w,@"Message signatures",w.slot);if(!ed)return;__weak TG26List *we=ed;
                NSArray *labels=@[@"Off",@"Signatures only",@"Signatures and profiles"];
                for(NSUInteger i=0;i<labels.count;i++)Add(ed,labels[i],nil,^{TG88Write(we,@"channels.toggleSignatures",@{@"channel":ch,@"signatures_enabled":@(i>0),@"profiles_enabled":@(i==2)},NO,^{w.needsRefresh=YES;Finish(we,nil);});});Reload(ed);
            });
        }
    }
    Add(c,@"My public channels and groups",nil,^{TG88ChatList(w,@"Public channels and groups",@"channels.getAdminedPublicChannels",@{});});
    Add(c,@"Inactive chats",nil,^{TG88ChatList(w,@"Inactive chats",@"channels.getInactiveChannels",@{});});
    Reload(c);
}
static void TG88GroupLoad(TG26List *c,NSDictionary *group){
    NSDictionary *ch=Channel(group);NSNumber *gid=group[@"peer"][@"id"];if(!gid||!c)return;__weak TG26List *w=c;
    Call(c,ch?@"channels.getFullChannel":@"messages.getChats",ch?@{@"channel":ch}:@{@"id":@[gid]},NO,^(NSDictionary *v){
        NSDictionary *fresh=Map(v)[group[@"peerKey"]];if(!fresh||!TG26Peer(fresh)||(ch&&![v[@"full_chat"][@"_"] isEqual:@"channelFull"])){Error(w,@"Current chat settings unavailable.");return;}
        [w.items removeAllObjects];TG88GroupRows(w,fresh,v[@"full_chat"]?:@{});
    });
}
static void TG88GroupTools(TG26List *c,NSDictionary *group){
    __weak TG26List *w=c;Add(c,@"Advanced management",@"Server settings and ownership",^{TG26List *ed=List(w,@"Advanced management",w.slot);if(ed){TG81Mark(ed);__weak TG26List *we=ed;ed.refreshOnReturn=^{TG88GroupLoad(we,group);};TG88GroupLoad(ed,group);}});
}

void TG89OpenChatManagement(UIViewController *owner,NSString *slot){
    TG26List *c=List(owner,@"Manage chats",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Add(c,@"My public channels and groups",nil,^{TG88ChatList(w,@"Public channels and groups",@"channels.getAdminedPublicChannels",@{});});
    Add(c,@"Inactive chats",nil,^{TG88ChatList(w,@"Inactive chats",@"channels.getInactiveChannels",@{});});
    Reload(c);
}

// 0.53.1.91 — all user actions use the existing scoped RPC codec and list stack.
static NSDictionary *TG91Set(NSDictionary *pack){
    if([pack[@"id"] unsignedLongLongValue]&&pack[@"access_hash"])return @{@"_":@"inputStickerSetID",@"id":pack[@"id"],@"access_hash":pack[@"access_hash"]};
    if([pack[@"short_name"] length])return @{@"_":@"inputStickerSetShortName",@"short_name":pack[@"short_name"]};return nil;
}
static NSString *TG91Trim(NSString *s){return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];}
static BOOL TG91ShortName(NSString *s){
    if(s.length<1||s.length>64)return NO;
    NSCharacterSet *cs=[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"];
    return [s rangeOfCharacterFromSet:cs.invertedSet].location==NSNotFound;
}
static void TG91PackPage(TG26List *,NSDictionary *);
static void TG91ApplyPack(TG26List *c,NSString *method,NSDictionary *args){
    __weak TG26List *w=c;Call(c,method,args,YES,^(NSDictionary *v){
        TG26List *owner=w;if(!v[@"set"]){Error(owner,@"Sticker set not confirmed");return;}
        NSDictionary *set=v[@"set"];if(owner.refreshOnReturn){owner.refreshOnReturn();return;}UINavigationController *nav=owner.navigationController;
        for(UIViewController *vc in [nav.viewControllers reverseObjectEnumerator]){
            if(vc!=owner&&[vc isKindOfClass:[TG26List class]]&&((TG26List *)vc).refreshOnReturn){TG26List *list=(TG26List *)vc;list.needsRefresh=YES;[nav popToViewController:list animated:TGThemeMotion()];return;}
        }
        [owner.items removeAllObjects];TG91PackPage(owner,set);
    });
}
static NSString *TG91FileMIME(NSString *ext){return @{@"png":@"image/png",@"webp":@"image/webp",@"tgs":@"application/x-tgsticker",@"webm":@"video/webm"}[ext.lowercaseString];}
static BOOL TG91StickerFileOK(NSData *data,NSString *ext){
    if(!data.length||data.length>2*1024*1024||!TG91FileMIME(ext))return NO;const unsigned char *p=data.bytes;
    if([ext isEqual:@"png"])return data.length>=8&&!memcmp(p,"\x89PNG\r\n\x1a\n",8);
    if([ext isEqual:@"webp"])return data.length>=12&&!memcmp(p,"RIFF",4)&&!memcmp(p+8,"WEBP",4);
    if([ext isEqual:@"tgs"])return data.length>=2&&p[0]==0x1f&&p[1]==0x8b;
    return data.length>=4&&p[0]==0x1a&&p[1]==0x45&&p[2]==0xdf&&p[3]==0xa3;
}
static void TG91ChooseSticker(TG26List *c,void (^done)(NSDictionary *)){
    if(!Visible(c,c.slot)||c.busy||!done)return;__weak TG26List *w=c;
    Input(c,@"Sticker emoji",@"",^(NSString *value){
        TG26List *owner=w;NSString *emoji=TG91Trim(value);
        if(!Visible(owner,owner.slot)||!emoji.length||emoji.length>64){Error(owner,@"Enter the emoji associated with this sticker");return;}
        owner.tg91FilePicked=^(NSURL *url){
            TG26List *s=w;if(!s||!TGCMSlotValid(s.slot))return;NSString *slot=[s.slot copy],*name=url.lastPathComponent,*ext=name.pathExtension.lowercaseString;
            s.busy=YES;[s tg81Status:@"Validating sticker file…" working:YES error:NO];
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{
                NSNumber *size=nil;[url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];NSData *data=url.isFileURL&&size&&size.unsignedLongLongValue>0&&size.unsignedLongLongValue<=2*1024*1024?[NSData dataWithContentsOfURL:url]:nil;
                BOOL valid=TG91StickerFileOK(data,ext);unsigned char digest[SHA256_DIGEST_LENGTH];NSData *sha=nil;if(valid){SHA256(data.bytes,data.length,digest);sha=[NSData dataWithBytes:digest length:sizeof(digest)];}
                dispatch_async(dispatch_get_main_queue(),^{
                    TG26List *v=w;if(!v||!TGCMSlotValid(slot))return;
                    if(!valid){v.busy=NO;[v tg81Status:@"Select a valid PNG, WebP, TGS or WebM file (up to 2 MiB)." working:NO error:YES];return;}
                    void (^upload)(void)=^{
                        if(!Visible(w,slot)){w.busy=NO;return;}
                    TG91UploadStickerBytes(data,name,slot,^(NSUInteger p){TG26List *view=w;if(view)[view tg81Status:[NSString stringWithFormat:@"Uploading sticker… %lu%%",(unsigned long)p] working:YES error:NO];},^(NSDictionary *file,NSString *err){
                        TG26List *view=w;if(!view||!TGCMSlotValid(slot))return;view.busy=NO;
                        if(err||!file){[view tg81Status:err?:@"Upload not confirmed" working:NO error:YES];return;}
                        NSDictionary *media=@{@"_":@"inputMediaUploadedDocument",@"file":file,@"mime_type":TG91FileMIME(ext),@"attributes":@[@{@"_":@"documentAttributeFilename",@"file_name":name}]};
                        Call(view,@"messages.uploadMedia",@{@"peer":Obj(@"inputPeerSelf"),@"media":media},YES,^(NSDictionary *result){
                            NSDictionary *doc=TG36Doc(result[@"document"]);if(!doc){Error(w,@"Uploaded document unavailable");return;}
                            done(@{@"_":@"inputStickerSetItem",@"document":doc,@"emoji":emoji});
                        });
                    });
                    };
                    [v tg81Status:@"Checking existing file…" working:YES error:NO];
                    TG26RPC(@"messages.getDocumentByHash",@{@"sha256":sha,@"size":@(data.length),@"mime_type":TG91FileMIME(ext)},slot,NO,^(NSDictionary *raw,NSString *err){
                        TG26List *view=w;if(!TGCMSlotValid(slot)||!Visible(view,slot)){view.busy=NO;return;}
                        NSDictionary *doc=!err&&[raw[@"_"] isEqual:@"document"]&&[raw[@"size"] unsignedLongLongValue]==data.length&&[raw[@"mime_type"] isEqual:TG91FileMIME(ext)]&&[raw[@"file_reference"] length]?TG36Doc(raw):nil;
                        if(doc){view.busy=NO;[view tg81Status:nil working:NO error:NO];done(@{@"_":@"inputStickerSetItem",@"document":doc,@"emoji":emoji});}
                        else upload();
                    });
                });
            }});
        };
        UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc]initWithDocumentTypes:@[@"public.data"] inMode:UIDocumentPickerModeImport];
        picker.delegate=owner;[owner presentViewController:picker animated:TGThemeMotion() completion:nil];
    });
}
static void TG91StickerItem(TG26List *parent,NSDictionary *set,NSDictionary *doc,NSUInteger position,NSUInteger count){
    NSDictionary *idoc=TG36Doc(doc),*pack=TG91Set(set);if(!idoc||!pack)return;
    TG26List *c=List(parent,@"Sticker details",parent.slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    NSDictionary *meta=TGDocumentMetadata(@{@"document":doc});Add(c,meta[@"name"]?:@"Sticker",doc[@"mime_type"],nil);TG92Attach(c,@"tg92Sticker",@YES);TG92Attach(c,@"tg92Photo",TG92StickerPreviewPhoto(doc,set));
    if(![set[@"creator"] boolValue]){Reload(c);return;}
    Add(c,@"Change emoji",nil,^{Input(w,@"Associated emoji",@"",^(NSString *v){if(TG91Trim(v).length)TG91ApplyPack(w,@"stickers.changeSticker",@{@"sticker":idoc,@"emoji":TG91Trim(v)});});});
    Add(c,@"Change keywords",nil,^{Input(w,@"Keywords (comma separated)",@"",^(NSString *v){TG91ApplyPack(w,@"stickers.changeSticker",@{@"sticker":idoc,@"keywords":v?:@""});});});
    if([set[@"masks"] boolValue])Add(c,@"Mask placement",@"Anchor: 0 forehead, 1 eyes, 2 mouth, 3 chin; X Y zoom",^{Input(w,@"Anchor X Y zoom",@"1 0 0 1",^(NSString *v){
        NSScanner *scanner=[NSScanner scannerWithString:v];int n=0;double x=0,y=0,z=0;
        if(![scanner scanInt:&n]||![scanner scanDouble:&x]||![scanner scanDouble:&y]||![scanner scanDouble:&z]||!scanner.isAtEnd||n<0||n>3||!isfinite(x)||!isfinite(y)||!isfinite(z)||fabs(x)>10||fabs(y)>10||z<=0||z>10){Error(w,@"Invalid mask placement");return;}
        TG91ApplyPack(w,@"stickers.changeSticker",@{@"sticker":idoc,@"mask_coords":@{@"_":@"maskCoords",@"n":@(n),@"x":@(x),@"y":@(y),@"zoom":@(z)}});
    });});
    if(position>0)Add(c,@"Move earlier",nil,^{TG91ApplyPack(w,@"stickers.changeStickerPosition",@{@"sticker":idoc,@"position":@(position-1)});});
    if(position+1<count)Add(c,@"Move later",nil,^{TG91ApplyPack(w,@"stickers.changeStickerPosition",@{@"sticker":idoc,@"position":@(position+1)});});
    Add(c,@"Set as pack thumbnail",nil,^{TG91ApplyPack(w,@"stickers.setStickerSetThumb",@{@"stickerset":pack,@"thumb":idoc});});
    Add(c,@"Replace sticker",@"Import a new file",^{TG91ChooseSticker(w,^(NSDictionary *item){TG91ApplyPack(w,@"stickers.replaceSticker",@{@"sticker":idoc,@"new_sticker":item});});});
    TG81Add(c,@"delete",@"Remove sticker",nil,YES,^{Ask(w,@"Remove sticker from pack?",nil,YES,^{TG91ApplyPack(w,@"stickers.removeStickerFromSet",@{@"sticker":idoc});});});Reload(c);
}
static void TG91PackPage(TG26List *c,NSDictionary *pack){
    NSDictionary *input=TG91Set(pack);if(!input)return;__weak TG26List *w=c;
    c.refreshOnReturn=^{TG91PackPage(w,pack);};Call(c,@"messages.getStickerSet",@{@"stickerset":input,@"hash":@0},NO,^(NSDictionary *v){
        TG26List *s=w;NSDictionary *set=v[@"set"];if(!set){Error(s,@"Sticker pack unavailable");return;}s.title=set[@"title"]?:@"Sticker pack";[s.items removeAllObjects];
        if([set[@"creator"] boolValue]){
            TG81Add(s,@"add",@"Add sticker",@"Import PNG, WebP, TGS or WebM",NO,^{TG91ChooseSticker(w,^(NSDictionary *item){TG91ApplyPack(w,@"stickers.addStickerToSet",@{@"stickerset":input,@"sticker":item});});});
            Add(s,@"Reset pack thumbnail",nil,^{TG91ApplyPack(w,@"stickers.setStickerSetThumb",@{@"stickerset":input,@"thumb":Obj(@"inputDocumentEmpty")});});
        }else if(!set[@"installed_date"]){
            Add(s,@"Install pack",nil,^{__weak TG26List *weak=w;TGStickerInstallVerified(set,w.slot,^(NSDictionary *installed,NSString *error){if(error)Error(weak,error);else TG91PackPage(weak,set);});});
        }
        NSArray *docs=Arr(v[@"documents"]);for(NSUInteger i=0;i<docs.count;i++){NSDictionary *doc=docs[i];NSDictionary *m=TGDocumentMetadata(@{@"document":doc});NSString *title=m[@"name"]?:[NSString stringWithFormat:@"Sticker %lu",(unsigned long)i+1];Add(s,title,doc[@"mime_type"],^{TG91StickerItem(w,set,doc,i,docs.count);});TG92Attach(s,@"tg92Sticker",@YES);TG92Attach(s,@"tg92Photo",TG92StickerPreviewPhoto(doc,set));}
        if(!docs.count)Add(s,@"No stickers returned",nil,nil);Reload(s);
    });
}
static void TG91StickerSets(TG26List *owner,BOOL masks){
    TG26List *c=List(owner,masks?@"Mask packs":@"Sticker packs",owner.slot);if(!c)return;TG81Mark(c);c.tg92SearchAll=YES;[c tg27EnablePeerSearch];__weak TG26List *w=c;
    c.refreshOnReturn=^{Call(w,masks?@"messages.getMaskStickers":@"messages.getAllStickers",@{@"hash":@0},NO,^(NSDictionary *v){TG26List *s=w;[s.items removeAllObjects];for(NSDictionary *set in Arr(v[@"sets"])){if(!TG91Set(set))continue;Add(s,set[@"title"]?:@"Sticker pack",[NSString stringWithFormat:@"%@ stickers",set[@"count"]?:@0],^{TG26List *p=List(w,set[@"title"],w.slot);TG81Mark(p);TG91PackPage(p,set);});TG92PackRow(s,set);}if(!s.items.count)Add(s,@"No packs returned",nil,nil);Reload(s);});};c.pending=c.refreshOnReturn;
}
static void TG91CreatePack(TG26List *c){
    __weak TG26List *w=c;Input(c,@"Sticker pack title",@"",^(NSString *text){NSString *title=TG91Trim(text);if(!title.length||title.length>64){Error(w,@"Enter a title (1–64 characters)");return;}
        Call(w,@"stickers.suggestShortName",@{@"title":title},NO,^(NSDictionary *v){Input(w,@"Pack short name",v[@"short_name"]?:@"",^(NSString *raw){NSString *name=TG91Trim(raw);
            if(!TG91ShortName(name)){Error(w,@"Invalid short name");return;}
            Call(w,@"stickers.checkShortName",@{@"short_name":name},NO,^(id result){if(![result boolValue]){Error(w,@"Short name not available");return;}
                TG91ChooseSticker(w,^(NSDictionary *item){TG91ApplyPack(w,@"stickers.createStickerSet",@{@"user_id":Obj(@"inputUserSelf"),@"title":title,@"short_name":name,@"stickers":@[item]});});
            });
        });});
    });
}
static void TG91OwnedPage(TG26List *c,uint64_t offset){
    __weak TG26List *w=c;Call(c,@"messages.getMyStickers",@{@"offset_id":@(offset),@"limit":@50},NO,^(NSDictionary *result){
        TG26List *s=w;if(!offset)[s.items removeAllObjects];else if(s.items.count)[s.items removeLastObject];
        NSArray *sets=Arr(result[@"sets"]);uint64_t last=0;for(NSDictionary *record in sets){NSDictionary *pack=record[@"set"];if(!TG91Set(pack))continue;last=[pack[@"id"] unsignedLongLongValue];Add(s,pack[@"title"]?:@"Owned sticker pack",[NSString stringWithFormat:@"%@ stickers",pack[@"count"]?:@0],^{TG26List *p=List(w,pack[@"title"],w.slot);TG81Mark(p);TG91PackPage(p,pack);});TG92PackRow(s,pack);NSDictionary *cover=record[@"cover"]?:Arr(record[@"covers"]).firstObject;if(cover)TG92Attach(s,@"tg92Photo",TG92StickerPreviewPhoto(cover,pack));}
        if(last&&last!=offset&&sets.count>=50)Add(s,@"More packs",nil,^{TG91OwnedPage(w,last);});if(!s.items.count)Add(s,@"No owned packs",nil,nil);Reload(s);
    });
}
void TG91OpenStickerLibrary(UIViewController *owner,NSString *slot){
    TG26List *c=List(owner,@"Sticker library",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    TG81Add(c,@"sticker",@"My sticker packs",nil,NO,^{TG26List *p=List(w,@"My sticker packs",slot);TG81Mark(p);p.tg92SearchAll=YES;[p tg27EnablePeerSearch];__weak TG26List *pw=p;p.refreshOnReturn=^{TG91OwnedPage(pw,0);};TG91OwnedPage(p,0);});
    TG81Add(c,@"list",@"Installed sticker packs",nil,NO,^{TG91StickerSets(w,NO);});
    TG81Add(c,@"eye",@"Mask packs",nil,NO,^{TG91StickerSets(w,YES);});
    TG81Add(c,@"add",@"Create sticker pack",nil,NO,^{TG91CreatePack(w);});
    TG81Add(c,@"link",@"Open pack by short name",nil,NO,^{Input(w,@"Pack short name",@"",^(NSString *v){NSString *name=TG91Trim(v);if(!TG91ShortName(name)){Error(w,@"Invalid pack name");return;}TG26List *p=List(w,name,slot);TG81Mark(p);TG91PackPage(p,@{@"short_name":name});});});Reload(c);
}
void TG91OpenAttachedStickers(UIViewController *owner,NSDictionary *row,NSString *slot){
    NSDictionary *doc=row[@"document"],*photo=row[@"photo"],*media=nil,*d=TG36Doc(doc);
    if(d)media=@{@"_":@"inputStickeredMediaDocument",@"id":d};
    else if([photo[@"id"] unsignedLongLongValue]&&photo[@"access_hash"]&&[photo[@"file_reference"] isKindOfClass:[NSData class]])media=@{@"_":@"inputStickeredMediaPhoto",@"id":@{@"_":@"inputPhoto",@"id":photo[@"id"],@"access_hash":photo[@"access_hash"],@"file_reference":photo[@"file_reference"]}};
    if(!media){Error(owner,@"Media reference unavailable");return;}TG26List *c=List(owner,@"Attached sticker packs",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Call(c,@"messages.getAttachedStickers",@{@"media":media},NO,^(id v){for(NSDictionary *record in Arr(v)){NSDictionary *set=record[@"set"];if(!TG91Set(set))continue;Add(w,set[@"title"],[NSString stringWithFormat:@"%@ stickers",set[@"count"]?:@0],^{TG26List *p=List(w,set[@"title"],slot);TG81Mark(p);TG91PackPage(p,set);});TG92PackRow(w,set);NSDictionary *cover=record[@"cover"]?:Arr(record[@"covers"]).firstObject;if(cover)TG92Attach(w,@"tg92Photo",TG92StickerPreviewPhoto(cover,set));}if(!w.items.count)Add(w,@"No attached sticker packs",nil,nil);Reload(w);});
}

static NSDictionary *TG91Filter(NSString *name){return Obj(name?:@"inputMessagesFilterEmpty");}
static NSArray *TG91Filters(void){return @[@"inputMessagesFilterPhotos",@"inputMessagesFilterVideo",@"inputMessagesFilterPhotoVideo",@"inputMessagesFilterDocument",@"inputMessagesFilterUrl",@"inputMessagesFilterMusic",@"inputMessagesFilterRoundVoice"];}
static NSArray *TG91FilterNames(void){return @[@"Photos",@"Videos",@"Photos and videos",@"Files",@"Links",@"Music",@"Voice / video notes"];}
static void TG91ResultRows(TG26List *c,NSDictionary *result,NSDictionary *fallback){
    __weak TG26List *w=c;NSDictionary *map=Map(result);NSUInteger count=0;
    for(NSDictionary *m in Arr(result[@"messages"])){
        if(![m[@"_"] isEqual:@"message"]||![m[@"id"] unsignedIntValue])continue;
        NSString *key=TGAdvancedPeerKey(m[@"peer_id"]);NSDictionary *target=key?map[key]:nil;
        if(!target&&[fallback[@"peerKey"] isEqual:key])target=fallback;
        uint32_t mid=[m[@"id"] unsignedIntValue];NSString *title=[m[@"message"] length]?m[@"message"]:@"Media attachment";
        void (^open)(void)=nil;if(target&&TG26Peer(target))open=^{OpenRow(w,target,mid);};Add(c,title,TG33Date(m[@"date"]),open);count++;
    }
    if(!count)Add(c,@"No messages found",nil,nil);Reload(c);
}
static void TG91GlobalPostsPage(TG26List *c,NSString *query,BOOL hashtag,NSInteger rate,NSDictionary *peer,uint32_t offset){
    if(!query.length)return;__weak TG26List *w=c;
    NSMutableDictionary *args=[@{@"offset_rate":@(rate),@"offset_peer":peer?:Obj(@"inputPeerEmpty"),@"offset_id":@(offset),@"limit":@40} mutableCopy];
    args[hashtag?@"hashtag":@"query"]=query;
    // Never set allow_paid_stars; no automatic purchase or retries after a payment error.
    Call(c,@"channels.searchPosts",args,NO,^(NSDictionary *v){TG26List *s=w;if(offset&&s.items.count)[s.items removeLastObject];TG91ResultRows(s,v,nil);
        NSDictionary *last=Arr(v[@"messages"]).lastObject,*map=Map(v);NSString *key=TGAdvancedPeerKey(last[@"peer_id"]);NSDictionary *row=key?map[key]:nil;NSDictionary *next=row?TG26Peer(row):nil;uint32_t mid=[last[@"id"] unsignedIntValue];
        if(next&&mid&&mid!=offset&&v[@"next_rate"]&&Arr(v[@"messages"]).count>=40)Add(s,@"Load more posts",nil,^{TG91GlobalPostsPage(w,query,hashtag,[v[@"next_rate"] integerValue],next,mid);});Reload(s);
    });
}
static void TG91GlobalSearch(TG26List *c,BOOL hashtag){
    __weak TG26List *w=c;Input(c,hashtag?@"Public hashtag":@"Search public posts",@"",^(NSString *raw){
        NSString *q=TG91Trim(raw);if(hashtag&&[q hasPrefix:@"#"])q=[q substringFromIndex:1];if(!q.length||q.length>256){Error(w,@"Enter a valid search query");return;}
        if(hashtag){TG26List *r=List(w,@"Public posts",w.slot);TG81Mark(r);TG91GlobalPostsPage(r,q,YES,0,nil,0);return;}
        Call(w,@"channels.checkSearchPostsFlood",@{@"query":q},NO,^(NSDictionary *flood){
            if(![flood[@"query_is_free"] boolValue]&&[flood[@"remains"] intValue]<=0&&[flood[@"stars_amount"] unsignedLongLongValue]>0){Error(w,@"Free searches exhausted. Paid searches are not enabled.");return;}
            TG26List *r=List(w,@"Public posts",w.slot);TG81Mark(r);TG91GlobalPostsPage(r,q,NO,0,nil,0);
        });
    });
}
static void TG91Calendar(TG26List *c,NSDictionary *dialog,NSDictionary *filter,NSInteger offsetDate,uint32_t offsetID){
    NSDictionary *peer=TG26Peer(dialog);if(!peer)return;__weak TG26List *w=c;
    Call(c,@"messages.getSearchResultsCalendar",@{@"peer":peer,@"filter":filter,@"offset_date":@(offsetDate),@"offset_id":@(offsetID)},NO,^(NSDictionary *v){
        TG26List *s=w;if(offsetID&&s.items.count)[s.items removeLastObject];NSArray *periods=Arr(v[@"periods"]);for(NSDictionary *p in periods){
            uint32_t mid=[p[@"max_msg_id"] unsignedIntValue];NSString *date=TG33Date(p[@"date"]);void (^jump)(void)=nil;if(mid)jump=^{OpenRow(w,dialog,mid);};Add(s,date.length?date:@"Date",[NSString stringWithFormat:@"%@ messages",p[@"count"]?:@0],jump);
        }
        NSDictionary *last=periods.lastObject;uint32_t next=[last[@"min_msg_id"] unsignedIntValue];NSInteger date=[last[@"date"] integerValue];
        if(next&&next!=offsetID&&periods.count>1)Add(s,@"Older dates",nil,^{TG91Calendar(w,dialog,filter,date,next);});
        if(!periods.count&&!s.items.count)Add(s,@"No dates returned",nil,nil);Reload(s);
    });
}
static void TG91Positions(TG26List *c,NSDictionary *dialog,NSDictionary *filter,uint32_t offset){
    NSDictionary *peer=TG26Peer(dialog);if(!peer)return;__weak TG26List *w=c;
    Call(c,@"messages.getSearchResultsPositions",@{@"peer":peer,@"filter":filter,@"offset_id":@(offset),@"limit":@50},NO,^(NSDictionary *v){
        TG26List *s=w;if(offset&&s.items.count)[s.items removeLastObject];NSArray *positions=Arr(v[@"positions"]);for(NSDictionary *p in positions){
            uint32_t mid=[p[@"msg_id"] unsignedIntValue];if(!mid)continue;Add(s,TG33Date(p[@"date"]),[NSString stringWithFormat:@"Result offset %@ of %@",p[@"offset"]?:@0,v[@"count"]?:@0],^{OpenRow(w,dialog,mid);});
        }uint32_t mid=[positions.lastObject[@"msg_id"] unsignedIntValue];if(mid&&mid!=offset&&positions.count>=50)Add(s,@"More positions",nil,^{TG91Positions(w,dialog,filter,mid);});if(!s.items.count)Add(s,@"No results",nil,nil);Reload(s);
    });
}
void TG91OpenSearchTools(UIViewController *owner,NSDictionary *dialog,NSString *slot){
    TG26List *c=List(owner,@"Search tools",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Add(c,@"Search public posts",@"Full text search (free requests only)",^{TG91GlobalSearch(w,NO);});
    Add(c,@"Search public hashtags",nil,^{TG91GlobalSearch(w,YES);});
    Add(c,@"Recently sent media",@"Search uploaded media by text",^{Input(w,@"Search sent media",@"",^(NSString *q){
        TG26List *r=List(w,@"Sent media",slot);TG81Mark(r);__weak TG26List *rweak=r;
        Call(r,@"messages.searchSentMedia",@{@"q":q?:@"",@"filter":TG91Filter(@"inputMessagesFilterPhotoVideo"),@"limit":@50},NO,^(NSDictionary *v){TG91ResultRows(rweak,v,dialog);});
    });});
    NSDictionary *peer=TG26Peer(dialog);if(peer){Add(c,@"Shared media counts",nil,^{TG26List *r=List(w,@"Shared media",slot);TG81Mark(r);__weak TG26List *rw=r;NSMutableArray *filters=[NSMutableArray new];for(NSString *name in TG91Filters())[filters addObject:TG91Filter(name)];
        Call(r,@"messages.getSearchCounters",@{@"peer":peer,@"filters":filters},NO,^(id result){for(NSDictionary *counter in Arr(result)){NSUInteger i=[TG91Filters() indexOfObject:counter[@"filter"][@"_"]?:@""];if(i==NSNotFound)continue;NSDictionary *filter=filters[i];Add(rw,TG91FilterNames()[i],[counter[@"count"] description],^{TG26List *p=List(rw,TG91FilterNames()[i],slot);TG81Mark(p);__weak TG26List *pw=p;Add(p,@"Calendar by date",nil,^{TG26List *q=List(pw,@"Media calendar",slot);TG81Mark(q);TG91Calendar(q,dialog,filter,0,0);});Add(p,@"Browse result positions",nil,^{TG26List *q=List(pw,@"Media positions",slot);TG81Mark(q);TG91Positions(q,dialog,filter,0);});Reload(p);});}if(!rw.items.count)Add(rw,@"No media counts returned",nil,nil);Reload(rw);});});}
    Reload(c);
}
static void TG91SendAs(TG26List *c,NSDictionary *dialog){
    NSDictionary *peer=TG26Peer(dialog);if(!peer)return;__weak TG26List *w=c;
    Call(c,@"channels.getSendAs",@{@"peer":peer},NO,^(NSDictionary *v){TG26List *owner=w;[owner.items removeAllObjects];NSDictionary *map=Map(v);
        for(NSDictionary *entry in Arr(v[@"peers"])){NSString *key=TGAdvancedPeerKey(entry[@"peer"]);NSDictionary *row=key?map[key]:nil;NSDictionary *as=TG26Peer(row);if(!as)continue;
            BOOL premium=[entry[@"premium_required"] boolValue];Add(owner,row[@"name"],premium?@"Premium required":@"Use this identity",^{Ask(w,@"Change default sending identity?",row[@"name"],NO,^{Call(w,@"messages.saveDefaultSendAs",@{@"peer":peer,@"send_as":as},YES,^(id ok){if([ok boolValue]){[w tg81Status:@"Default sending identity saved" working:NO error:NO];} });});});
        }if(!owner.items.count)Add(owner,@"No available sending identities",nil,nil);Reload(owner);
    });
}
static void TG91UnpinAll(TG26List *c,NSDictionary *peer,void (^refresh)(void),NSUInteger attempts){
    __weak TG26List *w=c;Call(c,@"messages.unpinAllMessages",@{@"peer":peer},YES,^(NSDictionary *v){
        if([v[@"offset"] intValue]>0){if(attempts<32)TG91UnpinAll(w,peer,refresh,attempts+1);else [w tg81Status:@"More pinned messages remain. Refresh and continue." working:NO error:YES];return;}
        [w tg81Status:@"Pinned messages removed" working:NO error:NO];if(refresh)refresh();
    });
}
void TG91OpenDialogTools(UIViewController *owner,NSDictionary *dialog,NSString *slot,void (^refresh)(void)){
    NSDictionary *peer=TG26Peer(dialog);if(!peer)return;TG26List *c=List(owner,@"Chat tools",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;NSDictionary *raw=dialog[@"peer"];
    BOOL group=[dialog[@"peerKey"] hasPrefix:@"chat:"]||[raw[@"megagroup"] boolValue];
    if(group)Add(c,@"Online members",@"Tap to refresh",^{Call(w,@"messages.getOnlines",@{@"peer":peer},NO,^(NSDictionary *v){TG81SetDetail(w,@"Online members",[v[@"onlines"] description]?:@"Unavailable");});});
    Add(c,@"Peer settings",nil,^{TG26List *r=List(w,@"Peer settings",slot);TG81Mark(r);__weak TG26List *rw=r;
        Call(r,@"messages.getPeerSettings",@{@"peer":peer},NO,^(NSDictionary *v){NSDictionary *settings=v[@"settings"];if(!settings){Error(rw,@"Settings unavailable");return;}
            for(NSString *key in @[@"report_spam",@"add_contact",@"block_contact",@"share_contact",@"need_contacts_exception",@"report_geo",@"autoarchived",@"request_chat_broadcast"]){if([settings[key] boolValue])Add(rw,[[key stringByReplacingOccurrencesOfString:@"_" withString:@" "] capitalizedString],@"Enabled by server",nil);}
            Add(rw,@"Hide peer settings bar",nil,^{Call(rw,@"messages.hidePeerSettingsBar",@{@"peer":peer},YES,^(id ok){if([ok boolValue])[rw tg81Status:@"Peer settings bar hidden on server" working:NO error:NO];});});Reload(rw);
        });
    });
    BOOL channel=[dialog[@"peerKey"] hasPrefix:@"channel:"],user=[dialog[@"peerKey"] hasPrefix:@"user:"];
    if(![raw[@"self"] boolValue]&&![raw[@"bot"] boolValue]&&(user||[raw[@"creator"] boolValue]||[raw[@"admin_rights"][@"delete_messages"] boolValue]))Add(c,@"Auto-delete messages",@"Choose a server history lifetime",^{TG26List *r=List(w,@"Auto-delete messages",slot);TG81Mark(r);__weak TG26List *rw=r;NSArray *titles=@[@"Off",@"24 hours",@"7 days",@"30 days"],*seconds=@[@0,@86400,@604800,@259200];for(NSUInteger i=0;i<titles.count;i++){NSNumber *time=seconds[i];Add(r,titles[i],nil,^{Ask(rw,@"Change auto-delete timer?",@"Applies according to server policy.",NO,^{Call(rw,@"messages.setHistoryTTL",@{@"peer":peer,@"period":time},YES,^(id v){(void)v;[rw tg81Status:@"Auto-delete timer saved" working:NO error:NO];if(refresh)refresh();});});});}Reload(r);});
    if(TGAdvancedCanPin(dialog))TG81Add(c,@"delete",@"Unpin all messages",@"Remove pinned status, not messages",YES,^{Ask(w,@"Unpin all messages?",@"This affects chat members.",YES,^{TG91UnpinAll(w,peer,refresh,0);});});
    if(channel&&[raw[@"megagroup"] boolValue])Add(c,@"Send as",@"Choose a default identity",^{TG26List *r=List(w,@"Send as",slot);TG81Mark(r);TG91SendAs(r,dialog);});
    if(group||(user&&![raw[@"self"] boolValue]&&![raw[@"bot"] boolValue]))Add(c,@"Recent live locations",nil,^{TG26List *r=List(w,@"Live locations",slot);TG81Mark(r);__weak TG26List *rw=r;Call(r,@"messages.getRecentLocations",@{@"peer":peer,@"limit":@50,@"hash":@0},NO,^(NSDictionary *v){TG91ResultRows(rw,v,dialog);});});
    if(user)TG99ContactPeerTools(c,dialog);
    TG103PeerTools(c,dialog);
    Add(c,@"Unread poll votes",nil,^{TG26List *d=List(w,@"Unread poll votes",slot);TG81Mark(d);TG99UnreadPolls(d,dialog,nil);});
    Add(c,@"Search tools",nil,^{TG91OpenSearchTools(w,dialog,slot);});Reload(c);
}

// 0.53.1.99 — account-scoped, server-confirmed management flows.
static void TG99Status(TG26List *c, NSString *message) {
    [c tg81Status:message working:NO error:NO];
}
static void TG99TopPeers(TG26List *c) {
    __weak TG26List *w=c;
    Call(c,@"contacts.getTopPeers",@{@"correspondents":@YES,@"bots_pm":@YES,@"bots_inline":@YES,@"phone_calls":@YES,@"forward_users":@YES,@"forward_chats":@YES,@"groups":@YES,@"channels":@YES,@"offset":@0,@"limit":@50,@"hash":@0},NO,^(NSDictionary *v){
        TG26List *s=w; [s.items removeAllObjects];
        if(![@[@"contacts.topPeers",@"contacts.topPeersDisabled"] containsObject:v[@"_"]?:@""]){Error(s,@"Suggestions unavailable");return;}
        BOOL disabled=[v[@"_"] isEqual:@"contacts.topPeersDisabled"];
        Add(s,disabled?@"Enable suggestions":@"Disable suggestions",disabled?@"Allow frequently used contacts":@"Clear and stop frequently used suggestions",^{
            Ask(w,disabled?@"Enable suggestions?":@"Disable suggestions?",nil,!disabled,^{
                TG88Write(w,@"contacts.toggleTopPeers",@{@"enabled":@(disabled)},YES,^{TG99TopPeers(w);});
            });
        });
        NSDictionary *map=Map(v);
        NSDictionary *names=@{@"topPeerCategoryCorrespondents":@"Frequent contacts",@"topPeerCategoryBotsPM":@"Bots",@"topPeerCategoryBotsInline":@"Inline bots",@"topPeerCategoryPhoneCalls":@"Calls",@"topPeerCategoryForwardUsers":@"Forward to users",@"topPeerCategoryForwardChats":@"Forward to chats",@"topPeerCategoryGroups":@"Groups",@"topPeerCategoryChannels":@"Channels"};
        for(NSDictionary *cat in Arr(v[@"categories"])) {
            NSDictionary *category=cat[@"category"]; NSString *label=names[category[@"_"]?:@""]?:@"Suggestions";
            for(NSDictionary *entry in Arr(cat[@"peers"])) {
                NSString *key=TGAdvancedPeerKey(entry[@"peer"]); NSDictionary *row=key?map[key]:nil,*p=TG26Peer(row); if(!p)continue;
                Add(s,row[@"name"],label,^{TG26List *d=List(w,row[@"name"],w.slot);TG81Mark(d);__weak TG26List *wd=d;
                    Add(d,@"Remove suggestion",label,^{Ask(wd,@"Remove this suggestion?",nil,NO,^{TG88Write(wd,@"contacts.resetTopPeerRating",@{@"category":category,@"peer":p},YES,^{w.needsRefresh=YES;[wd.navigationController popViewControllerAnimated:TGThemeMotion()];});});});Reload(d);
                });TG92Attach(s,@"peerRow",row);TG92Attach(s,@"tg92PeerLink",@YES);
            }
        }
        Reload(s);
    });
}
static void TG99ContactNotification(TG26List *c) {
    __weak TG26List *w=c;
    Call(c,@"account.getContactSignUpNotification",@{},NO,^(id v){
        if(![v isKindOfClass:[NSNumber class]]){Error(w,@"Notification preference unavailable");return;}
        BOOL silent=[v boolValue];[w.items removeAllObjects];
        Add(w,@"Contact joined Telegram",silent?@"Notifications off":@"Notifications on",^{TG88Write(w,@"account.setContactSignUpNotification",@{@"silent":@(!silent)},YES,^{TG99ContactNotification(w);});});Reload(w);
    });
}
static void TG99GroupPrivacy(TG26List *c) {
    __weak TG26List *w=c;
    Call(c,@"account.getGlobalPrivacySettings",@{},NO,^(NSDictionary *v){
        if(![v[@"_"] isEqual:@"globalPrivacySettings"]){Error(w,@"Privacy settings unavailable");return;}
        [w.items removeAllObjects];NSArray *keys=@[@"archive_and_mute_new_noncontact_peers",@"keep_archived_unmuted",@"keep_archived_folders",@"hide_read_marks"],*titles=@[@"Archive and mute unknown chats",@"Keep unmuted chats archived",@"Keep folder chats archived",@"Hide read time"];
        for(NSUInteger i=0;i<keys.count;i++){NSString *key=keys[i],*title=titles[i];BOOL on=[v[key] boolValue];Add(w,title,on?@"On":@"Off",^{
            // Re-read the complete object immediately before a write, preserve unrelated flags.
            Call(w,@"account.getGlobalPrivacySettings",@{},NO,^(NSDictionary *current){
                if(![current[@"_"] isEqual:@"globalPrivacySettings"]){Error(w,@"Privacy settings unavailable");return;}
                NSMutableDictionary *settings=[current mutableCopy];settings[key]=@(!on);
                Call(w,@"account.setGlobalPrivacySettings",@{@"settings":settings},YES,^(NSDictionary *saved){
                    if(![saved[@"_"] isEqual:@"globalPrivacySettings"]||[saved[key] boolValue]==on){Error(w,@"Change not confirmed");return;}TG99GroupPrivacy(w);
                });
            });
        });}Reload(w);
    });
}
static void TG99DefaultTTL(TG26List *c) {
    __weak TG26List *w=c;
    Call(c,@"messages.getDefaultHistoryTTL",@{},NO,^(NSDictionary *v){
        NSNumber *period=v[@"period"];if(!period){Error(w,@"Timer unavailable");return;}
        [w.items removeAllObjects];NSArray *titles=@[@"Off",@"1 day",@"7 days",@"30 days"],*times=@[@0,@86400,@604800,@2592000];
        Add(w,@"Current timer",period.intValue?[NSString stringWithFormat:@"%@ seconds",period]:@"Off",nil);
        for(NSUInteger i=0;i<times.count;i++){NSNumber *time=times[i];Add(w,titles[i],[period isEqual:time]?@"Selected":nil,^{Ask(w,@"Change default auto-delete?",@"Applies to new chats according to Telegram policy.",NO,^{TG88Write(w,@"messages.setDefaultHistoryTTL",@{@"period":time},YES,^{TG99DefaultTTL(w);});});});}Reload(w);
    });
}
static void TG99ContactStatuses(TG26List *c) {
    __weak TG26List *w=c;
    Call(c,@"contacts.getContacts",@{@"hash":@0},NO,^(NSDictionary *v){
        NSDictionary *map=Map(v);
        Call(w,@"contacts.getStatuses",@{},NO,^(id result){
            [w.items removeAllObjects];
            for(NSDictionary *record in Arr(result)){
                NSDictionary *row=map[[NSString stringWithFormat:@"user:%@",record[@"user_id"]]];if(!row)continue;
                NSDictionary *st=record[@"status"];NSString *kind=st[@"_"];NSString *status=@"Offline or hidden";
                if([kind isEqual:@"userStatusOnline"])status=@"Online";
                else if([kind isEqual:@"userStatusRecently"])status=@"Recently";
                else if([kind isEqual:@"userStatusLastWeek"])status=@"Within a week";
                else if([kind isEqual:@"userStatusLastMonth"])status=@"Within a month";
                else if([kind isEqual:@"userStatusOffline"]&&st[@"was_online"])status=[NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:[st[@"was_online"] doubleValue]] dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle];
                Add(w,row[@"name"],status,nil);TG92Attach(w,@"peerRow",row);
            }if(!w.items.count)TG99Status(w,@"No visible statuses returned.");Reload(w);
        });
    });
}
static NSSet *TG99CloseFriendIDs(NSDictionary *v) {
    if(![v[@"_"] isEqual:@"contacts.contacts"])return nil;
    NSMutableSet *ids=[NSMutableSet new];NSMutableSet *known=[NSMutableSet new];
    for(NSDictionary *u in Arr(v[@"users"])){if([u[@"min"] boolValue]||![u[@"id"] unsignedLongLongValue])continue;[known addObject:u[@"id"]];if([u[@"close_friend"] boolValue])[ids addObject:u[@"id"]];}
    for(NSDictionary *r in Arr(v[@"contacts"]))if(!r[@"user_id"]||![known containsObject:r[@"user_id"]])return nil;
    return ids;
}
static void TG99CloseFriends(TG26List *c) {
    __weak TG26List *w=c;
    Call(c,@"contacts.getContacts",@{@"hash":@0},NO,^(NSDictionary *v){
        NSSet *original=TG99CloseFriendIDs(v);if(!original){Error(w,@"Complete contact list unavailable");return;}
        NSMutableSet *selected=[original mutableCopy];[w.items removeAllObjects];
        Add(w,@"Save close friends",@"Replace the server list with the selected contacts",^{
            if(selected.count>10000){Error(w,@"Too many contacts");return;}
            Ask(w,@"Save close friends?",nil,NO,^{
                Call(w,@"contacts.getContacts",@{@"hash":@0},NO,^(NSDictionary *current){NSSet *fresh=TG99CloseFriendIDs(current);if(!fresh||![fresh isEqual:original]){Error(w,@"Close friends changed on another device. Reopen and retry.");return;}
                    TG88Write(w,@"contacts.editCloseFriends",@{@"id":selected.allObjects},YES,^{TG99CloseFriends(w);});});
            });
        });
        for(NSDictionary *u in Arr(v[@"users"])){
            NSDictionary *r=Row(u);NSNumber *uid=u[@"id"];if(!r||![u[@"contact"] boolValue]||[u[@"deleted"] boolValue]||[u[@"self"] boolValue]||[u[@"min"] boolValue])continue;
            NSUInteger index=w.items.count;Add(w,r[@"name"],[selected containsObject:uid]?@"Selected":@"Not selected",^{
                if([selected containsObject:uid])[selected removeObject:uid];else [selected addObject:uid];
                NSMutableDictionary *item=[w.items[index] mutableCopy];item[@"detail"]=[selected containsObject:uid]?@"Selected":@"Not selected";w.items[index]=item;Reload(w);
            });TG92Attach(w,@"peerRow",r);
        }[w tg27EnablePeerSearch];w.peerSearch.placeholder=@"Search contacts";Reload(w);
    });
}
static void TG100ContactsTools(TG26List *);
void TG99OpenContacts(UIViewController *owner,NSString *slot) {
    TG26List *c=List(owner,@"Contacts and suggestions",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    TG81Add(c,@"group",@"Frequent contacts",@"Manage suggestions",NO,^{TG26List *d=List(w,@"Suggestions",slot);TG81Mark(d);__weak TG26List *wd=d;d.refreshOnReturn=^{TG99TopPeers(wd);};TG99TopPeers(d);});
    Add(c,@"Close friends",nil,^{TG26List *d=List(w,@"Close friends",slot);TG81Mark(d);TG99CloseFriends(d);});
    Add(c,@"Contact activity",@"Server-visible last seen",^{TG26List *d=List(w,@"Contact activity",slot);TG81Mark(d);TG99ContactStatuses(d);});
    Add(c,@"Contact joined notifications",nil,^{TG26List *d=List(w,@"Contact notifications",slot);TG81Mark(d);TG99ContactNotification(d);});
    TG81Add(c,@"delete",@"Reset imported contacts",@"Remove imported phone numbers from Telegram",YES,^{Ask(w,@"Reset imported contacts?",@"This clears imported contacts on Telegram. It does not erase the device address book.",YES,^{TG88Write(w,@"contacts.resetSaved",@{},YES,^{TG99Status(w,@"Imported contacts reset.");});});});
    TG100ContactsTools(c);Reload(c);
}
static void TG99ChangePhone(TG26List *c) {
    __weak TG26List *w=c;NSString *slot=c.slot;
    Input(c,@"New phone number",@"",^(NSString *value){
        NSString *phone=TG91Trim(value);NSCharacterSet *digits=[NSCharacterSet characterSetWithCharactersInString:@"0123456789"];
        if(![phone hasPrefix:@"+"]||phone.length<6||phone.length>16||[[phone substringFromIndex:1] rangeOfCharacterFromSet:digits.invertedSet].location!=NSNotFound){Error(w,@"Enter an international phone number starting with +");return;}
        Ask(w,@"Change your account phone number?",@"Telegram will send a verification code to the new number. Only use a number you control.",NO,^{
            Call(w,@"account.sendChangePhoneCode",@{@"phone_number":phone,@"settings":Obj(@"codeSettings")},YES,^(NSDictionary *v){
                NSString *hash=v[@"phone_code_hash"];if(![v[@"_"] isEqual:@"auth.sentCode"]||!hash.length){Error(w,@"Verification code delivery is not supported or confirmed.");return;}
                TG26List *d=List(w,@"Verify new phone",slot);if(!d)return;TG81Mark(d);__weak TG26List *wd=d;
                Add(d,@"New phone number",phone,nil);
                Add(d,@"Enter verification code",@"The code sent to your new number",^{Input(wd,@"Verification code",@"",^(NSString *code){
                    if(!Visible(wd,slot)||!code.length||code.length>16||[code rangeOfCharacterFromSet:digits.invertedSet].location!=NSNotFound){Error(wd,@"Enter the numeric verification code");return;}
                    Call(wd,@"account.changePhone",@{@"phone_number":phone,@"phone_code_hash":hash,@"phone_code":code},YES,^(NSDictionary *user){
                        if(![user[@"_"] isEqual:@"user"]||![user[@"self"] boolValue]||![[@"+" stringByAppendingString:user[@"phone"]?:@""] isEqual:phone]){Error(wd,@"Phone change not confirmed. Refresh your profile before retrying.");return;}
                        [wd.items removeAllObjects];Add(wd,@"Phone changed",phone,nil);Reload(wd);TG99Status(wd,@"Confirmed by Telegram.");
                    });
                });});Reload(d);
            });
        });
    });
}
static void TG100DeleteAccount(TG26List *c){
    __weak TG26List *w=c;NSString *slot=c.slot;
    Ask(c,@"Permanently delete this account?",@"This is NOT logout. Telegram will permanently delete this account and its cloud data. This cannot be undone.",YES,^{
        Input(w,@"Type DELETE to confirm",@"",^(NSString *text){
            if(![text isEqual:@"DELETE"]){Error(w,@"Deletion cancelled. No request sent.");return;}
            Call(w,@"account.getPassword",@{},NO,^(NSDictionary *state){
                if(![state[@"_"] isEqual:@"account.password"]){Error(w,@"Password status unavailable. Nothing sent.");return;}
                void (^submit)(TG26List *,NSDictionary *)=^(TG26List *owner,NSDictionary *proof){
                    if(!Visible(owner,slot))return;
                    TGAppDelegate *delegate=(TGAppDelegate *)[UIApplication sharedApplication].delegate;
                    [delegate tg100DeleteAccountForSlot:slot proof:proof];
                };
                if([state[@"has_password"] boolValue])TG88Password(w,submit);else submit(w,nil);
            });
        });
    });
}
void TG99OpenPrivacy(UIViewController *owner,NSString *slot) {
    TG26List *c=List(owner,@"Chat privacy",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Add(c,@"Change phone number",@"Verify a new number for this account",^{TG99ChangePhone(w);});
    Add(c,@"Global privacy settings",nil,^{TG26List *d=List(w,@"Global privacy",slot);TG81Mark(d);TG99GroupPrivacy(d);});
    Add(c,@"Default auto-delete timer",nil,^{TG26List *d=List(w,@"Default auto-delete",slot);TG81Mark(d);TG99DefaultTTL(d);});
    TG81Add(c,@"delete",@"Delete account",@"Permanent server-side deletion",YES,^{TG100DeleteAccount(w);});Reload(c);
}
static void TG99EmojiPacks(TG26List *c,BOOL featured) {
    __weak TG26List *w=c;
    Call(c,featured?@"messages.getFeaturedEmojiStickers":@"messages.getEmojiStickers",@{@"hash":@0},NO,^(NSDictionary *v){
        [w.items removeAllObjects];for(NSDictionary *record in Arr(v[@"sets"])){
            NSDictionary *set=featured?record[@"set"]:record;if(!TG91Set(set))continue;
            Add(w,set[@"title"],[NSString stringWithFormat:@"%@ emoji",set[@"count"]?:@0],^{TG26List *d=List(w,set[@"title"],w.slot);TG81Mark(d);TG91PackPage(d,set);});TG92PackRow(w,set);
            if(featured){NSDictionary *cover=record[@"cover"]?:Arr(record[@"covers"]).firstObject;if(cover)TG92Attach(w,@"tg92Photo",TG92StickerPreviewPhoto(cover,set));}
        }if(!w.items.count)TG99Status(w,@"No emoji packs returned.");Reload(w);
    });
}
static void TG99ReactionList(TG26List *c,BOOL recent) {
    __weak TG26List *w=c;
    Call(c,recent?@"messages.getRecentReactions":@"messages.getTopReactions",@{@"limit":@50,@"hash":@0},NO,^(NSDictionary *v){
        [w.items removeAllObjects];
        if(recent)TG81Add(w,@"delete",@"Clear recent reactions",nil,YES,^{Ask(w,@"Clear recent reactions?",nil,YES,^{TG88Write(w,@"messages.clearRecentReactions",@{},YES,^{TG99ReactionList(w,YES);});});});
        for(NSDictionary *reaction in Arr(v[@"reactions"])){
            if(![reaction[@"_"] isEqual:@"reactionEmoji"]&&![reaction[@"_"] isEqual:@"reactionCustomEmoji"])continue;
            Add(w,@"Set as default reaction",reaction[@"document_id"]?@"Custom emoji":@"Standard reaction",^{Ask(w,@"Set default reaction?",nil,NO,^{TG88Write(w,@"messages.setDefaultReaction",@{@"reaction":reaction},YES,^{TG99Status(w,@"Default reaction saved.");});});});TG92Attach(w,@"tg99Reaction",reaction[@"document_id"]?:reaction[@"emoticon"]);
        }Reload(w);
    });
}
static void TG99EmojiResults(TG26List *c,NSString *query) {
    __weak TG26List *w=c;
    Call(c,@"messages.searchCustomEmoji",@{@"emoticon":query,@"hash":@0},NO,^(NSDictionary *v){
        [w.items removeAllObjects];for(NSNumber *ident in Arr(v[@"document_id"])){
            if(![ident unsignedLongLongValue])continue;
            NSDictionary *r=@{@"_":@"reactionCustomEmoji",@"document_id":ident};
            Add(w,@"Custom emoji",@"Set as default reaction",^{Ask(w,@"Set this as default reaction?",nil,NO,^{TG88Write(w,@"messages.setDefaultReaction",@{@"reaction":r},YES,^{TG99Status(w,@"Default reaction saved.");});});});
            TG92Attach(w,@"tg99Reaction",ident);
        }if(!w.items.count)TG99Status(w,@"No matching custom emoji.");Reload(w);
    });
}
void TG99OpenReactions(UIViewController *owner,NSString *slot) {
    TG26List *c=List(owner,@"Reactions and emoji",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Add(c,@"Popular reactions",@"Choose default",^{TG26List *d=List(w,@"Popular reactions",slot);TG81Mark(d);TG99ReactionList(d,NO);});
    Add(c,@"Recent reactions",nil,^{TG26List *d=List(w,@"Recent reactions",slot);TG81Mark(d);TG99ReactionList(d,YES);});
    Add(c,@"Find custom emoji",@"Search by emoji",^{Input(w,@"Search emoji",@"",^(NSString *query){if(!query.length||query.length>64){Error(w,@"Enter an emoji to search");return;}TG26List *d=List(w,@"Custom emoji results",slot);TG81Mark(d);TG99EmojiResults(d,query);});});
    Add(c,@"Installed emoji packs",nil,^{TG26List *d=List(w,@"Emoji packs",slot);TG81Mark(d);TG99EmojiPacks(d,NO);});
    Add(c,@"Featured emoji packs",nil,^{TG26List *d=List(w,@"Featured emoji",slot);TG81Mark(d);TG99EmojiPacks(d,YES);});
    Add(c,@"Emoji profile photo",nil,^{TG100EmojiPhoto(w,nil);});Reload(c);
}

static void TG99InvitePage(TG26List *c,NSDictionary *peer,NSDictionary *admin,BOOL revoked,NSDictionary *cursor) {
    __weak TG26List *w=c;
    NSMutableDictionary *args=[@{@"peer":peer,@"admin_id":admin,@"revoked":@(revoked),@"limit":@50} mutableCopy];
    if(cursor){args[@"offset_date"]=cursor[@"date"];args[@"offset_link"]=cursor[@"link"];}
    Call(c,@"messages.getExportedChatInvites",args,NO,^(NSDictionary *v){
        TG26List *s=w;if(!cursor){[s.items removeAllObjects];if(revoked)TG81Add(s,@"delete",@"Delete all revoked links",nil,YES,^{Ask(w,@"Delete all revoked links?",@"Only links already revoked will be deleted.",YES,^{TG88Write(w,@"messages.deleteRevokedExportedChatInvites",@{@"peer":peer,@"admin_id":admin},YES,^{TG99InvitePage(w,peer,admin,YES,nil);});});});}
        else if([s.items.lastObject[@"title"] isEqual:@"Load more"])[s.items removeLastObject];
        NSArray *invites=Arr(v[@"invites"]);
        for(NSDictionary *invite in invites){NSString *link=invite[@"link"];if(!link.length)continue;
            Add(s,invite[@"title"]?:@"Invite link",link,^{TG26List *d=List(w,@"Invite information",w.slot);TG81Mark(d);__weak TG26List *wd=d;
                Call(d,@"messages.getExportedChatInvite",@{@"peer":peer,@"link":link},NO,^(NSDictionary *result){
                    NSDictionary *current=result[@"invite"];if(!current[@"link"]){Error(wd,@"Invite unavailable");return;}
                    Add(wd,current[@"title"]?:@"Invite link",[current[@"revoked"] boolValue]?@"Revoked":@"Active",nil);
                    Add(wd,@"Uses",[current[@"usage"] description]?:@"0",nil);
                    if([current[@"revoked"] boolValue])TG81Add(wd,@"delete",@"Delete revoked link",nil,YES,^{Ask(wd,@"Delete revoked link?",nil,YES,^{TG88Write(wd,@"messages.deleteExportedChatInvite",@{@"peer":peer,@"link":link},YES,^{w.needsRefresh=YES;Finish(wd,nil);});});});
                    else Add(wd,@"Manage link",nil,^{InviteOptions(wd,peer,current);});Reload(wd);
                });
            });
        }
        NSDictionary *last=invites.lastObject;if(invites.count==50&&last[@"date"]&&last[@"link"]&&![last[@"link"] isEqual:cursor[@"link"]])Add(s,@"Load more",nil,^{TG99InvitePage(w,peer,admin,revoked,last);});Reload(s);
    });
}
static void TG99InviteArchive(TG26List *c,NSDictionary *peer,NSDictionary *admin,BOOL revoked) {
    __weak TG26List *w=c;c.refreshOnReturn=^{TG99InvitePage(w,peer,admin,revoked,nil);};TG99InvitePage(c,peer,admin,revoked,nil);
}
static void TG99AdminInvites(TG26List *c,NSDictionary *peer) {
    __weak TG26List *w=c;
    Call(c,@"messages.getAdminsWithInvites",@{@"peer":peer},NO,^(NSDictionary *v){
        NSDictionary *map=Map(v);for(NSDictionary *a in Arr(v[@"admins"])){
            NSDictionary *row=map[[NSString stringWithFormat:@"user:%@",a[@"admin_id"]]];NSDictionary *u=User(row);if([row[@"peer"][@"self"] boolValue])u=Obj(@"inputUserSelf");if(!u)continue;
            NSDictionary *admin=u;
            Add(w,row[@"name"],[NSString stringWithFormat:@"%@ active · %@ revoked",a[@"invites_count"]?:@0,a[@"revoked_invites_count"]?:@0],^{
                TG26List *d=List(w,row[@"name"],w.slot);TG81Mark(d);__weak TG26List *wd=d;
                Add(d,@"Active links",nil,^{TG26List *p=List(wd,@"Active links",wd.slot);TG81Mark(p);TG99InviteArchive(p,peer,admin,NO);});
                Add(d,@"Revoked links",nil,^{TG26List *p=List(wd,@"Revoked links",wd.slot);TG81Mark(p);TG99InviteArchive(p,peer,admin,YES);});Reload(d);
            });TG92Attach(w,@"peerRow",row);
        }if(!w.items.count)TG99Status(w,@"No invite administrators returned.");Reload(w);
    });
}
static void TG99GroupJoinPolicy(TG26List *c,NSDictionary *group) {
    NSDictionary *ch=Channel(group);if(!ch)return;__weak TG26List *w=c;
    Call(c,@"channels.getFullChannel",@{@"channel":ch},NO,^(NSDictionary *v){
        NSDictionary *raw=Map(v)[group[@"peerKey"]];raw=raw[@"peer"];if(!raw){Error(w,@"Channel unavailable");return;}[w.items removeAllObjects];
        for(NSString *key in @[@"join_request",@"join_to_send"]){
            BOOL on=[raw[key] boolValue];NSString *title=[key isEqual:@"join_request"]?@"Require join approval":@"Require joining before sending";
            NSString *method=[key isEqual:@"join_request"]?@"channels.toggleJoinRequest":@"channels.toggleJoinToSend";
            Add(w,title,on?@"On":@"Off",^{Ask(w,@"Change joining policy?",title,NO,^{TG88Write(w,method,@{@"channel":ch,@"enabled":@(!on)},NO,^{TG99GroupJoinPolicy(w,group);});});});
        }Reload(w);
    });
}
static void TG99ReadPolls(TG26List *c,NSDictionary *dialog,NSUInteger remaining) {
    NSDictionary *peer=TG26Peer(dialog);if(!peer||!remaining)return;__weak TG26List *w=c;
    Call(c,@"messages.readPollVotes",@{@"peer":peer},YES,^(NSDictionary *result){
        if(![result[@"_"] isEqual:@"messages.affectedHistory"]){Error(w,@"Read operation not confirmed");return;}
        if([result[@"offset"] intValue]>0){if(remaining>1)TG99ReadPolls(w,dialog,remaining-1);else Error(w,@"More unread poll votes remain. Refresh and retry.");return;}
        TG99UnreadPolls(w,dialog,nil);
    });
}
static void TG99UnreadPolls(TG26List *c,NSDictionary *dialog,NSNumber *offset) {
    __weak TG26List *w=c;NSDictionary *peer=TG26Peer(dialog);if(!peer)return;
    Call(c,@"messages.getUnreadPollVotes",@{@"peer":peer,@"offset_id":offset?:@0,@"add_offset":@0,@"limit":@50,@"max_id":@0,@"min_id":@0},NO,^(NSDictionary *v){
        if(!offset){[w.items removeAllObjects];Add(w,@"Mark poll votes as read",nil,^{TG99ReadPolls(w,dialog,8);});}
        else if([w.items.lastObject[@"title"] isEqual:@"Load more"])[w.items removeLastObject];
        TG91ResultRows(w,v,dialog);NSArray *messages=Arr(v[@"messages"]);NSNumber *last=messages.lastObject[@"id"];if(messages.count==50&&last.intValue>0&&(!offset||last.intValue<offset.intValue))Add(w,@"Load more",nil,^{TG99UnreadPolls(w,dialog,last);});Reload(w);
    });
}
void TG99OpenPollOptions(UIViewController *owner,NSDictionary *dialog,NSNumber *mid,NSDictionary *poll,NSString *slot,void (^refresh)(void)) {
    NSDictionary *peer=TG26Peer(dialog);if(!peer||mid.intValue<=0||![poll[@"openAnswers"] boolValue]||[poll[@"closed"] boolValue]||([poll[@"closeDate"] doubleValue]>0&&[poll[@"closeDate"] doubleValue]<=[[NSDate date] timeIntervalSince1970]))return;
    TG26List *c=List(owner,@"Poll answers",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Add(c,@"Add answer",nil,^{Input(w,@"New answer",@"",^(NSString *value){NSString *answer=TG91Trim(value);if(!answer.length||answer.length>100){Error(w,@"Enter 1–100 characters");return;}
        NSDictionary *text=@{@"_":@"textWithEntities",@"text":answer,@"entities":@[]};
        TG88Write(w,@"messages.addPollAnswer",@{@"peer":peer,@"msg_id":mid,@"answer":@{@"_":@"inputPollAnswer",@"text":text}},NO,^{Finish(w,refresh);});
    });});
    for(NSDictionary *entry in Arr(poll[@"answers"])){
        if(![poll[@"creator"] boolValue]||![entry[@"option"] isKindOfClass:[NSData class]])continue;
        TG81Add(c,@"delete",entry[@"text"],@"Remove answer from poll",YES,^{Ask(w,@"Remove poll answer?",entry[@"text"],YES,^{TG88Write(w,@"messages.deletePollAnswer",@{@"peer":peer,@"msg_id":mid,@"option":entry[@"option"]},NO,^{Finish(w,refresh);});});});
    }Reload(c);
}
static void TG99ContactPeerTools(TG26List *c,NSDictionary *dialog) {
    NSDictionary *u=User(dialog),*raw=dialog[@"peer"];if(!u||[raw[@"self"] boolValue]||[raw[@"bot"] boolValue])return;__weak TG26List *w=c;
    if(![raw[@"contact"] boolValue])Add(c,@"Accept contact",nil,^{Ask(w,@"Accept this contact?",@"Share contact information according to Telegram settings.",NO,^{TG88Write(w,@"contacts.acceptContact",@{@"id":u},NO,^{TG99Status(w,@"Contact accepted.");[[NSNotificationCenter defaultCenter] postNotificationName:TGCMContactsChanged object:w.slot];});});});
    NSString *phone=raw[@"phone"];if([raw[@"contact"] boolValue]&&phone.length)TG81Add(c,@"delete",@"Remove imported phone",nil,YES,^{Ask(w,@"Remove contact by phone?",@"Removes the imported contact from Telegram.",YES,^{TG88Write(w,@"contacts.deleteByPhones",@{@"phones":@[phone]},YES,^{TG99Status(w,@"Contact removed.");[[NSNotificationCenter defaultCenter] postNotificationName:TGCMContactsChanged object:w.slot];});});});
    Add(c,@"Messaging requirements",nil,^{Call(w,@"users.getRequirementsToContact",@{@"id":@[u]},NO,^(id result){
        NSDictionary *r=Arr(result).firstObject;NSString *kind=r[@"_"];NSString *detail=[kind isEqual:@"requirementToContactPremium"]?@"Premium required":[kind isEqual:@"requirementToContactPaidMessages"]?[NSString stringWithFormat:@"%@ Stars per message",r[@"stars_amount"]]:[kind isEqual:@"requirementToContactEmpty"]?@"No special requirement":@"Unavailable";TG81SetDetail(w,@"Messaging requirements",detail);
    });});
}

// Server reaction controls preserve paid reaction settings unless explicitly requested.
static void TG99ChatReactionPolicy(TG26List *c,NSDictionary *group) {
    NSDictionary *peer=TG26Peer(group),*ch=Channel(group);if(!peer)return;__weak TG26List *w=c;
    Call(c,ch?@"channels.getFullChannel":@"messages.getFullChat",ch?@{@"channel":ch}:@{@"chat_id":group[@"peer"][@"id"]},NO,^(NSDictionary *v){
        NSDictionary *full=v[@"full_chat"],*current=full[@"available_reactions"];if(!full){Error(w,@"Chat policy unavailable");return;}
        [w.items removeAllObjects];NSString *kind=current[@"_"];
        NSArray *labels=@[@"All standard reactions",@"All reactions including custom emoji",@"No reactions"],*policies=@[@{@"_":@"chatReactionsAll"},@{@"_":@"chatReactionsAll",@"allow_custom":@YES},Obj(@"chatReactionsNone")];
        Add(w,@"Current policy",[kind isEqual:@"chatReactionsSome"]?@"Selected reactions":[kind isEqual:@"chatReactionsAll"]?([current[@"allow_custom"] boolValue]?labels[1]:labels[0]):[kind isEqual:@"chatReactionsNone"]?labels[2]:@"Not specified",nil);
        for(NSUInteger i=0;i<labels.count;i++){NSString *label=labels[i];NSDictionary *policy=policies[i];Add(w,label,nil,^{Ask(w,@"Replace chat reaction policy?",label,NO,^{TG88Write(w,@"messages.setChatAvailableReactions",@{@"peer":peer,@"available_reactions":policy},NO,^{TG99ChatReactionPolicy(w,group);});});});}
        Reload(w);
    });
}
static void TG99ReactionActions(TG26List *c,NSDictionary *dialog,NSDictionary *participant,uint32_t mid) {
    NSDictionary *peer=TG26Peer(dialog),*target=TG26Peer(participant);if(!peer||!target||!mid)return;
    TG26List *d=List(c,participant[@"name"]?:@"Reaction",c.slot);if(!d)return;TG81Mark(d);__weak TG26List *w=d;__weak TG26List *parent=c;
    NSDictionary *raw=dialog[@"peer"];BOOL admin=[raw[@"creator"] boolValue]||[raw[@"admin_rights"][@"delete_messages"] boolValue];
    if(![participant[@"peer"][@"self"] boolValue])TG81Add(d,@"delete",@"Report reaction",nil,YES,^{Ask(w,@"Report this reaction to Telegram?",nil,YES,^{TG88Write(w,@"messages.reportReaction",@{@"peer":peer,@"id":@(mid),@"reaction_peer":target},YES,^{TG99Status(w,@"Reaction reported.");});});});
    if(admin){
        TG81Add(d,@"delete",@"Remove reactions on this message",nil,YES,^{Ask(w,@"Remove participant reactions on this message?",nil,YES,^{TG88Write(w,@"messages.deleteParticipantReaction",@{@"peer":peer,@"msg_id":@(mid),@"participant":target},NO,^{parent.needsRefresh=YES;Finish(w,nil);});});});
        TG81Add(d,@"delete",@"Remove all participant reactions",@"Across this chat",YES,^{Ask(w,@"Remove every reaction by this participant?",@"Applies to all messages in this chat.",YES,^{TG88Write(w,@"messages.deleteParticipantReactions",@{@"peer":peer,@"participant":target},YES,^{parent.needsRefresh=YES;Finish(w,nil);});});});
    }Reload(d);
}
static void TG99ReactionNotifications(TG26List *c) {
    __weak TG26List *w=c;
    Call(c,@"account.getReactionsNotifySettings",@{},NO,^(NSDictionary *v){
        if(![v[@"_"] isEqual:@"reactionsNotifySettings"]||!v[@"sound"]||!v[@"show_previews"]){Error(w,@"Settings unavailable");return;}
        [w.items removeAllObjects];
        NSArray *keys=@[@"messages_notify_from",@"stories_notify_from",@"poll_votes_notify_from"],*names=@[@"Message reactions",@"Story reactions",@"Poll votes"];
        for(NSUInteger i=0;i<keys.count;i++){
            NSString *key=keys[i],*title=names[i];NSDictionary *from=v[key];NSString *kind=from[@"_"];NSString *label=[kind isEqual:@"reactionNotificationsFromAll"]?@"Everyone":[kind isEqual:@"reactionNotificationsFromContacts"]?@"Contacts":@"Off";
            Add(w,title,label,^{TG26List *d=List(w,title,w.slot);TG81Mark(d);__weak TG26List *wd=d;
                for(NSString *pick in @[@"Off",@"Contacts",@"Everyone"])Add(d,pick,[pick isEqual:label]?@"Selected":nil,^{
                    Call(wd,@"account.getReactionsNotifySettings",@{},NO,^(NSDictionary *latest){
                        if(![latest[@"_"] isEqual:@"reactionsNotifySettings"]||!latest[@"sound"]||!latest[@"show_previews"]){Error(wd,@"Settings unavailable");return;}
                        NSMutableDictionary *settings=[latest mutableCopy];if([pick isEqual:@"Off"])[settings removeObjectForKey:key];else settings[key]=Obj([pick isEqual:@"Contacts"]?@"reactionNotificationsFromContacts":@"reactionNotificationsFromAll");
                        Call(wd,@"account.setReactionsNotifySettings",@{@"settings":settings},YES,^(NSDictionary *saved){
                            if(![saved[@"_"] isEqual:@"reactionsNotifySettings"]||![(saved[key]?:[NSNull null]) isEqual:(settings[key]?:[NSNull null])]){Error(wd,@"Preference not confirmed");return;}w.needsRefresh=YES;Finish(wd,nil);
                        });
                    });
                });Reload(d);
            });
        }
        Add(w,@"Show notification previews",[v[@"show_previews"] boolValue]?@"On":@"Off",^{
            Call(w,@"account.getReactionsNotifySettings",@{},NO,^(NSDictionary *latest){
                if(![latest[@"_"] isEqual:@"reactionsNotifySettings"]||!latest[@"sound"]||!latest[@"show_previews"]){Error(w,@"Settings unavailable");return;}
                NSMutableDictionary *settings=[latest mutableCopy];settings[@"show_previews"]=@(![latest[@"show_previews"] boolValue]);
                Call(w,@"account.setReactionsNotifySettings",@{@"settings":settings},YES,^(NSDictionary *saved){
                    if(![saved[@"_"] isEqual:@"reactionsNotifySettings"]||![saved[@"show_previews"] isEqual:settings[@"show_previews"]]){Error(w,@"Preference not confirmed");return;}TG99ReactionNotifications(w);
                });
            });
        });Reload(w);
    });
}

// Cumulative completion: never replace a partial/stale blocklist.
static void TG100ContactIDs(TG26List *c){
    __weak TG26List *w=c;
    Call(c,@"contacts.getContacts",@{@"hash":@0},NO,^(NSDictionary *contacts){
        NSDictionary *map=Map(contacts);
        Call(w,@"contacts.getContactIDs",@{@"hash":@0},NO,^(id result){
            if(![result isKindOfClass:[NSArray class]]){Error(w,@"Contact IDs unavailable.");return;}
            [w.items removeAllObjects];NSUInteger hidden=0,linked=0;
            for(NSNumber *uid in result){if(![uid isKindOfClass:[NSNumber class]])continue;if(!uid.intValue){hidden++;continue;}linked++;
                NSDictionary *row=map[[NSString stringWithFormat:@"user:%@",uid]];
                Add(w,row[@"name"]?:[NSString stringWithFormat:@"Telegram ID %@",uid],@"Linked contact",nil);TG92Attach(w,@"peerRow",row);
            }
            Add(w,@"Contact summary",[NSString stringWithFormat:@"%lu linked · %lu hidden or unregistered",(unsigned long)linked,(unsigned long)hidden],nil);Reload(w);
        });
    });
}
static NSData *TG100TakeoutBody(NSNumber *tid,NSString *method,NSDictionary *args){
    NSMutableData *data=[NSMutableData dataWithLength:256];TLWriter writer;tl_writer_init(&writer,data.mutableBytes,data.length);
    if(!tid.unsignedLongLongValue||!tl_write_u32(&writer,0xaca9fd2eu)||!tl_write_u64(&writer,tid.unsignedLongLongValue)||!Encode(&writer,Methods()[method],args,0))return nil;
    data.length=writer.offset;return data;
}
static void TG100SavedContacts(TG26List *c){
    if(!Visible(c,c.slot)||c.busy)return;
    NSString *slot=c.slot;__weak TG26List *w=c;c.busy=YES;[c tg81Status:@"Requesting contacts export…" working:YES error:NO];
    TG26RPC(@"users.getUsers",@{@"id":@[Obj(@"inputUserSelf")]},slot,NO,^(id users,NSString *error){
        if(error||![Arr(users).firstObject[@"self"] boolValue]||!Visible(w,slot)){w.busy=NO;if(Visible(w,slot))[w tg81Status:error?:@"Account identity unavailable" working:NO error:YES];return;}
        TG26RPC(@"account.initTakeoutSession",@{@"contacts":@YES},slot,YES,^(NSDictionary *session,NSString *e){
            NSNumber *tid=session[@"id"];
            if(e||![session[@"_"] isEqual:@"account.takeout"]||!tid.unsignedLongLongValue){w.busy=NO;if(Visible(w,slot))[w tg81Status:e?:@"Export not initialized" working:NO error:YES];return;}
            // Finish even after the screen is dismissed, without exposing saved contacts on another account.
            TG26RawRPC(TG100TakeoutBody(tid,@"contacts.getSaved",@{}),@"Vector<SavedContact>",slot,NO,^(id rows,NSString *readError){
                BOOL success=!readError&&[rows isKindOfClass:[NSArray class]];
                TG26RawRPC(TG100TakeoutBody(tid,@"account.finishTakeoutSession",success?@{@"success":@YES}:@{}),@"Bool",slot,YES,^(id confirmed,NSString *finishError){
                    w.busy=NO;if(!Visible(w,slot))return;
                    if(!success||finishError||![confirmed boolValue]){[w tg81Status:readError?:finishError?:@"Export completion unconfirmed" working:NO error:YES];return;}
                    [w.items removeAllObjects];for(NSDictionary *row in rows){if(![row[@"_"] isEqual:@"savedPhoneContact"])continue;NSString *name=TG91Trim([NSString stringWithFormat:@"%@ %@",row[@"first_name"]?:@"",row[@"last_name"]?:@""]);Add(w,name.length?name:@"Unnamed contact",row[@"phone"],nil);}
                    if(!w.items.count)Add(w,@"No saved contacts",nil,nil);[w tg81Status:nil working:NO error:NO];Reload(w);
                });
            });
        });
    });
}
static void TG100BlockFetch(NSString *slot,BOOL stories,NSUInteger offset,NSMutableDictionary *rows,NSInteger expected,void (^done)(NSDictionary *,NSString *)){
    if(!TGCMSlotValid(slot)||offset>10000){done(nil,@"Blocklist incomplete");return;}
    NSMutableDictionary *args=[@{@"offset":@(offset),@"limit":@100} mutableCopy];if(stories)args[@"my_stories_from"]=@YES;
    TG26RPC(@"contacts.getBlocked",args,slot,NO,^(NSDictionary *v,NSString *err){
        if(err){done(nil,err);return;}
        BOOL slice=[v[@"_"] isEqual:@"contacts.blockedSlice"],full=[v[@"_"] isEqual:@"contacts.blocked"];
        NSArray *blocked=v[@"blocked"];if((!slice&&!full)||![blocked isKindOfClass:[NSArray class]]||blocked.count>100){done(nil,@"Invalid blocklist response");return;}
        NSInteger total=slice?[v[@"count"] integerValue]:(NSInteger)(offset+blocked.count);
        if(total<0||total>10000||(expected>=0&&total!=expected)){done(nil,@"Blocklist changed during loading");return;}
        NSDictionary *map=Map(v);
        for(NSDictionary *entry in blocked){NSString *key=TGAdvancedPeerKey(entry[@"peer_id"]);NSDictionary *row=key?map[key]:nil;NSDictionary *peer=TG26Peer(row);
            if(!peer||rows[key]){done(nil,@"Incomplete or duplicate peer in blocklist");return;}rows[key]=row;
        }
        if(rows.count==(NSUInteger)total){done([rows copy],nil);return;}
        if(!slice||!blocked.count||rows.count>(NSUInteger)total){done(nil,@"Blocklist incomplete");return;}
        TG100BlockFetch(slot,stories,offset+blocked.count,rows,total,done);
    });
}
static void TG100Blocked(TG26List *c,BOOL stories){
    if(c&&!c.appeared&&c.navigationController.topViewController==c){__weak TG26List *w=c;c.pending=^{TG100Blocked(w,stories);};return;}
    if(!Visible(c,c.slot))return;
    if(c.busy)return;__weak TG26List *w=c;NSString *slot=c.slot;c.busy=YES;[c tg81Status:@"Loading complete blocklist…" working:YES error:NO];
    TG100BlockFetch(slot,stories,0,[NSMutableDictionary new],-1,^(NSDictionary *original,NSString *err){
        w.busy=NO;if(!Visible(w,slot))return;if(err){[w tg81Status:err working:NO error:YES];return;}
        [w.items removeAllObjects];NSMutableSet *removed=[NSMutableSet new];
        NSArray *keys=[original.allKeys sortedArrayUsingSelector:@selector(compare:)];
        Add(w,@"Apply changes",@"Only explicitly selected entries will be unblocked",^{
            if(!removed.count){[w tg81Status:@"Select at least one entry." working:NO error:NO];return;}
            NSSet *selection=[removed copy];Ask(w,@"Apply blocklist changes?",[NSString stringWithFormat:@"Remove %lu selected entries from this blocklist?",(unsigned long)selection.count],YES,^{
                if(!Visible(w,slot)||w.busy)return;w.busy=YES;[w tg81Status:@"Rechecking server list…" working:YES error:NO];
                TG100BlockFetch(slot,stories,0,[NSMutableDictionary new],-1,^(NSDictionary *fresh,NSString *e){
                    w.busy=NO;if(!Visible(w,slot))return;
                    if(e||![[NSSet setWithArray:fresh.allKeys] isEqual:[NSSet setWithArray:original.allKeys]]){[w tg81Status:e?:@"Blocklist changed. Reopen and retry." working:NO error:YES];return;}
                    NSMutableArray *keep=[NSMutableArray new];for(NSString *key in fresh)if(![selection containsObject:key]){NSDictionary *p=TG26Peer(fresh[key]);if(!p){Error(w,@"Incomplete peer list");return;}[keep addObject:p];}
                    NSMutableDictionary *args=[@{@"id":keep,@"limit":@(MAX((NSUInteger)1,fresh.count))} mutableCopy];if(stories)args[@"my_stories_from"]=@YES;
                    TG88Write(w,@"contacts.setBlocked",args,YES,^{TG100Blocked(w,stories);});
                });
            });
        });
        for(NSString *key in keys){NSDictionary *row=original[key];NSUInteger idx=w.items.count;Add(w,row[@"name"],@"Blocked",^{if([removed containsObject:key])[removed removeObject:key];else [removed addObject:key];NSMutableDictionary *item=[w.items[idx] mutableCopy];item[@"detail"]=[removed containsObject:key]?@"Remove on Apply":@"Blocked";w.items[idx]=item;Reload(w);});TG92Attach(w,@"peerRow",row);}
        if(!keys.count)Add(w,@"No blocked peers",nil,nil);[w tg81Status:nil working:NO error:NO];Reload(w);
    });
}
static void TG100OpenNearby(TG26List *);
static void TG100ContactsTools(TG26List *c){
    __weak TG26List *w=c;NSString *slot=c.slot;
    Add(c,@"Nearby chats",@"Search only; does not publish location",^{TG100OpenNearby(w);});
    Add(c,@"Linked contact IDs",nil,^{TG26List *d=List(w,@"Linked contacts",slot);TG81Mark(d);TG100ContactIDs(d);});
    Add(c,@"Saved phone contacts",@"Read your Telegram contact export",^{Ask(w,@"Read saved phone contacts?",@"Telegram may require account security confirmation before allowing an export.",NO,^{TG26List *d=List(w,@"Saved phone contacts",slot);TG81Mark(d);__weak TG26List *wd=d;Add(d,@"Load saved contacts",nil,^{TG100SavedContacts(wd);});Reload(d);});});
    Add(c,@"Manage blocklists",nil,^{TG26List *d=List(w,@"Blocklists",slot);TG81Mark(d);__weak TG26List *wd=d;Add(d,@"Blocked accounts",nil,^{TG26List *b=List(wd,@"Blocked accounts",slot);TG81Mark(b);TG100Blocked(b,NO);});Add(d,@"Story blocklist",nil,^{TG26List *b=List(wd,@"Story blocklist",slot);TG81Mark(b);TG100Blocked(b,YES);});Reload(d);});
}

// Only an explicit confirmation link for the current account can initiate the cancellation flow.
static void TG100PhoneConfirmation(UIViewController *owner,NSString *slot,NSString *phone,NSString *hash){
    NSCharacterSet *digits=[NSCharacterSet characterSetWithCharactersInString:@"0123456789"];
    NSString *normalized=[phone hasPrefix:@"+"]?[phone substringFromIndex:1]:phone;
    if(normalized.length<5||normalized.length>15||[normalized rangeOfCharacterFromSet:digits.invertedSet].location!=NSNotFound||!Token(hash)||hash.length>256){Error(owner,@"Invalid phone confirmation link");return;}
    TG26List *c=List(owner,@"Confirm phone ownership",slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Add(c,@"Request confirmation code",@"Cancel a pending account deletion",^{
        Call(w,@"users.getUsers",@{@"id":@[Obj(@"inputUserSelf")]},NO,^(id v){
            NSDictionary *selfUser=Arr(v).firstObject;
            if(![selfUser[@"self"] boolValue]||![selfUser[@"phone"] isEqual:normalized]){Error(w,@"This link is not for the current account.");return;}
            Ask(w,@"Confirm your phone number?",@"Telegram will send a code to prove ownership and cancel the pending deletion.",NO,^{
                Call(w,@"account.sendConfirmPhoneCode",@{@"hash":hash,@"settings":Obj(@"codeSettings")},YES,^(NSDictionary *sent){
                    NSString *codeHash=sent[@"phone_code_hash"];if(![sent[@"_"] isEqual:@"auth.sentCode"]||!codeHash.length){Error(w,@"Code delivery not confirmed");return;}
                    [w.items removeAllObjects];Add(w,@"Enter confirmation code",nil,^{Input(w,@"Verification code",@"",^(NSString *code){
                        if(!code.length||code.length>16||[code rangeOfCharacterFromSet:digits.invertedSet].location!=NSNotFound){Error(w,@"Enter a valid numeric code");return;}
                        TG88Write(w,@"account.confirmPhone",@{@"phone_code_hash":codeHash,@"phone_code":code},YES,^{[w.items removeAllObjects];Add(w,@"Phone confirmed",@"Telegram confirmed cancellation.",nil);Reload(w);});
                    });});Reload(w);
                });
            });
        });
    });Reload(c);
}

// Emoji photo composer: use decoded Telegram artwork, not an OS emoji glyph.
static void TG100EmojiPhotoColor(TG26List *owner,NSDictionary *group,NSNumber *emoji){
    TG26List *c=List(owner,@"Emoji photo",owner.slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;NSString *slot=c.slot;
    NSArray *hex=@[@0x386c93,@0x597d65,@0x89659b,@0xab7850,@0x363c49,@0xe0d5c4];
    NSArray *names=@[@"Slate blue",@"Forest",@"Violet",@"Sandstone",@"Graphite",@"Cream"];
    __block NSNumber *selected=hex[0];
    UIView *header=[[UIView alloc]initWithFrame:CGRectMake(0,0,c.tableView.bounds.size.width,208)];
    UIView *canvas=[[UIView alloc]initWithFrame:CGRectMake((header.bounds.size.width-180)/2,14,180,180)];canvas.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin|UIViewAutoresizingFlexibleRightMargin;canvas.layer.cornerRadius=16;canvas.clipsToBounds=YES;[header addSubview:canvas];
    UIImageView *preview=TG69NewReactionPreview(emoji);preview.frame=CGRectMake(30,30,120,120);preview.contentMode=UIViewContentModeScaleAspectFit;[canvas addSubview:preview];c.tableView.tableHeaderView=header;
    UIColor *(^color)(NSNumber *)=^UIColor *(NSNumber *n){uint32_t rgb=n.unsignedIntValue;return [UIColor colorWithRed:((rgb>>16)&255)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1];};
    canvas.backgroundColor=color(selected);
    for(NSUInteger i=0;i<hex.count;i++){NSNumber *rgb=hex[i];NSString *title=names[i];Add(c,title,i?nil:@"Selected",^{selected=rgb;canvas.backgroundColor=color(rgb);for(NSUInteger j=0;j<hex.count;j++){NSMutableDictionary *row=[w.items[j] mutableCopy];row[@"detail"]=[hex[j] isEqual:selected]?@"Selected":@"";w.items[j]=row;}Reload(w);});}
    Add(c,@"Set emoji photo",nil,^{
        if(!preview.image){[w tg81Status:@"Wait for the emoji preview to finish loading." working:NO error:NO];return;}
        UIImage *poster=preview.image;NSNumber *rgb=selected;Ask(w,@"Set this photo?",@"Your current profile or chat photo will change.",NO,^{
            if(!Visible(w,slot)||w.busy)return;
            CGSize sz=poster.size;if(sz.width<=0||sz.height<=0)return;
            UIGraphicsBeginImageContextWithOptions(CGSizeMake(512,512),YES,1);[color(rgb) setFill];UIRectFill(CGRectMake(0,0,512,512));CGFloat ratio=MIN(340/sz.width,340/sz.height);CGSize fitted=CGSizeMake(sz.width*ratio,sz.height*ratio);[poster drawInRect:CGRectMake((512-fitted.width)/2,(512-fitted.height)/2,fitted.width,fitted.height)];UIImage *square=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();
            NSData *jpeg=UIImageJPEGRepresentation(square,.85);if(!jpeg.length){Error(w,@"Could not render photo.");return;}
            w.busy=YES;[w tg81Status:@"Uploading photo…" working:YES error:NO];
            TG82UploadChatPhoto(jpeg,slot,nil,^(NSDictionary *file,NSString *err){
                w.busy=NO;if(!Visible(w,slot))return;
                if(err||!file[@"file"]){[w tg81Status:err?:@"Upload not confirmed" working:NO error:YES];return;}
                NSDictionary *markup=@{@"_":@"videoSizeEmojiMarkup",@"emoji_id":emoji,@"background_colors":@[rgb]};
                NSDictionary *ch=Channel(group);
                NSString *method=group?(ch?@"channels.editPhoto":@"messages.editChatPhoto"):@"photos.uploadProfilePhoto";
                NSDictionary *photo=@{@"_":@"inputChatUploadedPhoto",@"file":file[@"file"],@"video_emoji_markup":markup};
                NSDictionary *args=group?(ch?@{@"channel":ch,@"photo":photo}:@{@"chat_id":group[@"peer"][@"id"],@"photo":photo}):@{@"file":file[@"file"],@"video_emoji_markup":markup};
                Call(w,method,args,YES,^(NSDictionary *v){
                    if(!group&&(![v[@"_"] isEqual:@"photos.photo"]||!v[@"photo"])){Error(w,@"Photo change unconfirmed");return;}
                    [w tg81Status:@"Photo saved. Reopen the profile to refresh." working:NO error:NO];
                });
            });
        });
    });Reload(c);
}
static void TG100EmojiPhoto(TG26List *owner,NSDictionary *group){
    TG26List *c=List(owner,@"Choose emoji photo",owner.slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Call(c,group?@"account.getDefaultGroupPhotoEmojis":@"account.getDefaultProfilePhotoEmojis",@{@"hash":@0},NO,^(NSDictionary *v){
        if(![v[@"_"] isEqual:@"emojiList"]){Error(w,@"Emoji suggestions unavailable");return;}
        NSMutableSet *seen=[NSMutableSet new];NSUInteger index=0;
        for(NSNumber *emoji in Arr(v[@"document_id"])){if(![emoji isKindOfClass:[NSNumber class]]||!emoji.unsignedLongLongValue||[seen containsObject:emoji])continue;[seen addObject:emoji];Add(w,[NSString stringWithFormat:@"Emoji %lu",(unsigned long)++index],@"Preview and choose color",^{TG100EmojiPhotoColor(w,group,emoji);});TG92Attach(w,@"tg99Reaction",emoji);}
        if(!index)Add(w,@"No suggestions returned",nil,nil);Reload(w);
    });
}

// Paid reactions are real Stars transfers. No optimistic debit, automatic retry or synthetic confirmation.
static NSArray *TG100UpdateList(NSDictionary *v){
    if(![v isKindOfClass:[NSDictionary class]])return @[];
    return [v[@"updates"] isKindOfClass:[NSArray class]]?v[@"updates"]:v[@"update"]?@[v[@"update"]]:@[];
}
static NSDictionary *TG100PrivacyFromUpdates(NSDictionary *v){
    for(NSDictionary *event in TG100UpdateList(v))if([event[@"_"] isEqual:@"updatePaidReactionPrivacy"]&&[event[@"private"] isKindOfClass:[NSDictionary class]])return event[@"private"];
    return nil;
}
static NSString *TG100PrivacyName(NSDictionary *p){
    if([p[@"_"] isEqual:@"paidReactionPrivacyAnonymous"])return @"Anonymous";
    if([p[@"_"] isEqual:@"paidReactionPrivacyDefault"])return @"Your profile";
    if([p[@"_"] isEqual:@"paidReactionPrivacyPeer"])return @"A channel";
    return @"Unavailable";
}
static void TG100PaidSend(TG26List *c,NSDictionary *dialog,uint32_t mid,NSDictionary *privacy){
    __weak TG26List *w=c;NSString *slot=c.slot;NSDictionary *peer=TG26Peer(dialog);
    if(!peer||!mid)return;
    NSString *journal=[NSString stringWithFormat:@"tg100.paid.pending.%@.%@.%u",slot,dialog[@"peerKey"],mid];
    Call(c,@"payments.getStarsStatus",@{@"peer":Obj(@"inputPeerSelf")},NO,^(NSDictionary *status){
        NSDictionary *balance=status[@"balance"];if(![balance[@"_"] isEqual:@"starsAmount"]||[balance[@"amount"] longLongValue]<1){Error(w,@"No available Stars balance");return;}
        Input(w,@"Send reaction Stars",@"1",^(NSString *text){
            NSScanner *scanner=[NSScanner scannerWithString:text];int amount=0;if(![scanner scanInt:&amount]||!scanner.isAtEnd||amount<1||amount>100||amount>[balance[@"amount"] longLongValue]){Error(w,@"Enter 1–100 Stars, within your balance.");return;}
            NSString *privacyName=TG100PrivacyName(privacy);
            Ask(w,[NSString stringWithFormat:@"Send %d Stars?",amount],[NSString stringWithFormat:@"Transfers %d Stars to %@. Visible as %@. This spends your Stars balance.",amount,dialog[@"name"]?:@"this channel",privacyName],NO,^{
                if(!Visible(w,slot)||w.busy)return;
                NSUserDefaults *defaults=[NSUserDefaults standardUserDefaults];NSDictionary *pending=[defaults dictionaryForKey:journal];
                uint64_t timestamp=(uint64_t)[[NSDate date] timeIntervalSince1970];uint64_t nonce=0;
                if(pending){uint64_t when=[pending[@"time"] unsignedLongLongValue];BOOL same=[pending[@"count"] intValue]==amount&&[pending[@"privacy"] isEqual:privacy];
                    if(!same||timestamp<when||timestamp-when>60){Error(w,@"An earlier Stars transfer is unconfirmed. Check your Stars history before making another transfer on this post.");return;}
                    nonce=[pending[@"nonce"] unsignedLongLongValue];
                }else{nonce=(timestamp<<32)|(uint64_t)arc4random();[defaults setObject:@{@"time":@(timestamp),@"nonce":@(nonce),@"count":@(amount),@"privacy":privacy} forKey:journal];if(![defaults synchronize]){[defaults removeObjectForKey:journal];Error(w,@"Could not save transfer identity. Nothing sent.");return;}}
                if(!nonce){Error(w,@"Transfer identity unavailable");return;}
                w.busy=YES;[w tg81Status:@"Sending Stars…" working:YES error:NO];
                TG26RPC(@"messages.sendPaidReaction",@{@"peer":peer,@"msg_id":@(mid),@"count":@(amount),@"random_id":@(nonce),@"private":privacy},slot,YES,^(NSDictionary *result,NSString *err){
                    BOOL confirmed=!err&&[@[@"updates",@"updatesCombined",@"updateShort"] containsObject:result[@"_"]?:@""];
                    if(confirmed){[defaults removeObjectForKey:journal];[defaults synchronize];}
                    w.busy=NO;if(!Visible(w,slot))return;
                    [w tg81Status:confirmed?@"Stars transfer confirmed. Return to the message to refresh reactions.":(err?:@"Transfer unconfirmed. Check your balance before retrying.") working:NO error:!confirmed];
                });
            });
        });
    });
}
static void TG100PaidScreen(TG26List *owner,NSDictionary *dialog,uint32_t mid){
    NSDictionary *ch=Channel(dialog),*peer=TG26Peer(dialog);if(!ch||!peer||!mid)return;
    TG26List *c=List(owner,@"Star reactions",owner.slot);if(!c)return;TG81Mark(c);__weak TG26List *w=c;
    Call(c,@"channels.getFullChannel",@{@"channel":ch},NO,^(NSDictionary *info){
        if(![info[@"full_chat"][@"paid_reactions_available"] boolValue]){[w tg81Status:@"This channel does not accept Star reactions." working:NO error:NO];return;}
        Call(w,@"messages.getPaidReactionPrivacy",@{},NO,^(NSDictionary *updates){
            NSDictionary *current=TG100PrivacyFromUpdates(updates);
            Add(w,@"Current privacy",TG100PrivacyName(current),nil);
            NSArray *choices=@[Obj(@"paidReactionPrivacyDefault"),Obj(@"paidReactionPrivacyAnonymous")];
            for(NSDictionary *privacy in choices){Add(w,[@"Send as " stringByAppendingString:TG100PrivacyName(privacy)],@"Uses Telegram Stars",^{TG100PaidSend(w,dialog,mid,privacy);});}
            Call(w,@"messages.getMessagesReactions",@{@"peer":peer,@"id":@[@(mid)]},NO,^(NSDictionary *result){
                BOOL mine=NO;
                for(NSDictionary *event in TG100UpdateList(result)){
                    if(![event[@"_"] isEqual:@"updateMessageReactions"]||[event[@"msg_id"] unsignedIntValue]!=mid||![TGAdvancedPeerKey(event[@"peer"]) isEqual:dialog[@"peerKey"]])continue;
                    for(NSDictionary *reactor in Arr(event[@"reactions"][@"top_reactors"]))if([reactor[@"my"] boolValue]&&[reactor[@"count"] intValue]>0){mine=YES;break;}
                }
                if(mine)for(NSDictionary *privacy in choices){Add(w,[@"Change existing privacy: " stringByAppendingString:TG100PrivacyName(privacy)],@"No additional Stars",^{Ask(w,@"Change Star reaction privacy?",@"Changes your existing reaction and default privacy.",NO,^{TG88Write(w,@"messages.togglePaidReactionPrivacy",@{@"peer":peer,@"msg_id":@(mid),@"private":privacy},YES,^{TG81SetDetail(w,@"Current privacy",TG100PrivacyName(privacy));[w tg81Status:@"Privacy saved." working:NO error:NO];});});});}
                Reload(w);
            });Reload(w);
        });
    });
}

@interface TG100Nearby : TG26List <CLLocationManagerDelegate>
@property(nonatomic,strong) CLLocationManager *locator;
@property(nonatomic) NSUInteger locationGeneration;
- (void)locate;
@end
@implementation TG100Nearby
- (void)stopLocation{
    self.locationGeneration++;[self.locator stopUpdatingLocation];self.locator.delegate=nil;self.locator=nil;
}
- (void)viewDidDisappear:(BOOL)animated{
    [super viewDidDisappear:animated];if(self.locator){[self stopLocation];self.busy=NO;}
}
- (void)locate{
    if(self.busy||!Visible(self,self.slot))return;
    __weak TG100Nearby *w=self;
    Ask(self,@"Find nearby chats?",@"Your current location will be sent to Telegram for this search. The app will not publish your location or change visibility settings.",NO,^{
        TG100Nearby *c=w;if(!Visible(c,c.slot)||c.busy)return;
        if(![CLLocationManager locationServicesEnabled]){[c tg81Status:@"Location services are disabled." working:NO error:YES];return;}
        c.locator=[CLLocationManager new];c.locator.delegate=c;c.locator.desiredAccuracy=kCLLocationAccuracyHundredMeters;c.busy=YES;NSUInteger generation=++c.locationGeneration;
        [c tg81Status:@"Waiting for location…" working:YES error:NO];
        CLAuthorizationStatus status=[CLLocationManager authorizationStatus];
        if(status==kCLAuthorizationStatusNotDetermined)[c.locator requestWhenInUseAuthorization];else [c locationManager:c.locator didChangeAuthorizationStatus:status];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,20*NSEC_PER_SEC),dispatch_get_main_queue(),^{TG100Nearby *s=w;if(s.locator&&generation==s.locationGeneration){[s stopLocation];s.busy=NO;if(Visible(s,s.slot))[s tg81Status:@"Location unavailable. Try again." working:NO error:YES];}});
    });
}
- (void)locationManager:(CLLocationManager *)manager didChangeAuthorizationStatus:(CLAuthorizationStatus)status{
    if(manager!=self.locator)return;
    if(status==kCLAuthorizationStatusAuthorizedWhenInUse||status==kCLAuthorizationStatusAuthorizedAlways){[manager startUpdatingLocation];}
    else if(status==kCLAuthorizationStatusDenied||status==kCLAuthorizationStatusRestricted){[self stopLocation];self.busy=NO;if(Visible(self,self.slot))[self tg81Status:@"Location access not granted." working:NO error:YES];}
}
- (void)locationManager:(CLLocationManager *)manager didFailWithError:(NSError *)error{
    if(manager!=self.locator||error.code==kCLErrorLocationUnknown)return;[self stopLocation];self.busy=NO;if(Visible(self,self.slot))[self tg81Status:@"Could not obtain a location." working:NO error:YES];
}
- (void)locationManager:(CLLocationManager *)manager didUpdateLocations:(NSArray *)locations{
    if(manager!=self.locator)return;CLLocation *location=locations.lastObject;
    if(!location||location.horizontalAccuracy<0||fabs([location.timestamp timeIntervalSinceNow])>30||!CLLocationCoordinate2DIsValid(location.coordinate))return;
    CLLocationCoordinate2D point=location.coordinate;[self stopLocation];self.busy=NO;
    if(!Visible(self,self.slot))return;__weak TG100Nearby *w=self;
    // Omitting self_expires is mandatory: searching must never make the account publicly visible.
    Call(self,@"contacts.getLocated",@{@"geo_point":@{@"_":@"inputGeoPoint",@"lat":@(point.latitude),@"long":@(point.longitude)}},NO,^(NSDictionary *v){
        NSDictionary *map=Map(v);NSMutableSet *seen=[NSMutableSet new];[w.items removeAllObjects];Add(w,@"Search again",nil,^{[w locate];});
        BOOL answer=NO;for(NSDictionary *event in TG100UpdateList(v)){
            if(![event[@"_"] isEqual:@"updatePeerLocated"])continue;answer=YES;
            for(NSDictionary *entry in Arr(event[@"peers"])){if(![entry[@"_"] isEqual:@"peerLocated"]||[entry[@"distance"] intValue]<0)continue;NSString *key=TGAdvancedPeerKey(entry[@"peer"]);NSDictionary *row=key?map[key]:nil;if(!row||[seen containsObject:key])continue;[seen addObject:key];Add(w,row[@"name"],[NSString stringWithFormat:@"%@ m away",entry[@"distance"]],^{if(TG26Peer(row))RouteRow(w,row,0,0,w.slot);});TG92Attach(w,@"peerRow",row);}
        }
        if(!seen.count)Add(w,answer?@"No nearby results":@"Nearby search is unavailable on the server",nil,nil);Reload(w);
    });
}
@end
static void TG100OpenNearby(TG26List *owner){
    if(!Visible(owner,owner.slot))return;TG100Nearby *c=[[TG100Nearby alloc]initWithStyle:UITableViewStyleGrouped];c.title=@"Nearby chats";c.slot=owner.slot;c.items=[NSMutableArray new];TG81Mark(c);__weak TG100Nearby *w=c;Add(c,@"Find nearby chats",nil,^{[w locate];});[owner.navigationController pushViewController:c animated:TGThemeMotion()];
}


// 0.53.1.103: typed, account-scoped UI routes. No startup RPC fan-out.
static NSString *TG103String(id value){return [value isKindOfClass:[NSString class]]?value:@"";}
static BOOL TG103WebURL(NSString *value){
    if(value.length>4096)return NO;NSURLComponents *u=[NSURLComponents componentsWithString:value];
    return u.host.length&&!u.user.length&&!u.password.length&&[@[@"https",@"http"] containsObject:u.scheme.lowercaseString?:@""];
}
static void TG103ShowText(TG26List *owner,NSString *title,NSString *text,NSString *url){
    if(!Visible(owner,owner.slot))return;
    UIViewController *page=[UIViewController new];page.title=title;page.view.backgroundColor=TGThemeColor(@"surface");
    UITextView *body=[[UITextView alloc]initWithFrame:page.view.bounds];body.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    body.editable=NO;body.selectable=YES;body.font=[UIFont systemFontOfSize:18];body.textColor=TGThemeColor(@"text");body.backgroundColor=TGThemeColor(@"surface");
    body.textContainerInset=UIEdgeInsetsMake(24,24,24,24);body.text=text.length?text:@"No details available.";
    if(TG103WebURL(url)){body.text=[body.text stringByAppendingFormat:@"\n\n%@",url];body.dataDetectorTypes=UIDataDetectorTypeLink;}
    [page.view addSubview:body];TGThemeApplyChrome(page);[owner.navigationController pushViewController:page animated:TGThemeMotion()];
}
static TG26List *TG103List(UIViewController *owner,NSString *title,NSString *slot){TG26List *c=List(owner,title,slot);TG81Mark(c);return c;}
static void TG103WebPage(TG26List *,NSString *);
static void TG103Countries(TG26List *owner){
    TG26List *c=TG103List(owner,@"Countries",owner.slot);if(!c)return;c.tg92SearchAll=YES;[c tg27EnablePeerSearch];c.peerSearch.placeholder=@"Search countries";__weak TG26List *w=c;
    Call(c,@"help.getCountriesList",@{@"lang_code":@"en",@"hash":@0},NO,^(NSDictionary *v){
        for(NSDictionary *country in Arr(v[@"countries"])){if([country[@"hidden"] boolValue])continue;NSMutableArray *codes=[NSMutableArray new];
            for(NSDictionary *code in Arr(country[@"country_codes"])){NSString *n=TG103String(code[@"country_code"]);if(n.length)[codes addObject:[@"+" stringByAppendingString:n]];}
            Add(w,country[@"name"]?:country[@"default_name"],[codes componentsJoinedByString:@", "],nil);}
        if(!w.items.count)[w tg81Status:@"No country list returned." working:NO error:YES];Reload(w);
    });
}
// Server-issued suggestion IDs only; never dismiss automatically.
static void TG103LoadSuggestions(TG26List *c,NSDictionary *dialog);
static void TG103SuggestionRow(TG26List *c,NSDictionary *peer,NSString *sid,NSString *title,NSString *body,NSString *url){
    if(!sid.length||sid.length>512||!title.length)return;
    __weak TG26List *w=c;
    Add(c,title,body.length?body:@"Tap for details",^{
        TG26List *detail=TG103List(w,title,w.slot);if(!detail)return;__weak TG26List *weakDetail=detail;
        if(body.length||TG103WebURL(url))Add(detail,@"View details",nil,^{TG103ShowText(weakDetail,title,body,url);});
        Add(detail,@"Dismiss suggestion",nil,^{Ask(weakDetail,@"Dismiss this suggestion?",@"Telegram will stop showing this reminder.",NO,^{
            Call(weakDetail,@"help.dismissSuggestion",@{@"peer":peer,@"suggestion":sid},YES,^(id v){
                TG26List *ed=weakDetail;if(![v isKindOfClass:[NSNumber class]]||![v boolValue]){[ed tg81Status:@"Dismissal not confirmed." working:NO error:YES];return;}
                w.needsRefresh=YES;[ed.navigationController popViewControllerAnimated:TGThemeMotion()];
            });
        });});Reload(detail);
    });
}
static void TG103LoadSuggestions(TG26List *c,NSDictionary *dialog){
    if(!Visible(c,c.slot))return;
    NSDictionary *channel=dialog?Channel(dialog):nil,*peer=dialog?TG26Peer(dialog):Obj(@"inputPeerEmpty");
    if(!peer||(dialog&&!channel))return;
    __weak TG26List *w=c;
    Call(c,dialog?@"channels.getFullChannel":@"help.getPromoData",dialog?@{@"channel":channel}:@{},NO,^(NSDictionary *v){
        [w.items removeAllObjects];NSDictionary *data=dialog?v[@"full_chat"]:v;
        if(![data isKindOfClass:[NSDictionary class]]){[w tg81Status:@"Suggestions unavailable." working:NO error:YES];Reload(w);return;}
        NSDictionary *labels=@{@"AUTOARCHIVE_POPULAR":@"Archive new chats from non-contacts",@"VALIDATE_PASSWORD":@"Review your two-step verification password",@"VALIDATE_PHONE_NUMBER":@"Check your login phone number",@"NEWCOMER_TICKS":@"Learn about message delivery ticks",@"SETUP_PASSWORD":@"Review two-step verification",@"PREMIUM_ANNUAL":@"Annual Premium subscription",@"PREMIUM_UPGRADE":@"Review Premium subscription",@"PREMIUM_RESTORE":@"Restore Premium subscription",@"PREMIUM_CHRISTMAS":@"Premium gifts",@"PREMIUM_GRACE":@"Renew Premium subscription",@"BIRTHDAY_SETUP":@"Set your birthday",@"CONVERT_GIGAGROUP":@"Review large group options"};
        if(!dialog&&[data[@"_"] isEqual:@"help.promoData"]&&data[@"peer"]){
            NSDictionary *row=Map(v)[TGAdvancedPeerKey(data[@"peer"])?:@""],*promo=TG26Peer(row);
            if(promo)Add(w,@"Hide promoted chat",row[@"name"],^{Ask(w,@"Hide this promotion?",nil,NO,^{Call(w,@"help.hidePromoData",@{@"peer":promo},YES,^(id confirmed){if([confirmed boolValue])TG103LoadSuggestions(w,nil);});});});
        }
        NSMutableSet *seen=[NSMutableSet new];NSDictionary *custom=dialog?nil:data[@"custom_pending_suggestion"];
        if([custom isKindOfClass:[NSDictionary class]]){NSString *sid=TG103String(custom[@"suggestion"]),*title=TG103String(custom[@"title"][@"text"]);if(sid.length&&title.length){[seen addObject:sid];TG103SuggestionRow(w,peer,sid,title,TG103String(custom[@"description"][@"text"]),TG103String(custom[@"url"]));}}
        for(id value in Arr(data[@"pending_suggestions"])){NSString *sid=TG103String(value),*title=labels[sid];if(!title.length||[seen containsObject:sid])continue;[seen addObject:sid];TG103SuggestionRow(w,peer,sid,title,@"",nil);}
        if(!w.items.count)[w tg81Status:@"No supported suggestions." working:NO error:NO];Reload(w);
    });
}
static void TG103OpenSuggestions(TG26List *owner,NSDictionary *dialog){
    TG26List *c=TG103List(owner,@"Suggestions",owner.slot);if(!c)return;__weak TG26List *w=c;
    c.refreshOnReturn=^{TG103LoadSuggestions(w,dialog);};TG103LoadSuggestions(c,dialog);
}
void TG103OpenSupport(UIViewController *owner,NSString *slot){
    TG26List *c=TG103List(owner,@"Help and information",slot);if(!c)return;__weak TG26List *w=c;
    TG81Add(c,@"person",@"Telegram support",@"Open support conversation",NO,^{Call(w,@"help.getSupport",@{},NO,^(NSDictionary *v){NSDictionary *r=Row(v[@"user"]);if(TG26Peer(r))RouteRow(w,r,0,0,slot);else [w tg81Status:@"Support unavailable." working:NO error:YES];});});
    Add(c,@"Support name",nil,^{Call(w,@"help.getSupportName",@{},NO,^(NSDictionary *v){TG81SetDetail(w,@"Support name",TG103String(v[@"name"]));});});
    Add(c,@"Countries and phone codes",nil,^{TG103Countries(w);});
    Add(c,@"Telegram suggestions",nil,^{TG103OpenSuggestions(w,nil);});
    Add(c,@"Installation referral links",nil,^{TG109RecentLinks(w);});
    Add(c,@"Invite text",nil,^{Call(w,@"help.getInviteText",@{},NO,^(NSDictionary *v){NSString *s=TG103String(v[@"message"]);if(!s.length)return;TG103ShowText(w,@"Invite text",s,nil);});});
    Add(c,@"Telegram update information",nil,^{Call(w,@"help.getAppUpdate",@{@"source":@"TelegramLegacy"},NO,^(NSDictionary *v){
        if([v[@"_"] isEqual:@"help.noAppUpdate"]){[w tg81Status:@"Telegram did not return update information." working:NO error:NO];return;}
        NSString *message=TG103String(v[@"text"]);if(![v[@"_"] isEqual:@"help.appUpdate"]||!message.length){[w tg81Status:@"No readable information." working:NO error:YES];return;}
        // Never install binaries from Telegram API into this independent legacy client.
        TG103ShowText(w,@"Telegram update information",message,nil);
    });});
    Add(c,@"Read web page",@"Enter a link",^{Input(w,@"Web page URL",@"",^(NSString *s){TG103WebPage(w,s);});});
    Reload(c);
}
static void TG103DeepLink(UIViewController *owner,NSString *slot,NSString *path){
    TG26List *c=TG103List(owner,@"Telegram link",slot);if(!c)return;__weak TG26List *w=c;
    Call(c,@"help.getDeepLinkInfo",@{@"path":path},NO,^(NSDictionary *v){
        NSString *s=TG103String(v[@"message"]);if(!s.length){[w tg81Status:@"This link is not supported." working:NO error:NO];return;}
        Add(w,@"Link information",@"Tap to read",^{TG103ShowText(w,@"Link information",s,nil);});Reload(w);
    });
}
static NSString *TG103Rich(id node,NSUInteger depth){
    if(depth>12||![node isKindOfClass:[NSDictionary class]])return @"";
    id text=node[@"text"];if([text isKindOfClass:[NSString class]])return text;
    if([text isKindOfClass:[NSDictionary class]])return TG103Rich(text,depth+1);
    NSMutableString *s=[NSMutableString new];for(id part in Arr(node[@"texts"])){if(s.length>20000)break;[s appendString:TG103Rich(part,depth+1)];}return s;
}
static void TG103WebPage(TG26List *owner,NSString *url){
    if(!TG103WebURL(url)){[owner tg81Status:@"Enter a valid HTTP or HTTPS link." working:NO error:YES];return;}
    Call(owner,@"messages.getWebPage",@{@"url":url,@"hash":@0},NO,^(NSDictionary *v){
        NSDictionary *page=v[@"webpage"];NSString *title=TG103String(page[@"title"]);if(!title.length)title=@"Web page";
        NSMutableString *text=[NSMutableString stringWithString:TG103String(page[@"description"])];
        BOOL skipped=NO;for(NSDictionary *block in Arr(page[@"cached_page"][@"blocks"])){if(text.length>100000){skipped=YES;break;}
            NSString *part=TG103Rich(block[@"text"]?:block[@"author"],0);if(part.length)[text appendFormat:@"\n\n%@",part];else skipped=YES;
        }
        if(skipped)[text appendString:@"\n\nSome embedded media or formatting is not available in this text view."];
        TG103ShowText(owner,title,text,url);
    });
}
static void TG103ReportStep(TG26List *c,NSDictionary *peer,NSNumber *mid,NSData *option,NSString *comment,NSUInteger depth){
    if(depth>8||!mid.unsignedIntValue||!option||option.length>4096)return;
    __weak TG26List *w=c;Call(c,@"messages.report",@{@"peer":peer,@"id":@[mid],@"option":option,@"message":comment?:@""},YES,^(NSDictionary *v){
        [w.items removeAllObjects];NSString *kind=v[@"_"];
        if([kind isEqual:@"reportResultReported"]){[w tg81Status:@"Report received by Telegram." working:NO error:NO];}
        else if([kind isEqual:@"reportResultChooseOption"]){for(NSDictionary *r in Arr(v[@"options"])){NSData *token=r[@"option"];NSString *title=TG103String(r[@"text"]);if(!title.length||![token isKindOfClass:[NSData class]]||!token.length)continue;
            Add(w,title,nil,^{TG103ReportStep(w,peer,mid,token,@"",depth+1);});}}
        else if([kind isEqual:@"reportResultAddComment"]){NSData *token=v[@"option"];if([token isKindOfClass:[NSData class]]&&token.length){
            Add(w,@"Add details",@"Describe the issue",^{Input(w,@"Report details",@"",^(NSString *s){if(s.length)TG103ReportStep(w,peer,mid,token,s,depth+1);});});
            if([v[@"optional"] boolValue])Add(w,@"Submit without details",nil,^{TG103ReportStep(w,peer,mid,token,@"",depth+1);});}}
        else [w tg81Status:@"Unexpected report response." working:NO error:YES];Reload(w);
    });
}
void TG103ReportMessage(UIViewController *owner,NSDictionary *dialog,uint32_t mid,NSString *slot){
    NSDictionary *peer=TG26Peer(dialog);if(!peer||!mid||[dialog[@"peer"][@"self"] boolValue])return;
    TG26List *c=TG103List(owner,@"Report message",slot);if(!c)return;__weak TG26List *w=c;
    Add(c,@"Choose reason",@"Report this message to Telegram",^{TG103ReportStep(w,peer,@(mid),[NSData data],@"",0);});Reload(c);
}
static void TG103ReportPeer(TG26List *owner,NSDictionary *peer){
    TG26List *c=TG103List(owner,@"Report chat",owner.slot);if(!c)return;__weak TG26List *w=c;
    NSArray *names=@[@"Spam",@"Violence",@"Pornography",@"Fake account",@"Personal details",@"Other"];
    NSArray *reasons=@[@"Spam",@"Violence",@"Pornography",@"Fake",@"PersonalDetails",@"Other"];
    for(NSUInteger i=0;i<names.count;i++){NSString *reason=[@"inputReportReason" stringByAppendingString:reasons[i]],*label=names[i];
        Add(c,label,nil,^{Input(w,@"Report details",@"",^(NSString *s){Ask(w,@"Send report?",@"This report will be sent to Telegram.",NO,^{TG88Write(w,@"account.reportPeer",@{@"peer":peer,@"reason":Obj(reason),@"message":s?:@""},YES,^{[w.items removeAllObjects];Reload(w);[w tg81Status:@"Report received by Telegram." working:NO error:NO];});});});});}
    Reload(c);
}
static NSDictionary *TG103Birthday(NSString *s){
    if(!s.length)return nil;NSArray *parts=[s componentsSeparatedByString:@"-"];if(parts.count!=2&&parts.count!=3)return nil;
    for(NSString *p in parts)if(!p.length||p.length>4||[p rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location!=NSNotFound)return nil;
    NSInteger day=[parts[0] integerValue],month=[parts[1] integerValue],year=parts.count==3?[parts[2] integerValue]:2000;
    NSCalendar *cal=[[NSCalendar alloc]initWithCalendarIdentifier:NSCalendarIdentifierGregorian];NSDateComponents *d=[NSDateComponents new];d.day=day;d.month=month;d.year=year;NSDate *date=[cal dateFromComponents:d];if(!date||year<1900||[date compare:[NSDate date]]==NSOrderedDescending)return nil;
    NSDateComponents *check=[cal components:NSCalendarUnitDay|NSCalendarUnitMonth|NSCalendarUnitYear fromDate:date];if(check.day!=day||check.month!=month||check.year!=year)return nil;
    NSMutableDictionary *out=[@{@"_":@"birthday",@"day":@(day),@"month":@(month)} mutableCopy];if(parts.count==3)out[@"year"]=@(year);return out;
}
static NSString *TG103BirthdayLabel(NSDictionary *d){if(!d[@"day"]||!d[@"month"])return @"Not set";return d[@"year"]?[NSString stringWithFormat:@"%02d-%02d-%@",[d[@"day"] intValue],[d[@"month"] intValue],d[@"year"]]:[NSString stringWithFormat:@"%02d-%02d",[d[@"day"] intValue],[d[@"month"] intValue]];}
static void TG103BirthdayEdit(TG26List *c,NSDictionary *user,NSDictionary *birthday){
    __weak TG26List *w=c;Input(c,user?@"Suggest birthday (DD-MM-YYYY)":@"Birthday (DD-MM-YYYY)",birthday?TG103BirthdayLabel(birthday):@"",^(NSString *s){
        NSDictionary *date=TG103Birthday(s);if(!date){[w tg81Status:@"Use DD-MM or DD-MM-YYYY (valid date)." working:NO error:YES];return;}
        if(user)Ask(w,@"Suggest this birthday?",@"Telegram will notify the contact.",NO,^{TG88Write(w,@"users.suggestBirthday",@{@"id":user,@"birthday":date},NO,nil);});
        else TG88Write(w,@"account.updateBirthday",@{@"birthday":date},YES,^{TG81SetDetail(w,@"Birthday",TG103BirthdayLabel(date));});
    });
}
static void TG103Tabs(TG26List *owner,NSDictionary *channel){
    TG26List *c=TG103List(owner,@"Profile tab",owner.slot);if(!c)return;__weak TG26List *w=c;
    for(NSString *name in @[@"Posts",@"Media",@"Files",@"Music",@"Voice",@"Links",@"Gifs",@"Gifts"]){
        NSString *kind=[@"profileTab" stringByAppendingString:name];
        Add(c,name,nil,^{NSDictionary *args=channel?@{@"tab":Obj(kind),@"channel":channel}:@{@"tab":Obj(kind)};
            TG88Write(w,channel?@"channels.setMainProfileTab":@"account.setMainProfileTab",args,YES,^{[w tg81Status:@"Profile tab saved on server." working:NO error:NO];});});}
    Reload(c);
}
static void TG103PersonalChannel(TG26List *owner){
    TG26List *c=TG103List(owner,@"Personal channel",owner.slot);if(!c)return;__weak TG26List *w=c;
    Call(c,@"channels.getAdminedPublicChannels",@{@"for_personal":@YES},NO,^(NSDictionary *v){
        Add(w,@"Remove personal channel",nil,^{Ask(w,@"Remove personal channel?",@"The channel itself will not be deleted.",NO,^{TG88Write(w,@"account.updatePersonalChannel",@{@"channel":Obj(@"inputChannelEmpty")},YES,nil);});});
        for(NSDictionary *p in Arr(v[@"chats"])){NSDictionary *row=Row(p),*channel=Channel(row);if(!channel||![p[@"broadcast"] boolValue])continue;
            Add(w,row[@"name"],p[@"username"],^{Ask(w,@"Link this channel?",row[@"name"],NO,^{TG88Write(w,@"account.updatePersonalChannel",@{@"channel":channel},YES,nil);});});TG92Attach(w,@"peerRow",row);}
        Reload(w);
    });
}
static void TG103Birthdays(TG26List *owner){
    TG26List *c=TG103List(owner,@"Contact birthdays",owner.slot);if(!c)return;__weak TG26List *w=c;
    Call(c,@"contacts.getBirthdays",@{},NO,^(NSDictionary *v){NSDictionary *peers=Map(v);for(NSDictionary *r in Arr(v[@"contacts"])){
        NSDictionary *row=peers[[NSString stringWithFormat:@"user:%@",r[@"contact_id"]]];
        if(row){Add(w,row[@"name"],TG103BirthdayLabel(r[@"birthday"]),^{RouteRow(w,row,0,0,w.slot);});TG92Attach(w,@"peerRow",row);}}
        if(!w.items.count)[w tg81Status:@"No upcoming birthdays." working:NO error:NO];Reload(w);
    });
}
static void TG103Music(TG26List *owner,NSDictionary *user,BOOL own,NSUInteger offset){
    __weak TG26List *w=owner;Call(owner,@"users.getSavedMusic",@{@"id":user,@"offset":@(offset),@"limit":@30,@"hash":@0},NO,^(NSDictionary *v){
        NSArray *docs=Arr(v[@"documents"]);for(NSDictionary *d in docs){NSDictionary *input=TG36Doc(d);if(!input)continue;
            NSString *title=@"Audio";for(NSDictionary *a in Arr(d[@"attributes"]))if([a[@"_"] isEqual:@"documentAttributeAudio"]&&[a[@"title"] length])title=a[@"title"];
            Add(w,title,own?@"Manage saved track":@"Save to your profile",^{TG26List *c=TG103List(w,title,w.slot);if(!c)return;__weak TG26List *cw=c;
                Add(c,own?@"Remove from profile":@"Save to my profile",nil,^{Ask(cw,own?@"Remove this track?":@"Save this track?",@"This changes your profile music.",NO,^{TG88Write(cw,@"account.saveMusic",@{@"id":input,@"unsave":@(own)},YES,nil);});});
                Add(c,@"Refresh track information",nil,^{Call(cw,@"users.getSavedMusicByID",@{@"id":user,@"documents":@[input]},NO,^(NSDictionary *r){[cw tg81Status:Arr(r[@"documents"]).count?@"Track is available.":@"Track no longer available." working:NO error:NO];});});Reload(c);
            });}
        NSUInteger next=offset+docs.count;if(docs.count&&next<[v[@"count"] unsignedIntegerValue]&&next<300)Add(w,@"Load more",nil,^{[w.items removeAllObjects];TG103Music(w,user,own,next);});
        if(!w.items.count)[w tg81Status:@"No saved music." working:NO error:NO];Reload(w);
    });
}
static void TG103OpenMusic(TG26List *owner,NSDictionary *user,BOOL own){
    TG26List *c=TG103List(owner,@"Profile music",owner.slot);if(!c)return;TG103Music(c,user,own,0);
}
void TG103OpenProfile(UIViewController *owner,NSString *slot){
    TG26List *c=TG103List(owner,@"Profile settings",slot);if(!c)return;__weak TG26List *w=c;
    Add(c,@"Birthday",@"Edit your birthday",^{Call(w,@"users.getFullUser",@{@"id":Obj(@"inputUserSelf")},NO,^(NSDictionary *v){TG103BirthdayEdit(w,nil,v[@"full_user"][@"birthday"]);});});
    TG81Add(c,@"delete",@"Remove birthday",nil,YES,^{Ask(w,@"Remove birthday?",@"Remove birthday from your profile.",NO,^{TG88Write(w,@"account.updateBirthday",@{},YES,^{TG81SetDetail(w,@"Birthday",@"Not set");});});});
    Add(c,@"Personal channel",nil,^{TG103PersonalChannel(w);});Add(c,@"Main profile tab",nil,^{TG103Tabs(w,nil);});
    Add(c,@"My profile music",nil,^{TG103OpenMusic(w,Obj(@"inputUserSelf"),YES);});
    Add(c,@"Saved track count",nil,^{Call(w,@"account.getSavedMusicIds",@{@"hash":@0},NO,^(NSDictionary *v){TG81SetDetail(w,@"Saved track count",[NSString stringWithFormat:@"%lu",(unsigned long)Arr(v[@"ids"]).count]);});});
    Add(c,@"Contact birthdays",nil,^{TG103Birthdays(w);});Reload(c);
}
static void TG103ReportPhoto(TG26List *owner,NSDictionary *peer,NSDictionary *user){
    __weak TG26List *w=owner;
    Call(owner,@"users.getFullUser",@{@"id":user},NO,^(NSDictionary *v){
        NSDictionary *photo=v[@"full_user"][@"profile_photo"];NSData *ref=photo[@"file_reference"];
        if(![photo[@"id"] unsignedLongLongValue]||![photo[@"access_hash"] unsignedLongLongValue]||![ref isKindOfClass:[NSData class]]){[w tg81Status:@"Public profile photo unavailable." working:NO error:YES];return;}
        NSDictionary *input=@{@"_":@"inputPhoto",@"id":photo[@"id"],@"access_hash":photo[@"access_hash"],@"file_reference":ref};
        TG26List *c=TG103List(w,@"Report profile photo",w.slot);if(!c)return;__weak TG26List *cw=c;
        for(NSString *reason in @[@"Spam",@"Fake",@"Violence",@"Pornography",@"Other"]){
            Add(c,reason,nil,^{Input(cw,@"Report details",@"",^(NSString *note){Ask(cw,@"Report public profile photo?",@"Send a report about the current public profile photo.",NO,^{TG88Write(cw,@"account.reportProfilePhoto",@{@"peer":peer,@"photo_id":input,@"reason":Obj([@"inputReportReason" stringByAppendingString:reason]),@"message":note?:@""},YES,^{[cw.items removeAllObjects];Reload(cw);[cw tg81Status:@"Report received by Telegram." working:NO error:NO];});});});});}
        Reload(c);
    });
}
static void TG103ContactPhoto(TG26List *owner,NSDictionary *user){
    NSString *slot=owner.slot;TG81Form *f=TG81OpenForm(owner,slot,TG82EditPhoto,nil);if(!f)return;
    f.submit=^(TG81Form *form,NSString *name,NSString *desc,BOOL group){(void)name;(void)desc;(void)group;
        [form setWorking:YES message:@"Uploading photo…"];__weak TG81Form *wf=form;
        TG82UploadChatPhoto(form.photoData,slot,^(NSUInteger pct){[wf setWorking:YES message:[NSString stringWithFormat:@"Uploading… %lu%%",(unsigned long)pct]];},^(NSDictionary *v,NSString *error){
            TG81Form *ed=wf;if(!Visible(ed,slot))return;
            if(error||!v[@"file"]){[ed setWorking:NO message:nil];[ed showProblem:error?:@"Upload failed."];return;}
            TG26RPC(@"photos.uploadContactProfilePhoto",@{@"user_id":user,@"file":v[@"file"],@"save":@YES},slot,YES,^(NSDictionary *response,NSString *err){
                TG81Form *form=wf;if(!Visible(form,slot))return;[form setWorking:NO message:nil];
                if(err||![response[@"_"] isEqual:@"photos.photo"]){[form showProblem:err?:@"Photo update unconfirmed."];return;}
                [form finishSubmission:@"Photo saved. Reopen contact to refresh."];[form.navigationController popViewControllerAnimated:TGThemeMotion()];
                [[NSNotificationCenter defaultCenter] postNotificationName:TGCMContactsChanged object:slot];
            });
        });
    };
}
static void TG103PeerTools(TG26List *c,NSDictionary *dialog){
    NSDictionary *peer=TG26Peer(dialog),*raw=dialog[@"peer"],*user=User(dialog),*channel=Channel(dialog);if(!peer||[raw[@"self"] boolValue])return;__weak TG26List *w=c;
    TG81Add(c,@"lock",@"Report chat",nil,YES,^{TG103ReportPeer(w,peer);});
    if(channel&&([raw[@"creator"] boolValue]||[raw[@"admin_rights"][@"change_info"] boolValue]))Add(c,@"Main profile tab",nil,^{TG103Tabs(w,channel);});
    if(channel&&([raw[@"creator"] boolValue]||[raw[@"admin_rights"] isKindOfClass:[NSDictionary class]]))Add(c,@"Group suggestions",nil,^{TG103OpenSuggestions(w,dialog);});
    if(channel&&[raw[@"creator"] boolValue]&&[raw[@"broadcast"] boolValue])Add(c,@"Monetization",nil,^{TG109Revenue(w,peer);});
    if(channel&&[raw[@"monoforum"] boolValue]&&([raw[@"creator"] boolValue]||[raw[@"admin_rights"] isKindOfClass:[NSDictionary class]]))Add(c,@"Direct message topics",nil,^{TG109MonoTopics(w,peer);});
    if(!user||[raw[@"bot"] boolValue]||[raw[@"deleted"] boolValue])return;
    Add(c,@"Profile music",nil,^{TG103OpenMusic(w,user,NO);});
    Add(c,@"Report public profile photo",nil,^{TG103ReportPhoto(w,peer,user);});
    Add(c,@"Personal channel posts",nil,^{TG26List *r=TG103List(w,@"Personal channel posts",w.slot);__weak TG26List *rw=r;
        Call(r,@"messages.getPersonalChannelHistory",@{@"user_id":user,@"limit":@30,@"max_id":@0,@"min_id":@0,@"hash":@0},NO,^(NSDictionary *v){TG91ResultRows(rw,v,nil);});});
    if([raw[@"contact"] boolValue]){
        Add(c,@"Set contact photo",@"Visible only to you",^{TG103ContactPhoto(w,user);});
        Add(c,@"Contact note",@"Edit your private note",^{Call(w,@"users.getFullUser",@{@"id":user},NO,^(NSDictionary *full){Input(w,@"Contact note",TG103String(full[@"full_user"][@"note"][@"text"]),^(NSString *s){if(s.length>512){[w tg81Status:@"Note is too long." working:NO error:YES];return;}Ask(w,@"Replace contact note?",@"This replaces the existing private note.",NO,^{TG88Write(w,@"contacts.updateContactNote",@{@"id":user,@"note":@{@"_":@"textWithEntities",@"text":s,@"entities":@[]}},YES,nil);});});});});
        Add(c,@"Suggest birthday",nil,^{TG103BirthdayEdit(w,user,nil);});
    }
}
static void TG103SessionOptions(TG26List *owner,NSDictionary *session){
    TG26List *c=TG103List(owner,session[@"device_model"]?:@"Session",owner.slot);if(!c)return;__weak TG26List *w=c;
    NSNumber *hash=session[@"hash"];if(!hash.unsignedLongLongValue)return;
    if([session[@"unconfirmed"] boolValue])Add(c,@"Confirm session",@"Only if you recognize this device",^{Ask(w,@"Confirm this session?",session[@"device_model"],NO,^{TG88Write(w,@"account.changeAuthorizationSettings",@{@"hash":hash,@"confirmed":@YES},YES,nil);});});
    for(NSString *key in @[@"call_requests_disabled",@"encrypted_requests_disabled"]){
        BOOL disabled=[session[key] boolValue];NSString *label=[key hasPrefix:@"call"]?@"Incoming calls":@"Encrypted chat requests";
        Add(c,label,disabled?@"Disabled":@"Enabled",^{Ask(w,disabled?@"Enable requests?":@"Disable requests?",label,NO,^{TG88Write(w,@"account.changeAuthorizationSettings",@{@"hash":hash,key:@(!disabled)},YES,^{[w tg81Status:@"Saved. Reopen this session to refresh." working:NO error:NO];[w.items removeAllObjects];Reload(w);});});});
    }
    Reload(c);
}
void TG103OpenSessions(UIViewController *owner,NSString *slot){
    TG26List *c=TG103List(owner,@"Session preferences",slot);if(!c)return;__weak TG26List *w=c;
    Call(c,@"account.getAuthorizations",@{},NO,^(NSDictionary *v){
        NSString *detail=[NSString stringWithFormat:@"%@ days",v[@"authorization_ttl_days"]?:@"?"];
        Add(w,@"Inactive session lifetime",detail,^{TG26List *d=TG103List(w,@"Session lifetime",slot);__weak TG26List *dw=d;
            for(NSNumber *days in @[@7,@30,@90,@180,@365]){NSString *label=[NSString stringWithFormat:@"%@ days",days];
                Add(d,label,nil,^{Ask(dw,@"Change session lifetime?",label,NO,^{TG88Write(dw,@"account.setAuthorizationTTL",@{@"authorization_ttl_days":days},YES,^{TG81SetDetail(w,@"Inactive session lifetime",label);[dw tg81Status:@"Saved on server." working:NO error:NO];});});});}Reload(d);});
        for(NSDictionary *session in Arr(v[@"authorizations"])){if([session[@"current"] boolValue]||![session[@"hash"] unsignedLongLongValue])continue;
            Add(w,session[@"device_model"]?:@"Other device",session[@"app_name"],^{TG103SessionOptions(w,session);});}
        Reload(w);
    });
}
static void TG103DeleteSaved(TG26List *c,NSDictionary *peer,NSNumber *maxID,NSUInteger attempt,void (^refresh)(void)){
    if(attempt>=8){[c tg81Status:@"Partial deletion. Refresh before continuing." working:NO error:YES];if(refresh)refresh();return;}
    __weak TG26List *w=c;Call(c,@"messages.deleteSavedHistory",@{@"peer":peer,@"max_id":maxID},YES,^(NSDictionary *v){
        if(![v[@"_"] isEqual:@"messages.affectedHistory"]){[w tg81Status:@"Deletion not confirmed." working:NO error:YES];return;}
        if([v[@"offset"] intValue]>0)TG103DeleteSaved(w,peer,maxID,attempt+1,refresh);
        else {if(refresh)refresh();[w tg81Status:@"Saved copies removed." working:NO error:NO];}
    });
}
static void TG103SavedTools(TG26List *c,NSDictionary *row,NSDictionary *peer,void (^refresh)(void)){
    __weak TG26List *w=c;
    Add(c,@"Refresh source details",nil,^{Call(w,@"messages.getSavedDialogsByID",@{@"ids":@[peer]},NO,^(NSDictionary *v){
        NSDictionary *found=nil;for(NSDictionary *d in Arr(v[@"dialogs"]))if([TGAdvancedPeerKey(d[@"peer"]) isEqual:row[@"peerKey"]]){found=d;break;}
        if(found)TG81SetDetail(w,@"Refresh source details",[found[@"pinned"] boolValue]?@"Pinned":@"Not pinned");else [w tg81Status:@"Source not found." working:NO error:YES];
    });});
    TG81Add(c,@"delete",@"Delete saved copies",@"Original chat remains unchanged",YES,^{Call(w,@"messages.getSavedDialogsByID",@{@"ids":@[peer]},NO,^(NSDictionary *v){
        NSNumber *top=nil;for(NSDictionary *d in Arr(v[@"dialogs"]))if([TGAdvancedPeerKey(d[@"peer"]) isEqual:row[@"peerKey"]]){top=d[@"top_message"];break;}
        if(!top.unsignedIntValue){[w tg81Status:@"No saved copies found." working:NO error:NO];return;}
        Ask(w,@"Delete saved copies?",@"Permanently deletes saved copies from this source up to the latest loaded message. Original chat messages are not deleted.",YES,^{TG103DeleteSaved(w,peer,top,0,refresh);});
    });});
}
static void TG103PinnedLoad(TG26List *c){
    if(!c)return;__weak TG26List *w=c;NSString *slot=c.slot;
    Call(c,@"messages.getPinnedSavedDialogs",@{},NO,^(NSDictionary *v){[w.items removeAllObjects];NSDictionary *peers=Map(v);
        for(NSDictionary *d in Arr(v[@"dialogs"])){NSDictionary *row=peers[TGAdvancedPeerKey(d[@"peer"])?:@""];if(!row||!TG26Peer(row))continue;
            NSMutableDictionary *r=[row mutableCopy];r[@"pinned"]=@YES;Add(w,r[@"name"],@"Saved source",^{TG26SavedSource(w,r,slot,^{w.needsRefresh=YES;});});TG92Attach(w,@"peerRow",r);}
        if(!w.items.count)[w tg81Status:@"No pinned saved chats." working:NO error:NO];Reload(w);
    });
}
void TG103OpenPinnedSaved(UIViewController *owner,NSString *slot){
    TG26List *c=TG103List(owner,@"Pinned saved chats",slot);if(!c)return;__weak TG26List *w=c;c.refreshOnReturn=^{TG103PinnedLoad(w);};TG103PinnedLoad(c);
}

void TG103BlockReplies(UIViewController *owner,NSDictionary *dialog,uint32_t mid,NSString *slot){
    if(!mid||!Visible(owner,slot)||![dialog[@"peer"][@"bot"] boolValue]||[dialog[@"peer"][@"id"] unsignedLongLongValue]!=1271266957ull)return;
    __weak UIViewController *w=owner;Ask(owner,@"Stop notifications from this reply sender?",@"This blocks replies from the sender represented by this message. It does not delete messages or submit a spam report.",YES,^{
        if(!Visible(w,slot))return;
        TG26RPC(@"contacts.blockFromReplies",@{@"msg_id":@(mid)},slot,YES,^(id result,NSString *error){if(!Visible(w,slot))return;Error(w,error?:@"Reply sender blocked.");});
    });
}

void TG103ReportGroupSpam(UIViewController *owner,NSDictionary *dialog,NSDictionary *sender,uint32_t mid,NSString *slot){
    NSDictionary *channel=Channel(dialog),*participant=TG26Peer(sender),*group=dialog[@"peer"];
    if(!Visible(owner,slot)||!mid||!channel||![participant[@"_"] isEqual:@"inputPeerUser"]||![group[@"megagroup"] boolValue]||(![group[@"creator"] boolValue]&&![group[@"admin_rights"] isKindOfClass:[NSDictionary class]]))return;
    __weak UIViewController *w=owner;
    Ask(owner,@"Report member spam?",@"Report only this message to Telegram as group spam. This does not ban the member.",YES,^{
        if(!Visible(w,slot))return;
        TG26RPC(@"channels.reportSpam",@{@"channel":channel,@"participant":participant,@"id":@[@(mid)]},slot,YES,^(id result,NSString *error){
            if(!Visible(w,slot))return;
            Error(w,error?:([result isKindOfClass:[NSNumber class]]&&[result boolValue]?@"Spam report received.":@"Spam report not confirmed."));
        });
    });
}

// v0.53.1.109: account-scoped screens; no payment submission or Passport plaintext.
static NSString *TG109StarsAmount(id value){
    if(![value isKindOfClass:[NSDictionary class]]||![value[@"_"] isEqual:@"starsAmount"]||![value[@"amount"] isKindOfClass:[NSNumber class]])return @"Unavailable";
    NSDecimalNumber *whole=[NSDecimalNumber decimalNumberWithDecimal:[value[@"amount"] decimalValue]];
    NSDecimalNumber *fraction=[[NSDecimalNumber decimalNumberWithDecimal:[([value[@"nanos"] isKindOfClass:[NSNumber class]]?value[@"nanos"]:@0) decimalValue]] decimalNumberByMultiplyingByPowerOf10:-9];
    return [[whole decimalNumberByAdding:fraction] stringValue];
}
static void TG109StarsDetails(TG26List *owner,NSDictionary *peer,NSDictionary *entry){
    NSString *identifier=TG103String(entry[@"id"]);if(!identifier.length)return;
    TG26List *c=TG103List(owner,@"Transaction",owner.slot);if(!c)return;__weak TG26List *w=c;
    NSDictionary *idArg=@{@"_":@"inputStarsTransaction",@"id":identifier,@"refund":@([entry[@"refund"] boolValue])};
    Call(c,@"payments.getStarsTransactionsByID",@{@"peer":peer,@"id":@[idArg]},NO,^(NSDictionary *v){
        NSDictionary *found=nil;for(NSDictionary *x in Arr(v[@"history"]))if([x[@"id"] isEqual:identifier]&&[x[@"refund"] boolValue]==[entry[@"refund"] boolValue]){found=x;break;}
        if(!found){[w tg81Status:@"Transaction unavailable." working:NO error:YES];return;}
        Add(w,@"Amount",TG109StarsAmount(found[@"amount"]),nil);
        Add(w,@"Status",[found[@"failed"] boolValue]?@"Failed":[found[@"pending"] boolValue]?@"Pending":[found[@"refund"] boolValue]?@"Refunded":@"Completed",nil);
        NSString *title=TG103String(found[@"title"]),*description=TG103String(found[@"description"]);
        if(title.length)Add(w,@"Title",title,nil);
        if(description.length)Add(w,@"Description",description,^{TG103ShowText(w,@"Description",description,nil);});
        Add(w,@"Transaction ID",identifier,nil);Reload(w);
    });
}
static void TG109StarsPage(TG26List *c,NSDictionary *peer,NSString *offset,NSMutableSet *seen){
    __weak TG26List *w=c;
    Call(c,@"payments.getStarsTransactions",@{@"peer":peer,@"offset":offset,@"limit":@25},NO,^(NSDictionary *v){
        if(![v[@"_"] isEqual:@"payments.starsStatus"]){[w tg81Status:@"Invalid Stars response." working:NO error:YES];return;}
        if(!offset.length){[w.items removeAllObjects];[seen removeAllObjects];Add(w,@"Balance",TG109StarsAmount(v[@"balance"]),nil);}
        else if([w.items.lastObject[@"title"] isEqual:@"Load more"])[w.items removeLastObject];
        NSDictionary *map=Map(v);
        for(NSDictionary *entry in Arr(v[@"history"])){
            NSString *identifier=TG103String(entry[@"id"]);if(!identifier.length)continue;
            NSString *key=[NSString stringWithFormat:@"%@:%d",identifier,[entry[@"refund"] boolValue]];
            if([seen containsObject:key]||seen.count>=1000)continue;[seen addObject:key];
            NSString *title=TG103String(entry[@"title"]);NSDictionary *row=map[TGAdvancedPeerKey(entry[@"peer"][@"peer"])?:@""];
            if(!title.length)title=row[@"name"]?:@"Stars transaction";
            NSString *detail=TG109StarsAmount(entry[@"amount"]);
            if([entry[@"pending"] boolValue])detail=[detail stringByAppendingString:@" · Pending"];
            if([entry[@"failed"] boolValue])detail=[detail stringByAppendingString:@" · Failed"];
            Add(w,title,detail,^{TG109StarsDetails(w,peer,entry);});
        }
        NSString *next=TG103String(v[@"next_offset"]);
        if(next.length&&![next isEqual:offset]&&seen.count<1000)Add(w,@"Load more",nil,^{TG109StarsPage(w,peer,next,seen);});
        else if(!seen.count)Add(w,@"No transactions",nil,nil);
        Reload(w);
    });
}
static void TG109StarsOptions(TG26List *owner,BOOL gifts){
    TG26List *c=TG103List(owner,gifts?@"Gift options":@"Top-up options",owner.slot);if(!c)return;__weak TG26List *w=c;
    Call(c,gifts?@"payments.getStarsGiftOptions":@"payments.getStarsTopupOptions",@{},NO,^(id result){
        for(NSDictionary *row in Arr(result)){
            if(![row[@"stars"] isKindOfClass:[NSNumber class]]||[row[@"stars"] longLongValue]<=0)continue;
            NSString *currency=TG103String(row[@"currency"]);if(!currency.length||![row[@"amount"] isKindOfClass:[NSNumber class]])continue;
            // Display exact server minor units; the legacy client does not have a purchase provider.
            Add(w,[NSString stringWithFormat:@"%@ Stars",row[@"stars"]],[NSString stringWithFormat:@"%@ %@ (minor units)",row[@"amount"],currency],nil);
        }
        [w tg81Status:@"Options only. Purchases require a supported payment provider." working:NO error:NO];Reload(w);
    });
}
void TG109OpenStars(UIViewController *owner,NSString *slot){
    TG26List *c=TG103List(owner,@"Telegram Stars",slot);if(!c)return;__weak TG26List *w=c;NSDictionary *peer=Obj(@"inputPeerSelf");
    Add(c,@"Balance",@"Tap to refresh",^{Call(w,@"payments.getStarsStatus",@{@"peer":peer},NO,^(NSDictionary *v){TG81SetDetail(w,@"Balance",TG109StarsAmount(v[@"balance"]));});});
    TG81Add(c,@"list",@"Transactions",nil,NO,^{TG26List *d=TG103List(w,@"Transactions",slot);TG109StarsPage(d,peer,@"",[NSMutableSet new]);});
    Add(c,@"Top-up options",nil,^{TG109StarsOptions(w,NO);});
    Add(c,@"Gift options",nil,^{TG109StarsOptions(w,YES);});Reload(c);
    Call(c,@"payments.getStarsStatus",@{@"peer":peer},NO,^(NSDictionary *v){TG81SetDetail(w,@"Balance",TG109StarsAmount(v[@"balance"]));});
}
static void TG109Revenue(TG26List *owner,NSDictionary *peer){
    TG26List *c=TG103List(owner,@"Monetization",owner.slot);if(!c)return;__weak TG26List *w=c;
    Call(c,@"payments.getStarsRevenueStats",@{@"peer":peer},NO,^(NSDictionary *v){
        NSDictionary *status=v[@"status"];if(![v[@"_"] isEqual:@"payments.starsRevenueStats"]||![status isKindOfClass:[NSDictionary class]]){[w tg81Status:@"Revenue unavailable." working:NO error:YES];return;}
        Add(w,@"Current balance",TG109StarsAmount(status[@"current_balance"]),nil);
        Add(w,@"Available balance",TG109StarsAmount(status[@"available_balance"]),nil);
        Add(w,@"Total revenue",TG109StarsAmount(status[@"overall_revenue"]),nil);
        Add(w,@"Transactions",nil,^{TG26List *d=TG103List(w,@"Transactions",w.slot);TG109StarsPage(d,peer,@"",[NSMutableSet new]);});
        Add(w,@"Advertising account",@"Open Telegram Ads in browser",^{Ask(w,@"Open Telegram Ads?",@"No payment is submitted by this app.",NO,^{
            Call(w,@"payments.getStarsRevenueAdsAccountUrl",@{@"peer":peer},NO,^(NSDictionary *r){
                NSURL *url=[NSURL URLWithString:TG103String(r[@"url"])];
                if(![url.scheme.lowercaseString isEqual:@"https"]||![url.host.lowercaseString isEqual:@"ads.telegram.org"]||url.user.length||url.password.length){[w tg81Status:@"Unsupported advertising URL." working:NO error:YES];return;}
                if(![[UIApplication sharedApplication] openURL:url])[w tg81Status:@"Cannot open browser." working:NO error:YES];
            });
        });});Reload(w);
    });
}
static NSString *TG109PassportName(NSString *type){
    NSDictionary *labels=@{@"secureValueTypePersonalDetails":@"Personal details",@"secureValueTypePassport":@"Passport",@"secureValueTypeDriverLicense":@"Driver license",@"secureValueTypeIdentityCard":@"Identity card",@"secureValueTypeInternalPassport":@"Internal passport",@"secureValueTypeAddress":@"Address",@"secureValueTypeUtilityBill":@"Utility bill",@"secureValueTypeBankStatement":@"Bank statement",@"secureValueTypeRentalAgreement":@"Rental agreement",@"secureValueTypePassportRegistration":@"Passport registration",@"secureValueTypeTemporaryRegistration":@"Temporary registration",@"secureValueTypePhone":@"Phone",@"secureValueTypeEmail":@"Email"};
    return type.length?labels[type]:nil;
}
static void TG109PassportLoad(TG26List *c){
    __weak TG26List *w=c;
    Call(c,@"account.getAllSecureValues",@{},NO,^(id result){
        [w.items removeAllObjects];
        // Only type metadata reaches UI closures. Never retain/render plaintext values or encrypted document bytes.
        NSMutableSet *types=[NSMutableSet new];for(NSDictionary *value in Arr(result)){NSString *type=TG103String(value[@"type"][@"_"]);if(TG109PassportName(type))[types addObject:type];}
        for(NSString *type in [[types allObjects] sortedArrayUsingSelector:@selector(compare:)]){
            NSString *title=TG109PassportName(type);
            Add(w,title,@"Stored",^{
                TG26List *d=TG103List(w,title,w.slot);if(!d)return;__weak TG26List *dw=d;
                Call(d,@"account.getSecureValue",@{@"types":@[Obj(type)]},NO,^(id values){
                    BOOL exists=NO;for(NSDictionary *value in Arr(values))if([value[@"type"][@"_"] isEqual:type])exists=YES;
                    Add(dw,@"Status",exists?@"Stored in Telegram":@"Not found",nil);
                    if(exists)TG81Add(dw,@"delete",@"Delete stored value",nil,YES,^{Ask(dw,@"Delete this Passport value?",@"This permanently deletes the selected value from Telegram. It may affect verification with other services.",YES,^{
                        Call(dw,@"account.deleteSecureValue",@{@"types":@[Obj(type)]},YES,^(id confirmed){
                            if(![confirmed boolValue])return;[dw.items removeAllObjects];Add(dw,@"Status",@"Deleted",nil);Reload(dw);w.needsRefresh=YES;
                        });
                    });});Reload(dw);
                });
            });
        }
        if(!types.count)Add(w,@"No supported stored values",nil,nil);
        Add(w,@"Passport configuration",nil,^{Call(w,@"help.getPassportConfig",@{@"hash":@0},NO,^(NSDictionary *v){
            NSString *json=TG103String(v[@"countries_langs"][@"data"]);NSData *data=[json dataUsingEncoding:NSUTF8StringEncoding];
            id decoded=data.length<=262144&&data.length?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
            if(![decoded isKindOfClass:[NSDictionary class]]){[w tg81Status:@"Configuration unavailable." working:NO error:YES];return;}
            TG81SetDetail(w,@"Passport configuration",[NSString stringWithFormat:@"%lu entries",(unsigned long)[decoded count]]);
        });});
        [w tg81Status:@"Stored value management only. Creating and sharing encrypted documents is not available in this build." working:NO error:NO];Reload(w);
    });
}
void TG109OpenPassport(UIViewController *owner,NSString *slot){
    TG26List *c=TG103List(owner,@"Telegram Passport",slot);if(!c)return;__weak TG26List *w=c;
    c.refreshOnReturn=^{TG109PassportLoad(w);};TG109PassportLoad(c);
}
static void TG109RecentLinks(TG26List *owner){
    Input(owner,@"Installation referral",@"",^(NSString *value){
        if(!value.length||value.length>512){[owner tg81Status:@"A valid installation referral is required." working:NO error:YES];return;}
        TG26List *c=TG103List(owner,@"Referred links",owner.slot);if(!c)return;__weak TG26List *w=c;
        Call(c,@"help.getRecentMeUrls",@{@"referer":value},NO,^(NSDictionary *v){
            for(NSDictionary *row in Arr(v[@"urls"])){
                NSString *link=TG103String(row[@"url"]);if(!link.length)continue;
                NSURL *url=[NSURL URLWithString:[link hasPrefix:@"t.me/"]?[@"https://" stringByAppendingString:link]:link];
                if(![url.scheme.lowercaseString isEqual:@"https"]||![url.host.lowercaseString isEqual:@"t.me"]||url.user.length||url.password.length)continue;
                Add(w,url.absoluteString,nil,^{TG26OpenLink(w,url.absoluteString);});
            }
            if(!w.items.count)Add(w,@"No referred links",nil,nil);Reload(w);
        });
    });
}

// A read-only preview is not an account export. Do not allocate a Takeout session.
static void TG109SavedPreview(TG26List *c){
    if(!c||!TGCMSlotValid(c.slot)||c.busy)return;
    if(!c.appeared&&c.navigationController.topViewController==c){
        __weak TG26List *pending=c;c.pending=^{TG109SavedPreview(pending);};return;
    }
    if(!Visible(c,c.slot))return;
    __weak TG26List *w=c;NSString *slot=[c.slot copy];
    c.busy=YES;[c tg81Status:@"Loading Saved Messages…" working:YES error:NO];
    NSDictionary *args=@{@"peer":Obj(@"inputPeerSelf"),@"offset_id":@0,@"offset_date":@0,@"add_offset":@0,@"limit":@50,@"max_id":@0,@"min_id":@0,@"hash":@0};
    TG26RPC(@"messages.getHistory",args,slot,NO,^(id result,NSString *error){
        TG26List *view=w;view.busy=NO;
        if(!Visible(view,slot))return;
        [view.items removeAllObjects];
        if(error||![result isKindOfClass:[NSDictionary class]]||![result[@"messages"] isKindOfClass:[NSArray class]]){
            [view tg81Status:error?:@"Invalid history response." working:NO error:YES];
            Add(view,@"Retry",nil,^{TG109SavedPreview(w);});Reload(view);return;
        }
        NSMutableSet *seen=[NSMutableSet new];NSUInteger count=0;
        for(id raw in Arr(result[@"messages"])){
            if(![raw isKindOfClass:[NSDictionary class]]||![raw[@"_"] isEqual:@"message"]||![raw[@"id"] isKindOfClass:[NSNumber class]]||[raw[@"id"] intValue]<=0||[seen containsObject:raw[@"id"]])continue;
            [seen addObject:raw[@"id"]];
            NSString *title=[NSString stringWithFormat:@"Message %@",raw[@"id"]];
            NSString *detail=TG103String(raw[@"message"]);
            if(!detail.length)detail=raw[@"media"]?@"Media attachment":@"Empty message";
            Add(view,title,detail,^{TG103ShowText(w,title,detail,nil);});
            if(++count==50)break;
        }
        if(!count)Add(view,@"No saved messages returned",nil,nil);
        Add(view,@"Refresh",nil,^{TG109SavedPreview(w);});Reload(view);
        [view tg81Status:[NSString stringWithFormat:@"%lu messages · Preview only",(unsigned long)count] working:NO error:NO];
    });
}
static NSData *TG109RangeBody(NSNumber *tid,NSDictionary *range){
    NSMutableData *data=[NSMutableData dataWithLength:2048];TLWriter writer;tl_writer_init(&writer,data.mutableBytes,data.length);
    NSDictionary *args=@{@"peer":Obj(@"inputPeerSelf"),@"offset_id":@0,@"offset_date":@0,@"add_offset":@0,@"limit":@50,@"max_id":@0,@"min_id":@0,@"hash":@0};
    if(!tid.unsignedLongLongValue||!tl_write_u32(&writer,0xaca9fd2eu)||!tl_write_u64(&writer,tid.unsignedLongLongValue)||!tl_write_u32(&writer,0x365275f2u)||!Write(&writer,@"MessageRange",range,0)||!Encode(&writer,Methods()[@"messages.getHistory"],args,0))return nil;
    data.length=writer.offset;return data;
}
static void TG109TakeoutFinish(NSString *slot,NSNumber *tid,BOOL success,void (^done)(NSString *)){
    TG26RawRPC(TG100TakeoutBody(tid,@"account.finishTakeoutSession",success?@{@"success":@YES}:@{}),@"Bool",slot,YES,^(id result,NSString *error){if(done)done(error?:(![result boolValue]?@"Export session not closed.":nil));});
}
static void TG109TakeoutStart(TG26List *c,BOOL left){
    if(!Visible(c,c.slot)||c.busy)return;NSString *slot=c.slot;__weak TG26List *w=c;
    c.busy=YES;[c tg81Status:@"Starting export session…" working:YES error:NO];
    NSDictionary *flags=left?@{@"message_channels":@YES,@"message_megagroups":@YES}:@{@"message_users":@YES};
    TG26RPC(@"account.initTakeoutSession",flags,slot,YES,^(NSDictionary *session,NSString *error){
        NSNumber *tid=session[@"id"];if(error||![session[@"_"] isEqual:@"account.takeout"]||!tid.unsignedLongLongValue){w.busy=NO;if(Visible(w,slot))[w tg81Status:error?:@"Export unavailable." working:NO error:YES];return;}
        void (^finish)(NSArray *,NSString *)=^(NSArray *rows,NSString *readError){
            TG109TakeoutFinish(slot,tid,NO,^(NSString *finishError){
                w.busy=NO;if(!Visible(w,slot))return;if(readError||finishError){[w tg81Status:readError?:finishError working:NO error:YES];return;}
                [w.items removeAllObjects];for(NSDictionary *row in rows){NSString *title=TG103String(row[@"title"]);if(!title.length)title=@"Message";NSString *detail=TG103String(row[@"detail"]);if(detail.length)Add(w,title,detail,^{TG103ShowText(w,title,detail,nil);});else Add(w,title,nil,nil);}
                if(!w.items.count)Add(w,@"No items returned",nil,nil);
                [w tg81Status:@"Preview complete. Full archive export is not available in this build." working:NO error:NO];Reload(w);
            });
        };
        if(!Visible(w,slot)){finish(nil,@"Export cancelled");return;}
        if(left){
            TG26RawRPC(TG100TakeoutBody(tid,@"channels.getLeftChannels",@{@"offset":@0}),@"messages.Chats",slot,NO,^(NSDictionary *v,NSString *e){
                NSMutableArray *rows=[NSMutableArray new];for(NSDictionary *raw in Arr(v[@"chats"])){NSString *title=TG103String(raw[@"title"]);if(title.length)[rows addObject:@{@"title":title,@"detail":@"Previously left chat"}];}
                finish(rows,e);
            });return;
        }
        TG26RawRPC(TG100TakeoutBody(tid,@"messages.getSplitRanges",@{}),@"Vector<MessageRange>",slot,NO,^(id result,NSString *e){
            if(e){finish(nil,e);return;}NSDictionary *range=Arr(result).lastObject;
            if(![range[@"_"] isEqual:@"messageRange"]||[range[@"min_id"] intValue]<0||[range[@"max_id"] intValue]<[range[@"min_id"] intValue]){finish(nil,@"No valid export range returned.");return;}
            if(!Visible(w,slot)){finish(nil,@"Export cancelled");return;}
            TG26RawRPC(TG109RangeBody(tid,range),@"messages.Messages",slot,NO,^(NSDictionary *v,NSString *err){
                NSMutableArray *rows=[NSMutableArray new];for(NSDictionary *raw in Arr(v[@"messages"]))if([raw[@"_"] isEqual:@"message"]){
                    NSString *title=[NSString stringWithFormat:@"Message %@",raw[@"id"]?:@0];NSString *detail=TG103String(raw[@"message"]);[rows addObject:@{@"title":title,@"detail":detail.length?detail:@"Media attachment"}];
                }finish(rows,err);
            });
        });
    });
}
void TG109OpenExport(UIViewController *owner,NSString *slot){
    TG26List *c=TG103List(owner,@"Export Data",slot);if(!c)return;__weak TG26List *w=c;
    Add(c,@"Saved contacts",@"Read server export",^{Ask(w,@"Request saved contacts?",@"Telegram may require a security confirmation.",NO,^{TG26List *d=TG103List(w,@"Saved contacts",slot);__weak TG26List *dw=d;if(d.appeared)TG100SavedContacts(d);else d.pending=^{TG100SavedContacts(dw);};});});
    Add(c,@"Left channels",@"First page preview",^{Ask(w,@"Request export preview?",@"Only the first page of left channels is fetched.",NO,^{TG26List *d=TG103List(w,@"Left channels",slot);__weak TG26List *dw=d;if(d.appeared)TG109TakeoutStart(d,YES);else d.pending=^{TG109TakeoutStart(dw,YES);};});});
    Add(c,@"Saved Messages",@"Preview up to 50 messages",^{TG26List *d=TG103List(w,@"Saved Messages preview",slot);TG109SavedPreview(d);});
    Add(c,@"Takeout range preview",@"Experimental export session",^{Ask(w,@"Request export preview?",@"Only the latest returned range is previewed, not a full archive.",NO,^{TG26List *d=TG103List(w,@"Takeout range preview",slot);__weak TG26List *dw=d;if(d.appeared)TG109TakeoutStart(d,NO);else d.pending=^{TG109TakeoutStart(dw,NO);};});});Reload(c);
}
void TG109OpenRequestedPeer(UIViewController *owner,NSDictionary *bot,uint32_t mid,NSDictionary *button,NSString *slot){
    NSDictionary *peer=TG26Peer(bot),*type=button[@"peer_type"];NSNumber *bid=button[@"button_id"],*maximum=button[@"max_quantity"];
    if(!Visible(owner,slot)||!mid||![bot[@"peer"][@"bot"] boolValue]||![peer[@"_"] isEqual:@"inputPeerUser"]||![type[@"_"] isEqual:@"requestPeerTypeUser"]||![bid isKindOfClass:[NSNumber class]]||maximum.intValue<1||maximum.intValue>10)return;
    __weak UIViewController *weak=owner;
    TGCacheRead(@"dialogs:known",^(NSArray *rows){
        UIViewController *c=weak;if(!Visible(c,slot))return;
        NSMutableArray *eligible=[NSMutableArray new];for(NSDictionary *row in rows){
            NSDictionary *raw=row[@"peer"];if(!User(row)||[raw[@"deleted"] boolValue]||[raw[@"min"] boolValue])continue;
            if(type[@"bot"]&&[type[@"bot"] boolValue]!=[raw[@"bot"] boolValue])continue;
            if(type[@"premium"]&&[type[@"premium"] boolValue]!=[raw[@"premium"] boolValue])continue;
            [eligible addObject:row];
        }
        if(!eligible.count){Error(c,@"No eligible cached chat. Refresh Chats and try again.");return;}
        PickPeers(c,@"Choose users",slot,eligible,@[],^(TG26List *picker,NSArray *chosen){
            if(!chosen.count||chosen.count>(NSUInteger)maximum.intValue){Error(picker,@"Select an allowed number of users.");return;}
            __weak TG26List *pw=picker;Ask(picker,@"Share selected users?",[NSString stringWithFormat:@"Send %lu selected user identities to %@.",(unsigned long)chosen.count,bot[@"name"]?:@"this bot"],NO,^{
                Call(pw,@"messages.sendBotRequestedPeer",@{@"peer":peer,@"msg_id":@(mid),@"button_id":bid,@"requested_peers":chosen},YES,^(id updates){
                    if(![updates isKindOfClass:[NSDictionary class]]){[pw tg81Status:@"Request not confirmed." working:NO error:YES];return;}
                    [pw.navigationController popToViewController:weak animated:TGThemeMotion()];
                });
            });
        });
    });
}
static void TG109MonoTopics(TG26List *owner,NSDictionary *parent){
    TG26List *c=TG103List(owner,@"Direct message topics",owner.slot);if(!c)return;__weak TG26List *w=c;
    Call(c,@"messages.getSavedDialogs",@{@"parent_peer":parent,@"offset_date":@0,@"offset_id":@0,@"offset_peer":Obj(@"inputPeerEmpty"),@"limit":@50,@"hash":@0},NO,^(NSDictionary *v){
        NSDictionary *map=Map(v);
        for(NSDictionary *topic in Arr(v[@"dialogs"])){
            if(![topic[@"_"] isEqual:@"monoForumDialog"]||![topic[@"top_message"] intValue])continue;
            NSDictionary *row=map[TGAdvancedPeerKey(topic[@"peer"])?:@""],*peer=TG26Peer(row);if(!peer)continue;
            Add(w,row[@"name"],[NSString stringWithFormat:@"%@ unread",topic[@"unread_count"]?:@0],^{
                TG26List *d=TG103List(w,row[@"name"],w.slot);if(!d)return;__weak TG26List *dw=d;
                Call(d,@"messages.getSavedHistory",@{@"parent_peer":parent,@"peer":peer,@"offset_id":@0,@"offset_date":@0,@"add_offset":@0,@"limit":@30,@"max_id":@0,@"min_id":@0,@"hash":@0},NO,^(NSDictionary *history){
                    for(NSDictionary *m in Arr(history[@"messages"])){if(![m[@"_"] isEqual:@"message"])continue;NSString *text=TG103String(m[@"message"]);Add(dw,text.length?text:@"Media attachment",nil,nil);}
                    Add(dw,@"Mark topic as read",nil,^{Call(dw,@"messages.readSavedHistory",@{@"parent_peer":parent,@"peer":peer,@"max_id":topic[@"top_message"]},YES,^(id ok){if([ok boolValue])[dw tg81Status:@"Marked as read." working:NO error:NO];});});Reload(dw);
                });
            });TG92Attach(w,@"peerRow",row);
        }
        if(!w.items.count)Add(w,@"No accessible topics",nil,nil);Reload(w);
        [w tg81Status:@"Showing the first page of direct message topics." working:NO error:NO];
    });
}
