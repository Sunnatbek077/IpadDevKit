#import "TG81Form.h"
#import "TGAppearance.h"
#import "TGAvatarRenderer.h"
#import "TG82Icon.h"
#import "TG82ChatPhoto.h"
#include "TG82CreationPolicy.h"
#import "TGChatManagement53119.h"
#import <QuartzCore/QuartzCore.h>

@interface TG81Form()
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UIImageView *avatar;
@property(nonatomic,strong) UIButton *photoButton;
@property(nonatomic,strong) UILabel *visibilityLabel,*usernameHint,*inviteLabel;
@property(nonatomic,strong) UISwitch *inviteSwitch;
@property(nonatomic,strong) UISegmentedControl *visibility;
@property(nonatomic,strong) UITextField *usernameField;
@property(nonatomic,strong) UIView *usernameCard;
@property(nonatomic,copy,readwrite) NSData *photoData;
@property(nonatomic,strong) UIImage *photoPreview;
@property(nonatomic) BOOL preparingPhoto;
@property(nonatomic,strong) UILabel *nameLabel,*aboutLabel,*hint,*status,*counter;
@property(nonatomic,strong) UITextField *nameField;
@property(nonatomic,strong) UITextView *aboutField;
@property(nonatomic,strong) UISegmentedControl *groupType;
@property(nonatomic,strong) UIActivityIndicatorView *spinner;
@property(nonatomic,strong) UIView *nameCard,*aboutCard;
@property(nonatomic) BOOL working,locked,problem,tg92Focused;
@property(nonatomic) CGFloat keyboardInset;
@end
@implementation TG81Form
- (BOOL)isCreation{return self.kind==TG81NewGroup||self.kind==TG81NewChannel;}
- (BOOL)isSupergroup{return self.kind==TG81NewGroup&&self.groupType.selectedSegmentIndex==1;}
- (BOOL)hasName{return self.kind==TG81EditTitle||self.kind==TG82GenericInput||[self isCreation];}
- (BOOL)hasAbout{return self.kind==TG81EditDescription||[self isCreation];}
- (BOOL)hasPhoto{return [self isCreation]||self.kind==TG82EditPhoto;}
- (BOOL)inviteMembersNow{return [self isCreation]&&[self hasVisibility]&&self.inviteSwitch.on;}
- (BOOL)hasVisibility{return self.kind==TG81NewChannel||[self isSupergroup]||self.kind==TG82EditUsername;}
- (NSString *)publicUsername{if(![self hasVisibility]||self.visibility.selectedSegmentIndex==0)return @"";return [self.usernameField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]?:@"";}
- (BOOL)usernameValid{if(![self hasVisibility]||self.visibility.selectedSegmentIndex==0)return YES;NSString *name=[self publicUsername];return TG82UsernameValid(name.UTF8String,[name lengthOfBytesUsingEncoding:NSUTF8StringEncoding]);}
- (UILabel *)label:(CGFloat)size bold:(BOOL)bold{
    UILabel *l=[UILabel new];l.font=bold?[UIFont boldSystemFontOfSize:size]:[UIFont systemFontOfSize:size];l.numberOfLines=0;[self.scroll addSubview:l];return l;
}
- (void)viewDidLoad{
    [super viewDidLoad];self.edgesForExtendedLayout=UIRectEdgeNone;self.automaticallyAdjustsScrollViewInsets=NO;
    self.title=self.kind==TG81NewGroup?@"New group":self.kind==TG81NewChannel?@"New channel":self.kind==TG81EditTitle?@"Edit name":self.kind==TG81EditDescription?@"Edit description":self.kind==TG82EditPhoto?@"Edit photo":self.kind==TG82GenericInput?self.customTitle:@"Chat visibility";
    self.scroll=[[UIScrollView alloc]initWithFrame:self.view.bounds];self.scroll.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.scroll.alwaysBounceVertical=YES;self.scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeInteractive;[self.view addSubview:self.scroll];
    self.avatar=[UIImageView new];self.avatar.contentMode=UIViewContentModeScaleAspectFill;self.avatar.clipsToBounds=YES;self.avatar.layer.cornerRadius=37;self.avatar.isAccessibilityElement=NO;[self.scroll addSubview:self.avatar];
    self.photoButton=[UIButton buttonWithType:UIButtonTypeSystem];self.photoButton.titleLabel.font=[UIFont systemFontOfSize:16];self.photoButton.accessibilityLabel=@"Add or change photo";[self.photoButton addTarget:self action:@selector(choosePhoto) forControlEvents:UIControlEventTouchUpInside];[self.scroll addSubview:self.photoButton];
    UITapGestureRecognizer *tap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(choosePhoto)];self.avatar.userInteractionEnabled=YES;[self.avatar addGestureRecognizer:tap];
    self.nameLabel=[self label:13 bold:YES];self.nameLabel.text=self.kind==TG81NewChannel?@"CHANNEL NAME":self.kind==TG82GenericInput?(self.inputLabel?:@""):@"NAME";
    self.nameCard=[UIView new];self.nameCard.layer.cornerRadius=10;[self.scroll addSubview:self.nameCard];
    self.nameField=[UITextField new];self.nameField.font=[UIFont systemFontOfSize:18];self.nameField.placeholder=self.kind==TG82GenericInput?(self.inputPlaceholder?:self.customTitle):@"Enter name";self.nameField.delegate=self;self.nameField.clearButtonMode=UITextFieldViewModeWhileEditing;self.nameField.returnKeyType=UIReturnKeyDone;self.nameField.autocapitalizationType=self.kind==TG82GenericInput?UITextAutocapitalizationTypeNone:UITextAutocapitalizationTypeSentences;[self.nameField addTarget:self action:@selector(changed) forControlEvents:UIControlEventEditingChanged];[self.nameCard addSubview:self.nameField];if(self.kind==TG82GenericInput&&[self.customTitle isEqual:@"Verification code"]){self.nameField.secureTextEntry=YES;self.nameField.keyboardType=UIKeyboardTypeNumberPad;}else if(self.kind==TG82GenericInput&&[self.customTitle isEqual:@"New phone number"]){self.nameField.keyboardType=UIKeyboardTypePhonePad;}
    self.groupType=[[UISegmentedControl alloc]initWithItems:@[@"Group",@"Supergroup"]];self.groupType.selectedSegmentIndex=0;[self.groupType addTarget:self action:@selector(typeChanged) forControlEvents:UIControlEventValueChanged];[self.scroll addSubview:self.groupType];
    self.aboutLabel=[self label:13 bold:YES];self.aboutLabel.text=@"DESCRIPTION";self.aboutCard=[UIView new];self.aboutCard.layer.cornerRadius=10;[self.scroll addSubview:self.aboutCard];
    self.aboutField=[UITextView new];self.aboutField.font=[UIFont systemFontOfSize:17];self.aboutField.delegate=self;self.aboutField.textContainerInset=UIEdgeInsetsMake(10,9,10,9);[self.aboutCard addSubview:self.aboutField];
    self.visibilityLabel=[self label:13 bold:YES];self.visibilityLabel.text=@"VISIBILITY";
    self.visibility=[[UISegmentedControl alloc]initWithItems:@[@"Private",@"Public"]];self.visibility.selectedSegmentIndex=0;[self.visibility addTarget:self action:@selector(visibilityChanged) forControlEvents:UIControlEventValueChanged];[self.scroll addSubview:self.visibility];
    self.usernameCard=[UIView new];self.usernameCard.layer.cornerRadius=10;[self.scroll addSubview:self.usernameCard];
    self.usernameField=[UITextField new];self.usernameField.placeholder=@"Public username";self.usernameField.font=[UIFont systemFontOfSize:17];self.usernameField.autocapitalizationType=UITextAutocapitalizationTypeNone;self.usernameField.autocorrectionType=UITextAutocorrectionTypeNo;self.usernameField.spellCheckingType=UITextSpellCheckingTypeNo;self.usernameField.keyboardType=UIKeyboardTypeASCIICapable;self.usernameField.returnKeyType=UIReturnKeyDone;self.usernameField.delegate=self;[self.usernameField addTarget:self action:@selector(changed) forControlEvents:UIControlEventEditingChanged];[self.usernameCard addSubview:self.usernameField];
    self.usernameHint=[self label:13 bold:NO];self.inviteLabel=[self label:16 bold:NO];self.inviteLabel.text=@"Invite members now";self.inviteSwitch=[UISwitch new];[self.inviteSwitch addTarget:self action:@selector(changed) forControlEvents:UIControlEventValueChanged];[self.scroll addSubview:self.inviteSwitch];
    self.counter=[self label:12 bold:NO];self.counter.textAlignment=NSTextAlignmentRight;
    self.hint=[self label:14 bold:NO];self.status=[self label:14 bold:NO];
    self.spinner=[[UIActivityIndicatorView alloc]initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];self.spinner.hidesWhenStopped=YES;[self.scroll addSubview:self.spinner];
    if(self.kind==TG81EditDescription)self.aboutField.text=self.initialValue?:@"";else if(self.kind==TG82EditUsername){self.usernameField.text=self.initialValue?:@"";self.visibility.selectedSegmentIndex=self.initialValue.length?1:0;}else self.nameField.text=self.initialValue?:@"";
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Save" style:UIBarButtonItemStyleDone target:self action:@selector(commit)];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboard:) name:UIKeyboardWillChangeFrameNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboard:) name:UIKeyboardWillHideNotification object:nil];
    [self tgApplyAppearance];[self changed];
}
- (void)dealloc{[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];[self tgApplyAppearance];[self changed];}
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];if(!self.tg92Focused&&(self.kind==TG82GenericInput||self.kind==TG81EditDescription)){self.tg92Focused=YES;if(self.kind==TG81EditDescription)[self.aboutField becomeFirstResponder];else [self.nameField becomeFirstResponder];}}
- (void)tgApplyAppearance{
    TGThemeApplyChrome(self);self.view.backgroundColor=TGThemeColor(@"group");self.scroll.backgroundColor=TGThemeColor(@"group");
    for(UIView *v in @[self.nameCard,self.aboutCard,self.usernameCard])v.backgroundColor=TGThemeColor(@"surface");
    TGThemeField(self.nameField);self.nameField.backgroundColor=[UIColor clearColor];TGThemeField(self.usernameField);self.usernameField.backgroundColor=[UIColor clearColor];self.photoButton.tintColor=TGThemeColor(@"accent");self.avatar.backgroundColor=TGThemeColor(@"accent");
    self.aboutField.backgroundColor=[UIColor clearColor];self.aboutField.textColor=TGThemeColor(@"text");self.aboutField.tintColor=TGThemeColor(@"accent");self.aboutField.keyboardAppearance=TGThemeIsDark()?UIKeyboardAppearanceDark:UIKeyboardAppearanceDefault;
    for(UILabel *l in @[self.nameLabel,self.aboutLabel,self.counter,self.hint,self.visibilityLabel,self.usernameHint])l.textColor=TGThemeColor(@"secondary");
    self.status.textColor=TGThemeColor(self.problem?@"danger":@"secondary");self.spinner.color=TGThemeColor(@"secondary");self.groupType.tintColor=TGThemeColor(@"accent");self.visibility.tintColor=TGThemeColor(@"accent");self.inviteLabel.textColor=TGThemeColor(@"text");self.inviteSwitch.onTintColor=TGThemeColor(@"accent");
}
- (NSString *)trimmedName{return [self.nameField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]?:@"";}
- (void)changed{
    NSString *name=[self trimmedName];BOOL valid=(![self hasName]||(self.kind==TG82GenericInput?((!self.inputRequiresValue||name.length>0)&&self.nameField.text.length<=(self.inputMaxLength?:4096)):(name.length>0&&name.length<=128)))&&(![self hasAbout]||self.aboutField.text.length<=255)&&[self usernameValid]&&(self.kind!=TG82EditPhoto||self.photoData.length>0);
    self.navigationItem.rightBarButtonItem.title=[self isCreation]?((self.kind==TG81NewGroup&&![self isSupergroup])||self.inviteMembersNow?@"Next":@"Create"):(self.kind==TG82GenericInput?self.inputAction?:@"Save":@"Save");
    self.navigationItem.rightBarButtonItem.enabled=valid&&!self.working&&!self.locked&&!self.preparingPhoto&&TGCMSlotValid(self.slot);
    self.counter.text=[NSString stringWithFormat:@"%lu / 255",(unsigned long)self.aboutField.text.length];
    if([self hasPhoto]){
        if(self.photoPreview)self.avatar.image=self.photoPreview;
        else if(name.length){NSString *initial=[name substringWithRange:[name rangeOfComposedCharacterSequenceAtIndex:0]];if(![self.avatar.accessibilityValue isEqual:initial]){self.avatar.image=TGAvatarImage(initial,@"new-chat-preview");self.avatar.accessibilityValue=initial;}}
        else{self.avatar.image=TG82Icon(@"camera",[UIColor whiteColor],40);self.avatar.accessibilityValue=nil;self.avatar.contentMode=UIViewContentModeCenter;}
        if(self.photoPreview||name.length)self.avatar.contentMode=UIViewContentModeScaleAspectFill;
        [self.photoButton setTitle:self.photoPreview?@"Change photo":@"Add photo" forState:UIControlStateNormal];
    }
    self.usernameHint.text=[self usernameValid]?@"Server availability is checked before assigning the public address.":@"Enter 5–32 letters, numbers or underscores, starting with a letter.";
    self.usernameHint.textColor=TGThemeColor([self usernameValid]?@"secondary":@"danger");
    self.hint.text=self.kind==TG81NewGroup?([self isSupergroup]?@"Members can also be invited later.":@"Choose members on the next screen."):(self.kind==TG82GenericInput?self.inputHint?:@"":@"");
    [self.view setNeedsLayout];
}
- (void)typeChanged{if(![self hasVisibility])[self.usernameField resignFirstResponder];[self changed];}
- (void)visibilityChanged{if(self.visibility.selectedSegmentIndex==0)[self.usernameField resignFirstResponder];[self changed];}
- (void)textViewDidChange:(UITextView *)textView{(void)textView;[self changed];}
- (BOOL)textFieldShouldReturn:(UITextField *)field{[field resignFirstResponder];return YES;}
- (void)choosePhoto{
    if(![self hasPhoto]||self.working||self.locked||self.preparingPhoto||self.presentedViewController||!TGCMSlotValid(self.slot))return;
    [self.view endEditing:YES];UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Chat photo" message:nil preferredStyle:UIAlertControllerStyleActionSheet];__weak TG81Form *w=self;
    if([UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary])[a addAction:[UIAlertAction actionWithTitle:@"Choose Photo" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){(void)x;dispatch_async(dispatch_get_main_queue(),^{[w pickSource:UIImagePickerControllerSourceTypePhotoLibrary];});}]];
    if([UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera])[a addAction:[UIAlertAction actionWithTitle:@"Take Photo" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){(void)x;dispatch_async(dispatch_get_main_queue(),^{[w pickSource:UIImagePickerControllerSourceTypeCamera];});}]];
    if(self.photoData.length)[a addAction:[UIAlertAction actionWithTitle:@"Remove Selection" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){(void)x;TG81Form *f=w;f.photoData=nil;f.photoPreview=nil;f.avatar.accessibilityValue=nil;[f changed];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];a.popoverPresentationController.sourceView=self.photoButton;a.popoverPresentationController.sourceRect=self.photoButton.bounds;[self presentViewController:a animated:TGThemeMotion() completion:nil];
}
- (void)pickSource:(UIImagePickerControllerSourceType)source{
    if(!TGCMSlotValid(self.slot)||![UIImagePickerController isSourceTypeAvailable:source]){[self showProblem:@"Photo source unavailable."];return;}
    // Wait for action-sheet dismissal, not an arbitrary timer.
    if(self.presentedViewController){__weak TG81Form *w=self;[self dismissViewControllerAnimated:NO completion:^{[w pickSource:source];}];return;}
    UIImagePickerController *p=[UIImagePickerController new];p.sourceType=source;p.delegate=self;p.allowsEditing=YES;p.modalPresentationStyle=source==UIImagePickerControllerSourceTypeCamera?UIModalPresentationFullScreen:UIModalPresentationPopover;p.popoverPresentationController.sourceView=self.photoButton;p.popoverPresentationController.sourceRect=self.photoButton.bounds;[self presentViewController:p animated:TGThemeMotion() completion:nil];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker{[picker dismissViewControllerAnimated:TGThemeMotion() completion:nil];}
- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info{
    UIImage *image=info[UIImagePickerControllerEditedImage]?:info[UIImagePickerControllerOriginalImage];__weak TG81Form *w=self;
    [picker dismissViewControllerAnimated:TGThemeMotion() completion:^{TG81Form *f=w;if(!f||!TGCMSlotValid(f.slot))return;f.preparingPhoto=YES;[f setWorking:YES message:@"Preparing photo…"];
        TG82PreparePhoto(image,^(NSData *jpeg,UIImage *preview){TG81Form *ed=w;if(!ed)return;ed.preparingPhoto=NO;[ed setWorking:NO message:nil];if(!TGCMSlotValid(ed.slot))return;if(!jpeg.length){[ed showProblem:@"Could not prepare photo. Choose another image."];return;}ed.photoData=jpeg;ed.photoPreview=preview;[ed changed];});}];
}
- (void)commit{
    if(!self.navigationItem.rightBarButtonItem.enabled||!TGCMSlotValid(self.slot)||self.navigationController.topViewController!=self)return;
    [self.view endEditing:YES];if(self.submit)self.submit(self,self.kind==TG82GenericInput?(self.nameField.text?:@""):[self trimmedName],[self hasAbout]?(self.aboutField.text?:@""):@"",[self isSupergroup]);
}
- (void)setWorking:(BOOL)working message:(NSString *)message{
    self.working=working;self.problem=NO;self.status.text=message?:@"";self.navigationItem.hidesBackButton=working;
    self.nameField.enabled=!working&&!self.locked;self.aboutField.editable=!working&&!self.locked;self.groupType.enabled=!working&&!self.locked;self.visibility.enabled=!working&&!self.locked;self.usernameField.enabled=!working&&!self.locked;self.inviteSwitch.enabled=!working&&!self.locked;self.photoButton.enabled=!working&&!self.locked;self.avatar.userInteractionEnabled=!working&&!self.locked;
    if(working)[self.spinner startAnimating];else [self.spinner stopAnimating];[self tgApplyAppearance];[self changed];
}
- (void)showProblem:(NSString *)message{[self setWorking:NO message:message];self.problem=YES;self.status.textColor=TGThemeColor(@"danger");[self.view setNeedsLayout];}
- (void)lockSubmission:(NSString *)message{self.locked=YES;[self showProblem:message];}
- (void)finishSubmission:(NSString *)message{self.locked=YES;[self setWorking:NO message:message];}
- (void)keyboard:(NSNotification *)note{
    CGRect screen=[note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];CGRect local=[self.view convertRect:screen fromView:nil];CGRect overlap=CGRectIntersection(self.view.bounds,local);
    self.keyboardInset=[note.name isEqual:UIKeyboardWillHideNotification]||CGRectIsNull(overlap)?0:CGRectGetHeight(overlap);
    [self.view setNeedsLayout];[self.view layoutIfNeeded];
    UIView *field=self.aboutField.isFirstResponder?self.aboutCard:self.nameField.isFirstResponder?self.nameCard:self.usernameField.isFirstResponder?self.usernameCard:nil;if(field)[self.scroll scrollRectToVisible:CGRectInset(field.frame,0,-12) animated:NO];
}
- (void)viewDidLayoutSubviews{
    [super viewDidLayoutSubviews];CGFloat width=MIN(500,MAX(0,self.scroll.bounds.size.width-36)),x=(self.scroll.bounds.size.width-width)/2,y=22;
    self.scroll.contentInset=UIEdgeInsetsMake(0,0,self.keyboardInset,0);self.scroll.scrollIndicatorInsets=self.scroll.contentInset;
    BOOL photo=[self hasPhoto];self.avatar.hidden=self.photoButton.hidden=!photo;if(photo){self.avatar.frame=CGRectMake((self.scroll.bounds.size.width-74)/2,y,74,74);y+=80;self.photoButton.frame=CGRectMake(x,y,width,44);y+=54;}
    self.nameCard.hidden=self.nameLabel.hidden=![self hasName];if([self hasName]){self.nameLabel.hidden=!self.nameLabel.text.length;if(!self.nameLabel.hidden){self.nameLabel.frame=CGRectMake(x+3,y,width-6,18);y+=24;}self.nameCard.frame=CGRectMake(x,y,width,52);self.nameField.frame=CGRectInset(self.nameCard.bounds,14,0);y+=68;}
    self.groupType.hidden=self.kind!=TG81NewGroup;if(!self.groupType.hidden){self.groupType.frame=CGRectMake(x,y,width,36);y+=52;}
    self.aboutCard.hidden=self.aboutLabel.hidden=self.counter.hidden=![self hasAbout];if([self hasAbout]){self.aboutLabel.frame=CGRectMake(x+3,y,width-6,18);y+=24;self.aboutCard.frame=CGRectMake(x,y,width,112);self.aboutField.frame=self.aboutCard.bounds;y+=117;self.counter.frame=CGRectMake(x,y,width,18);y+=24;}
    BOOL visibility=[self hasVisibility];self.visibility.hidden=self.visibilityLabel.hidden=!visibility;BOOL isPublic=visibility&&self.visibility.selectedSegmentIndex==1;self.usernameCard.hidden=self.usernameHint.hidden=!isPublic;
    if(visibility){self.visibilityLabel.frame=CGRectMake(x+3,y,width-6,18);y+=24;self.visibility.frame=CGRectMake(x,y,width,36);y+=48;}
    if(isPublic){self.usernameCard.frame=CGRectMake(x,y,width,48);self.usernameField.frame=CGRectInset(self.usernameCard.bounds,14,0);y+=54;CGSize h=[self.usernameHint sizeThatFits:CGSizeMake(width-6,CGFLOAT_MAX)];self.usernameHint.frame=CGRectMake(x+3,y,width-6,h.height);y+=h.height+14;}
    BOOL invite=[self isCreation]&&visibility;self.inviteLabel.hidden=self.inviteSwitch.hidden=!invite;if(invite){CGSize sw=self.inviteSwitch.bounds.size;self.inviteLabel.frame=CGRectMake(x+3,y,width-sw.width-14,44);self.inviteSwitch.frame=CGRectMake(x+width-sw.width,y+(44-sw.height)/2,sw.width,sw.height);y+=50;}
    if(self.hint.text.length){CGSize size=[self.hint sizeThatFits:CGSizeMake(width-6,CGFLOAT_MAX)];self.hint.frame=CGRectMake(x+3,y,width-6,size.height);y+=size.height+16;}else self.hint.frame=CGRectZero;
    if(self.status.text.length){CGFloat offset=self.working?30:0;CGSize size=[self.status sizeThatFits:CGSizeMake(width-offset,CGFLOAT_MAX)];self.status.frame=CGRectMake(x+offset,y,width-offset,MAX(20,size.height));self.spinner.frame=CGRectMake(x,y,20,20);y+=MAX(20,size.height)+12;}else self.status.frame=CGRectZero;
    self.scroll.contentSize=CGSizeMake(self.scroll.bounds.size.width,y+20);
}
@end
