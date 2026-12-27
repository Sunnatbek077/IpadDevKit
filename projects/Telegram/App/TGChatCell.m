#import "TGAppearance.h"
#import <QuartzCore/QuartzCore.h>
#import "TGChatAvatarService.h"
#import "TGChatCell.h"
#import "TGReadState.h"
#import "TGAvatarRenderer.h"

@interface TGChatCell ()
@property(nonatomic, assign) BOOL tgPersistentSelected;
@property(nonatomic,copy) NSString *representedAvatarKey;

@property(nonatomic, strong) UIImageView *avatar;
@property(nonatomic, strong) UILabel *name;
@property(nonatomic, strong) UILabel *preview;
@property(nonatomic, strong) UILabel *timeLabel;
@property(nonatomic, strong) UILabel *badge;

@property(nonatomic, assign) CGFloat badgeWidth;
@property(nonatomic) BOOL tg50AppearanceValid,tg50AppearanceSelected,tg50AppearanceHighlighted,tg50UIKitSelected;
@property(nonatomic) NSUInteger tg50ThemeRevision;

@end

// Avoid invalidating UILabel glyph/layout caches for identical values.
static void TG50SetLabel(UILabel *label,NSString *value){
    if(label.text!=value&&![label.text isEqualToString:value])label.text=value;
}

@implementation TGChatCell

- (instancetype)initWithStyle:
    (UITableViewCellStyle)style
    reuseIdentifier:(NSString *)identifier
{
    self = [super initWithStyle:style
                reuseIdentifier:identifier];

    if (!self)
        return nil;

    self.opaque = YES;
    self.backgroundColor = [UIColor whiteColor];

    self.contentView.opaque = YES;
    self.contentView.backgroundColor =
        [UIColor whiteColor];

    self.avatar = [[UIImageView alloc] init];

    self.avatar.backgroundColor =
        [UIColor whiteColor];

    self.avatar.opaque = YES;

    self.name = [[UILabel alloc] init];

    self.name.font =
        [UIFont boldSystemFontOfSize:16];

    self.name.lineBreakMode =
        NSLineBreakByTruncatingTail;

    self.preview = [[UILabel alloc] init];

    self.preview.font =
        [UIFont systemFontOfSize:13];

    self.preview.textColor =
        [UIColor grayColor];

    self.preview.numberOfLines = 2;

    self.preview.lineBreakMode =
        NSLineBreakByTruncatingTail;

    self.timeLabel = [[UILabel alloc] init];

    self.timeLabel.font =
        [UIFont systemFontOfSize:11];

    self.timeLabel.textAlignment =
        NSTextAlignmentRight;

    self.timeLabel.textColor =
        [UIColor grayColor];

    self.badge = [[UILabel alloc] init];

    self.badge.font =
        [UIFont boldSystemFontOfSize:12];

    self.badge.textColor =
        [UIColor colorWithRed:.10
                        green:.52
                         blue:.83 alpha:1];

    self.badge.textAlignment =
        NSTextAlignmentRight;

    for (UIView *view in @[
        self.name,
        self.preview,
        self.timeLabel,
        self.badge
    ]) {

        view.opaque = YES;

        view.backgroundColor =
            [UIColor whiteColor];
    }

    for (UIView *view in @[
        self.avatar,
        self.name,
        self.preview,
        self.timeLabel,
        self.badge
    ]) {

        [self.contentView addSubview:view];
    }

    self.selectionStyle =
        UITableViewCellSelectionStyleDefault;

    self.selectedBackgroundView =
        [[UIView alloc] init];

    self.selectedBackgroundView.backgroundColor =
        [UIColor colorWithRed:0.15
                        green:0.55
                         blue:0.81
                        alpha:1.0];

    return self;
}

