#import "NMLocalization.h"
#import "NMHomeCells.h"
#import "NMImageView.h"
@interface NMHomeEventCollectionCell ()
@property(nonatomic, strong) NMEventCardView *card;
@end
@implementation NMHomeEventCollectionCell
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled() ? 0 : .12
                          delay:0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         self.contentView.alpha = highlighted ? .72 : 1;
                     }
                     completion:nil];
}
- (void)configure:(NMEvent *)event share:(void (^)(void))share more:(void (^)(void))more {
    if (!self.card) {
        self.card = [[NMEventCardView alloc] initWithEvent:event open:nil share:share];
        [self.contentView addSubview:self.card];
        NMPin(self.card, self.contentView, UIEdgeInsetsZero);
    } else
        [self.card configureWithEvent:event share:share];
    [self.card setMoreAction:more];
    self.isAccessibilityElement=YES;
    self.accessibilityTraits=UIAccessibilityTraitButton;
    self.accessibilityCustomActions=@[[[UIAccessibilityCustomAction alloc]initWithName:NML(@"Event options") actionHandler:^BOOL(UIAccessibilityCustomAction *action){more();return YES;}],[[UIAccessibilityCustomAction alloc]initWithName:NML(@"Share event") actionHandler:^BOOL(UIAccessibilityCustomAction *action){share();return YES;}]];
    self.accessibilityLabel = [NML(@"Open ") stringByAppendingString:event.title];
    self.accessibilityIdentifier = [NSString stringWithFormat:@"numie.home.upcoming.%ld", (long)event.identifier];
}
- (void)prepareForReuse {
    [super prepareForReuse];
    self.accessibilityIdentifier = nil;
}
@end
@interface NMHomeGroupCollectionCell ()
@property(nonatomic, strong) NMImageView *cover;
@property(nonatomic, strong) UILabel *nameLabel;
@end
@implementation NMHomeGroupCollectionCell
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled() ? 0 : .12
                          delay:0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         self.contentView.alpha = highlighted ? .72 : 1;
                     }
                     completion:nil];
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 6);
        copy.alignment = UIStackViewAlignmentCenter;
        self.cover = NMImageView.new;
        self.cover.layer.cornerRadius = 15;
        [self.cover.widthAnchor constraintEqualToConstant:54].active = YES;
        [self.cover.heightAnchor constraintEqualToConstant:54].active = YES;
        self.nameLabel = NMLabel(@"", 10, UIFontWeightRegular);
        self.nameLabel.numberOfLines = 1;
        self.nameLabel.lineBreakMode=NSLineBreakByTruncatingTail;
        self.nameLabel.textAlignment = NSTextAlignmentCenter;
        self.nameLabel.textColor = NMAccent();
        [copy addArrangedSubview:self.cover];
        [copy addArrangedSubview:self.nameLabel];
        copy.userInteractionEnabled = NO;
        [self.contentView addSubview:copy];
        NMPin(copy, self.contentView, UIEdgeInsetsZero);
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
    }
    return self;
}
- (void)configure:(NMGroup *)group {
    [self.cover loadPath:NMCoverPath(group.cover, group.coverURL)];
    self.nameLabel.text = group.name;
    self.accessibilityLabel = [NML(@"Open ") stringByAppendingString:group.name];
    self.accessibilityIdentifier = [NSString stringWithFormat:@"numie.home.group.%ld", (long)group.identifier];
}
@end
@interface NMHomeEventTableCell ()
@property(nonatomic, strong) NMEventCardView *card;
@end
@implementation NMHomeEventTableCell
- (void)setHighlighted:(BOOL)highlighted animated:(BOOL)animated {
    [super setHighlighted:highlighted animated:animated];
    self.card.alpha = highlighted ? .72 : 1;
}
- (void)configure:(NMEvent *)event share:(void (^)(void))share more:(void (^)(void))more {
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    self.backgroundColor = UIColor.clearColor;
    if (!self.card) {
        self.card = [[NMEventCardView alloc] initWithEvent:event open:nil share:share];
        [self.contentView addSubview:self.card];
        NMPin(self.card, self.contentView, UIEdgeInsetsMake(6, 20, 6, 20));
    } else
        [self.card configureWithEvent:event share:share];
    [self.card setMoreAction:more];
    self.isAccessibilityElement=YES;
    self.accessibilityTraits=UIAccessibilityTraitButton;
    self.accessibilityCustomActions=@[[[UIAccessibilityCustomAction alloc]initWithName:NML(@"Event options") actionHandler:^BOOL(UIAccessibilityCustomAction *action){more();return YES;}],[[UIAccessibilityCustomAction alloc]initWithName:NML(@"Share event") actionHandler:^BOOL(UIAccessibilityCustomAction *action){share();return YES;}]];
    self.accessibilityLabel = [NML(@"Open ") stringByAppendingString:event.title];
    self.accessibilityIdentifier = [NSString stringWithFormat:@"numie.home.event.%ld", (long)event.identifier];
}
@end
