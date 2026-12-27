#import <UIKit/UIKit.h>
#import <math.h>
#import <QuartzCore/QuartzCore.h>
#import "CalcCore.h"

// Ixtiyoriy flag (make ... CALC_FLAGS="-DFIRE_ON_DOWN=1"):
//  FIRE_ON_DOWN - tugma barmoq tegishi bilan ishlaydi (ko'tarilishini kutmaydi)

@interface AboutViewController : UIViewController
@end

@implementation AboutViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"About";
    self.view.backgroundColor = [UIColor colorWithRed:0.055 green:0.067 blue:0.09 alpha:1.0];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                                            target:self action:@selector(close)];
    UITextView *textView = [[UITextView alloc] initWithFrame:self.view.bounds];
    textView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    textView.editable = NO;
    textView.selectable = YES;
    textView.backgroundColor = [UIColor clearColor];
    textView.textContainerInset = UIEdgeInsetsMake(16.0, 14.0, 24.0, 14.0);
    textView.attributedText = [self aboutText];
    [self.view addSubview:textView];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSAttributedString *)aboutText {
    NSDictionary *info = [[NSBundle mainBundle] infoDictionary];
    NSString *version = info[@"CFBundleShortVersionString"] ?: @"?";
    NSString *build = info[@"CFBundleVersion"] ?: @"?";

    NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
    style.lineSpacing = 2.0;
    style.paragraphSpacing = 8.0;
    NSDictionary *titleAttrs = @{NSFontAttributeName: [UIFont systemFontOfSize:28.0 weight:UIFontWeightLight],
                                 NSForegroundColorAttributeName: [UIColor whiteColor], NSParagraphStyleAttributeName: style};
    NSDictionary *headAttrs = @{NSFontAttributeName: [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold],
                                NSForegroundColorAttributeName: [UIColor colorWithRed:0.19 green:0.67 blue:0.98 alpha:1.0],
                                NSParagraphStyleAttributeName: style};
    NSDictionary *bodyAttrs = @{NSFontAttributeName: [UIFont systemFontOfSize:15.0],
                                NSForegroundColorAttributeName: [UIColor colorWithWhite:0.82 alpha:1.0],
                                NSParagraphStyleAttributeName: style};

    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] init];
    void (^add)(NSString *, NSDictionary *) = ^(NSString *string, NSDictionary *attrs) {
        [text appendAttributedString:[[NSAttributedString alloc] initWithString:string attributes:attrs]];
    };
    add(@"Calculator\n", titleAttrs);
    add([NSString stringWithFormat:@"Version %@ (build %@)\n", version, build], bodyAttrs);
    add(@"A lightweight native UIKit calculator for the iPad 4 on iOS 8. No third-party code and no network access.\n\n", bodyAttrs);

    add(@"Developer\n", headAttrs);
    add(@"Sunnatbek Abdunabiyev\n", bodyAttrs);
    NSMutableDictionary *linkAttrs = [bodyAttrs mutableCopy];
    linkAttrs[NSLinkAttributeName] = [NSURL URLWithString:@"https://github.com/Sunnatbek077"];
    add(@"https://github.com/Sunnatbek077\n", linkAttrs);
    add(@"\n", bodyAttrs);

    add(@"Modes\n", headAttrs);
    add(@"Simple: everyday arithmetic with ±, % and backspace.\n"
        @"Mid: parentheses, square root and memory keys (MC, MR, M+, M−).\n"
        @"Pro: scientific keys. Trigonometric and inverse functions with a DEG/RAD toggle, ln, log, x², xʸ, 1/x, x!, π and e.\n"
        @"Expression: type a whole expression and see the result live. Press = to finish; pressing an operator afterwards continues from ans.\n"
        @"Programmer: integer maths in HEX, DEC, OCT and BIN at the same time, with 8, 16, 32 or 64-bit width.\n\n", bodyAttrs);

    add(@"Expression mode\n", headAttrs);
    add(@"Operators: + − × ÷ ^ ! % and the words mod, nCr, nPr, gcd, lcm, root, and, or, xor, shl, shr.\n"
        @"Order of evaluation, lowest first: or/xor, and, shl/shr, + −, × ÷ mod nCr nPr gcd lcm root, unary minus, ^ (right to left), ! and %.\n"
        @"So −2^2 = −4, 2^3^2 = 512, 200 × 15% = 30. Implicit multiplication works: 2π, 2(3+4), (2)(3).\n"
        @"n root x is the n-th root of x, for example 3 root 27 = 3. Bit operators need whole numbers.\n"
        @"Constants: π, e, ans (last result). Open parentheses are closed automatically.\n\n", bodyAttrs);

    add(@"Programmer mode\n", headAttrs);
    add(@"Values wrap as signed integers at the chosen width, so FF at 8 bit is −1. Digits that do not exist in the current base are disabled. Division or mod by zero shows Error.\n\n", bodyAttrs);

    add(@"Good to know\n", headAttrs);
    add(@"Keys act when you lift your finger, so swiping across the keypad never enters a digit.\n"
        @"Pressing = again repeats the last operation (for example 5 + 3 = = gives 11).\n"
        @"Calculations use double precision, about 15 to 16 significant digits. Results show up to 10 significant digits, and very large or small values use scientific notation. Division by zero and invalid input show Error.\n", bodyAttrs);
    return text;
}

@end

@interface CalculatorViewController : UIViewController
@property (nonatomic, strong) UILabel *display;
@property (nonatomic, strong) UILabel *expressionLabel;
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, strong) UIView *keyPad;
@property (nonatomic, strong) NSMutableArray *keyButtons;
@property (nonatomic, strong) NSMutableDictionary *imageCache;
@property (nonatomic, strong) NSMutableDictionary *fontCache;
@property (nonatomic) NSInteger displayFontSize;
@property (nonatomic, strong) NSMutableString *expression;
@property (nonatomic, copy) NSString *entry;
@property (nonatomic) BOOL startsNewEntry;
@property (nonatomic) BOOL degrees;
@property (nonatomic) double memoryValue;
@property (nonatomic) NSInteger openParentheses;
@property (nonatomic) NSInteger mode;
@property (nonatomic, copy) NSString *lastOperator;
@property (nonatomic) double lastOperand;
@property (nonatomic) BOOL hasLastOperation;
@property (nonatomic, strong) NSMutableString *ifoda;
@property (nonatomic) BOOL ifodaDone;
@property (nonatomic) double lastAnswer;
@property (nonatomic) BOOL landscape;
@property (nonatomic, strong) UILabel *progInfo;
@property (nonatomic, strong) UIButton *aboutButton;
@property (nonatomic) NSInteger progBase;
@property (nonatomic) NSInteger progBits;
@property (nonatomic) long long progAcc;
@property (nonatomic) long long progEntry;
@property (nonatomic, copy) NSString *progOp;
@property (nonatomic) BOOL progHasEntry;
@property (nonatomic) BOOL progError;
@end

@implementation CalculatorViewController

