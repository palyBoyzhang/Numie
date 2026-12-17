#import "NMLocalization.h"
#import "NMSharePresenter.h"
#import "NMActionSheet.h"
#import "NMEventActionsRepository.h"
#import "NMHomeViewController.h"
#import "NMContentScrollView.h"
#import "NMHomeCells.h"
#import "NMImageView.h"
#import "NMRouter.h"
#import "NMSnapshotViewModel.h"
@interface NMHomeFilterButton : NMButton
@property(nonatomic) BOOL filled;
@property(nonatomic,strong) UIView *plate;
@property(nonatomic,strong) CAGradientLayer *fade;
@end
@implementation NMHomeFilterButton
- (void)setGradient:(BOOL)value {self.filled=value;[self setNeedsLayout];}
- (BOOL)gradient {return self.filled;}
- (void)layoutSubviews {[super layoutSubviews];if(!self.plate){self.plate=UIView.new;self.plate.userInteractionEnabled=NO;self.plate.layer.zPosition=-1;self.plate.layer.cornerRadius=17;self.plate.clipsToBounds=YES;[self insertSubview:self.plate atIndex:0];self.fade=CAGradientLayer.layer;self.fade.colors=@[(id)NMColor(0xff925f).CGColor,(id)NMColor(0xffc1df).CGColor];[self.plate.layer insertSublayer:self.fade atIndex:0];}[CATransaction begin];[CATransaction setDisableActions:YES];self.plate.frame=CGRectInset(self.bounds,0,5);self.plate.backgroundColor=NMColor(0xfff0ea);self.fade.frame=self.plate.bounds;self.fade.hidden=!self.filled;[CATransaction commit];}
@end
@interface NMHomeViewController () <UITableViewDataSource, UITableViewDelegate, UICollectionViewDataSource,
                                    UICollectionViewDelegate>
