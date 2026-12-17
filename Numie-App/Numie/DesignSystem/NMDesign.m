#import "NMLocalization.h"
#import "NMDesign.h"
#import <objc/runtime.h>
UIColor *NMColor(NSInteger h) {
    return [UIColor colorWithRed:((h >> 16) & 255) / 255.0
                           green:((h >> 8) & 255) / 255.0
                            blue:(h & 255) / 255.0
                           alpha:1];
}
UIColor *NMAccent(void) { return NMColor(0xb33355); }
NSAttributedString *NMSymbolText(NSString *symbol, NSString *text, CGFloat size, UIColor *color) {
    NSTextAttachment *attachment = NSTextAttachment.new;
    UIImage *image =
        [UIImage systemImageNamed:symbol
                withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:size
                                                                                  weight:UIImageSymbolWeightRegular]];
    attachment.image = [image imageWithTintColor:color renderingMode:UIImageRenderingModeAlwaysOriginal];
    attachment.bounds = CGRectMake(0, -2, size, size);
    NSMutableAttributedString *value = [[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];
    [value appendAttributedString:[[NSAttributedString alloc] initWithString:[@" " stringByAppendingString:text]]];
    return value;
}
UILabel *NMLabel(NSString *text, CGFloat size, UIFontWeight weight) {
    UILabel *l = UILabel.new;
    l.text = text;
    l.font = [UIFont systemFontOfSize:size weight:weight];
    l.textColor = NMColor(0x242425);
    l.numberOfLines = 0;
    return l;
}
UIStackView *NMStack(UILayoutConstraintAxis axis, CGFloat spacing) {
    UIStackView *s = UIStackView.new;
    s.axis = axis;
    s.spacing = spacing;
    return s;
}
void NMPin(UIView *c, UIView *p, UIEdgeInsets i) {
    c.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [c.topAnchor constraintEqualToAnchor:p.topAnchor constant:i.top],
        [c.leadingAnchor constraintEqualToAnchor:p.leadingAnchor constant:i.left],
        [c.trailingAnchor constraintEqualToAnchor:p.trailingAnchor constant:-i.right],
        [c.bottomAnchor constraintEqualToAnchor:p.bottomAnchor constant:-i.bottom]
    ]];
}
@interface NMButton ()
@property(nonatomic, strong) CAGradientLayer *gradientLayer;
@property(nonatomic,strong) NMLoadingMark *loadingMark;
@end
@implementation NMButton
+ (instancetype)button:(NSString *)title symbol:(NSString *)symbol action:(void (^)(void))action {
    NMButton *b = [self buttonWithType:UIButtonTypeCustom];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:NMAccent() forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    b.titleLabel.numberOfLines = 2;
    b.titleLabel.textAlignment = NSTextAlignmentCenter;
    b.titleLabel.adjustsFontSizeToFitWidth = YES;
    b.titleLabel.minimumScaleFactor = .85;
    if (symbol)
        [b setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    b.tintColor = NMAccent();
    b.backgroundColor = NMColor(0xfff0ea);
    b.layer.cornerRadius = 22;
    b.clipsToBounds = YES;
    b.contentEdgeInsets = UIEdgeInsetsMake(8, 12, 8, 12);
    if (symbol.length && title.length)
        b.imageEdgeInsets = UIEdgeInsetsMake(0, -5, 0, 5);
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [b.widthAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
           action();
       }]
        forControlEvents:UIControlEventTouchUpInside];
    return b;
}
- (void)setLoading:(BOOL)loading {
 _loading=loading;
 if(loading&&!self.loadingMark){self.loadingMark=NMLoadingMark.new;self.loadingMark.userInteractionEnabled=NO;[self addSubview:self.loadingMark];}
 self.loadingMark.animating=loading;self.loadingMark.hidden=!loading;self.userInteractionEnabled=!loading;
 self.titleLabel.alpha=loading?0:1;self.imageView.alpha=loading?0:1;[self setNeedsLayout];
}
- (void)setGradient:(BOOL)gradient {
    _gradient = gradient;
    if (gradient && !self.gradientLayer) {
        self.gradientLayer = CAGradientLayer.layer;
        // UIButton creates its image view lazily; keep the background behind it.
        self.gradientLayer.zPosition = -1;
        self.gradientLayer.colors = @[ (id)NMColor(0xff925f).CGColor, (id)NMColor(0xffc1df).CGColor ];
        [self.layer insertSublayer:self.gradientLayer atIndex:0];
    }
    self.gradientLayer.hidden = !gradient;
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.gradientLayer.frame = self.bounds;
    self.loadingMark.frame=CGRectMake((self.bounds.size.width-28)/2,(self.bounds.size.height-28)/2,28,28);
    CGFloat textWidth = MAX(1, self.bounds.size.width - self.contentEdgeInsets.left - self.contentEdgeInsets.right - (self.currentImage ? self.currentImage.size.width + 8 : 0));
    if (fabs(self.titleLabel.preferredMaxLayoutWidth - textWidth) > .5) {
        self.titleLabel.preferredMaxLayoutWidth = textWidth;
        [self invalidateIntrinsicContentSize];
    }
}
- (CGSize)intrinsicContentSize {
    CGSize size = [super intrinsicContentSize];
    if (self.titleLabel.preferredMaxLayoutWidth > 1 && self.currentTitle.length) {
        CGRect text = [self.currentTitle boundingRectWithSize:CGSizeMake(self.titleLabel.preferredMaxLayoutWidth, CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin attributes:@{NSFontAttributeName:self.titleLabel.font} context:nil];
        size.height = MAX(size.height, MIN(ceil(text.size.height), ceil(self.titleLabel.font.lineHeight * 2)) + self.contentEdgeInsets.top + self.contentEdgeInsets.bottom);
    }
    return size;
}
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    self.alpha = !self.enabled ? .45 : highlighted ? .7 : 1;
    if (!UIAccessibilityIsReduceMotionEnabled())
        [UIView
            animateWithDuration:.12
                          delay:0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         self.transform =
                             highlighted ? CGAffineTransformMakeScale(.97, .97) : CGAffineTransformIdentity;
                     }
                     completion:nil];
}
- (void)setEnabled:(BOOL)enabled {
    [super setEnabled:enabled];
    self.alpha = enabled ? 1 : .45;
}
@end
@implementation NMToast
+ (void)show:(NSString *)message inViewController:(UIViewController *)controller {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self show:message inViewController:controller];
        });
        return;
    }
    UIWindow *window = controller.view.window;
    if (!window || !message.length)
        return;
    static char key;
    UILabel *old = objc_getAssociatedObject(window, &key);
    [old removeFromSuperview];
    UILabel *label = NMLabel(message, 14, UIFontWeightMedium);
    label.accessibilityIdentifier = @"numie.toast";
    label.textColor = UIColor.whiteColor;
    label.backgroundColor = NMColor(0x29252a);
    label.textAlignment = NSTextAlignmentCenter;
    label.layer.cornerRadius = 16;
    label.clipsToBounds = YES;
    label.userInteractionEnabled = NO;
    label.accessibilityTraits = UIAccessibilityTraitStaticText;
    [window addSubview:label];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [label.centerXAnchor constraintEqualToAnchor:window.centerXAnchor],
        [label.leadingAnchor constraintGreaterThanOrEqualToAnchor:window.leadingAnchor constant:22],
        [label.trailingAnchor constraintLessThanOrEqualToAnchor:window.trailingAnchor constant:-22],
        [label.widthAnchor constraintEqualToAnchor:window.widthAnchor constant:-44],
        [label.topAnchor constraintEqualToAnchor:window.safeAreaLayoutGuide.topAnchor constant:12],
        [label.heightAnchor constraintGreaterThanOrEqualToConstant:52]
    ]];
    objc_setAssociatedObject(window, &key, label, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, message);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (objc_getAssociatedObject(window, &key) != label)
            return;
        [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled() ? 0 : .2
            animations:^{
                label.alpha = 0;
            }
            completion:^(BOOL finished) {
                [label removeFromSuperview];
                if (objc_getAssociatedObject(window, &key) == label)
                    objc_setAssociatedObject(window, &key, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }];
    });
}
@end
@interface NMPageStateView ()
@property(nonatomic, strong) UIStackView *content;
@property(nonatomic, strong) NMLoadingMark *spinner;
@property(nonatomic, strong) UILabel *message;
@property(nonatomic, strong) NMButton *retry;
@end
@implementation NMPageStateView
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.accessibilityIdentifier = @"numie.loading.page";
        self.axis = UILayoutConstraintAxisVertical;
        self.alignment = UIStackViewAlignmentFill;
        self.spacing = 0;
        self.layoutMargins = UIEdgeInsetsMake(24, 24, 24, 24);
        self.layoutMarginsRelativeArrangement = YES;
        // Background views receive the full table/collection height. Flexible,
        // equal spacers absorb it instead of stretching the last control.
        UIView *top = UIView.new, *bottom = UIView.new;
        top.userInteractionEnabled = bottom.userInteractionEnabled = NO;
        top.accessibilityElementsHidden = bottom.accessibilityElementsHidden = YES;
        _content = NMStack(UILayoutConstraintAxisVertical, 16);
        _content.alignment = UIStackViewAlignmentCenter;
        [self addArrangedSubview:top];
        [self addArrangedSubview:_content];
        [self addArrangedSubview:bottom];
        [NSLayoutConstraint activateConstraints:@[
            [top.heightAnchor constraintEqualToAnchor:bottom.heightAnchor],
            [top.heightAnchor constraintGreaterThanOrEqualToConstant:0]
        ]];
        _spinner = NMLoadingMark.new;
        [_spinner.widthAnchor constraintEqualToConstant:64].active = YES;
        [_spinner.heightAnchor constraintEqualToConstant:40].active = YES;
        _message = NMLabel(@"", 14, UIFontWeightRegular);
        _message.accessibilityIdentifier = @"numie.state.message";
        _message.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleSubheadline]
            scaledFontForFont:_message.font];
        _message.adjustsFontForContentSizeCategory = YES;
        [_message setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisVertical];
        _foregroundColor = NMColor(0x96857e);
        _message.textColor = _foregroundColor;
        _message.textAlignment = NSTextAlignmentCenter;
        [self.content addArrangedSubview:_spinner];
        [self.content addArrangedSubview:_message];
        [_message.widthAnchor constraintLessThanOrEqualToAnchor:self.content.widthAnchor].active = YES;
    }
    return self;
}
- (void)setForegroundColor:(UIColor *)color { _foregroundColor=color; self.message.textColor=color; }
- (void)showLoading {
    self.hidden = NO;
    self.message.text = NML(@"Loading…");
    self.spinner.hidden = NO;
    self.spinner.animating = YES;
    self.retry.hidden = YES;
}
- (void)showMessage:(NSString *)message retry:(void (^)(void))retry {
    self.hidden = NO;
    self.spinner.animating = NO;
    self.spinner.hidden = YES;
    self.message.text = message;
    if (self.retry) {
        [self.content removeArrangedSubview:self.retry];
        [self.retry removeFromSuperview];
        self.retry = nil;
    }
    if (retry) {
        self.retry = [NMButton button:NML(@"Try again") symbol:nil action:retry];
        self.retry.accessibilityIdentifier = @"numie.state.retry";
        self.retry.contentEdgeInsets = UIEdgeInsetsMake(12, 24, 12, 24);
        self.retry.titleLabel.numberOfLines = 0;
        self.retry.titleLabel.textAlignment = NSTextAlignmentCenter;
        self.retry.titleLabel.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleSubheadline]
            scaledFontForFont:self.retry.titleLabel.font];
        self.retry.titleLabel.adjustsFontForContentSizeCategory = YES;
        [self.retry setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisVertical];
        [self.content addArrangedSubview:self.retry];
        NSLayoutConstraint *width = [self.retry.widthAnchor constraintGreaterThanOrEqualToConstant:144];
        width.priority = UILayoutPriorityDefaultHigh;
        width.active = YES;
        [self.retry.widthAnchor constraintLessThanOrEqualToAnchor:self.content.widthAnchor].active = YES;
    }
}
@end