- (BOOL)shouldAutorotate {
    return YES;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskAll;
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleLightContent;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.055 green:0.067 blue:0.09 alpha:1.0];
    self.expression = [NSMutableString string];
    self.entry = @"0";
    self.startsNewEntry = YES;
    self.degrees = YES;
    self.keyButtons = [NSMutableArray array];
    self.ifoda = [NSMutableString string];
    self.progBase = 10;
    self.progBits = 64;
    self.imageCache = [NSMutableDictionary dictionary];
    self.fontCache = [NSMutableDictionary dictionary];

    self.modeControl = [[UISegmentedControl alloc] initWithItems:@[@"Simple", @"Mid", @"Pro", @"Expression", @"Programmer"]];
    self.modeControl.selectedSegmentIndex = 0;
    self.modeControl.tintColor = [UIColor colorWithRed:0.19 green:0.67 blue:0.98 alpha:1.0];
    [self.modeControl addTarget:self action:@selector(modeChanged:) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:self.modeControl];

    self.aboutButton = [UIButton buttonWithType:UIButtonTypeInfoLight];
    self.aboutButton.tintColor = [UIColor colorWithRed:0.19 green:0.67 blue:0.98 alpha:1.0];
    self.aboutButton.accessibilityLabel = @"About";
    [self.aboutButton addTarget:self action:@selector(showAbout) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.aboutButton];

    self.expressionLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.expressionLabel.textColor = [UIColor colorWithWhite:0.63 alpha:1.0];
    self.expressionLabel.font = [UIFont systemFontOfSize:23.0];
    self.expressionLabel.adjustsFontSizeToFitWidth = NO;
    self.expressionLabel.textAlignment = NSTextAlignmentRight;
    self.expressionLabel.lineBreakMode = NSLineBreakByTruncatingHead;
    [self.view addSubview:self.expressionLabel];

    self.display = [[UILabel alloc] initWithFrame:CGRectZero];
    self.display.text = @"0";
    self.display.textColor = [UIColor whiteColor];
    self.display.textAlignment = NSTextAlignmentRight;
    self.display.lineBreakMode = NSLineBreakByTruncatingHead;
    self.displayFontSize = 64;
    self.display.font = [self displayFontOfSize:64];
    [self.view addSubview:self.display];

    self.progInfo = [[UILabel alloc] initWithFrame:CGRectZero];
    self.progInfo.numberOfLines = 4;
    self.progInfo.textAlignment = NSTextAlignmentRight;
    self.progInfo.hidden = YES;
    [self.view addSubview:self.progInfo];

    self.keyPad = [[UIView alloc] initWithFrame:CGRectZero];
    [self.view addSubview:self.keyPad];
    [self rebuildKeys];
}

- (NSArray *)rowsForMode:(NSInteger)mode {
    if (mode == 0) return @[@[@"AC", @"±", @"%", @"÷"],
                              @[@"7", @"8", @"9", @"×"],
                              @[@"4", @"5", @"6", @"−"],
                              @[@"1", @"2", @"3", @"+"],
                              @[@"0", @".", @"⌫", @"="]];
    if (mode == 1) return @[@[@"MC", @"MR", @"M+", @"M−", @"AC"],
                              @[@"(", @")", @"±", @"%", @"÷"],
                              @[@"7", @"8", @"9", @"←", @"×"],
                              @[@"4", @"5", @"6", @"√", @"−"],
                              @[@"1", @"2", @"3", @".", @"+"],
                              @[@"0", @"00", @"=", @"", @""]];
    if (mode == 4) return @[@[@"HEX", @"DEC", @"OCT", @"BIN", @"64b", @"AC"],
                              @[@"A", @"B", @"C", @"D", @"E", @"F"],
                              @[@"7", @"8", @"9", @"÷", @"AND", @"OR"],
                              @[@"4", @"5", @"6", @"×", @"XOR", @"NOT"],
                              @[@"1", @"2", @"3", @"−", @"SHL", @"SHR"],
                              @[@"0", @"±", @"⌫", @"+", @"MOD", @"="]];
    if (mode == 3) return @[@[@"DEG", @"sin", @"cos", @"tan", @"asin", @"acos", @"atan"],
                              @[@"ln", @"log", @"√", @"x²", @"^", @"!", @"%"],
                              @[@"(", @")", @"π", @"e", @"ans", @",", @"⌫"],
                              @[@"7", @"8", @"9", @"÷", @"mod", @"nCr", @"nPr"],
                              @[@"4", @"5", @"6", @"×", @"gcd", @"lcm", @"root"],
                              @[@"1", @"2", @"3", @"−", @"and", @"or", @"xor"],
                              @[@"0", @".", @"AC", @"+", @"shl", @"shr", @"="]];
    return @[@[@"DEG", @"sin", @"cos", @"tan", @"asin", @"acos"],
              @[@"atan", @"ln", @"log", @"√", @"x²", @"xʸ"],
              @[@"1/x", @"x!", @"(", @")", @"π", @"e"],
              @[@"7", @"8", @"9", @"%", @"÷", @"←"],
              @[@"4", @"5", @"6", @"±", @"×", @"M+"],
              @[@"1", @"2", @"3", @".", @"−", @"M−"],
              @[@"0", @"00", @"MC", @"MR", @"+", @"="]];
}

- (BOOL)isDigitKey:(NSString *)key {
    return key.length == 1 && [key characterAtIndex:0] >= '0' && [key characterAtIndex:0] <= '9';
}

- (BOOL)isBinaryOperator:(NSString *)key {
    return [@[@"+", @"−", @"×", @"÷", @"xʸ"] containsObject:key];
}

- (void)rebuildKeys {
    for (UIView *view in self.keyPad.subviews) [view removeFromSuperview];
    [self.keyButtons removeAllObjects];
    self.mode = self.modeControl.selectedSegmentIndex;
    NSArray *rows = [self rowsForMode:self.mode];
    for (NSArray *row in rows) {
        for (NSString *title in row) {
            if (title.length == 0) continue;
            UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
            NSString *shownTitle = (self.mode == 4 && [title isEqualToString:@"64b"]) ? [NSString stringWithFormat:@"%ldb", (long)self.progBits] : title;
            [button setTitle:shownTitle forState:UIControlStateNormal];
            [button setTitleColor:[UIColor colorWithWhite:0.35 alpha:1.0] forState:UIControlStateDisabled];
            BOOL lightKey = [self isLightKey:shownTitle];
            [button setTitleColor:lightKey ? [UIColor colorWithWhite:0.08 alpha:1.0] : [UIColor whiteColor] forState:UIControlStateNormal];
                        button.accessibilityLabel = title;
            if (self.mode >= 2 && [title isEqualToString:@"DEG"] && !self.degrees) [button setTitle:@"RAD" forState:UIControlStateNormal];
            // Fon va bosilgan holat oldindan chizilgan rasm; cornerRadius/masksToBounds/alpha yo'q,
            // shuning uchun GPU offscreen render qilmaydi. Highlight UIButton ichida o'zi ishlaydi.
#ifdef FIRE_ON_DOWN
            UIControlEvents fireEvent = UIControlEventTouchDown;
#else
            UIControlEvents fireEvent = UIControlEventTouchUpInside;
#endif
            [button addTarget:self action:@selector(keyPressed:) forControlEvents:fireEvent];
            [self.keyPad addSubview:button];
            [self.keyButtons addObject:button];
        }
    }
    [self updateProgKeyStates];
    [self.view setNeedsLayout];
}

