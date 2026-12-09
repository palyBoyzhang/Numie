#import "NMTagListView.h"
#import "NMDesign.h"
@interface NMTagListView ()
@property(nonatomic, strong) NSArray<UIButton *> *buttons;
@property(nonatomic) CGFloat measuredWidth, measuredHeight;
@property(nonatomic, strong) NSMutableArray<NSString *> *baseTitles;
@end
@implementation NMTagListView
- (instancetype)initWithTags:(NSArray<NSString *> *)tags action:(void (^)(NSString *))action {
    if ((self = [super initWithFrame:CGRectZero])) {
        NSMutableArray *buttons = NSMutableArray.new;
        self.baseTitles = NSMutableArray.new;
        NSDictionary *emoji = @{
            @"Practice Hobbies" : @"🎯",
            @"Socialize" : @"🥂",
            @"Make Friends" : @"👋",
            @"Professionally Network" : @"🤝",
            @"Learn Something New" : @"💡",
            @"New In Town" : @"📍",
            @"Empty Nesters" : @"🏡",
            @"Reading" : @"📚",
            @"Fiction and Non-Fiction Reading" : @"📖",
            @"Coffee and Tea Socials" : @"☕",
            @"Cooking" : @"🍳",
            @"Photography" : @"📸",
            @"Travel" : @"✈️",
            @"Live Music" : @"🎵",
            @"Technology" : @"💻",
            @"Art" : @"🎨",
            @"Creativity" : @"💡",
            @"Hiking" : @"🥾",
            @"New Parents" : @"🍼",
            @"Recently Retired" : @"🌴",
            @"College Students" : @"🎓",
            @"Career Change" : @"💼"
        };
        for (NSString *tag in tags) {
            if (![tag isKindOfClass:NSString.class])
                continue;
            UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
            [button setTitle:[NSString stringWithFormat:@"%@ %@", emoji[tag] ?: @"✨", tag]
                    forState:UIControlStateNormal];
            [button setTitleColor:NMAccent() forState:UIControlStateNormal];
            button.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
            button.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
            button.contentEdgeInsets = UIEdgeInsetsMake(6, 10, 6, 10);
            button.backgroundColor = NMColor(0xfff0ea);
            button.layer.borderWidth = 1;
            button.layer.borderColor = NMColor(0xf7c9bb).CGColor;
            button.layer.cornerRadius = 14;
            button.accessibilityLabel = tag;
            [self.baseTitles addObject:[button titleForState:UIControlStateNormal]];
            [button addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
                        if (action)
                            action(tag);
                    }]
                forControlEvents:UIControlEventTouchUpInside];
            if (!action) {
                button.userInteractionEnabled = NO;
                button.accessibilityTraits = UIAccessibilityTraitStaticText;
            }
            [self addSubview:button];
            [buttons addObject:button];
        }
        _buttons = buttons;
    }
    return self;
}
- (void)setSelectedTags:(NSSet<NSString *> *)selectedTags {
    _selectedTags = selectedTags.copy;
    for (NSUInteger i = 0; i < self.buttons.count; i++) {
        UIButton *button = self.buttons[i];
        BOOL selected = [selectedTags containsObject:button.accessibilityLabel];
        [button setTitle:[self.baseTitles[i] stringByAppendingString:selected ? @" ×" : @" +"]
                forState:UIControlStateNormal];
        button.backgroundColor = NMColor(selected ? 0xffc2cf : 0xfff0ea);
        button.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
        button.layer.borderColor = NMColor(selected ? 0xffa69b : 0xf7c9bb).CGColor;
    }
    [self invalidateIntrinsicContentSize];
    [self setNeedsLayout];
}
- (CGFloat)layoutButtons:(CGFloat)width apply:(BOOL)apply {
    CGFloat x = 0, y = 0, h = 0;
    for (UIButton *button in self.buttons) {
        CGSize size = [button sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)];
        size.width = MIN(width, ceil(size.width));
        size.height = MAX(29, ceil(size.height));
        if (x > 0 && x + size.width > width) {
            x = 0;
            y += h + 8;
            h = 0;
        }
        if (apply)
            button.frame = CGRectMake(x, y, size.width, size.height);
        x += size.width + 8;
        h = MAX(h, size.height);
    }
    return y + h;
}
- (CGSize)intrinsicContentSize {
    CGFloat width = self.bounds.size.width ?: UIScreen.mainScreen.bounds.size.width - 76;
    return CGSizeMake(UIViewNoIntrinsicMetric, [self layoutButtons:width apply:NO]);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat h = [self layoutButtons:self.bounds.size.width apply:YES];
    if (fabs(self.measuredWidth - self.bounds.size.width) > .5 || fabs(self.measuredHeight - h) > .5) {
        self.measuredWidth = self.bounds.size.width;
        self.measuredHeight = h;
        [self invalidateIntrinsicContentSize];
    }
}
@end
