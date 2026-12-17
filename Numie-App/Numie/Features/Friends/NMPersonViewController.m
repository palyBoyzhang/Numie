#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMContentSheet.h"
#import "NMPersonOptionsPresenter.h"
#import "NMFriendsViewControllers.h"
#import "NMFriendsViewModel.h"
#import "NMImageView.h"
#import "NMRouter.h"
#import "NMTagListView.h"
@interface NMPersonViewController ()
@property(nonatomic, strong) NMPersonViewModel *model;
@property(nonatomic, strong) UIScrollView *scroll;
@property(nonatomic, strong) UIStackView *content;
@property(nonatomic, strong) UIView *hero;
@property(nonatomic, strong) CAGradientLayer *topFade, *bottomFade;
@property(nonatomic, strong) NSLayoutConstraint *controlsTop;
@end
@implementation NMPersonViewController
- (instancetype)initWithID:(NSInteger)identifier {
    if ((self = [super init]))
        _model = [[NMPersonViewModel alloc] initWithID:identifier repository:NMSocialRepository.new];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.person";
    self.scroll = NMContentScrollView.new;
    self.scroll.delaysContentTouches = NO;
    self.scroll.alwaysBounceVertical = YES;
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
    [self refresh];
}
- (void)refresh {
    [self.model refresh];
}
- (void)render {
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        [weakSelf renderContent];
    }];
}
- (void)renderContent {
    CGPoint offset = self.scroll.contentOffset;
    for (UIView *v in self.content.arrangedSubviews)
        [v removeFromSuperview];
    __weak typeof(self) weakSelf = self;
    NMPerson *person = self.model.person;
    if (!person) {
        UIView *top = UIView.new;
        [top.heightAnchor constraintEqualToConstant:120].active = YES;
        NMButton *close = [NMButton button:NML(@"Close profile")
                                    symbol:@"xmark"
                                    action:^{
                                        [weakSelf goBack];
                                    }];
        [top addSubview:close];
        NMPin(close, top, UIEdgeInsetsMake(66, 18, 10, 18));
        [self.content addArrangedSubview:top];
        NMPageStateView *state = NMPageStateView.new;
        if (self.model.loading && !self.model.error)
            [state showLoading];
        else
            [state showMessage:self.model.error?self.model.error.localizedDescription:NML(@"Loading profile…") retry:self.model.error?^{[weakSelf refresh];}:nil];
        [self.content addArrangedSubview:state];
        if (!self.model.loading)
            [self.scroll.refreshControl endRefreshing];
        return;
    }
    self.hero = UIView.new;
    [self.content addArrangedSubview:self.hero];
    self.hero.backgroundColor = NMColor(0xe8c3bd);
    [self.hero.heightAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:.91].active = YES;
    NMImageView *image = NMImageView.new;
    [image loadPath:person.imagePath];
    [self.hero addSubview:image];
    NMPin(image, self.hero, UIEdgeInsetsZero);
    if (!person.imagePath.length) {
        UILabel *initial = NMLabel(person.name.length ? [person.name substringToIndex:1] : @"N", 90, UIFontWeightBold);
        initial.textAlignment = NSTextAlignmentCenter;
        initial.textColor = UIColor.whiteColor;
        [image addSubview:initial];
        NMPin(initial, image, UIEdgeInsetsZero);
    }
    self.topFade = CAGradientLayer.layer;
    self.topFade.colors =
        @[ (id)[UIColor.whiteColor colorWithAlphaComponent:.85].CGColor, (id)UIColor.clearColor.CGColor ];
    [self.hero.layer addSublayer:self.topFade];
    self.bottomFade = CAGradientLayer.layer;
    self.bottomFade.colors =
        @[ (id)UIColor.clearColor.CGColor, (id)[UIColor.blackColor colorWithAlphaComponent:.7].CGColor ];
    [self.hero.layer addSublayer:self.bottomFade];
    UIStackView *controls = NMStack(UILayoutConstraintAxisHorizontal, 8);
    NMButton *close = [NMButton button:@""
                                symbol:@"xmark"
                                action:^{
                                    [weakSelf goBack];
                                }];
    close.accessibilityLabel = NML(@"Close profile");
    NMButton *options = [NMButton button:@""
                                  symbol:@"ellipsis"
                                  action:^{
                                      [weakSelf options];
                                  }];
    options.accessibilityLabel = NML(@"Profile options");
    [controls addArrangedSubview:close];
    [controls addArrangedSubview:UIView.new];
    [controls addArrangedSubview:options];
    for (NMButton *b in @[ close, options ])
        [b.widthAnchor constraintEqualToConstant:44].active = YES;
    [self.hero addSubview:controls];
    controls.translatesAutoresizingMaskIntoConstraints = NO;
    self.controlsTop = [controls.topAnchor constraintEqualToAnchor:self.hero.topAnchor
                                                          constant:self.view.safeAreaInsets.top + 8];
    [NSLayoutConstraint activateConstraints:@[
        self.controlsTop, [controls.leadingAnchor constraintEqualToAnchor:self.hero.leadingAnchor constant:16],
        [controls.trailingAnchor constraintEqualToAnchor:self.hero.trailingAnchor constant:-16]
    ]];
    UIStackView *identity = NMStack(UILayoutConstraintAxisVertical, 6);
    UILabel *name = NMLabel(person.name, 28, UIFontWeightBold);
    name.textColor = UIColor.whiteColor;
    UILabel *city = NMLabel(person.city, 14, UIFontWeightRegular);
    city.textColor = UIColor.whiteColor;
    city.attributedText = NMSymbolText(@"mappin.circle", person.city, 14, UIColor.whiteColor);
    [identity addArrangedSubview:name];
    [identity addArrangedSubview:city];
    [self.hero addSubview:identity];
    identity.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [identity.leadingAnchor constraintEqualToAnchor:self.hero.leadingAnchor constant:18],
        [identity.trailingAnchor constraintEqualToAnchor:self.hero.trailingAnchor constant:-18],
        [identity.bottomAnchor constraintEqualToAnchor:self.hero.bottomAnchor constant:-42]
    ]];

    [self.content setCustomSpacing:-26 afterView:self.hero];
    UIView *body = UIView.new;
    body.backgroundColor = UIColor.whiteColor;
    body.layer.cornerRadius = 28;
    body.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    UIStackView *stack = NMStack(UILayoutConstraintAxisVertical, 18);
    [body addSubview:stack];
    NMPin(stack, body, UIEdgeInsetsMake(14, 17, 45, 17));
    UIStackView *stats = NMStack(UILayoutConstraintAxisHorizontal, 0);
    stats.distribution = UIStackViewDistributionFillEqually;
    NSArray *names = @[ @"Groups", @"Interests", @"RSVPs" ],
            *counts = @[ @(person.groups.count), @(person.interests.count), @(person.rsvpCount) ];
    for (NSUInteger i = 0; i < 3; i++) {
        NSString *title = names[i];
        NMButton *stat = [NMButton button:@""
                                   symbol:nil
                                   action:^{
                                       [weakSelf showCollection:title];
                                   }];
        stat.accessibilityLabel = NML(title);
        stat.accessibilityValue = [counts[i] stringValue];
        stat.backgroundColor = UIColor.clearColor;
        UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 4);
        copy.alignment = UIStackViewAlignmentCenter;
        copy.userInteractionEnabled = NO;
        [copy addArrangedSubview:NMLabel([counts[i] stringValue], 23, UIFontWeightBold)];
        UILabel *label = NMLabel(NML(title), 12, UIFontWeightRegular);
        label.textColor = NMAccent();
        [copy addArrangedSubview:label];
        [stat addSubview:copy];
        NMPin(copy, stat, UIEdgeInsetsZero);
        [stat.heightAnchor constraintEqualToConstant:58].active = YES;
        [stats addArrangedSubview:stat];
    }
    [stack addArrangedSubview:stats];
    BOOL friend = [person.relationship isEqual:@"friends"];
    UIStackView *actions = NMStack(UILayoutConstraintAxisHorizontal, 12);
    actions.distribution = UIStackViewDistributionFillEqually;
    NSString *primary = friend                                      ? NML(@"Message")
                        : [person.relationship isEqual:@"sent"]     ? NML(@"Cancel request")
                        : [person.relationship isEqual:@"received"] ? NML(@"Review request")
                        : person.allowFriendRequests                ? NML(@"Add friend")
                                                                    : NML(@"Not accepting requests");
    NMButton *connect = [NMButton button:primary
                                  symbol:friend ? @"bubble.left" : @"person.badge.plus"
                                  action:^{
                                      [weakSelf primaryAction];
                                  }];
    connect.backgroundColor = NMColor(0x171717);
    connect.tintColor = UIColor.whiteColor;
    [connect setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    connect.enabled = !self.model.working && !self.model.loading &&
                      (friend || person.allowFriendRequests || ![person.relationship isEqual:@"none"]);
    NMButton *message =
        [NMButton button:friend ? NML(@"Video call") : NML(@"Message")
                  symbol:friend ? @"video" : @"lock"
                  action:^{
                      if(friend)[NMRouter openRoute:@"callPreview" parameters:@{@"id":@(person.identifier)} from:weakSelf modal:NO];
                      else [weakSelf information:NML(@"Friends only") message:NML(@"Become friends before messaging or video calling.")];
                  }];
    message.backgroundColor = friend ? NMColor(0xd92f72) : NMColor(0xf3f0ed);
    message.tintColor = friend ? UIColor.whiteColor : NMColor(0x746862);
    [message setTitleColor:message.tintColor forState:UIControlStateNormal];
    [actions addArrangedSubview:connect];
    [actions addArrangedSubview:message];
    [stack addArrangedSubview:actions];
    if (!friend) {
        UILabel *hint =
            NMLabel([person.relationship isEqual:@"sent"] ? NML(@"Request pending. Become friends to message or video call.")
                    : [person.relationship isEqual:@"received"] ? NML(@"This person sent you a friend request.")
                                                                : NML(@"Become friends to message or video call."),
                    12, UIFontWeightRegular);
        hint.textColor = NMColor(0x93817b);
        [stack addArrangedSubview:hint];
    }
    [stack addArrangedSubview:NMLabel(NML(@"I'm looking to ☆"), 16, UIFontWeightSemibold)];
    if (person.looking.count)
        [stack addArrangedSubview:[[NMTagListView alloc] initWithTags:person.looking action:nil]];
    [stack
        addArrangedSubview:NMLabel([NSString stringWithFormat:NML(@"Interests  %lu"), (unsigned long)person.interests.count],
                                   16, UIFontWeightSemibold)];
    if (person.interests.count)
        [stack addArrangedSubview:[[NMTagListView alloc] initWithTags:person.interests action:nil]];
    else if (!person.interestsPublic)
        [stack addArrangedSubview:NMLabel(NML(@"🔒 Not public"), 12, UIFontWeightRegular)];
    UIView *about = UIView.new;
    about.backgroundColor = NMColor(0xfff8f5);
    about.layer.cornerRadius = 18;
    about.layer.borderWidth = 1;
    about.layer.borderColor = NMColor(0xf6e7e0).CGColor;
    UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 9);
    [copy addArrangedSubview:NMLabel(NML(@"About me"), 16, UIFontWeightSemibold)];
    UILabel *bio = NMLabel(person.bio.length ? person.bio : NML(@"No introduction yet."), 14, UIFontWeightRegular);
    bio.textColor = NMColor(0x81746e);
    [copy addArrangedSubview:bio];
    [about addSubview:copy];
    NMPin(copy, about, UIEdgeInsetsMake(15, 15, 15, 15));
    [stack addArrangedSubview:about];
    NSInteger organizer = 0;
    for (NMGroup *g in person.groups)
        if (g.ownerID == person.identifier)
            organizer++;
    UIStackView *organizerRow = NMStack(UILayoutConstraintAxisHorizontal, 8);
    [organizerRow addArrangedSubview:NMLabel([NSString stringWithFormat:NML(@"Organizer  %ld"), (long)organizer], 14,
                                             UIFontWeightSemibold)];
    if (!person.groupsPublic) {
        UILabel *privacy = NMLabel(NML(@"Not public"), 11, UIFontWeightRegular);
        privacy.textColor = NMColor(0x93817b);
        privacy.textAlignment = NSTextAlignmentRight;
        privacy.attributedText = NMSymbolText(@"lock", NML(@"Not public"), 10, privacy.textColor);
        [organizerRow addArrangedSubview:privacy];
    }
    [stack addArrangedSubview:organizerRow];
    for (NMGroup *g in person.groups)
        if (g.ownerID == person.identifier)
            [stack addArrangedSubview:[self publicRow:g.name
                                                 path:NMCoverPath(g.cover, g.coverURL)
                                               action:^{
                                                   [NMRouter openRoute:@"group"
                                                            parameters:@{@"name" : g.name}
                                                                  from:weakSelf
                                                                 modal:NO];
                                               }]];
    [self.content addArrangedSubview:body];
    if (!self.model.loading)
        [self.scroll.refreshControl endRefreshing];
    [self.view layoutIfNeeded];
    self.scroll.contentOffset = offset;
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.controlsTop.constant = self.view.safeAreaInsets.top + 8;
    CGSize s = self.hero.bounds.size;
    self.topFade.frame = CGRectMake(0, 0, s.width, 110);
    self.bottomFade.frame = CGRectMake(0, s.height * .42, s.width, s.height * .58);
}
- (NMButton *)publicRow:(NSString *)name path:(NSString *)path action:(void (^)(void))action {
    NMButton *button = [NMButton button:@"" symbol:nil action:action];
    button.accessibilityLabel = name;
    button.backgroundColor = UIColor.clearColor;
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 10);
    row.userInteractionEnabled = NO;
    NMImageView *image = NMImageView.new;
    [image.widthAnchor constraintEqualToConstant:48].active = YES;
    [image.heightAnchor constraintEqualToConstant:48].active = YES;
    image.layer.cornerRadius = 12;
    [image loadPath:path];
    [row addArrangedSubview:image];
    [row addArrangedSubview:NMLabel(name, 14, UIFontWeightSemibold)];
    [row addArrangedSubview:NMLabel(@"›", 20, UIFontWeightRegular)];
    [button addSubview:row];
    NMPin(row, button, UIEdgeInsetsMake(8, 0, 8, 0));
    return button;
}
- (void)primaryAction {
    NMPerson *p = self.model.person;
    if ([p.relationship isEqual:@"friends"]) {
        [NMRouter openRoute:@"chat" parameters:@{@"id" : @(p.identifier)} from:self modal:NO];
        return;
    }
    if ([p.relationship isEqual:@"received"]) {
        [NMRouter openRoute:@"myFriends" parameters:@{@"tab" : @"Requests"} from:self modal:NO];
        return;
    }
    __weak typeof(self) weakSelf = self;
    [self.model changeFriend:[p.relationship isEqual:@"sent"] ? @"DELETE" : @"POST"
                  completion:^(NSError *error) {
                      if (error)
                          [NMToast show:error.localizedDescription inViewController:weakSelf];
                  }];
}
- (void)information:(NSString *)title message:(NSString *)message {
    NMPresentSheet(self, [[NMContentSheet alloc]
                             initWithTitle:title
                                     build:^(NMContentSheet *sheet) {
                                         [sheet.form addArrangedSubview:NMLabel(message, 15, UIFontWeightRegular)];
                                     }]);
}
- (void)options {
 __weak typeof(self) w=self;
 [NMPersonOptionsPresenter presentFrom:self person:self.model.person busy:self.model.working block:^{
  [w.model block:^(NSError *error){if(error)[NMToast show:error.localizedDescription inViewController:w];else[w goBack];}];
 } remove:^{
  [w.model changeFriend:@"DELETE" completion:^(NSError *error){if(error)[NMToast show:error.localizedDescription inViewController:w];}];
 }];
}
- (void)showCollection:(NSString *)kind {
    NMPerson *p = self.model.person;
    __weak typeof(self) weakSelf = self;
    NMPresentSheet(
        self,
        [[NMContentSheet alloc]
            initWithTitle:NML(kind)
                    build:^(NMContentSheet *sheet) {
                        __weak NMContentSheet *weakSheet = sheet;
                        if ([kind isEqual:@"Interests"]) {
                            if (p.interests.count)
                                [sheet.form addArrangedSubview:[[NMTagListView alloc] initWithTags:p.interests
                                                                                            action:nil]];
                            else
                                [sheet.form addArrangedSubview:NMLabel(p.interestsPublic ? NML(@"No interests shared yet.")
                                                                                         : NML(@"Interests are not public."),
                                                                       14, UIFontWeightRegular)];
                            return;
                        }
                        NSArray *items = [kind isEqual:@"Groups"] ? (NSArray *)p.groups : (NSArray *)p.rsvps;
                        for (id item in items) {
                            BOOL group = [item isKindOfClass:NMGroup.class];
                            NSString *title = group ? [(NMGroup *)item name] : [(NMEvent *)item title];
                            NSString *path = group ? NMCoverPath([(NMGroup *)item cover], [(NMGroup *)item coverURL])
                                                   : NMCoverPath([(NMEvent *)item cover], [(NMEvent *)item coverURL]);
                            [sheet.form
                                addArrangedSubview:[weakSelf publicRow:title
                                                                  path:path
                                                                action:^{
                                                                    [weakSheet closeThen:^{
                                                                        [NMRouter
                                                                             openRoute:group ? @"group" : @"event"
                                                                            parameters:group ? @{@"name" : title} : @{
                                                                                @"id" : @([(NMEvent *)item identifier])
                                                                            }
                                                                                  from:weakSelf
                                                                                 modal:NO];
                                                                    }];
                                                                }]];
                        }
                        if (!items.count)
                            [sheet.form addArrangedSubview:NMLabel([kind isEqual:@"Groups"] && !p.groupsPublic
                                                                       ? NML(@"Groups are not public.")
                                                                       : NML(@"Nothing to show yet."),
                                                                   14, UIFontWeightRegular)];
                    }]);
}
@end