- (BOOL)isLightKey:(NSString *)key {
    static NSSet *set;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        set = [NSSet setWithArray:@[@"AC", @"MC", @"±", @"%", @"√", @"x²", @"xʸ", @"1/x", @"x!", @"!", @"sin", @"cos", @"tan", @"asin", @"acos", @"atan", @"ln", @"log", @"(", @")", @"DEG", @"RAD", @"HEX", @"DEC", @"OCT", @"BIN", @"8b", @"16b", @"32b", @"64b"]];
    });
    return [set containsObject:key];
}

- (BOOL)isWordKey:(NSString *)key {
    return [@[@"mod", @"nCr", @"nPr", @"gcd", @"lcm", @"root", @"and", @"or", @"xor", @"shl", @"shr"] containsObject:key];
}

// Rang guruhlari: to'q ko'k (raqamlar), kulrang (funksiyalar), to'q kulrang (xotira/so'z operatorlar), to'q sariq (amallar).
- (BOOL)isProgWordKey:(NSString *)key {
    return [@[@"AND", @"OR", @"XOR", @"NOT", @"SHL", @"SHR", @"MOD"] containsObject:key];
}

- (UIColor *)colorForKey:(NSString *)key {
    if (self.mode == 4 && [key isEqualToString:[self progBaseName]]) return [UIColor colorWithRed:0.19 green:0.67 blue:0.98 alpha:1.0];
    if ([self isProgWordKey:key]) return [UIColor colorWithRed:0.30 green:0.32 blue:0.35 alpha:1.0];
    if ([key isEqualToString:@"="] || [key isEqualToString:@"^"] || [self isBinaryOperator:key]) return [UIColor colorWithRed:1.0 green:0.59 blue:0.0 alpha:1.0];
    if ([self isLightKey:key]) return [UIColor colorWithWhite:0.65 alpha:1.0];
    if ([self isWordKey:key] || [@[@"M+", @"M−", @"MR", @"←", @"⌫", @"ans", @","] containsObject:key]) return [UIColor colorWithRed:0.30 green:0.32 blue:0.35 alpha:1.0];
    return [UIColor colorWithRed:0.16 green:0.19 blue:0.24 alpha:1.0];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    BOOL landscape = width > height;
    self.landscape = landscape;

    CGFloat top = MAX(20.0, self.topLayoutGuide.length) + (landscape ? 4.0 : 8.0);
    CGFloat bottom = MAX(landscape ? 6.0 : 8.0, self.bottomLayoutGuide.length + (landscape ? 4.0 : 8.0));
    CGFloat sideMargin = landscape ? 24.0 : 16.0;
    CGFloat panelWidth = landscape ? width - 2.0 * sideMargin : MIN(width - 48.0, 680.0);
    CGFloat panelX = (width - panelWidth) / 2.0;

    // Yuqori qism: rejim tanlagich, ifoda satri, asosiy displey. Landscape da balandligi kamaytiriladi,
    // shunda tugmalarga ko'proq joy qoladi, displey esa butun kenglikda raqamlarni sig'diradi.
    CGFloat controlWidth = landscape ? MIN(panelWidth, 580.0) : panelWidth - 56.0;
    CGFloat controlHeight = landscape ? 30.0 : 36.0;
    CGFloat exprHeight = landscape ? 22.0 : 28.0;
    CGFloat displayHeight = landscape ? 72.0 : 78.0;
    self.modeControl.frame = CGRectMake((width - controlWidth) / 2.0, top, controlWidth, controlHeight);
    self.aboutButton.frame = CGRectMake(CGRectGetMaxX(self.modeControl.frame) + 6.0,
                                        top + (controlHeight - 44.0) / 2.0, 44.0, 44.0);
    BOOL prog = self.mode == 4;
    CGFloat infoHeight = prog ? (landscape ? 58.0 : 70.0) : 0.0;
    self.progInfo.hidden = !prog;
    self.progInfo.frame = CGRectMake(panelX + 8.0, CGRectGetMaxY(self.modeControl.frame) + 4.0, panelWidth - 16.0, infoHeight);
    CGFloat exprY = CGRectGetMaxY(self.modeControl.frame) + (landscape ? 2.0 : 9.0) + (prog ? infoHeight + 4.0 : 0.0);
    self.expressionLabel.font = [UIFont systemFontOfSize:landscape ? 18.0 : 23.0];
    self.expressionLabel.frame = CGRectMake(panelX + 8.0, exprY, panelWidth - 16.0, exprHeight);
    self.display.frame = CGRectMake(panelX + 8.0, CGRectGetMaxY(self.expressionLabel.frame) + (landscape ? 0.0 : -1.0), panelWidth - 16.0, displayHeight);
    [self updateDisplayFont];

    CGFloat keyTop = CGRectGetMaxY(self.display.frame) + (landscape ? 4.0 : 10.0);
    self.keyPad.frame = CGRectMake(0.0, keyTop, width, MAX(0.0, height - keyTop - bottom));

    NSArray *rows = [self rowsForMode:self.mode];
    NSInteger columns = self.mode == 0 ? 4 : (self.mode == 2 ? 6 : (self.mode == 3 ? 7 : (self.mode == 4 ? 6 : 5)));
    CGFloat gap = landscape ? 8.0 : 10.0;
    CGFloat availableHeight = self.keyPad.bounds.size.height;
    CGFloat heightLimit = (availableHeight - gap * (rows.count + 1)) / rows.count;
    CGFloat cellWidth, cellHeight, gridWidth;
    if (landscape) {
        // Landscape: tugmalar kenglikka cho'ziladi (kapsula shakli), balandligi mavjud joyga moslanadi.
        cellHeight = floor(MAX(34.0, MIN(112.0, heightLimit)));
        gridWidth = MIN(panelWidth, 1100.0);
        cellWidth = (gridWidth - gap * (columns - 1)) / columns;
        cellWidth = MIN(cellWidth, cellHeight * (columns <= 5 ? 1.9 : 2.3));
        gridWidth = columns * cellWidth + gap * (columns - 1);
    } else {
        CGFloat widthLimit = (panelWidth - gap * (columns - 1)) / columns;
        cellHeight = MAX(48.0, MIN(132.0, MIN(heightLimit, widthLimit)));
        gridWidth = columns * cellHeight + gap * (columns - 1);
        cellWidth = (gridWidth - gap * (columns - 1)) / columns;
    }
    CGFloat side = (width - gridWidth) / 2.0;
    CGFloat contentHeight = gap + rows.count * (cellHeight + gap);
    if (!landscape) {
        // Portrait: tugmalar pastga yopishadi, displey va ifoda satri ularning tepasiga tushadi.
        // Ortiqcha bo'sh joy displey bilan rejim tanlagich orasida qoladi (oddiy kalkulyatordagidek).
        CGFloat newKeyTop = height - bottom - contentHeight;
        self.keyPad.frame = CGRectMake(0.0, newKeyTop, width, contentHeight);
        CGRect displayFrame = self.display.frame;
        displayFrame.origin.y = newKeyTop - 2.0 - displayFrame.size.height;
        self.display.frame = displayFrame;
        CGRect exprFrame = self.expressionLabel.frame;
        exprFrame.origin.y = displayFrame.origin.y - exprFrame.size.height;
        self.expressionLabel.frame = exprFrame;
        if (prog) {
            CGRect infoFrame = self.progInfo.frame;
            infoFrame.origin.y = exprFrame.origin.y - infoFrame.size.height;
            self.progInfo.frame = infoFrame;
        }
        availableHeight = contentHeight;
    }
    CGFloat verticalOffset = MAX(0.0, (availableHeight - contentHeight) / 2.0);
    NSUInteger buttonIndex = 0;
    for (NSUInteger rowIndex = 0; rowIndex < rows.count; rowIndex++) {
        NSArray *row = rows[rowIndex];
        NSUInteger occupiedColumns = 0;
        for (NSString *title in row) if (title.length > 0) occupiedColumns++;
        CGFloat leadingColumnOffset = (columns - occupiedColumns) / 2.0;
        for (NSUInteger column = 0; column < row.count; column++) {
            if ([row[column] length] == 0) continue;
            UIButton *button = self.keyButtons[buttonIndex++];
            CGFloat bw = landscape ? floor(cellWidth) : floor(MIN(cellWidth, cellHeight));
            CGFloat bh = floor(cellHeight);
            if (!landscape) bh = bw;
            CGFloat cellX = side + (column + leadingColumnOffset) * (cellWidth + gap);
            CGFloat cellY = verticalOffset + gap + rowIndex * (cellHeight + gap);
            button.frame = CGRectMake(floor(cellX + (cellWidth - bw) / 2.0),
                                      floor(cellY + (cellHeight - bh) / 2.0), bw, bh);
            [self applyBackgroundToButton:button width:bw height:bh];
            [self applyFontToButton:button];
        }
    }
}

