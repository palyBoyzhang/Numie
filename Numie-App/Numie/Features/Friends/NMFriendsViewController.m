#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMAppStore.h"
#import "NMContentSheet.h"
#import "NMPersonOptionsPresenter.h"
#import "NMFriendsViewControllers.h"
#import "NMFriendsViewModel.h"
#import "NMImageView.h"
#import "NMRouter.h"
@interface NMPersonPhotoCell : UICollectionViewCell
@property(nonatomic, strong) NMImageView *photo;
@property(nonatomic, strong) UIImageView *statusIcon, *moreIcon;
@property(nonatomic, strong) NMButton *open, *connect, *more;
@property(nonatomic, strong) UILabel *name, *tags;
@property(nonatomic, strong) CAGradientLayer *fade;
@property(nonatomic, copy) void (^onOpen)(void), (^onConnect)(void), (^onMore)(void);
- (void)show:(NMPerson *)person busy:(BOOL)busy;
@end
@implementation NMPersonPhotoCell
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.contentView.layer.cornerRadius = 18;
        self.contentView.clipsToBounds = YES;
        self.photo = NMImageView.new;
        [self.contentView addSubview:self.photo];
        self.fade = CAGradientLayer.layer;
        self.fade.colors =
            @[ (id)UIColor.clearColor.CGColor, (id)[UIColor.blackColor colorWithAlphaComponent:.72].CGColor ];
        [self.contentView.layer addSublayer:self.fade];
        __weak typeof(self) weakSelf = self;
        self.open = [NMButton button:@""
                              symbol:nil
                              action:^{
                                  if (weakSelf.onOpen)
                                      weakSelf.onOpen();
                              }];
        self.open.backgroundColor = UIColor.clearColor;
        [self.contentView addSubview:self.open];
        self.name = NMLabel(@"", 14, UIFontWeightSemibold);
        self.name.textColor = UIColor.whiteColor;
        self.tags = NMLabel(@"", 10, UIFontWeightRegular);
        self.tags.textColor = UIColor.whiteColor;
        self.tags.numberOfLines = 2;
        for (UIView *v in @[ self.name, self.tags ]) {
            v.userInteractionEnabled = NO;
            [self.contentView addSubview:v];
        }
        self.connect = [NMButton button:@""
                                 symbol:@"person.badge.plus"
                                 action:^{
                                     if (weakSelf.onConnect)
                                         weakSelf.onConnect();
                                 }];
        self.more=[NMButton button:@"" symbol:@"ellipsis" action:^{if(weakSelf.onMore)weakSelf.onMore();}];
        self.more.backgroundColor=UIColor.clearColor;[self.more setImage:nil forState:UIControlStateNormal];
        self.moreIcon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"ellipsis" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold]]];
        self.moreIcon.backgroundColor=NMColor(0x171717);self.moreIcon.tintColor=NMColor(0xffb4cd);self.moreIcon.layer.cornerRadius=14;self.moreIcon.clipsToBounds=YES;self.moreIcon.contentMode=UIViewContentModeCenter;self.moreIcon.userInteractionEnabled=NO;[self.more addSubview:self.moreIcon];[self.contentView addSubview:self.more];
        self.connect.backgroundColor = UIColor.clearColor;
        [self.connect setImage:nil forState:UIControlStateNormal];
        self.statusIcon = UIImageView.new;
        self.statusIcon.backgroundColor = NMColor(0x171717);
        self.statusIcon.layer.cornerRadius = 14;
        self.statusIcon.clipsToBounds = YES;
        self.statusIcon.contentMode = UIViewContentModeCenter;
        self.statusIcon.userInteractionEnabled = NO;
        [self.connect addSubview:self.statusIcon];
        self.connect.tintColor = NMColor(0xffb4cd);
        [self.contentView addSubview:self.connect];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize s = self.contentView.bounds.size;
    self.photo.frame = self.contentView.bounds;
    self.open.frame = self.contentView.bounds;
    self.fade.frame = CGRectMake(0, s.height * .5, s.width, s.height * .5);
    self.name.frame = CGRectMake(11, s.height - 49, s.width - 22, 20);
    self.tags.frame = CGRectMake(11, s.height - 28, s.width - 22, 25);
    self.connect.frame = CGRectMake(s.width - 48, 4, 44, 44);
    self.statusIcon.frame = CGRectMake(8, 8, 28, 28);
    self.more.frame = CGRectMake(4, 4, 44, 44);
    self.moreIcon.frame = CGRectMake(8, 8, 28, 28);
}
- (void)show:(NMPerson *)person busy:(BOOL)busy {
    [self.photo loadPath:person.imagePath];
    self.name.text = person.name;
    self.tags.text = [person.interests componentsJoinedByString:@" · "];
    self.more.accessibilityLabel=[NML(@"Options for ") stringByAppendingString:person.name];
    self.more.accessibilityIdentifier=[NSString stringWithFormat:@"numie.person.more.%ld",(long)person.identifier];
    self.more.enabled=!busy;
    self.open.accessibilityLabel = [NML(@"View ") stringByAppendingString:person.name];
    self.connect.accessibilityLabel =
        [NSString stringWithFormat:@"%@ %@",
                                   [person.relationship isEqual:@"friends"]    ? NML(@"View friend")
                                   : [person.relationship isEqual:@"received"] ? NML(@"Review request from")
                                   : [person.relationship isEqual:@"sent"]     ? NML(@"Cancel request to")
                                                                               : NML(@"Add friend"),
                                   person.name];
    NSString *symbol = [person.relationship isEqual:@"friends"]    ? @"checkmark"
                       : [person.relationship isEqual:@"sent"]     ? @"clock"
                       : [person.relationship isEqual:@"received"] ? @"person.crop.circle.badge.exclamationmark"
                                                                   : @"person.badge.plus";
    self.statusIcon.image =
        [UIImage systemImageNamed:symbol
                withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15
                                                                                  weight:UIImageSymbolWeightSemibold]];
    self.statusIcon.tintColor = [person.relationship isEqual:@"friends"] ? UIColor.whiteColor : NMColor(0xffb4cd);
    self.connect.enabled = !busy && (person.allowFriendRequests || ![person.relationship isEqual:@"none"]);
}
- (void)prepareForReuse {
    [super prepareForReuse];
    self.onOpen = nil;
    self.onConnect = nil;
    self.onMore = nil;
    [self.photo loadPath:@""];
}
@end
@interface NMFriendsViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property(nonatomic, strong) NMFriendsViewModel *model;
@property(nonatomic) BOOL loadedPeople, socialDirty;
@property(nonatomic, copy) NSArray<NMPerson *> *shown;
@property(nonatomic, strong) UICollectionView *grid;
@property(nonatomic, strong) UIView *heading;
@property(nonatomic, strong) NMButton *entry, *distance, *age, *location;
@property(nonatomic, strong) UILabel *status, *friendCount, *pendingBadge;
@end
@implementation NMFriendsViewController
- (instancetype)init {
    if ((self = [super init]))
        _model = [[NMFriendsViewModel alloc] initWithRepository:NMSocialRepository.new];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(socialChanged:)
                                               name:NMAppStateDidChange
                                             object:nil];
    self.view.accessibilityIdentifier = @"numie.native.friends";
    self.heading = UIView.new;
    [self.view addSubview:self.heading];
    self.heading.translatesAutoresizingMaskIntoConstraints = NO;
    UICollectionViewFlowLayout *layout = UICollectionViewFlowLayout.new;
    layout.minimumInteritemSpacing = 12;
    layout.minimumLineSpacing = 14;
    layout.sectionInset = UIEdgeInsetsMake(0, 18, 24, 18);
    self.grid = [[NMContentCollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    self.grid.backgroundColor = UIColor.whiteColor;
    self.grid.delaysContentTouches = NO;
    self.grid.alwaysBounceVertical = YES;
    self.grid.dataSource = self;
    self.grid.delegate = self;
    self.grid.translatesAutoresizingMaskIntoConstraints = NO;
    [self.grid registerClass:NMPersonPhotoCell.class forCellWithReuseIdentifier:@"person"];
    [self.view addSubview:self.grid];
    [NSLayoutConstraint activateConstraints:@[
        [self.heading.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.heading.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.heading.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.heading.heightAnchor constraintEqualToConstant:156],
        [self.grid.topAnchor constraintEqualToAnchor:self.heading.bottomAnchor],
        [self.grid.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.grid.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.grid.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]
    ]];
    UILabel *title = NMLabel(NML(@"Friends"), 23, UIFontWeightBold);
    NSMutableAttributedString *titleText = [[NSMutableAttributedString alloc] initWithString:NML(@"Friends ")];
    NSTextAttachment *heart = NSTextAttachment.new;
    heart.image = [[UIImage systemImageNamed:@"heart"] imageWithTintColor:NMAccent()
                                                            renderingMode:UIImageRenderingModeAlwaysOriginal];
    heart.bounds = CGRectMake(0, -1, 18, 18);
    [titleText appendAttributedString:[NSAttributedString attributedStringWithAttachment:heart]];
    title.attributedText = titleText;
    title.frame = CGRectMake(18, 15, 155, 44);
    [self.heading addSubview:title];
    __weak typeof(self) weakSelf = self;
    self.entry = [NMButton button:@""
                           symbol:nil
                           action:^{
                               [weakSelf openConnections];
                           }];
    self.entry.accessibilityLabel = NML(@"My friends");
    self.entry.backgroundColor = NMColor(0x171717);
    [self.entry setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.entry.tintColor = NMColor(0xffb7cf);
    self.entry.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    [self.heading addSubview:self.entry];
    UIStackView *entryContent = NMStack(UILayoutConstraintAxisHorizontal, 6);
    entryContent.alignment = UIStackViewAlignmentCenter;
    entryContent.distribution=UIStackViewDistributionEqualSpacing;
    entryContent.userInteractionEnabled = NO;
    UIImageView *users = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"person.2"]];
    users.tintColor = NMColor(0xffb7cf);
    users.contentMode = UIViewContentModeScaleAspectFit;
    [users.widthAnchor constraintEqualToConstant:17].active = YES;
    [entryContent addArrangedSubview:users];
    UILabel *entryTitle = NMLabel(NML(@"My friends"), 11, UIFontWeightSemibold);
    entryTitle.textColor = UIColor.whiteColor;
    entryTitle.numberOfLines=1;entryTitle.adjustsFontSizeToFitWidth=YES;entryTitle.minimumScaleFactor=.6;[entryTitle.widthAnchor constraintEqualToConstant:56].active=YES;
    [entryContent addArrangedSubview:entryTitle];
    self.friendCount = NMLabel(@"0", 11, UIFontWeightBold);
    self.friendCount.textAlignment = NSTextAlignmentCenter;
    self.friendCount.backgroundColor = NMColor(0xffb4c6);
    self.friendCount.layer.cornerRadius = 10;
    self.friendCount.clipsToBounds = YES;
    [self.friendCount.widthAnchor constraintEqualToConstant:21].active = YES;
    [self.friendCount.heightAnchor constraintEqualToConstant:21].active = YES;
    [entryContent addArrangedSubview:self.friendCount];
    UILabel *chevron = NMLabel(@"›", 16, UIFontWeightRegular);
    chevron.textColor = NMColor(0xc5bfc1);
    [chevron.widthAnchor constraintEqualToConstant:8].active=YES;
    [entryContent addArrangedSubview:chevron];
    [self.entry addSubview:entryContent];
    NMPin(entryContent, self.entry, UIEdgeInsetsMake(10, 12, 10, 12));
    self.pendingBadge = NMLabel(@"", 10, UIFontWeightBold);
    self.pendingBadge.textColor = UIColor.whiteColor;
    self.pendingBadge.textAlignment = NSTextAlignmentCenter;
    self.pendingBadge.backgroundColor = NMColor(0xe63179);
    self.pendingBadge.layer.cornerRadius = 9;
    self.pendingBadge.clipsToBounds = YES;
    self.pendingBadge.userInteractionEnabled = NO;
    [self.heading addSubview:self.pendingBadge];
    self.distance = [NMButton button:[NSString stringWithFormat:NML(@"Nearby %lu⌄"), (unsigned long)self.model.people.count]
                              symbol:nil
                              action:^{
                                  [weakSelf chooseScope];
                              }];
    self.distance.accessibilityLabel = NML(@"People source");
    self.age = [NMButton button:NML(@"Any age⌄")
                         symbol:nil
                         action:^{
                             [weakSelf chooseAge];
                         }];
    self.age.accessibilityLabel = NML(@"Age range");
    self.location = [NMButton button:@""
                              symbol:nil
                              action:^{
                                  if ([weakSelf.model.scope isEqual:@"groups"])
                                      [weakSelf chooseGroup];
                              }];
    self.location.backgroundColor = UIColor.clearColor;
    self.location.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    for (NMButton *b in @[ self.distance, self.age, self.location ]) {
        b.titleLabel.font = [UIFont systemFontOfSize:12];
        [self.heading addSubview:b];
    }
    self.status = NMLabel(@"", 14, UIFontWeightRegular);
    self.status.textAlignment = NSTextAlignmentCenter;
    self.status.textColor = NMColor(0x93817b);
    self.grid.backgroundView = self.status;
    self.grid.refreshControl = NMRefreshControl.new;
    [self.grid.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    self.model.onChange = ^{
        [weakSelf render];
    };
    [self render];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width;
    self.entry.frame = CGRectMake(w - 163, 15, 145, 44);
    self.pendingBadge.frame = CGRectMake(w - 31, 8, 18, 18);
    self.distance.frame = CGRectMake(18, 69, 117, 44);
    self.age.frame = CGRectMake(141, 69, 100, 44);
    self.location.frame = CGRectMake(6, 113, w - 24, 40);
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)socialChanged:(NSNotification *)note {
 if(!note.userInfo[@"people"])return;
 if(!self.view.window||self.navigationController.topViewController!=self){self.socialDirty=YES;return;}
 [self.model refreshDiscover:YES];
}
- (void)viewDidAppear:(BOOL)animated {
 [super viewDidAppear:animated];
 if(!self.loadedPeople||self.socialDirty){self.loadedPeople=YES;self.socialDirty=NO;[self refresh];}
}
- (void)refresh {
    __weak typeof(self) weakSelf = self;
    [NMAppRepository.shared refresh:^(NSError *error) {
        [weakSelf render];
    }];
    [self.model refreshDiscover:YES];
}
- (void)render {
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        [weakSelf renderContent];
    }];
}
- (void)renderContent {
    self.shown = self.model.people;
    self.friendCount.text = [NSString stringWithFormat:@"%lu", (unsigned long)self.model.accepted.count];
    self.pendingBadge.text = [NSString stringWithFormat:@"%lu", (unsigned long)self.model.received.count];
    self.pendingBadge.hidden = !self.model.received.count;
    self.entry.accessibilityValue =
        [NSString stringWithFormat:NML(@"%lu friends, %lu pending requests"), (unsigned long)self.model.accepted.count,
                                   (unsigned long)self.model.received.count];
    [self.distance setTitle:[self.model.scope isEqual:@"nearby"] ? [NSString stringWithFormat:NML(@"Nearby %lu⌄"), (unsigned long)self.model.people.count] : NML(@"My groups⌄")
                   forState:UIControlStateNormal];
    [self.age setTitle:[self.model.age isEqual:@"any"]
                           ? NML(@"Any age⌄")
                           : [[self.model.age stringByReplacingOccurrencesOfString:@"-"
                                                                        withString:@"–"] stringByAppendingString:@"⌄"]
              forState:UIControlStateNormal];
    NSString *city = NMAppRepository.shared.current.profile.city;
    NSString *location = [NSString stringWithFormat:NML(@"People in %@"), city.length ? city : NML(@"your area")];
    if ([self.model.scope isEqual:@"groups"]) {
        NSString *name = NML(@"All my groups");
        for (NMGroup *group in NMAppRepository.shared.current.groups)
            if ([@(group.identifier).stringValue isEqual:self.model.groupID])
                name = group.name;
        location = [NML(@"From ") stringByAppendingString:name];
    }
    [self.location setTitle:location forState:UIControlStateNormal];
    [self.location setTitleColor:NMColor(0x93817b) forState:UIControlStateNormal];
    self.status.text = self.model.error        ? self.model.error.localizedDescription
                       : self.model.people.count ? @""
                       : self.model.loading      ? NML(@"Finding your people…")
                                                 : NML(@"No people to show yet.\nTry another age range or group.");
    // Keep retry accessible when the grid has no items.
    for (UIView *v in self.status.subviews)
        [v removeFromSuperview];
    if (self.model.loading && !self.model.people.count && !self.model.error) {
        self.status.text = @"";
        NMPageStateView *loading = NMPageStateView.new;
        [loading showLoading];
        [self.status addSubview:loading];
        NMPin(loading, self.status, UIEdgeInsetsZero);
    }
    if (self.model.error) {
        __weak typeof(self) weakSelf = self;
        NMButton *retry = [NMButton button:NML(@"Try again")
                                    symbol:nil
                                    action:^{
                                        [weakSelf refresh];
                                    }];
        self.status.userInteractionEnabled = YES;
        [self.status addSubview:retry];
        retry.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [retry.centerXAnchor constraintEqualToAnchor:self.status.centerXAnchor],
            [retry.topAnchor constraintEqualToAnchor:self.status.centerYAnchor constant:44]
        ]];
    }
    [self.grid reloadData];
    if (!self.model.loading)
        [self.grid.refreshControl endRefreshing];
}
- (void)openConnections {
    [NMRouter openRoute:@"myFriends"
             parameters:@{@"tab" : self.model.received.count ? @"Requests" : @"Friends"}
                   from:self
                  modal:NO];
}
- (void)chooseScope {
    __weak typeof(self) weakSelf = self;
    NMChoose(self, NML(@"People source"), @[ NML(@"Nearby"), NML(@"My groups") ],
             [self.model.scope isEqual:@"nearby"] ? NML(@"Nearby") : NML(@"My groups"), ^(NSUInteger i) {
                 weakSelf.model.scope = i ? @"groups" : @"nearby";
                 [weakSelf refresh];
             });
}
- (void)chooseAge {
    NSArray *values = @[ @"any", @"18-30", @"31-45", @"46-60", @"60+" ];
    NSArray *labels = @[ NML(@"Any age"), @"18–30", @"31–45", @"46–60", @"60+" ];
    __weak typeof(self) weakSelf = self;
    NMChoose(self, NML(@"Age range"), labels, labels[[values indexOfObject:self.model.age]], ^(NSUInteger i) {
        weakSelf.model.age = values[i];
        [weakSelf refresh];
    });
}
- (void)chooseGroup {
    NSMutableArray *labels = [NSMutableArray arrayWithObject:NML(@"All my groups")],
                   *ids = [NSMutableArray arrayWithObject:@""];
    NMSnapshot *s = NMAppRepository.shared.current;
    for (NMGroup *g in s.groups)
        if ([s.joined containsObject:g.name]) {
            [labels addObject:g.name];
            [ids addObject:@(g.identifier).stringValue];
        }
    __weak typeof(self) weakSelf = self;
    NMChoose(self, NML(@"From"), labels,
             labels[[ids containsObject:self.model.groupID] ? [ids indexOfObject:self.model.groupID] : 0],
             ^(NSUInteger i) {
                 weakSelf.model.groupID = ids[i];
                 [weakSelf refresh];
             });
}
- (NSInteger)collectionView:(UICollectionView *)view numberOfItemsInSection:(NSInteger)section {
    return self.shown.count;
}
- (CGSize)collectionView:(UICollectionView *)view
                    layout:(UICollectionViewLayout *)layout
    sizeForItemAtIndexPath:(NSIndexPath *)path {
    CGFloat w = floor((view.bounds.size.width - 48) / 2);
    return CGSizeMake(w, w * 1.18);
}
- (__kindof UICollectionViewCell *)collectionView:(UICollectionView *)view cellForItemAtIndexPath:(NSIndexPath *)path {
    NMPersonPhotoCell *cell = [view dequeueReusableCellWithReuseIdentifier:@"person" forIndexPath:path];
    NMPerson *person = self.shown[path.item];
    [cell show:person busy:[self.model isWorkingForPerson:person.identifier] || self.model.loading];
    __weak typeof(self) weakSelf = self;
    cell.onOpen = ^{
        [NMRouter openRoute:@"person" parameters:@{@"id" : @(person.identifier)} from:weakSelf modal:NO];
    };
    cell.onMore=^{
      [NMPersonOptionsPresenter presentFrom:weakSelf person:person busy:[weakSelf.model isWorkingForPerson:person.identifier] block:^{[weakSelf.model block:person completion:^(NSError *error){[NMToast show:error?error.localizedDescription:NML(@"User blocked") inViewController:weakSelf];}];} remove:^{[weakSelf.model changeFriend:person method:@"DELETE" completion:^(NSError *error){if(error)[NMToast show:error.localizedDescription inViewController:weakSelf];}];}];
    };
    cell.onConnect = ^{
        if ([person.relationship isEqual:@"received"]) {
            [NMRouter openRoute:@"myFriends" parameters:@{@"tab" : @"Requests"} from:weakSelf modal:NO];
            return;
        }
        if ([person.relationship isEqual:@"friends"]) {
            [NMRouter openRoute:@"person" parameters:@{@"id" : @(person.identifier)} from:weakSelf modal:NO];
            return;
        }
        [weakSelf.model changeFriend:person
                              method:[person.relationship isEqual:@"sent"] ? @"DELETE" : @"POST"
                          completion:^(NSError *error) {
                              if (error)
                                  [NMToast show:error.localizedDescription inViewController:weakSelf];
                          }];
    };
    return cell;
}
@end
