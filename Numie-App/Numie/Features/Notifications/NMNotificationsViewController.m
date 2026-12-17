#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMActionSheet.h"
#import "NMNotificationsViewController.h"
#import "NMAppStore.h"
#import "NMImageView.h"
#import "NMNotificationsViewModel.h"
#import "NMRouter.h"
@interface NMNoticeCell : UITableViewCell
@property(nonatomic, strong) NMImageView *photo;
@property(nonatomic, strong) UIImageView *symbol;
@property(nonatomic, strong) UILabel *title, *body, *time;
@property(nonatomic, strong) UIView *dot;
- (void)configure:(NMNotice *)notice;
@end
@implementation NMNoticeCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    if ((self = [super initWithStyle:style reuseIdentifier:identifier])) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = UIColor.whiteColor;
        _photo = NMImageView.new;
        _photo.layer.cornerRadius = 15;
        _symbol = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"bell"]];
        _symbol.tintColor = NMAccent();
        _symbol.contentMode = UIViewContentModeCenter;
        [_photo addSubview:_symbol];
        NMPin(_symbol, _photo, UIEdgeInsetsZero);
        _title = NMLabel(@"", 13, UIFontWeightSemibold);
        _title.textColor = NMAccent();
        _body = NMLabel(@"", 13, UIFontWeightRegular);
        _body.textColor = NMColor(0x756a66);
        _body.numberOfLines = 2;
        _title.numberOfLines = 2;
        _time = NMLabel(@"", 11, UIFontWeightRegular);
        _time.textColor = NMColor(0xa39791);
        UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 6);
        for (UIView *v in @[ _title, _body, _time ])
            [copy addArrangedSubview:v];
        _dot = UIView.new;
        _dot.backgroundColor = NMColor(0xd74478);
        _dot.layer.cornerRadius = 3;
        for (UIView *v in @[ _photo, copy, _dot ]) {
            [self.contentView addSubview:v];
            v.translatesAutoresizingMaskIntoConstraints = NO;
        }
        [NSLayoutConstraint activateConstraints:@[
            [_photo.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:20],
            [_photo.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:14],
            [_photo.widthAnchor constraintEqualToConstant:60], [_photo.heightAnchor constraintEqualToConstant:66],
            [_photo.bottomAnchor constraintLessThanOrEqualToAnchor:self.contentView.bottomAnchor constant:-20],
            [copy.leadingAnchor constraintEqualToAnchor:_photo.trailingAnchor constant:14],
            [copy.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-36],
            [copy.topAnchor constraintEqualToAnchor:_photo.topAnchor],
            [copy.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-20],
            [_dot.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-22],
            [_dot.topAnchor constraintEqualToAnchor:copy.topAnchor constant:6],
            [_dot.widthAnchor constraintEqualToConstant:6], [_dot.heightAnchor constraintEqualToConstant:6]
        ]];
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
    }
    return self;
}
- (void)configure:(NMNotice *)n {
    self.title.text = n.title;
    self.body.text = n.body;
    self.time.text = [NMNotificationsViewModel relativeTime:n.createdAt];
    self.dot.hidden = n.read;
    self.accessibilityLabel = [NSString stringWithFormat:@"%@: %@", n.title, n.body];
    self.accessibilityIdentifier = [NSString stringWithFormat:@"numie.notice.%ld", (long)n.identifier];
    NMSnapshot *state = NMAppRepository.shared.current;
    NSString *image = @"";
    if ([@[ @"event", @"attendees" ] containsObject:n.route])
        for (NMEvent *event in state.events)
            if (event.identifier == [n.parameters[@"id"] integerValue]) {
                image = NMCoverPath(event.cover, event.coverURL);
                break;
            }
    if ([@[@"group",@"groupAccess",@"groupWelcome"] containsObject:n.route])
        for (NMGroup *group in state.groups)
            if (group.identifier==[n.parameters[@"id"]integerValue]) { image=NMCoverPath(group.cover,group.coverURL); break; }
    self.symbol.image=[UIImage systemImageNamed:[n.route isEqual:@"groupWelcome"]?@"sparkles":@"bell"];
    if (!image.length)
        for (NSDictionary *p in NMArray(NMAppStore.shared.snapshot[@"people"]))
            if ([n.body hasPrefix:NMString(p[@"name"])] && NMString(p[@"name"]).length) {
                image = NMProfilePath(NMString(p[@"avatar"]), NMInteger(p[@"avatarPreset"]));
                break;
            }
    [self.photo loadPath:image];
    self.symbol.hidden = image.length > 0;
}
@end
@interface NMNotificationsViewController () <UITableViewDataSource, UITableViewDelegate>
@property(nonatomic, strong) NMNotificationsViewModel *model;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) UIView *banner;
@property(nonatomic, strong) UIStackView *bannerStack;
@property(nonatomic, strong) NMPageStateView *status;
@property(nonatomic, strong) NSError *shownError;
@end
@implementation NMNotificationsViewController
- (instancetype)init {
    if ((self = [super init]))
        _model = NMNotificationsViewModel.new;
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.notifications";
    [self configureTitle:NML(@"Notifications") close:NO];
    __weak typeof(self) weakSelf = self;
    NMButton *options = [NMButton button:@""
                                  symbol:@"ellipsis"
                                  action:^{
                                      [weakSelf showOptions];
                                  }];
    options.accessibilityLabel = NML(@"Notification options");
    [self.toolbarActions addArrangedSubview:options];
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.rowHeight = UITableViewAutomaticDimension;
    self.table.estimatedRowHeight = 100;
    self.table.sectionHeaderTopPadding = 0;
    [self.table registerClass:NMNoticeCell.class forCellReuseIdentifier:@"notice"];
    [self.view addSubview:self.table];
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.table.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]
    ]];
    self.table.refreshControl = NMRefreshControl.new;
    [self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    [self buildBanner];
    self.model.onChange = ^{
        [weakSelf render];
    };
    [self render];
    [self refresh];
}
- (void)buildBanner {
    __weak typeof(self) weakSelf = self;
    self.banner = UIView.new;
    UIView *card = UIView.new;
    card.backgroundColor = NMColor(0xffdfe8);
    card.layer.cornerRadius = 24;
    [self.banner addSubview:card];
    NMPin(card, self.banner, UIEdgeInsetsMake(18, 20, 18, 20));
    UIImageView *calendar = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"calendar"]];
    calendar.tintColor = NMColor(0xa53953);
    calendar.contentMode = UIViewContentModeScaleAspectFit;
    [calendar.widthAnchor constraintEqualToConstant:40].active = YES;
    [calendar.heightAnchor constraintEqualToConstant:44].active = YES;
    UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 7);
    [copy addArrangedSubview:NMLabel(NML(@"Start creating amazing events"), 15, UIFontWeightSemibold)];
    UILabel *hint = NMLabel(NML(@"Turn your passions into events that inspire.\nStart your group and make an impact now."),
                            12, UIFontWeightRegular);
    hint.textColor = NMColor(0x796c6d);
    [copy addArrangedSubview:hint];
    NMButton *start = [NMButton button:NML(@"Start now")
                                symbol:nil
                                action:^{
                                    [NMRouter openRoute:@"createGroup" parameters:@{} from:weakSelf modal:NO];
                                }];
    start.gradient = YES;
    [start setTitleColor:NMColor(0x302529) forState:UIControlStateNormal];
    UIStackView *buttonRow = NMStack(UILayoutConstraintAxisHorizontal, 0);
    [buttonRow addArrangedSubview:start];
    [buttonRow addArrangedSubview:UIView.new];
    [start.widthAnchor constraintEqualToConstant:100].active = YES;
    [copy addArrangedSubview:buttonRow];
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 18);
    row.alignment = UIStackViewAlignmentCenter;
    [row addArrangedSubview:calendar];
    [row addArrangedSubview:copy];
    [card addSubview:row];
    NMPin(row, card, UIEdgeInsetsMake(20, 22, 20, 22));
    self.bannerStack = row;
}
- (void)sizeBanner {
    CGFloat width = self.table.bounds.size.width ?: self.view.bounds.size.width;
    self.banner.frame = CGRectMake(0, 0, width, 1);
    CGFloat height = [self.banner systemLayoutSizeFittingSize:CGSizeMake(width, UILayoutFittingCompressedSize.height)
                                withHorizontalFittingPriority:UILayoutPriorityRequired
                                      verticalFittingPriority:UILayoutPriorityFittingSizeLevel]
                         .height;
    self.banner.frame = CGRectMake(0, 0, width, height);
    self.table.tableHeaderView = self.banner;
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (!self.table.tableHeaderView || fabs(self.banner.bounds.size.width - self.table.bounds.size.width) > .5)
        [self sizeBanner];
}
- (void)refresh {
    [self.model refresh];
    __weak typeof(self) weakSelf = self;
    [NMAppRepository.shared refresh:^(NSError *error) {
        if (!error)
            [weakSelf.table reloadData];
    }];
}
- (void)render {
    NSInteger unread=NMAppRepository.shared.current.unread;self.toolbarActions.arrangedSubviews.firstObject.accessibilityValue=unread?[NSString stringWithFormat:NML(@"%ld unread notifications"),(long)unread]:NML(@"All read");
    [self.table reloadData];
    if (!self.model.loading)
        [self.table.refreshControl endRefreshing];
    if (!self.model.sections.count) {
        if (!self.status) {
            self.status = NMPageStateView.new;
            self.status.frame = CGRectMake(20, 0, self.view.bounds.size.width - 40, 170);
        }
        if (self.model.loading)
            [self.status showLoading];
        else if (self.model.error) {
            __weak typeof(self) weakSelf = self;
            [self.status showMessage:self.model.error.localizedDescription
                               retry:^{
                                   [weakSelf refresh];
                               }];
        } else
            [self.status
                showMessage:NML(@"You're all caught up.\nUpdates about your groups, events and friends will appear here.")
                      retry:nil];
        self.table.tableFooterView = self.status;
    } else {
        self.table.tableFooterView = nil;
        if (self.model.error && self.model.error != self.shownError) {
            self.shownError = self.model.error;
            [NMToast show:self.model.error.localizedDescription inViewController:self];
        }
    }
}
- (void)showOptions {
    __weak typeof(self) w=self;
    BOOL unread=NMAppRepository.shared.current.unread>0,busy=self.model.working||self.model.loading;
    NMActionSheetAction *read=[NMActionSheetAction action:unread?NML(@"Mark all read"):NML(@"All read") detail:unread?NML(@"Clear your unread notification badges."):NML(@"You’re all caught up.") symbol:@"checkmark.circle" handler:^{if(w.view.window)[w.model markAllRead];}];
    read.enabled=unread&&!busy;read.primary=read.enabled;
    NMActionSheetAction *refresh=[NMActionSheetAction action:NML(@"Refresh") detail:busy?NML(@"Your notifications are updating…"):NML(@"Check for your latest updates.") symbol:@"arrow.clockwise" handler:^{if(w.view.window)[w refresh];}];refresh.enabled=!busy;
    [NMActionSheet presentFrom:self title:NML(@"Notification options") subtitle:NML(@"Keep up with your people and plans.") actions:@[read,refresh] identifier:@"numie.notifications.optionsSheet"];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.model.sections.count;
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.model.sections[section].items.count;
}
- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return 40;
}
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    UIView *v = UIView.new;
    v.backgroundColor = UIColor.whiteColor;
    UILabel *label = NMLabel(self.model.sections[section].title, 16, UIFontWeightSemibold);
    [v addSubview:label];
    NMPin(label, v, UIEdgeInsetsMake(5, 22, 10, 20));
    return v;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    NMNoticeCell *cell = [tableView dequeueReusableCellWithIdentifier:@"notice" forIndexPath:path];
    [cell configure:self.model.sections[path.section].items[path.row]];
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    NMNotice *notice = self.model.sections[path.section].items[path.row];
    NSMutableDictionary *parameters=notice.parameters.mutableCopy;
    if ([notice.route isEqual:@"groupWelcome"]) parameters[@"notificationId"]=@(notice.identifier);
    else [self.model markRead:notice];
    [NMRouter openRoute:notice.route parameters:parameters from:self modal:NO];
}
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.isMovingFromParentViewController)
        [self.model cancel];
}
@end