// Tugma shrifti tugma balandligiga va yozuv uzunligiga qarab tanlanadi (landscape da past tugmalarga ham sig'adi).
- (void)applyFontToButton:(UIButton *)button {
    CGFloat base = self.mode >= 2 ? 21.0 : 25.0;
    if (self.landscape) base += 5.0;
    CGFloat limit = floor(MIN(button.bounds.size.height, button.bounds.size.width) * (self.landscape ? 0.46 : 0.4));
    CGFloat size = MIN(base, limit);
    NSString *title = button.currentTitle;
    NSUInteger length = title.length;
    if (length >= 3) size = MIN(size, floor(button.bounds.size.width / (length * 0.62)));
    // Bir belgili amal/belgi tugmalari (÷ × − + ^ ! % ( ) ,) tipografiyada kichik ko'rinadi: kattalashtiramiz.
    if (length == 1 && ![title rangeOfCharacterFromSet:[NSCharacterSet alphanumericCharacterSet]].length && ![title isEqualToString:@"⌫"] && ![title isEqualToString:@"←"]) {
        size = MIN(size * 1.3, floor(MIN(button.bounds.size.height, button.bounds.size.width) * 0.6));
    }
    size = MAX(11.0, size);
    button.titleLabel.font = [UIFont systemFontOfSize:size weight:UIFontWeightMedium];
}

- (void)showAbout {
    AboutViewController *about = [[AboutViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:about];
    nav.navigationBar.barStyle = UIBarStyleBlack;
    nav.navigationBar.translucent = NO;
    nav.navigationBar.tintColor = [UIColor colorWithRed:0.19 green:0.67 blue:0.98 alpha:1.0];
    nav.modalPresentationStyle = UIModalPresentationFormSheet;
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)resetState {
    [self.expression setString:@""];
    [self.ifoda setString:@""];
    self.ifodaDone = NO;
    self.entry = @"0";
    self.startsNewEntry = YES;
    self.openParentheses = 0;
    self.hasLastOperation = NO;
    self.lastOperator = nil;
    self.lastOperand = 0.0;
    self.expressionLabel.text = @"";
    [self setDisplayText:@"0"];
    [self progClear];
    if (self.mode == 4) [self progRefresh];
}

// Rejim almashganda hisoblagich holati to'liq tozalanadi (eski ifoda yangi rejimga o'tib qolmasin).
- (void)modeChanged:(UISegmentedControl *)sender {
    [self rebuildKeys];
    [self resetState];
}

// Kapsula (yoki w == h bo'lsa doira) shaklidagi cho'ziladigan rasm. cornerRadius/masksToBounds ishlatilmaydi.
- (UIImage *)pillImageWithColor:(UIColor *)color width:(CGFloat)width height:(CGFloat)height {
    BOOL circle = fabs(width - height) < 1.0;
    NSString *cacheKey = [NSString stringWithFormat:@"%@|%.0f|%@", circle ? @"c" : @"p", height, color];
    UIImage *image = self.imageCache[cacheKey];
    if (image) return image;
    CGFloat imageWidth = circle ? height : height + 2.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(imageWidth, height), NO, 0.0);
    [color setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0.0, 0.0, imageWidth, height) cornerRadius:height / 2.0] fill];
    image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (!circle) {
        CGFloat cap = floor(height / 2.0);
        image = [image resizableImageWithCapInsets:UIEdgeInsetsMake(0.0, cap, 0.0, cap) resizingMode:UIImageResizingModeStretch];
    }
    self.imageCache[cacheKey] = image;
    return image;
}

- (void)applyBackgroundToButton:(UIButton *)button width:(CGFloat)width height:(CGFloat)height {
    UIColor *normal = [self colorForKey:button.currentTitle];
    CGFloat r = 0.0, g = 0.0, b = 0.0, a = 0.0;
    if (![normal getRed:&r green:&g blue:&b alpha:&a]) {
        CGFloat w = 0.0;
        [normal getWhite:&w alpha:&a];
        r = g = b = w;
    }
    // Eski 0.68 alpha ko'rinishiga teng: rangni fon rangiga 32% aralashtirish.
    UIColor *pressed = [UIColor colorWithRed:r * 0.68 + 0.055 * 0.32
                                       green:g * 0.68 + 0.067 * 0.32
                                        blue:b * 0.68 + 0.09 * 0.32 alpha:1.0];
    [button setBackgroundImage:[self pillImageWithColor:normal width:width height:height] forState:UIControlStateNormal];
    [button setBackgroundImage:[self pillImageWithColor:pressed width:width height:height] forState:UIControlStateHighlighted];
}