@property(nonatomic, strong) NMHomeViewModel *model;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) UIView *header, *navigationHeader;
@property(nonatomic, strong) UICollectionView *upcomingCollection, *groupsCollection;
@property(nonatomic, copy) NSArray<NMEvent *> *renderedUpcoming;
@property(nonatomic, copy) NSArray<NMGroup *> *renderedGroups;
@property(nonatomic) BOOL pendingRender, blockingEvent;
@property(nonatomic, strong) NMEventActionsRepository *eventActions;
@property(nonatomic, strong) UIStackView *headerStack;
@property(nonatomic, strong) CAGradientLayer *wash;
@property(nonatomic, strong) NSDate *refreshedAt;
@property(nonatomic, strong) NMButton *bellButton;
@property(nonatomic, strong) UILabel *unreadBadge;
@property(nonatomic, strong) NSLayoutConstraint *unreadBadgeWidth;
@property(nonatomic, strong) NMImageView *avatarView;
@property(nonatomic, strong) UILabel *initialLabel;
@property(nonatomic, copy) NSArray<NMEvent *> *renderedEvents;
@end
@implementation NMHomeViewController
- (instancetype)init {
    if ((self = [super init]))
        _model = [[NMHomeViewModel alloc] initWithRepository:NMAppRepository.shared];
    return self;
}
- (void)showEventOptions:(NMEvent *)event {
    __weak typeof(self) weakSelf = self;
    NMActionSheetAction *report = [NMActionSheetAction action:NML(@"Report event") detail:NML(@"Tell us about a problem with this event.") symbol:@"flag" handler:^{
        [weakSelf open:@"composeContent" parameters:@{@"mode":@"report", @"target":@"event", @"id":@(event.identifier)}];
    }];
    report.enabled = !event.hosted && !self.blockingEvent;
    NMActionSheetAction *block = [NMActionSheetAction action:NML(@"Block event") detail:event.hosted ? NML(@"Events you organize can’t be blocked.") : NML(@"Hide this event. Your registration and ticket stay valid.") symbol:@"hand.raised" handler:^{
        if (weakSelf.blockingEvent) return;
        weakSelf.blockingEvent = YES;
        [weakSelf.eventActions setBlocked:YES event:event.identifier completion:^(NSDictionary *result, NSError *error) {
            weakSelf.blockingEvent = NO;
            [NMToast show:error ? error.localizedDescription : NML(@"Event blocked. Your registration is preserved.") inViewController:weakSelf];
        }];
    }];
    block.enabled = !event.hosted && !self.blockingEvent;
    [NMActionSheet presentFrom:self title:NML(@"Event options") subtitle:event.title actions:@[report,block] identifier:@"numie.home.eventOptions"];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.home";
    self.eventActions = NMEventActionsRepository.new;
    [self buildNavigationHeader];
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.delaysContentTouches = NO;
    self.table.canCancelContentTouches = YES;
    self.table.accessibilityIdentifier = @"numie.home.feed";
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.backgroundColor = UIColor.clearColor;
    self.table.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.table.contentInset = UIEdgeInsetsMake(0, 0, 24, 0);
    [self.view addSubview:self.table];
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.table.topAnchor constraintEqualToAnchor:self.navigationHeader.bottomAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    UIView *status = UIView.new;
    status.backgroundColor = NMColor(0xffe8df);
    [self.view insertSubview:status atIndex:0];
    status.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [status.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [status.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [status.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [status.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    self.table.refreshControl = NMRefreshControl.new;
    [self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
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
- (void)buildNavigationHeader {
    self.navigationHeader = UIView.new;
    self.navigationHeader.accessibilityIdentifier = @"numie.home.navigation";
    self.navigationHeader.backgroundColor = NMColor(0xffe8df);
    [self.view addSubview:self.navigationHeader];
    self.navigationHeader.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.navigationHeader.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.navigationHeader.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.navigationHeader.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.navigationHeader.heightAnchor constraintEqualToConstant:66]
    ]];
    __weak typeof(self) weakSelf = self;
    UIStackView *identity = NMStack(UILayoutConstraintAxisHorizontal, 8);
    identity.alignment = UIStackViewAlignmentCenter;
    UILabel *brand = NMLabel(@"Numie", 30, UIFontWeightHeavy);
    UILabel *sparkle = NMLabel(@"✧", 32, UIFontWeightRegular);
    sparkle.textColor = NMAccent();
    [identity addArrangedSubview:brand];
    [identity addArrangedSubview:sparkle];
    UIView *spacer = UIView.new;
    [identity addArrangedSubview:spacer];
    [brand setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [sparkle setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    NMButton *bell = [NMButton button:@""
                               symbol:@"bell"
                               action:^{
                                   [weakSelf open:@"notifications"
                                       parameters:@{}];
                               }];
    bell.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:.7];
    bell.clipsToBounds = NO;
    bell.accessibilityLabel = NML(@"Notifications");
    [bell.widthAnchor constraintEqualToConstant:46].active = YES;
    [bell.heightAnchor constraintEqualToConstant:46].active = YES;
    {
        UILabel *badge = NMLabel(@"0", 9, UIFontWeightBold);
        badge.textColor = UIColor.whiteColor;
        badge.backgroundColor = NMAccent();
        badge.layer.cornerRadius = 7;
        badge.clipsToBounds = YES;
        badge.numberOfLines = 1;
        badge.userInteractionEnabled = NO;
        badge.textAlignment = NSTextAlignmentCenter;
        self.unreadBadge = badge;
        [bell addSubview:badge];
        badge.translatesAutoresizingMaskIntoConstraints = NO;
        self.unreadBadgeWidth = [badge.widthAnchor constraintEqualToConstant:16];
        [NSLayoutConstraint activateConstraints:@[
            [badge.trailingAnchor constraintEqualToAnchor:bell.trailingAnchor],
            [badge.topAnchor constraintEqualToAnchor:bell.topAnchor],
            self.unreadBadgeWidth,
            [badge.heightAnchor constraintEqualToConstant:15]
        ]];
    }
    NMButton *profile = [NMButton button:@""
                                  symbol:nil
                                  action:^{
                                      [weakSelf open:@"profile" parameters:@{}];
                                  }];
    profile.accessibilityLabel = NML(@"My profile");
    profile.backgroundColor = UIColor.clearColor;
    [profile.widthAnchor constraintEqualToConstant:46].active = YES;
    [profile.heightAnchor constraintEqualToConstant:46].active = YES;
    NMImageView *avatar = NMImageView.new;
    avatar.layer.cornerRadius = 19;
    avatar.userInteractionEnabled = NO;
    [profile addSubview:avatar];
    NMPin(avatar, profile, UIEdgeInsetsMake(4, 4, 4, 4));
    self.avatarView = avatar;
    UILabel *initial = NMLabel(@"N", 16, UIFontWeightBold);
    initial.textAlignment = NSTextAlignmentCenter;
    initial.userInteractionEnabled = NO;
    [avatar addSubview:initial];
    NMPin(initial, avatar, UIEdgeInsetsZero);
    self.initialLabel = initial;
    self.bellButton = bell;
    [identity addArrangedSubview:profile];
    [identity addArrangedSubview:bell];
    [self.navigationHeader addSubview:identity];
    NMPin(identity, self.navigationHeader, UIEdgeInsetsMake(8, 20, 8, 20));
}
- (void)refresh {
    self.refreshedAt = NSDate.date;
    [self.model refresh];
}
- (void)open:(NSString *)route parameters:(NSDictionary *)parameters {
    [NMRouter openRoute:route parameters:parameters from:self modal:NO];
}
- (UICollectionView *)collectionWithSize:(CGSize)size spacing:(CGFloat)spacing identifier:(NSString *)identifier {
    UICollectionViewFlowLayout *layout = UICollectionViewFlowLayout.new;
    layout.scrollDirection = UICollectionViewScrollDirectionHorizontal;
    layout.itemSize = size;
    layout.minimumLineSpacing = spacing;
    layout.minimumInteritemSpacing = spacing;
    UICollectionView *collection = [[NMContentCollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    collection.backgroundColor = UIColor.clearColor;
    collection.showsHorizontalScrollIndicator = NO;
    collection.directionalLockEnabled = YES;
    collection.delaysContentTouches = NO;
    collection.canCancelContentTouches = YES;
    collection.dataSource = self;
    collection.delegate = self;
    collection.accessibilityIdentifier = identifier;
    [collection registerClass:NMHomeEventCollectionCell.class forCellWithReuseIdentifier:@"event"];
    [collection registerClass:NMHomeGroupCollectionCell.class forCellWithReuseIdentifier:@"group"];
    [collection.heightAnchor constraintEqualToConstant:size.height].active = YES;
    return collection;
}
- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return collectionView == self.upcomingCollection ? self.renderedUpcoming.count : self.renderedGroups.count;
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)path {
    if (collectionView == self.upcomingCollection) {
        NMHomeEventCollectionCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"event"
                                                                                    forIndexPath:path];
        NMEvent *event = self.renderedUpcoming[path.item];
        __weak typeof(self) weakSelf = self;
        [cell configure:event
                  share:^{
                      [weakSelf shareEvent:event];
                  } more:^{[weakSelf showEventOptions:event];}];
        return cell;
    }
    NMHomeGroupCollectionCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"group"
                                                                                forIndexPath:path];
    [cell configure:self.renderedGroups[path.item]];
    return cell;
}
- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)path {
    [collectionView deselectItemAtIndexPath:path animated:NO];
    if (collectionView == self.upcomingCollection) {
        if (path.item < self.renderedUpcoming.count)
            [self open:@"event" parameters:@{@"id" : @(self.renderedUpcoming[path.item].identifier)}];
    } else if (path.item < self.renderedGroups.count) {
        NMGroup *g = self.renderedGroups[path.item];
        [self open:@"group" parameters:@{@"id" : @(g.identifier), @"name" : g.name}];
    }
}
- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate {
    if (!decelerate && self.pendingRender)
        [self render];
}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView {
    if (self.pendingRender)
        [self render];
}
- (UIView *)heading:(NSString *)title count:(NSInteger)count {
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 8);
    row.alignment = UIStackViewAlignmentCenter;
    UILabel *label = NMLabel(title, 18, UIFontWeightBold);
    UILabel *badge = NMLabel([NSString stringWithFormat:@" %ld ", (long)count], 11, UIFontWeightMedium);
    badge.textColor = NMAccent();
    badge.backgroundColor = NMColor(0xfff0ea);
    badge.layer.cornerRadius = 10;
    badge.clipsToBounds = YES;
    badge.textAlignment = NSTextAlignmentCenter;
    [badge.widthAnchor constraintGreaterThanOrEqualToConstant:23].active = YES;
    [badge.heightAnchor constraintEqualToConstant:23].active = YES;
    [row addArrangedSubview:label];
    [row addArrangedSubview:badge];
    [row addArrangedSubview:UIView.new];
    [label setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [badge setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    return row;
}
- (UIScrollView *)rail:(UIStackView *)content height:(CGFloat)height {
    UIScrollView *rail = NMContentScrollView.new;
    rail.canCancelContentTouches = YES;
    rail.directionalLockEnabled = YES;
    rail.showsHorizontalScrollIndicator = NO;
    rail.delaysContentTouches = NO;
    [rail.heightAnchor constraintEqualToConstant:height].active = YES;
    [rail addSubview:content];
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:rail.contentLayoutGuide.topAnchor],
        [content.bottomAnchor constraintEqualToAnchor:rail.contentLayoutGuide.bottomAnchor],
        [content.leadingAnchor constraintEqualToAnchor:rail.contentLayoutGuide.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:rail.contentLayoutGuide.trailingAnchor],
        [content.heightAnchor constraintEqualToAnchor:rail.frameLayoutGuide.heightAnchor]
    ]];
    return rail;
}
- (void)shareEvent:(NMEvent *)event {
    [NMSharePresenter presentItems:@[event.title] from:self identifier:nil completion:nil];
}
- (void)render {
    if (self.table.dragging || self.table.decelerating || self.upcomingCollection.dragging ||
        self.upcomingCollection.decelerating || self.groupsCollection.dragging || self.groupsCollection.decelerating) {
        self.pendingRender = YES;
        return;
    }
    self.pendingRender = NO;
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        [weakSelf renderContent];
    }];
}
- (void)renderContent {
    if (!self.isViewLoaded)
        return;
    CGPoint offset = self.table.contentOffset;
    NMSnapshot *s = self.model.snapshot;
    __weak typeof(self) weakSelf = self;
    if (!self.header) {
        self.header = UIView.new;
        self.header.backgroundColor = UIColor.whiteColor;
        self.wash = CAGradientLayer.layer;
        self.wash.colors =
            @[ (id)NMColor(0xffe8df).CGColor, (id)NMColor(0xfff4f8).CGColor, (id)UIColor.whiteColor.CGColor ];
        [self.header.layer addSublayer:self.wash];
        self.headerStack = NMStack(UILayoutConstraintAxisVertical, 20);
        [self.header addSubview:self.headerStack];
        NMPin(self.headerStack, self.header, UIEdgeInsetsMake(20, 20, 14, 20));
        UIStackView *quick = NMStack(UILayoutConstraintAxisHorizontal, 12);
        quick.distribution = UIStackViewDistributionFillEqually;
        for (NSString *kind in @[ @"event", @"group" ]) {
            BOOL event = [kind isEqual:@"event"];
            NMButton *button =
                [NMButton button:event ? NML(@"New event") : NML(@"New group")
                          symbol:nil
                          action:^{
                              [weakSelf open:event ? @"create" : @"createGroup"
                                  parameters:@{}];
                          }];
            button.backgroundColor = NMColor(event ? 0x9974ff : 0x00c8cf);
            [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
            [button setImage:[[UIImage imageNamed:event ? @"CreationEvent" : @"CreationGroup"]
                                 imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal]
                    forState:UIControlStateNormal];
            button.imageEdgeInsets = UIEdgeInsetsMake(0, -7, 0, 7);
            button.imageView.layer.cornerRadius = 10;
            button.imageView.clipsToBounds = YES;
            button.layer.cornerRadius = 18;
            [button.heightAnchor constraintEqualToConstant:62].active = YES;
            [quick addArrangedSubview:button];
        }
        [self.headerStack addArrangedSubview:quick];
        [self.headerStack setCustomSpacing:28 afterView:quick];
    } else {
        NSArray<UIView *> *sections = self.headerStack.arrangedSubviews.copy;
        for (NSUInteger i = 1; i < sections.count; i++) {
            [self.headerStack removeArrangedSubview:sections[i]];
            [sections[i] removeFromSuperview];
        }
    }
    self.bellButton.accessibilityLabel =
        s.unread ? [NSString stringWithFormat:NML(@"Notifications, %ld unread"), (long)s.unread] : NML(@"Notifications");
    self.unreadBadge.hidden = s.unread == 0;
    self.unreadBadge.text = s.unread > 99 ? @"99+" : [NSString stringWithFormat:@"%ld", (long)s.unread];
    self.unreadBadgeWidth.constant = MAX(16, ceil([self.unreadBadge.text sizeWithAttributes:@{NSFontAttributeName:self.unreadBadge.font}].width) + 8);
    NSString *avatarPath = NMProfilePath(s.profile.avatar, s.profile.avatarPreset);
    [self.avatarView loadPath:avatarPath];
    self.initialLabel.hidden = avatarPath.length > 0;
    self.initialLabel.text = s.profile.name.length ? [[s.profile.name substringToIndex:1] uppercaseString] : @"N";
    self.renderedEvents = self.model.shownEvents.copy;
    self.renderedUpcoming = self.model.upcoming.copy;
    self.renderedGroups = self.model.joinedGroups.copy;
    UIStackView *upcomingHeading = (UIStackView *)[self heading:NML(@"Coming up") count:self.renderedUpcoming.count];
    if (self.renderedUpcoming.count) {
        NMButton *seeAll = [NMButton button:NML(@"See all") symbol:nil action:^{
            [weakSelf open:@"profileRSVPs" parameters:@{@"upcoming":@YES}];
        }];
        seeAll.backgroundColor = UIColor.clearColor;
        seeAll.accessibilityLabel = NML(@"See all upcoming events");
        seeAll.accessibilityIdentifier = @"numie.home.seeUpcoming";
        seeAll.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        [upcomingHeading addArrangedSubview:seeAll];
    }
    [self.headerStack addArrangedSubview:upcomingHeading];
    if (self.renderedUpcoming.count) {
        if (!self.upcomingCollection)
            self.upcomingCollection = [self collectionWithSize:CGSizeMake(268, 246)
                                                       spacing:13
                                                    identifier:@"numie.home.upcomingRail"];
        [self.headerStack addArrangedSubview:self.upcomingCollection];
        [self.upcomingCollection reloadData];
    }
    UIView *groupsHeading=[self heading:NML(@"Your groups") count:self.renderedGroups.count];[self.headerStack addArrangedSubview:groupsHeading];[self.headerStack setCustomSpacing:10 afterView:groupsHeading];
    if (self.renderedGroups.count) {
        if (!self.groupsCollection)
            self.groupsCollection = [self collectionWithSize:CGSizeMake(76, 78)
                                                     spacing:10
                                                  identifier:@"numie.home.groupsRail"];
        [self.headerStack addArrangedSubview:self.groupsCollection];
        [self.groupsCollection reloadData];
    }
    UIStackView *eventsTitle = NMStack(UILayoutConstraintAxisHorizontal, 0);
    eventsTitle.alignment = UIStackViewAlignmentCenter;
    [eventsTitle addArrangedSubview:NMLabel(NML(@"Your events"), 18, UIFontWeightBold)];
    [eventsTitle addArrangedSubview:UIView.new];
    UIButton *explore=[UIButton buttonWithType:UIButtonTypeSystem];[explore setTitle:NML(@"Explore ›") forState:UIControlStateNormal];explore.titleLabel.font=[UIFont systemFontOfSize:11];explore.tintColor=NMAccent();[explore.heightAnchor constraintGreaterThanOrEqualToConstant:28].active=YES;[explore addAction:[UIAction actionWithHandler:^(UIAction *action){[NMRouter selectTab:3 from:weakSelf];}] forControlEvents:UIControlEventTouchUpInside];
    [eventsTitle addArrangedSubview:explore];
    [self.headerStack addArrangedSubview:eventsTitle];
    [self.headerStack setCustomSpacing:4 afterView:eventsTitle];
    UIStackView *filters = NMStack(UILayoutConstraintAxisHorizontal, 8);
    for (NSString *filter in @[ @"Your groups", @"Hosting", @"Going", @"Saved", @"Past", @"Drafts" ]) {
        NMButton *chip = [NMHomeFilterButton button:NML(filter)
                                   symbol:nil
                                   action:^{
                                       weakSelf.model.filter = filter;
                                   }];
        chip.titleLabel.font = [UIFont systemFontOfSize:10 weight:UIFontWeightMedium];
        chip.contentEdgeInsets=UIEdgeInsetsMake(8,9,8,9);chip.backgroundColor=UIColor.clearColor;chip.clipsToBounds=NO;
        chip.gradient = [filter isEqual:self.model.filter];
        chip.accessibilityTraits |= chip.gradient ? UIAccessibilityTraitSelected : 0;
        [filters addArrangedSubview:chip];
    }
    [self.headerStack addArrangedSubview:[self rail:filters height:44]];
    if (self.model.switchingFilter) {
        self.renderedEvents = @[];
        NMPageStateView *state = NMPageStateView.new;
        state.accessibilityIdentifier = @"numie.home.filterLoading";
        [state showLoading];
        [self.headerStack addArrangedSubview:state];
        [self sizeHeader];
        [self.table reloadData];
        self.table.contentOffset = offset;
        return;
    }
    BOOL draft = [self.model.filter isEqual:@"Drafts"] && s.draft.count;
    if (draft) {
        NMButton *resume =
            [NMButton button:[NSString stringWithFormat:NML(@"%@ · Continue editing"), NMString(s.draft[@"title"]).length
                                                                                      ? s.draft[@"title"]
                                                                                      : NML(@"Untitled event")]
                      symbol:@"calendar"
                      action:^{
                          [weakSelf open:@"create" parameters:@{}];
                      }];
        [resume.heightAnchor constraintGreaterThanOrEqualToConstant:80].active = YES;
        [self.headerStack addArrangedSubview:resume];
    }
    if (self.model.error) {
        NMPageStateView *state = NMPageStateView.new;
        [state showMessage:self.model.error.localizedDescription
                     retry:^{
                         [weakSelf refresh];
                     }];
        [self.headerStack addArrangedSubview:state];
    } else if (!self.model.shownEvents.count && !draft) {
        if (self.model.loading && !s.events.count) {
            NMPageStateView *state = NMPageStateView.new;
            [state showLoading];
            [self.headerStack addArrangedSubview:state];
        } else {
            UIStackView *empty = NMStack(UILayoutConstraintAxisVertical, 14);
            empty.alignment = UIStackViewAlignmentCenter;
            NMImageView *art = NMImageView.new;
            art.contentMode = UIViewContentModeScaleAspectFit;
            art.backgroundColor = UIColor.clearColor;
            [art.widthAnchor constraintEqualToConstant:150].active = YES;
            [art.heightAnchor constraintEqualToConstant:110].active = YES;
            [art loadPath:@"meetup/empty-events.webp"];
            [empty addArrangedSubview:art];
            [empty addArrangedSubview:NMLabel([NSString stringWithFormat:NML(@"No %@ events yet"),
                                                                         NML(self.model.filter)],
                                              15, UIFontWeightSemibold)];
            UILabel *hint = NMLabel(NML(@"Find your next good plan in Explore."), 13, UIFontWeightRegular);
            hint.textColor = NMColor(0x96857e);
            [empty addArrangedSubview:hint];
            [empty addArrangedSubview:[NMButton button:NML(@"Explore events")
                                                symbol:nil
                                                action:^{
                                                    [NMRouter selectTab:3 from:weakSelf];
                                                }]];
            [self.headerStack addArrangedSubview:empty];
        }
    }
    [self sizeHeader];
    [self.table reloadData];
    if (!self.model.loading)
        [self.table.refreshControl endRefreshing];
    if (offset.y > 0 && offset.y < self.table.contentSize.height - self.table.bounds.size.height)
        self.table.contentOffset = offset;
}
- (void)sizeHeader {
    CGFloat width = self.table.bounds.size.width ?: self.view.bounds.size.width;
    if (width <= 0)
        return;
    self.header.frame = CGRectMake(0, 0, width, 1);
    CGFloat height = [self.header systemLayoutSizeFittingSize:CGSizeMake(width, UILayoutFittingCompressedSize.height)
                                withHorizontalFittingPriority:UILayoutPriorityRequired
                                      verticalFittingPriority:UILayoutPriorityFittingSizeLevel]
                         .height;
    self.header.frame = CGRectMake(0, 0, width, height);
    self.wash.frame = CGRectMake(0, 0, width, MIN(height, 350));
    self.table.tableHeaderView = self.header;
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (fabs(self.header.bounds.size.width - self.table.bounds.size.width) > .5)
        [self sizeHeader];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.renderedEvents.count;
}
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)path {
    return 260;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    NMHomeEventTableCell *cell = [tableView dequeueReusableCellWithIdentifier:@"event"];
    if (!cell)
        cell = [[NMHomeEventTableCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"event"];
    NMEvent *event = self.renderedEvents[path.row];
    __weak typeof(self) weakSelf = self;
    [cell configure:event
              share:^{
                  [weakSelf shareEvent:event];
              } more:^{[weakSelf showEventOptions:event];}];
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:NO];
    if (path.row < self.renderedEvents.count)
        [self open:@"event" parameters:@{@"id" : @(self.renderedEvents[path.row].identifier)}];
}
@end