- (void)configure:(NSDictionary *)row
{
    if(![row[@"tgForumPresentation"] boolValue])row=TGReadDecorate(row);
    TG50SetLabel(self.name,row[@"displayName"]?:row[@"name"]);
    TG50SetLabel(self.preview,row[@"displayPreview"]?:row[@"preview"]);
    NSString *time=row[@"displayTime"]?:@"";
    if([row[@"pinned"] boolValue]&&![row[@"tgForumPresentation"] boolValue])time=[NSString stringWithFormat:@"📌 %@",time];
    TG50SetLabel(self.timeLabel,time);
    NSString *unread=row[@"unreadText"]?:@"";
    if(!unread.length&&[row[@"tgFolderUnreadMark"] boolValue])unread=@"•";
    TG50SetLabel(self.badge,unread);
    BOOL hidden=unread.length==0;if(self.badge.hidden!=hidden)self.badge.hidden=hidden;
    CGFloat badgeWidth=MAX(28,unread.length*8+8);
    BOOL layoutChanged=self.badgeWidth!=badgeWidth;self.badgeWidth=badgeWidth;
    NSString *newKey=[TGChatAvatarService keyForRow:row];
    UIImage *cached=[TGChatAvatarService cachedAvatarForRow:row];
    if(cached){if(self.avatar.image!=cached)self.avatar.image=cached;}
    else if(!newKey||![newKey isEqualToString:self.representedAvatarKey]||!self.avatar.image)self.avatar.image=TGAvatarImage(row[@"initial"],row[@"peerKey"]);
    self.representedAvatarKey=newKey;
    self.avatar.opaque=NO;
    CGFloat radius=TGThemeSquareAvatar()?10:25;
    if(self.avatar.layer.cornerRadius!=radius)self.avatar.layer.cornerRadius=radius;
    self.avatar.clipsToBounds=YES;
    CGFloat scale=TGThemeInterfaceScale(),nameSize=16*scale,previewSize=13*scale;
    if(self.name.font.pointSize!=nameSize){self.name.font=[UIFont boldSystemFontOfSize:nameSize];layoutChanged=YES;}
    if(self.preview.font.pointSize!=previewSize){self.preview.font=[UIFont systemFontOfSize:previewSize];layoutChanged=YES;}
    [self updateInteractionAppearance];
    if(layoutChanged)[self setNeedsLayout];
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGFloat width =
        CGRectGetWidth(self.contentView.bounds);

    CGFloat height =
        CGRectGetHeight(self.contentView.bounds);

    self.avatar.frame =
        CGRectMake(
            10,
            floor((height - 50) / 2),
            50, 50
        );

    CGFloat rightWidth =
        MAX(54, self.badgeWidth);

    CGFloat textWidth =
        MAX(40, width - 82 - rightWidth);

    self.name.frame =
        CGRectMake(70, MAX(3,(height-56)/2), textWidth, 22);

    self.preview.frame =
        CGRectMake(70, MAX(25,(height-56)/2+22), textWidth, 34);

    self.timeLabel.frame =
        CGRectMake(width - 65, 10, 55, 18);

    self.badge.frame =
        CGRectMake(
            width - self.badgeWidth - 10,
            40,
            self.badgeWidth,
            20
        );
}


- (void)updateInteractionAppearance
{
    NSUInteger revision=TGThemeRevision();
    if(self.tg50AppearanceValid&&self.tg50ThemeRevision==revision&&self.tg50AppearanceSelected==self.tgPersistentSelected&&self.tg50AppearanceHighlighted==self.highlighted&&self.tg50UIKitSelected==self.selected)return;
    self.tg50AppearanceValid=YES;self.tg50ThemeRevision=revision;self.tg50AppearanceSelected=self.tgPersistentSelected;self.tg50AppearanceHighlighted=self.highlighted;self.tg50UIKitSelected=self.selected;
    UIColor *normalBackground=TGThemeColor(@"surface"), *pressedBackground=TGThemeColor(@"pressed"), *selectedBackground=TGThemeColor(@"selection"), *normalText=TGThemeColor(@"text"), *secondaryText=TGThemeColor(@"secondary"), *selectedText=[UIColor whiteColor], *selectedSecondary=[UIColor whiteColor], *accent=TGThemeColor(@"accent");
    BOOL selected = self.tgPersistentSelected;

    UIColor *background =
        selected
        ? selectedBackground
        : (self.highlighted
            ? pressedBackground
            : normalBackground);

    self.selectedBackgroundView.backgroundColor=selectedBackground;
    self.backgroundColor = background;
    self.contentView.backgroundColor = background;

    self.avatar.backgroundColor = background;
    self.name.backgroundColor = background;
    self.preview.backgroundColor = background;
    self.timeLabel.backgroundColor = background;
    self.badge.backgroundColor = background;

    self.name.textColor =
        selected ? selectedText : normalText;

    self.preview.textColor =
        selected ? selectedSecondary : secondaryText;

    self.timeLabel.textColor =
        selected ? selectedSecondary : secondaryText;

    self.badge.textColor =
        selected ? selectedText : accent;
}

- (void)setHighlighted:(BOOL)highlighted
              animated:(BOOL)animated
{
    [super setHighlighted:highlighted
                  animated:NO];

    [self updateInteractionAppearance];
}

- (void)setSelected:(BOOL)selected
           animated:(BOOL)animated
{
    [super setSelected:selected
               animated:NO];

    [self updateInteractionAppearance];
}

- (void)applyRealAvatar:(UIImage *)image forKey:(NSString *)key
{
    if (image && key && [self.representedAvatarKey isEqualToString:key]) self.avatar.image = image;
}

- (void)tgSetPersistentSelected:(BOOL)selected
{
    self.tgPersistentSelected = selected;
    [self updateInteractionAppearance];
}

- (void)prepareForReuse
{
    [super prepareForReuse];
    self.tgPersistentSelected = NO;self.tg50AppearanceValid=NO;

    self.avatar.image = nil;
    self.representedAvatarKey = nil;

    [self setHighlighted:NO animated:NO];
    [self setSelected:NO animated:NO];
}

@end