- (UIFont *)displayFontOfSize:(NSInteger)size {
    UIFont *font = self.fontCache[@(size)];
    if (!font) {
        font = [UIFont systemFontOfSize:size weight:UIFontWeightLight];
        self.fontCache[@(size)] = font;
    }
    return font;
}

// adjustsFontSizeToFitWidth har bosishda matnni o'lchaydi (iPad 4 da qimmat).
// O'rniga belgilar soniga qarab kesh qilingan shriftni tanlaymiz.
- (void)updateDisplayFont {
    CGFloat available = self.display.bounds.size.width;
    CGFloat availableHeight = self.display.bounds.size.height;
    NSUInteger length = MAX(1, self.display.text.length);
    NSInteger size = (NSInteger)floor(available / (length * 0.6));
    NSInteger maxSize = MIN(64, (NSInteger)floor(availableHeight * 0.88));
    size = MAX(self.mode == 4 ? 14 : 22, MIN(maxSize, size)) & ~1;
    if (size != self.displayFontSize) {
        self.displayFontSize = size;
        self.display.font = [self displayFontOfSize:size];
    }
}

- (void)setDisplayText:(NSString *)text {
    if ([text isEqualToString:self.display.text]) return;
    self.display.text = text;
    [self updateDisplayFont];
}

- (NSString *)cleanNumber:(double)value {
    if (!isfinite(value)) return @"Error";
    // Faqat suzuvchi nuqta qoldig'ini (sin(180), 0.1+0.2-0.3) nolga tenglaymiz.
    if (fabs(value) < 1e-14) value = 0.0;
    NSString *text = [NSString stringWithFormat:@"%.10g", value];
    return text;
}

- (NSString *)normalizedExpression:(NSString *)text {
    NSMutableString *result = [text mutableCopy];
    [result replaceOccurrencesOfString:@"×" withString:@"*" options:0 range:NSMakeRange(0, result.length)];
    [result replaceOccurrencesOfString:@"÷" withString:@"/" options:0 range:NSMakeRange(0, result.length)];
    [result replaceOccurrencesOfString:@"−" withString:@"-" options:0 range:NSMakeRange(0, result.length)];
    [result replaceOccurrencesOfString:@"π" withString:@"pi" options:0 range:NSMakeRange(0, result.length)];
    [result replaceOccurrencesOfString:@"√" withString:@"sqrt" options:0 range:NSMakeRange(0, result.length)];
    return result;
}

// Barcha rejimlar bitta C yadrosi (CalcCore.h) orqali hisoblaydi.
- (double)evaluate:(NSString *)text {
    CalcCtx ctx;
    memset(&ctx, 0, sizeof ctx);
    ctx.degrees = self.degrees;
    ctx.ans = self.lastAnswer;
    ctx.rnd = drand48();
    return calc_eval([[self normalizedExpression:text] UTF8String], &ctx);
}

// ---- Ifoda rejimi: tugmalar matn kiritadi, "=" hisoblaydi ----

- (NSString *)ifodaInsertionForKey:(NSString *)key {
    if ([self isWordKey:key]) return [NSString stringWithFormat:@" %@ ", key];
    if ([key isEqualToString:@"x²"]) return @"^2";
    if ([key isEqualToString:@"√"]) return @"√(";
    if ([@[@"sin", @"cos", @"tan", @"asin", @"acos", @"atan", @"ln", @"log"] containsObject:key]) return [key stringByAppendingString:@"("];
    return key;
}

- (NSString *)ifodaBalanced {
    NSMutableString *text = [self.ifoda mutableCopy];
    NSInteger open = 0;
    for (NSUInteger i = 0; i < text.length; i++) {
        unichar ch = [text characterAtIndex:i];
        if (ch == '(') open++;
        else if (ch == ')' && open > 0) open--;
    }
    while (open-- > 0) [text appendString:@")"];
    return text;
}

- (void)ifodaPreview {
    self.expressionLabel.text = self.ifoda;
    if (self.ifoda.length == 0) { [self setDisplayText:@"0"]; return; }
    double value = [self evaluate:[self ifodaBalanced]];
    [self setDisplayText:isfinite(value) ? [self cleanNumber:value] : @""];
}

- (void)ifodaKeyPressed:(UIButton *)sender key:(NSString *)key {
    if ([key isEqualToString:@"DEG"] || [key isEqualToString:@"RAD"]) {
        self.degrees = !self.degrees;
        [sender setTitle:self.degrees ? @"DEG" : @"RAD" forState:UIControlStateNormal];
        [self applyFontToButton:sender];
        if (!self.ifodaDone) [self ifodaPreview];
        return;
    }
    if ([key isEqualToString:@"AC"]) { [self resetState]; return; }
    if ([key isEqualToString:@"="]) {
        if (self.ifoda.length == 0 || self.ifodaDone) return;
        NSString *complete = [self ifodaBalanced];
        double value = [self evaluate:complete];
        self.expressionLabel.text = [complete stringByAppendingString:@" ="];
        if (isfinite(value)) { self.lastAnswer = value; [self setDisplayText:[self cleanNumber:value]]; }
        else [self setDisplayText:@"Error"];
        [self.ifoda setString:@""];
        self.ifodaDone = YES;
        return;
    }
    if ([key isEqualToString:@"⌫"]) {
        if (self.ifodaDone) { [self resetState]; return; }
        NSUInteger length = self.ifoda.length;
        if (length == 0) return;
        // Butun tokenni o'chiradi: " mod ", "sin(", "ans" va h.k.; aks holda bitta belgini.
        NSUInteger remove = 1;
        if ([self.ifoda hasSuffix:@" "] && length >= 2) {
            NSRange open = [self.ifoda rangeOfString:@" " options:NSBackwardsSearch range:NSMakeRange(0, length - 1)];
            remove = open.location == NSNotFound ? 1 : length - open.location;
        } else {
            for (NSString *token in @[@"asin(", @"acos(", @"atan(", @"sin(", @"cos(", @"tan(", @"log(", @"ln(", @"√(", @"ans"]) {
                if ([self.ifoda hasSuffix:token]) { remove = token.length; break; }
            }
        }
        [self.ifoda deleteCharactersInRange:NSMakeRange(length - remove, remove)];
        [self ifodaPreview];
        return;
    }
    BOOL continuesAnswer = [@[@"+", @"−", @"×", @"÷", @"^", @"!", @"%", @"x²"] containsObject:key] || [self isWordKey:key];
    if (self.ifodaDone) {
        [self.ifoda setString:continuesAnswer ? @"ans" : @""];
        self.ifodaDone = NO;
    }
    if (self.ifoda.length < 200) [self.ifoda appendString:[self ifodaInsertionForKey:key]];
    [self ifodaPreview];
}

// ---- Programmer rejimi: butun sonlar (8/16/32/64 bit), HEX/DEC/OCT/BIN ----

