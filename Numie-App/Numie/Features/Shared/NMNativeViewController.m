#import "NMLocalization.h"
#import "NMNativeViewController.h"
#import "NMImageView.h"
#import "NMModels.h"
// A separate delegate keeps subclasses' own gesture policies independent.
@interface NMBackgroundKeyboardDismissal : NSObject <UIGestureRecognizerDelegate>
@property(nonatomic,weak) UIView *root;
@end
@implementation NMBackgroundKeyboardDismissal
- (void)dismissKeyboard { [self.root endEditing:YES]; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldReceiveTouch:(UITouch *)touch {
    // Leave caret movement, selection, clear/eye buttons and controls untouched.
    for(UIView *view=touch.view;view;view=view.superview){
        if([view isKindOfClass:UITextField.class]||[view isKindOfClass:UITextView.class]||[view isKindOfClass:UIControl.class])return NO;
        if(view==self.root)break;
    }
    return YES;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {return YES;}
@end
@interface NMNativeViewController ()
@property(nonatomic, strong, readwrite) UIView *toolbar;
@property(nonatomic, strong, readwrite) UIStackView *toolbarActions;
@property(nonatomic, copy) void (^pendingContentUpdate)(void);
@property(nonatomic) BOOL contentUpdateScheduled;
@property(nonatomic,strong) NMBackgroundKeyboardDismissal *keyboardDismissal;
@end
@implementation NMNativeViewController
- (BOOL)hasTrackingControl:(UIView *)view {
    if ([view isKindOfClass:UIControl.class] && [(UIControl *)view isTracking])
        return YES;
    for (UIView *child in view.subviews)
        if ([self hasTrackingControl:child])
            return YES;
    return NO;
}
- (void)performContentUpdate:(void (^)(void))update {
    self.pendingContentUpdate = update;
    [self flushContentUpdate];
}
- (void)flushContentUpdate {
    if (!self.pendingContentUpdate)
        return;
    // Keep a pressed control alive through touch-up. A response may update its
    // data immediately, but must not replace the view halfway through a tap.
    if ([self hasTrackingControl:self.view]) {
        if (!self.contentUpdateScheduled) {
            self.contentUpdateScheduled = YES;
            __weak typeof(self) weakSelf = self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(.05 * NSEC_PER_SEC)), dispatch_get_main_queue(),
                           ^{
                               weakSelf.contentUpdateScheduled = NO;
                               [weakSelf flushContentUpdate];
                           });
        }
        return;
    }
    void (^update)(void) = self.pendingContentUpdate;
    self.pendingContentUpdate = nil;
    update();
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.whiteColor;
    self.keyboardDismissal=NMBackgroundKeyboardDismissal.new;
    self.keyboardDismissal.root=self.view;
    UITapGestureRecognizer *tap=[[UITapGestureRecognizer alloc]initWithTarget:self.keyboardDismissal action:@selector(dismissKeyboard)];
    tap.delegate=self.keyboardDismissal;tap.cancelsTouchesInView=NO;
    tap.delaysTouchesBegan=NO;tap.delaysTouchesEnded=NO;
    [self.view addGestureRecognizer:tap];
}
- (void)viewWillDisappear:(BOOL)animated {
    [self.view endEditing:YES];
    [super viewWillDisappear:animated];
}
- (void)configureTitle:(NSString *)title close:(BOOL)close {
    self.toolbar = UIView.new;
    self.toolbar.backgroundColor = UIColor.whiteColor;
    [self.view addSubview:self.toolbar];
    self.toolbar.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.toolbar.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.toolbar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.toolbar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.toolbar.heightAnchor constraintEqualToConstant:58]
    ]];
    __weak typeof(self) weakSelf = self;
    NMButton *back = [NMButton button:@""
                               symbol:close ? @"xmark" : @"chevron.left"
                               action:^{
                                   [weakSelf goBack];
                               }];
    back.accessibilityLabel = close ? NML(@"Close") : NML(@"Back");
    UILabel *label = NMLabel(title, 15, UIFontWeightSemibold);
    label.textAlignment = NSTextAlignmentCenter;
    label.isAccessibilityElement = YES;
    self.toolbarActions = NMStack(UILayoutConstraintAxisHorizontal, 6);
    self.toolbarActions.alignment=UIStackViewAlignmentCenter;
    for (UIView *v in @[ back, label, self.toolbarActions ]) {
        [self.toolbar addSubview:v];
        v.translatesAutoresizingMaskIntoConstraints = NO;
        [v.centerYAnchor constraintEqualToAnchor:self.toolbar.centerYAnchor].active = YES;
    }
    [NSLayoutConstraint activateConstraints:@[
        [back.leadingAnchor constraintEqualToAnchor:self.toolbar.leadingAnchor constant:14],
        [back.widthAnchor constraintEqualToConstant:44],
        [back.heightAnchor constraintEqualToConstant:44],
        [self.toolbarActions.heightAnchor constraintEqualToConstant:44],
        [label.centerXAnchor constraintEqualToAnchor:self.toolbar.centerXAnchor],
        [label.widthAnchor constraintLessThanOrEqualToAnchor:self.toolbar.widthAnchor multiplier:.6],
        [self.toolbarActions.trailingAnchor constraintEqualToAnchor:self.toolbar.trailingAnchor constant:-14]
    ]];
}
- (void)goBack {
    [self.view endEditing:YES];
    if (self.navigationController.transitionCoordinator)
        return;
    if (self.presentingViewController)
        [self dismissViewControllerAnimated:YES completion:nil];
    else
        [self.navigationController popViewControllerAnimated:YES];
}
@end
// Inset text keeps the calendar glyph away from the capsule edge at every width.
@interface NMEventDateLabel : UILabel
@end
@implementation NMEventDateLabel
- (void)drawTextInRect:(CGRect)rect { [super drawTextInRect:UIEdgeInsetsInsetRect(rect,UIEdgeInsetsMake(4,9,4,9))]; }
- (CGSize)intrinsicContentSize { CGSize size=[super intrinsicContentSize]; return CGSizeMake(size.width+18,size.height+8); }
@end
static NSAttributedString *NMCardDate(NMEvent *event) {
    NSString *value=event.dateText;
    NSDateFormatter *parser=NSDateFormatter.new;
    parser.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    parser.locale=NMAppLocale();parser.dateFormat=[NSDateFormatter dateFormatFromTemplate:@"yyyyMMMMEEEEd" options:0 locale:NMAppLocale()];
    NSDate *date=[parser dateFromString:value];
    if (date) { parser.locale=NMAppLocale();parser.dateFormat=[NSDateFormatter dateFormatFromTemplate:@"MMMEEEd" options:0 locale:NMAppLocale()]; value=[parser stringFromDate:date]; }
    return NMSymbolText(@"calendar",value,11,NMAccent());
}
@interface NMEventCardView ()
@property(nonatomic, strong) NMImageView *coverView;
@property(nonatomic, strong) UILabel *dateLabel, *timeLabel, *eventTitleLabel, *groupLabel;
@property(nonatomic, copy) void (^shareAction)(void), (^moreAction)(void);
@property(nonatomic, strong) NMButton *moreButton;
@end
@implementation NMEventCardView
- (void)setMoreAction:(void (^)(void))action {
    _moreAction = [action copy];
    if (!self.moreButton) {
        __weak typeof(self) weakSelf = self;
        self.moreButton = [NMButton button:@"" symbol:@"ellipsis" action:^{
            if (weakSelf.moreAction) weakSelf.moreAction();
        }];
        self.moreButton.accessibilityLabel = NML(@"Event options");
        self.moreButton.accessibilityIdentifier = @"numie.event.more";
        self.moreButton.backgroundColor = NMColor(0xfff0ea);
        [self addSubview:self.moreButton];
        self.moreButton.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [self.moreButton.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-10],
            [self.moreButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-58],
            [self.moreButton.widthAnchor constraintEqualToConstant:44],
            [self.moreButton.heightAnchor constraintEqualToConstant:44]
        ]];
    }
    self.moreButton.hidden = !action;
}
- (instancetype)initWithEvent:(NMEvent *)event open:(void (^)(void))open share:(void (^)(void))share {
    if ((self = [super initWithFrame:CGRectZero])) {
        self.backgroundColor = UIColor.whiteColor;
        self.layer.cornerRadius = 22;
        self.clipsToBounds = YES;
        self.layer.borderColor = NMColor(0xf0e5df).CGColor;
        self.layer.borderWidth = 1;
        self.accessibilityLabel = [NML(@"Open ") stringByAppendingString:event.title];
        self.accessibilityTraits = UIAccessibilityTraitButton;
        self.isAccessibilityElement = NO;
        self.shareAction = share;
        NMImageView *image = NMImageView.new;
        self.coverView = image;
        image.userInteractionEnabled = NO;
        [image loadPath:NMCoverPath(event.cover, event.coverURL)];
        [self addSubview:image];
        image.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [image.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [image.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [image.topAnchor constraintEqualToAnchor:self.topAnchor], [image.heightAnchor constraintEqualToConstant:126]
        ]];
        UILabel *date = NMEventDateLabel.new;
        date.font=[UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
        date.accessibilityIdentifier=@"numie.event.date";
        self.dateLabel = date;
        date.attributedText = NMCardDate(event);
        date.accessibilityLabel=event.dateText;
        date.backgroundColor = [NMColor(0xfff0e8) colorWithAlphaComponent:.94];
        date.textColor = NMAccent();
        date.layer.cornerRadius = 10;
        date.clipsToBounds = YES;
        date.numberOfLines = 1;
        date.userInteractionEnabled = NO;
        [self addSubview:date];
        date.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [date.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:10],
            [date.bottomAnchor constraintEqualToAnchor:image.bottomAnchor constant:-10],
            [date.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-10],
            [date.heightAnchor constraintEqualToConstant:28]
        ]];
        UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 7);
        copy.userInteractionEnabled = NO;
        copy.accessibilityElementsHidden = YES;
        UILabel *time =
            NMLabel([event.timeText componentsSeparatedByString:@" – "].firstObject ?: @"", 11, UIFontWeightMedium);
        self.timeLabel = time;
        time.textColor = NMAccent();
        UILabel *title = NMLabel(event.title, 16, UIFontWeightSemibold);
        self.eventTitleLabel = title;
        title.textColor = NMAccent();
        title.numberOfLines = 2;
        UILabel *group = NMLabel(event.groupName, 12, UIFontWeightRegular);
        self.groupLabel = group;
        group.textColor = NMColor(0x96857e);
        group.numberOfLines = 1;
        for (UIView *v in @[ time, title, group ])
            [copy addArrangedSubview:v];
        [self addSubview:copy];
        copy.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [copy.topAnchor constraintEqualToAnchor:image.bottomAnchor constant:12],
            [copy.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:14],
            [copy.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-110],
            [copy.bottomAnchor constraintLessThanOrEqualToAnchor:self.bottomAnchor constant:-14]
        ]];
        if (open) {
            UIButton *openButton = [UIButton buttonWithType:UIButtonTypeCustom];
            openButton.accessibilityLabel = self.accessibilityLabel;
            [openButton addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
                            open();
                        }]
                 forControlEvents:UIControlEventTouchUpInside];
            [self addSubview:openButton];
            NMPin(openButton, self, UIEdgeInsetsZero);
        }
        __weak typeof(self) weakSelf = self;
        NMButton *shareButton = [NMButton button:@""
                                          symbol:@"square.and.arrow.up"
                                          action:^{
                                              if (weakSelf.shareAction)
                                                  weakSelf.shareAction();
                                          }];
        shareButton.accessibilityLabel = NML(@"Share event");
        [self addSubview:shareButton];
        shareButton.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [shareButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-8],
            [shareButton.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-10],
            [shareButton.widthAnchor constraintEqualToConstant:44]
        ]];
    }
    return self;
}
- (void)configureWithEvent:(NMEvent *)event share:(void (^)(void))share {
    self.shareAction = share;
    [self.coverView loadPath:NMCoverPath(event.cover, event.coverURL)];
    self.dateLabel.attributedText = NMCardDate(event);
    self.dateLabel.accessibilityLabel=event.dateText;
    self.timeLabel.text = [event.timeText componentsSeparatedByString:@" – "].firstObject ?: @"";
    self.eventTitleLabel.text = event.title;
    self.groupLabel.text = event.groupName;
    self.accessibilityLabel = [NML(@"Open ") stringByAppendingString:event.title];
}
@end
