#import <UIKit/UIKit.h>
typedef NS_ENUM(NSUInteger,TG81FormKind){TG81NewGroup,TG81NewChannel,TG81EditTitle,TG81EditDescription,TG82EditPhoto,TG82EditUsername,TG82GenericInput};
@interface TG81Form : UIViewController <UITextFieldDelegate,UITextViewDelegate,UIImagePickerControllerDelegate,UINavigationControllerDelegate>
@property(nonatomic,copy) NSString *slot;
@property(nonatomic,copy) NSString *initialValue;
@property(nonatomic) TG81FormKind kind;
@property(nonatomic,copy) NSString *customTitle;
@property(nonatomic,copy) NSString *inputLabel,*inputPlaceholder,*inputHint,*inputAction;
@property(nonatomic) NSUInteger inputMaxLength;
@property(nonatomic) BOOL inputRequiresValue;
@property(nonatomic,copy,readonly) NSData *photoData;
@property(nonatomic,copy,readonly) NSString *publicUsername;
@property(nonatomic,readonly) BOOL inviteMembersNow;
@property(nonatomic,copy) void (^submit)(TG81Form *form,NSString *name,NSString *about,BOOL supergroup);
- (void)setWorking:(BOOL)working message:(NSString *)message;
- (void)showProblem:(NSString *)message;
- (void)lockSubmission:(NSString *)message;
- (void)finishSubmission:(NSString *)message;
@end