- (unsigned long long)progMask {
    return self.progBits >= 64 ? ~0ULL : ((1ULL << self.progBits) - 1ULL);
}

// Qiymatni tanlangan bit kengligiga (ishorali) keltiradi.
- (long long)progWrap:(long long)value {
    if (self.progBits >= 64) return value;
    unsigned long long mask = [self progMask];
    unsigned long long u = (unsigned long long)value & mask;
    if (u & (1ULL << (self.progBits - 1))) u |= ~mask;
    return (long long)u;
}

- (NSString *)progBaseName {
    switch (self.progBase) {
        case 16: return @"HEX";
        case 8: return @"OCT";
        case 2: return @"BIN";
        default: return @"DEC";
    }
}

- (NSString *)progString:(long long)value base:(NSInteger)base grouped:(BOOL)grouped {
    if (base == 10) return [NSString stringWithFormat:@"%lld", value];
    unsigned long long u = (unsigned long long)value & [self progMask];
    if (u == 0) return @"0";
    char digits[72];
    int n = 0;
    while (u > 0 && n < 70) {
        int d = (int)(u % (unsigned long long)base);
        digits[n++] = (char)(d < 10 ? '0' + d : 'A' + d - 10);
        u /= (unsigned long long)base;
    }
    NSMutableString *text = [NSMutableString string];
    for (int i = n - 1; i >= 0; i--) {
        [text appendFormat:@"%c", digits[i]];
        if (grouped && i > 0 && i % 4 == 0) [text appendString:@" "];
    }
    return text;
}

- (long long)progCurrent {
    return (self.progHasEntry || !self.progOp) ? self.progEntry : self.progAcc;
}

- (void)progClear {
    self.progAcc = 0;
    self.progEntry = 0;
    self.progOp = nil;
    self.progHasEntry = NO;
    self.progError = NO;
}

- (void)updateProgKeyStates {
    BOOL prog = self.mode == 4;
    for (UIButton *button in self.keyButtons) {
        NSString *title = button.currentTitle;
        BOOL enabled = YES;
        if (prog && title.length == 1) {
            unichar ch = [title characterAtIndex:0];
            NSInteger value = -1;
            if (ch >= '0' && ch <= '9') value = ch - '0';
            else if (ch >= 'A' && ch <= 'F') value = ch - 'A' + 10;
            if (value >= 0) enabled = value < self.progBase;
        }
        if (button.enabled != enabled) button.enabled = enabled;
    }
}

- (void)progRefresh {
    if (self.progError) {
        [self setDisplayText:@"Error"];
        self.expressionLabel.text = @"";
        self.progInfo.attributedText = nil;
        return;
    }
    long long current = [self progCurrent];
    [self setDisplayText:[self progString:current base:self.progBase grouped:NO]];
    self.expressionLabel.text = self.progOp
        ? [NSString stringWithFormat:@"%@ %@", [self progString:self.progAcc base:self.progBase grouped:NO], self.progOp] : @"";

    UIFont *font = [UIFont fontWithName:@"Menlo-Regular" size:self.landscape ? 12.0 : 14.0] ?: [UIFont systemFontOfSize:self.landscape ? 12.0 : 14.0];
    UIColor *accent = [UIColor colorWithRed:0.19 green:0.67 blue:0.98 alpha:1.0];
    UIColor *dim = [UIColor colorWithWhite:0.63 alpha:1.0];
    NSArray *names = @[@"HEX", @"DEC", @"OCT", @"BIN"];
    NSArray *bases = @[@16, @10, @8, @2];
    NSMutableAttributedString *info = [[NSMutableAttributedString alloc] init];
    for (NSUInteger i = 0; i < names.count; i++) {
        NSInteger base = [bases[i] integerValue];
        NSString *line = [NSString stringWithFormat:@"%@  %@%@", names[i], [self progString:current base:base grouped:base == 2], i + 1 < names.count ? @"\n" : @""];
        NSDictionary *attributes = @{NSFontAttributeName: font, NSForegroundColorAttributeName: base == self.progBase ? accent : dim};
        [info appendAttributedString:[[NSAttributedString alloc] initWithString:line attributes:attributes]];
    }
    self.progInfo.attributedText = info;
}

- (void)progFail {
    self.progAcc = 0;
    self.progEntry = 0;
    self.progOp = nil;
    self.progHasEntry = NO;
    self.progError = YES;
    [self progRefresh];
}

- (BOOL)progApply:(NSString *)op left:(long long)a right:(long long)b result:(long long *)out {
    unsigned long long ua = (unsigned long long)a, ub = (unsigned long long)b;
    long long r = 0;
    if ([op isEqualToString:@"+"]) r = (long long)(ua + ub);
    else if ([op isEqualToString:@"−"]) r = (long long)(ua - ub);
    else if ([op isEqualToString:@"×"]) r = (long long)(ua * ub);
    else if ([op isEqualToString:@"÷"]) {
        if (b == 0) return NO;
        r = b == -1 ? (long long)(0ULL - ua) : a / b;
    } else if ([op isEqualToString:@"MOD"]) {
        if (b == 0) return NO;
        r = b == -1 ? 0 : a % b;
    }
    else if ([op isEqualToString:@"AND"]) r = a & b;
    else if ([op isEqualToString:@"OR"]) r = a | b;
    else if ([op isEqualToString:@"XOR"]) r = a ^ b;
    else if ([op isEqualToString:@"SHL"]) r = (b < 0 || b >= self.progBits) ? 0 : (long long)(ua << b);
    else if ([op isEqualToString:@"SHR"]) r = (b < 0 || b >= self.progBits) ? (a < 0 ? -1 : 0) : (a >> b);
    else return NO;
    *out = [self progWrap:r];
    return YES;
}

