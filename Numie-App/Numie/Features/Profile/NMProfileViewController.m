#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMProfileViewController.h"
#import "NMImageView.h"
#import "NMRouter.h"
#import "NMSnapshotViewModel.h"
#import "NMTagListView.h"
@interface NMProfileViewController ()
@property(nonatomic, strong) NMSnapshotViewModel *model;
@property(nonatomic, strong) UIScrollView *scroll;
@property(nonatomic, strong) UIStackView *content;
@property(nonatomic, strong) NSLayoutConstraint *controlsTop;
@property(nonatomic, strong) NSDate *refreshedAt;
@property(nonatomic, strong) CAGradientLayer *bottomFade, *topFade;
@property(nonatomic, strong) UIView *hero;
@end
@implementation NMProfileViewController
- (instancetype)init {
    if ((self = [super init]))
        _model = [[NMSnapshotViewModel alloc] initWithRepository:NMAppRepository.shared];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.profile";
    self.scroll = NMContentScrollView.new;
    self.scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.view addSubview:self.scroll];
    NMPin(self.scroll, self.view, UIEdgeInsetsZero);
    self.content = NMStack(UILayoutConstraintAxisVertical, 0);
    [self.scroll addSubview:self.content];
    self.content.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.content.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],
        [self.content.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],
        [self.content.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],
        [self.content.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor],
        [self.content.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]
    ]];
    self.scroll.refreshControl = NMRefreshControl.new;
    [self.scroll.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    __weak typeof(self) weakSelf = self;
    self.model.onChange = ^{
        [weakSelf render];
    };
    [self render];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.refreshedAt || -[self.refreshedAt timeIntervalSinceNow] > 15)
        [self refresh];
}
- (void)refresh {
    self.refreshedAt = NSDate.date;
    [self.model refresh];
}
- (void)open:(NSString *)route parameters:(NSDictionary *)parameters {
    [NMRouter openRoute:route parameters:parameters from:self modal:NO];
}
- (void)render {
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        [weakSelf renderContent];
    }];
}
- (void)renderContent {
    if (!self.isViewLoaded)
        return;
    CGPoint offset = self.scroll.contentOffset;
    for (UIView *v in self.content.arrangedSubviews) {
        [self.content removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    NMSnapshot *s = self.model.snapshot;
    if (self.model.loading && !s.profile) {
        NMPageStateView *loading = NMPageStateView.new;
        [loading showLoading];
        [self.content addArrangedSubview:loading];
        return;
    }
    NMProfile *p = s.profile;
    __weak typeof(self) weakSelf = self;
    self.hero = UIView.new;
    self.hero.backgroundColor = NMColor(0xefb6aa);
    [self.hero.heightAnchor constraintEqualToConstant:390].active = YES;
    NMImageView *image = NMImageView.new;
    image.backgroundColor = NMColor(0xefb6aa);
    [self.hero addSubview:image];
    NMPin(image, self.hero, UIEdgeInsetsZero);
    NSString *path = NMProfilePath(p.avatar, p.avatarPreset);
    [image loadPath:path];
    if (!path.length) {
        UILabel *initial =
            NMLabel(p.name.length ? [[p.name substringToIndex:1] uppercaseString] : @"N", 100, UIFontWeightBold);
        initial.textColor = [UIColor.whiteColor colorWithAlphaComponent:.65];
        initial.textAlignment = NSTextAlignmentCenter;
        [image addSubview:initial];
        NMPin(initial, image, UIEdgeInsetsZero);
    }
    self.topFade = CAGradientLayer.layer;
    self.topFade.colors =
        @[ (id)[UIColor.whiteColor colorWithAlphaComponent:.85].CGColor, (id)UIColor.clearColor.CGColor ];
    [self.hero.layer addSublayer:self.topFade];
    self.bottomFade = CAGradientLayer.layer;
    self.bottomFade.colors =
        @[ (id)UIColor.clearColor.CGColor, (id)[UIColor.blackColor colorWithAlphaComponent:.65].CGColor ];
    [self.hero.layer addSublayer:self.bottomFade];
    UIStackView *controls = NMStack(UILayoutConstraintAxisHorizontal, 8);
    NMButton *close = [NMButton button:@""
                                symbol:@"xmark"
                                action:^{
                                    [weakSelf goBack];
                                }];
    close.accessibilityLabel = NML(@"Close profile");
    NMButton *edit = [NMButton button:@""
                               symbol:@"pencil"
                               action:^{
                                   [weakSelf open:@"profileEdit" parameters:@{}];
                               }];
    edit.accessibilityLabel = NML(@"Edit profile");
    NMButton *settings = [NMButton button:@""
                                   symbol:@"gearshape"
                                   action:^{
                                       [weakSelf open:@"settings" parameters:@{}];
                                   }];
    settings.accessibilityLabel = NML(@"Settings");
    settings.backgroundColor = NMColor(0x171717);
    settings.tintColor = UIColor.whiteColor;
    [controls addArrangedSubview:close];
    [controls addArrangedSubview:UIView.new];
    [controls addArrangedSubview:edit];
    [controls addArrangedSubview:settings];
    for (NMButton *b in @[ close, edit, settings ])
        [b.widthAnchor constraintEqualToConstant:44].active = YES;
    [self.hero addSubview:controls];
    controls.translatesAutoresizingMaskIntoConstraints = NO;
    self.controlsTop = [controls.topAnchor constraintEqualToAnchor:self.hero.topAnchor
                                                          constant:self.view.safeAreaInsets.top + 8];
    [NSLayoutConstraint activateConstraints:@[
        self.controlsTop, [controls.leadingAnchor constraintEqualToAnchor:self.hero.leadingAnchor constant:15],
        [controls.trailingAnchor constraintEqualToAnchor:self.hero.trailingAnchor constant:-15]
    ]];
    UIStackView *name = NMStack(UILayoutConstraintAxisVertical, 8);
    UILabel *title = NMLabel(p.name, 29, UIFontWeightBold);
    title.textColor = UIColor.whiteColor;
    UILabel *city =
        NMLabel([@"⌖ " stringByAppendingString:p.city.length ? p.city : NML(@"Location not set")], 15, UIFontWeightRegular);
    city.textColor = UIColor.whiteColor;
    city.attributedText =
        NMSymbolText(@"mappin.circle", p.city.length ? p.city : NML(@"Location not set"), 15, UIColor.whiteColor);
    [name addArrangedSubview:title];
    [name addArrangedSubview:city];
    [self.hero addSubview:name];
    name.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [name.leadingAnchor constraintEqualToAnchor:self.hero.leadingAnchor constant:20],
        [name.trailingAnchor constraintEqualToAnchor:self.hero.trailingAnchor constant:-20],
        [name.bottomAnchor constraintEqualToAnchor:self.hero.bottomAnchor constant:-47]
    ]];
    [self.content addArrangedSubview:self.hero];
    [self.content setCustomSpacing:-30 afterView:self.hero];
    UIView *body = UIView.new;
    body.backgroundColor = UIColor.whiteColor;
    body.layer.cornerRadius = 30;
    body.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    UIStackView *stack = NMStack(UILayoutConstraintAxisVertical, 16);
    [body addSubview:stack];
    NMPin(stack, body, UIEdgeInsetsMake(17, 18, 48, 18));
    NSUInteger groups = 0;
    for (NMGroup *g in s.groups)
        if ([s.joined containsObject:g.name])
            groups++;
    UIStackView *stats = NMStack(UILayoutConstraintAxisHorizontal, 0);
    stats.distribution = UIStackViewDistributionFillEqually;
    NSArray *routes = @[ @"profileGroups", @"profileInterests", @"profileRSVPs" ],
            *labels = @[ @"Groups", @"Interests", @"RSVPs" ],
            *counts = @[ @(groups), @(p.interests.count), @(s.going.count) ];
    for (NSUInteger i = 0; i < labels.count; i++) {
        NSString *route = routes[i];
        NMButton *stat = [NMButton button:@""
                                   symbol:nil
                                   action:^{
                                       [weakSelf open:route parameters:@{}];
                                   }];
        stat.backgroundColor = UIColor.clearColor;
        stat.accessibilityLabel = NML(labels[i]);
        stat.accessibilityValue = [counts[i] stringValue];
        [stat.heightAnchor constraintEqualToConstant:58].active = YES;
        UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 4);
        copy.alignment = UIStackViewAlignmentCenter;
        copy.userInteractionEnabled = NO;
        UILabel *count = NMLabel([counts[i] stringValue], 24, UIFontWeightBold);
        UILabel *label = NMLabel(NML(labels[i]), 13, UIFontWeightRegular);
        label.textColor = NMAccent();
        [copy addArrangedSubview:count];
        [copy addArrangedSubview:label];
        [stat addSubview:copy];
        NMPin(copy, stat, UIEdgeInsetsZero);
        [stats addArrangedSubview:stat];
    }
    [stack addArrangedSubview:stats];
    UIView *line = UIView.new;
    line.backgroundColor = NMColor(0xeeeeee);
    [line.heightAnchor constraintEqualToConstant:1].active = YES;
    [stack addArrangedSubview:line];
    [stack addArrangedSubview:NMLabel(NML(@"I'm looking to ☆"), 17, UIFontWeightSemibold)];
    if (p.looking.count) {
        [stack addArrangedSubview:[[NMTagListView alloc] initWithTags:p.looking
                                                               action:^(NSString *tag) {
                                                                   [weakSelf open:@"profileField"
                                                                       parameters:@{@"field" : @"looking"}];
                                                               }]];
    } else
        [stack addArrangedSubview:[NMButton button:NML(@"Add what you're looking for")
                                            symbol:nil
                                            action:^{
                                                [weakSelf open:@"profileField" parameters:@{@"field" : @"looking"}];
                                            }]];
    [stack addArrangedSubview:NMLabel([NSString stringWithFormat:NML(@"Interests  %lu"), (unsigned long)p.interests.count],
                                      17, UIFontWeightSemibold)];
    if (p.interests.count) {
        [stack addArrangedSubview:[[NMTagListView alloc] initWithTags:p.interests
                                                               action:^(NSString *tag) {
                                                                   [weakSelf open:@"profileInterestsEdit"
                                                                       parameters:@{}];
                                                               }]];
    } else
        [stack addArrangedSubview:[NMButton button:NML(@"Add your interests")
                                            symbol:nil
                                            action:^{
                                                [weakSelf open:@"profileInterestsEdit" parameters:@{}];
                                            }]];
    UIView *about = UIView.new;
    about.backgroundColor = NMColor(0xfff8f5);
    about.layer.cornerRadius = 18;
    about.layer.borderColor = NMColor(0xf6e7e0).CGColor;
    about.layer.borderWidth = 1;
    UIStackView *aboutCopy = NMStack(UILayoutConstraintAxisVertical, 9);
    [aboutCopy addArrangedSubview:NMLabel(NML(@"About me"), 17, UIFontWeightSemibold)];
    UILabel *bio = NMLabel(p.bio.length ? p.bio : NML(@"Tell people a little about yourself."), 14, UIFontWeightRegular);
    bio.textColor = NMColor(0x726963);
    NSMutableParagraphStyle *paragraph = NSMutableParagraphStyle.new;
    paragraph.lineSpacing = 4;
    bio.attributedText = [[NSAttributedString alloc] initWithString:bio.text
                                                         attributes:@{NSParagraphStyleAttributeName : paragraph}];
    [aboutCopy addArrangedSubview:bio];
    [about addSubview:aboutCopy];
    NMPin(aboutCopy, about, UIEdgeInsetsMake(16, 16, 16, 16));
    [stack addArrangedSubview:about];
    if (self.model.error) {
        NMPageStateView *status = NMPageStateView.new;
        [status showMessage:self.model.error.localizedDescription
                      retry:^{
                          [weakSelf refresh];
                      }];
        [stack addArrangedSubview:status];
    }
    [self.content addArrangedSubview:body];
    if (!self.model.loading)
        [self.scroll.refreshControl endRefreshing];
    [self.view layoutIfNeeded];
    self.scroll.contentOffset = offset;
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.controlsTop.constant = self.view.safeAreaInsets.top + 8;
    self.topFade.frame = CGRectMake(0, 0, self.hero.bounds.size.width, 100);
    self.bottomFade.frame = CGRectMake(0, 175, self.hero.bounds.size.width, 215);
}
@end