- (void)progKeyPressed:(UIButton *)sender key:(NSString *)key {
    if (self.progError) [self progClear];

    if ([key isEqualToString:@"AC"]) { [self progClear]; [self progRefresh]; return; }

    NSInteger newBase = [key isEqualToString:@"HEX"] ? 16 : [key isEqualToString:@"DEC"] ? 10 : [key isEqualToString:@"OCT"] ? 8 : [key isEqualToString:@"BIN"] ? 2 : 0;
    if (newBase) {
        self.progBase = newBase;
        [self updateProgKeyStates];
        [self.view setNeedsLayout];   // aktiv tugma rangini yangilaydi
        [self progRefresh];
        return;
    }
    if (key.length >= 2 && [key hasSuffix:@"b"] && [key characterAtIndex:0] >= '0' && [key characterAtIndex:0] <= '9') {
        self.progBits = self.progBits == 8 ? 16 : self.progBits == 16 ? 32 : self.progBits == 32 ? 64 : 8;
        self.progEntry = [self progWrap:self.progEntry];
        self.progAcc = [self progWrap:self.progAcc];
        [sender setTitle:[NSString stringWithFormat:@"%ldb", (long)self.progBits] forState:UIControlStateNormal];
        [self applyFontToButton:sender];
        [self progRefresh];
        return;
    }

    if (key.length == 1) {
        unichar ch = [key characterAtIndex:0];
        NSInteger digit = -1;
        if (ch >= '0' && ch <= '9') digit = ch - '0';
        else if (ch >= 'A' && ch <= 'F') digit = ch - 'A' + 10;
        if (digit >= 0) {
            if (digit >= self.progBase) return;
            if (!self.progHasEntry) { self.progEntry = 0; self.progHasEntry = YES; }
            if (self.progBase == 10) {
                long long n;
                if (__builtin_mul_overflow(self.progEntry, 10LL, &n)) return;
                if (self.progEntry < 0 ? __builtin_sub_overflow(n, (long long)digit, &n) : __builtin_add_overflow(n, (long long)digit, &n)) return;
                if ([self progWrap:n] != n) return;   // tanlangan kenglikka sig'maydi
                self.progEntry = n;
            } else {
                unsigned long long mask = [self progMask];
                unsigned long long u = (unsigned long long)self.progEntry & mask;
                if (u > (mask - (unsigned long long)digit) / (unsigned long long)self.progBase) return;
                self.progEntry = [self progWrap:(long long)(u * (unsigned long long)self.progBase + (unsigned long long)digit)];
            }
            [self progRefresh];
            return;
        }
    }

    if ([key isEqualToString:@"±"] || [key isEqualToString:@"NOT"]) {
        long long current = [self progCurrent];
        self.progEntry = [self progWrap:[key isEqualToString:@"NOT"] ? ~current : (long long)(0ULL - (unsigned long long)current)];
        self.progHasEntry = YES;
        [self progRefresh];
        return;
    }
    if ([key isEqualToString:@"⌫"]) {
        if (self.progHasEntry) {
            if (self.progBase == 10) self.progEntry /= 10;
            else self.progEntry = [self progWrap:(long long)(((unsigned long long)self.progEntry & [self progMask]) / (unsigned long long)self.progBase)];
        }
        [self progRefresh];
        return;
    }
    if ([key isEqualToString:@"="]) {
        if (!self.progOp) return;
        long long right = self.progHasEntry ? self.progEntry : self.progAcc, result = 0;
        if (![self progApply:self.progOp left:self.progAcc right:right result:&result]) { [self progFail]; return; }
        self.progAcc = result;
        self.progEntry = result;
        self.progOp = nil;
        self.progHasEntry = NO;
        [self progRefresh];
        return;
    }
    if ([self isBinaryOperator:key] || [@[@"AND", @"OR", @"XOR", @"SHL", @"SHR", @"MOD"] containsObject:key]) {
        if (self.progOp && self.progHasEntry) {
            long long result = 0;
            if (![self progApply:self.progOp left:self.progAcc right:self.progEntry result:&result]) { [self progFail]; return; }
            self.progAcc = result;
        } else if (!self.progOp) {
            self.progAcc = self.progEntry;
        }
        self.progOp = key;
        self.progHasEntry = NO;
        [self progRefresh];
    }
}

- (void)refreshDisplay {
    // entry allaqachon ko'rsatishga tayyor satr (raqam kiritilayotganda "0." yoki "1.50" ham to'g'ri chiqadi).
    if (self.entry.length > 0) [self setDisplayText:self.entry];
    NSString *preview = self.expression;
    if (!self.startsNewEntry && self.entry.length) preview = [self.expression stringByAppendingString:self.entry];
    if (![preview isEqualToString:self.expressionLabel.text ?: @""]) self.expressionLabel.text = preview;
}

- (void)appendDigit:(NSString *)digit {
    if (self.startsNewEntry || [self.entry isEqualToString:@"Error"]) {
        if (self.expression.length == 0) self.hasLastOperation = NO;
        self.entry = @"";
        self.startsNewEntry = NO;
    }
    if (self.entry.length < 24) self.entry = [self.entry stringByAppendingString:digit];
    if (self.entry.length == 0 || [self.entry isEqualToString:@"."]) self.entry = [@"0" stringByAppendingString:self.entry];
    [self refreshDisplay];
}

- (void)appendOperator:(NSString *)key {
    if (self.entry.length && (!self.startsNewEntry || self.expression.length == 0)) {
        // Manfiy asos qavsga olinadi: (-3)^2 = 9, aks holda -3^2 = -9 bo'lib qoladi.
        BOOL negativeBase = [key isEqualToString:@"xʸ"] && [self.entry hasPrefix:@"-"];
        [self.expression appendFormat:negativeBase ? @"(%@)" : @"%@", self.entry];
    }
    if (self.expression.length == 0 && self.entry.length == 0) [self.expression appendString:@"0"];
    if ([self.expression hasSuffix:@"+"] || [self.expression hasSuffix:@"−"] || [self.expression hasSuffix:@"×"] || [self.expression hasSuffix:@"÷"] || [self.expression hasSuffix:@"^"]) {
        [self.expression deleteCharactersInRange:NSMakeRange(self.expression.length - 1, 1)];
    }
    NSString *symbol = [key isEqualToString:@"xʸ"] ? @"^" : key;
    [self.expression appendString:symbol];
    self.lastOperator = symbol;
    self.hasLastOperation = YES;
    self.entry = @"";
    self.startsNewEntry = YES;
    [self refreshDisplay];
}

- (double)angleInput:(double)value {
    return self.degrees ? value * M_PI / 180.0 : value;
}

- (double)angleOutput:(double)value {
    return self.degrees ? value * 180.0 / M_PI : value;
}

- (void)applyUnary:(NSString *)key {
    double value = self.entry.doubleValue;
    double result = value;
    if ([key isEqualToString:@"±"]) result = -value;
    else if ([key isEqualToString:@"%"] ) result = value / 100.0;
    else if ([key isEqualToString:@"√"]) result = value < 0.0 ? NAN : sqrt(value);
    else if ([key isEqualToString:@"x²"]) result = value * value;
    else if ([key isEqualToString:@"1/x"]) result = value == 0.0 ? NAN : 1.0 / value;
    else if ([key isEqualToString:@"sin"]) result = sin([self angleInput:value]);
    else if ([key isEqualToString:@"cos"]) result = cos([self angleInput:value]);
    else if ([key isEqualToString:@"tan"]) result = tan([self angleInput:value]);
    else if ([key isEqualToString:@"asin"]) result = [self angleOutput:asin(value)];
    else if ([key isEqualToString:@"acos"]) result = [self angleOutput:acos(value)];
    else if ([key isEqualToString:@"atan"]) result = [self angleOutput:atan(value)];
    else if ([key isEqualToString:@"ln"]) result = value <= 0.0 ? NAN : log(value);
    else if ([key isEqualToString:@"log"]) result = value <= 0.0 ? NAN : log10(value);
    else if ([key isEqualToString:@"x!"]) {
        if (value < 0.0 || value > 170.0 || floor(value) != value) result = NAN;
        else { result = 1.0; for (NSInteger i = 2; i <= (NSInteger)value; i++) result *= i; }
    }
    self.entry = [self cleanNumber:result];
    self.startsNewEntry = NO;
    self.hasLastOperation = NO;
    [self refreshDisplay];
}

- (void)keyPressed:(UIButton *)sender {
    NSString *key = sender.currentTitle;
    // TouchUpInside faqat shu tugmada boshlangan bosish uchun keladi; qo'shimcha tekshiruv kerak emas
    // (eski activePressButton ikki barmoq bilan tez bosilganda bosishlarni yo'qotardi).
    if (self.mode == 3) { [self ifodaKeyPressed:sender key:key]; return; }
    if (self.mode == 4) { [self progKeyPressed:sender key:key]; return; }
    // "Error" holatida u ifodaga qo'shilib ketmasin.
    if ([self.entry isEqualToString:@"Error"]) {
        if ([key isEqualToString:@"←"] || [key isEqualToString:@"⌫"]) {
            self.entry = @"0"; self.startsNewEntry = YES; [self refreshDisplay]; return;
        }
        if ([key isEqualToString:@"."] || [key isEqualToString:@"("]) {
            self.entry = @""; self.startsNewEntry = YES;
        } else if (!([self isDigitKey:key] || [@[@"00", @"AC", @"DEG", @"RAD", @"π", @"e", @"MR", @"MC"] containsObject:key])) {
            return;
        }
    }
    if ([self isDigitKey:key] || [key isEqualToString:@"00"]) {
        if ([key isEqualToString:@"00"] && self.startsNewEntry) [self appendDigit:@"0"];
        else [self appendDigit:key];
        return;
    }
    if ([key isEqualToString:@"."]) {
        if (self.startsNewEntry) { if (self.expression.length == 0) self.hasLastOperation = NO; self.entry = @"0."; self.startsNewEntry = NO; }
        else if ([self.entry rangeOfString:@"."].location == NSNotFound) self.entry = [self.entry stringByAppendingString:@"."];
        [self refreshDisplay];
        return;
    }
    if ([key isEqualToString:@"AC"]) {
        [self.expression setString:@""]; self.entry = @"0"; self.startsNewEntry = YES; self.openParentheses = 0; self.hasLastOperation = NO;
        [self refreshDisplay]; return;
    }
    if ([key isEqualToString:@"←"] || [key isEqualToString:@"⌫"]) {
        if (self.startsNewEntry && self.expression.length) {
            unichar removed = [self.expression characterAtIndex:self.expression.length - 1];
            if (removed == ')') self.openParentheses++;
            else if (removed == '(') self.openParentheses--;
            [self.expression deleteCharactersInRange:NSMakeRange(self.expression.length - 1, 1)];
        }
        else if (self.entry.length > 1) self.entry = [self.entry substringToIndex:self.entry.length - 1];
        else self.entry = @"0";
        self.startsNewEntry = NO; [self refreshDisplay]; return;
    }
    if ([key isEqualToString:@"DEG"] || [key isEqualToString:@"RAD"]) {
        self.degrees = !self.degrees;
        [sender setTitle:self.degrees ? @"DEG" : @"RAD" forState:UIControlStateNormal];
        sender.accessibilityLabel = self.degrees ? @"Degrees" : @"Radians";
        return;
    }
    if ([key isEqualToString:@"π"] || [key isEqualToString:@"e"]) {
        if (self.expression.length == 0) self.hasLastOperation = NO;
        self.entry = [self cleanNumber:[key isEqualToString:@"π"] ? M_PI : M_E]; self.startsNewEntry = NO; [self refreshDisplay]; return;
    }
    if ([key isEqualToString:@"M+"]) { self.memoryValue += self.entry.doubleValue; return; }
    if ([key isEqualToString:@"M−"]) { self.memoryValue -= self.entry.doubleValue; return; }
    if ([key isEqualToString:@"MC"]) { self.memoryValue = 0.0; return; }
    if ([key isEqualToString:@"MR"]) { if (self.expression.length == 0) self.hasLastOperation = NO; self.entry = [self cleanNumber:self.memoryValue]; self.startsNewEntry = NO; [self refreshDisplay]; return; }
    if ([key isEqualToString:@"("]) {
        // Boshlang'ich "0" ko'paytuvchi emas; kiritilgan son yoki oldingi natija esa ko'paytuvchi.
        BOOL previousResult = self.expression.length == 0 && ![self.entry isEqualToString:@"0"];
        if (self.entry.length && (!self.startsNewEntry || previousResult)) [self.expression appendFormat:@"%@×", self.entry];
        [self.expression appendString:@"("]; self.openParentheses++;
        self.entry = @""; self.startsNewEntry = YES; [self refreshDisplay]; return;
    }
    if ([key isEqualToString:@")"]) {
        if (self.openParentheses > 0) {
            if (self.entry.length && !self.startsNewEntry) [self.expression appendString:self.entry];
            [self.expression appendString:@")"]; self.openParentheses--;
            self.entry = @""; self.startsNewEntry = YES; [self refreshDisplay];
        }
        return;
    }
    if ([self isBinaryOperator:key]) { [self appendOperator:key]; return; }
    if ([key isEqualToString:@"="]) {
        if (self.expression.length == 0 && !self.hasLastOperation) return;
        if (self.expression.length == 0 && self.startsNewEntry && self.hasLastOperation) {
            double left = self.entry.doubleValue;
            double result = NAN;
            if ([self.lastOperator isEqualToString:@"+"]) result = left + self.lastOperand;
            else if ([self.lastOperator isEqualToString:@"−"]) result = left - self.lastOperand;
            else if ([self.lastOperator isEqualToString:@"×"]) result = left * self.lastOperand;
            else if ([self.lastOperator isEqualToString:@"÷"]) result = self.lastOperand == 0.0 ? NAN : left / self.lastOperand;
            else if ([self.lastOperator isEqualToString:@"^"]) result = pow(left, self.lastOperand);
            self.expressionLabel.text = [NSString stringWithFormat:@"%@ %@ %@ =", self.entry, self.lastOperator, [self cleanNumber:self.lastOperand]];
            self.entry = [self cleanNumber:result];
            [self setDisplayText:self.entry];
            return;
        }
        NSMutableString *complete = [self.expression mutableCopy];
        if (self.entry.length && !self.startsNewEntry) [complete appendString:self.entry];
        while (self.openParentheses-- > 0) [complete appendString:@")"];
        self.openParentheses = 0;
        double result = [self evaluate:complete];
        if (isfinite(result)) self.lastAnswer = result;
        if (self.entry.length && !self.startsNewEntry && self.lastOperator.length) self.lastOperand = self.entry.doubleValue;
        self.expressionLabel.text = [NSString stringWithFormat:@"%@ =", complete];
        self.entry = [self cleanNumber:result];
        [self setDisplayText:self.entry];
        [self.expression setString:@""];
        self.startsNewEntry = YES;
        return;
    }
    [self applyUnary:key];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    self.window.rootViewController = [[CalculatorViewController alloc] init];
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}