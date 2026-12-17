#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMAppStore.h"
#import "NMFriendsViewControllers.h"
#import "NMFriendsViewModel.h"
#import "NMImageView.h"
#import "NMRouter.h"
@interface NMConnectionsViewController () <UITableViewDataSource, UITableViewDelegate>
@property(nonatomic, strong) NMFriendsViewModel *model;
@property(nonatomic, copy) NSArray<NMPerson *> *shownAccepted, *shownReceived, *shownSent;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, copy) NSString *tab;
@end
@implementation NMConnectionsViewController
- (instancetype)initWithTab:(NSString *)tab {
    if ((self = [super init])) {
        _tab = [tab isEqual:@"Requests"] ? @"Requests" : @"Friends";
        _model = [[NMFriendsViewModel alloc] initWithRepository:NMSocialRepository.new];
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(socialChanged:)
                                               name:NMAppStateDidChange
                                             object:nil];
    self.view.accessibilityIdentifier = @"numie.native.myFriends";
    [self configureTitle:NML(@"My friends") close:NO];
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.delaysContentTouches = NO;
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.sectionHeaderTopPadding = 0;
    self.table.backgroundColor = UIColor.whiteColor;
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.table];
    [NSLayoutConstraint activateConstraints:@[
        [self.table.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:18],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-18],
        [self.table.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]
    ]];
    self.table.refreshControl = NMRefreshControl.new;
    [self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    __weak typeof(self) weakSelf = self;
    self.model.onChange = ^{
        [weakSelf render];
    };
    [self render];
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)socialChanged:(NSNotification *)note {
    if (!note.userInfo[@"people"] || !self.view.window || self.navigationController.topViewController != self ||
        self.model.working)
        return;
    [self.model refreshDiscover:NO];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refresh];
}
- (void)refresh {
    [self.model refreshDiscover:NO];
}
- (void)render {
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        [weakSelf renderContent];
    }];
}
- (void)renderContent {
    self.shownAccepted = self.model.accepted;
    self.shownReceived = self.model.received;
    self.shownSent = self.model.sent;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.table.bounds.size.width, 68)];
    UIStackView *segments = NMStack(UILayoutConstraintAxisHorizontal, 7);
    segments.distribution = UIStackViewDistributionFillEqually;
    [header addSubview:segments];
    NMPin(segments, header, UIEdgeInsetsMake(8, 0, 16, 0));
    __weak typeof(self) weakSelf = self;
    for (NSString *tab in @[ @"Friends", @"Requests" ]) {
        NMButton *button = [NMButton
            button:[tab isEqual:@"Requests"] && self.model.received.count
                       ? [NSString stringWithFormat:NML(@"Requests  %lu"), (unsigned long)self.model.received.count]
                       : NML(tab)
            symbol:nil
            action:^{
                weakSelf.tab = tab;
                [weakSelf render];
            }];
        button.accessibilityLabel = NML(tab);
        button.accessibilityTraits |= [self.tab isEqual:tab] ? UIAccessibilityTraitSelected : 0;
        button.gradient = [self.tab isEqual:tab];
        button.backgroundColor = NMColor(0xf3f2f2);
        [segments addArrangedSubview:button];
    }
    self.table.tableHeaderView = header;
    [self.table reloadData];
    if (!self.model.loading)
        [self.table.refreshControl endRefreshing];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)table {
    return [self.tab isEqual:@"Requests"] ? 2 : 1;
}
- (NSArray *)items:(NSInteger)section {
    return [self.tab isEqual:@"Friends"] ? self.shownAccepted : section ? self.shownSent : self.shownReceived;
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return MAX(1, [self items:section].count);
}
- (CGFloat)tableView:(UITableView *)table heightForRowAtIndexPath:(NSIndexPath *)path {
    return ![self items:path.section].count ? 150 : ([self.tab isEqual:@"Requests"] && path.section == 0) ? 133 : 78;
}
- (CGFloat)tableView:(UITableView *)table heightForHeaderInSection:(NSInteger)section {
    return [self.tab isEqual:@"Friends"] ? .01 : section ? 50 : 78;
}
- (UIView *)tableView:(UITableView *)table viewForHeaderInSection:(NSInteger)section {
    if ([self.tab isEqual:@"Friends"])
        return UIView.new;
    UIView *view = UIView.new;
    view.backgroundColor = UIColor.whiteColor;
    UIStackView *stack = NMStack(UILayoutConstraintAxisVertical, 8);
    [view addSubview:stack];
    NMPin(stack, view, UIEdgeInsetsMake(12, 0, 12, 0));
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 6);
    [row addArrangedSubview:NMLabel(section ? NML(@"Sent") : NML(@"Received"), 17, UIFontWeightSemibold)];
    UILabel *count = NMLabel([NSString stringWithFormat:NML(@"%lu pending"), (unsigned long)[self items:section].count], 11,
                             UIFontWeightRegular);
    count.textColor = NMColor(0x95817b);
    count.textAlignment = NSTextAlignmentRight;
    [row addArrangedSubview:count];
    [stack addArrangedSubview:row];
    if (!section) {
        UILabel *hint =
            NMLabel(NML(@"Accept to become friends and unlock messages and video calls."), 12, UIFontWeightRegular);
        hint.textColor = NMColor(0x95817b);
        [stack addArrangedSubview:hint];
    }
    return view;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"connection"];
    if (!cell)
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"connection"];
    for (UIView *v in cell.contentView.subviews)
        [v removeFromSuperview];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    NSArray *items = [self items:path.section];
    __weak typeof(self) weakSelf = self;
    if (!items.count) {
        NMPageStateView *state = NMPageStateView.new;
        NSString *text = self.model.error     ? self.model.error.localizedDescription
                         : self.model.loading ? NML(@"Loading…")
                         : [self.tab isEqual:@"Friends"]
                             ? NML(@"See where your friends are going.\nFind people and add them as friends.")
                         : path.section ? NML(@"You haven't sent any friend requests.")
                                        : NML(@"You're all caught up.\nNew friend requests will appear here.");
        if (self.model.loading && !self.model.error)
            [state showLoading];
        else
            [state showMessage:text retry:self.model.error?^{[weakSelf refresh];}:nil];
        [cell.contentView addSubview:state];
        NMPin(state, cell.contentView, UIEdgeInsetsMake(12, 0, 0, 0));
        return cell;
    }
    NMPerson *person = items[path.row];
    BOOL incoming = [self.tab isEqual:@"Requests"] && path.section == 0;
    UIView *card = UIView.new;
    card.layer.cornerRadius = 19;
    card.layer.borderWidth = incoming ? 1 : 0;
    card.layer.borderColor = NMColor(0xf1ded6).CGColor;
    [cell.contentView addSubview:card];
    NMPin(card, cell.contentView, UIEdgeInsetsMake(0, 0, 12, 0));
    UIStackView *stack = NMStack(UILayoutConstraintAxisVertical, 8);
    [card addSubview:stack];
    NMPin(stack, card, UIEdgeInsetsMake(10, incoming ? 12 : 0, 10, incoming ? 12 : 0));
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 10);
    [stack addArrangedSubview:row];
    NMButton *open =
        [NMButton button:@""
                  symbol:nil
                  action:^{
                      [NMRouter openRoute:@"person" parameters:@{@"id" : @(person.identifier)} from:weakSelf modal:NO];
                  }];
    open.backgroundColor = UIColor.clearColor;
    open.accessibilityLabel = [NML(@"View ") stringByAppendingString:person.name];
    [row addArrangedSubview:open];
    UIStackView *identity = NMStack(UILayoutConstraintAxisHorizontal, 10);
    identity.userInteractionEnabled = NO;
    NMImageView *image = NMImageView.new;
    image.layer.cornerRadius = 12;
    [image.widthAnchor constraintEqualToConstant:46].active = YES;
    [image.heightAnchor constraintEqualToConstant:46].active = YES;
    [image loadPath:person.imagePath];
    [identity addArrangedSubview:image];
    UIStackView *text = NMStack(UILayoutConstraintAxisVertical, 4);
    [text addArrangedSubview:NMLabel(person.name, 14, UIFontWeightSemibold)];
    if (incoming) {
        UILabel *hint = NMLabel(NML(@"Wants to be your friend"), 11, UIFontWeightRegular);
        hint.textColor = NMColor(0x95817b);
        [text addArrangedSubview:hint];
    }
    [identity addArrangedSubview:text];
    [identity addArrangedSubview:NMLabel(@"›", 20, UIFontWeightRegular)];
    [open addSubview:identity];
    NMPin(identity, open, UIEdgeInsetsZero);
    if (!incoming) {
        BOOL accepted = [self.tab isEqual:@"Friends"];
        NMButton *action = [NMButton
            button:accepted ? @"" : NML(@"Cancel")
            symbol:accepted ? @"bubble.left" : nil
            action:^{
                if (accepted)
                    [NMRouter openRoute:@"chat" parameters:@{@"id" : @(person.identifier)} from:weakSelf modal:NO];
                else
                    [weakSelf act:person method:@"DELETE"];
            }];
        action.accessibilityLabel =
            [NSString stringWithFormat:accepted ? NML(@"Message %@") : NML(@"Cancel request to %@"), person.name];
        action.enabled = ![self.model isWorkingForPerson:person.identifier] && !self.model.loading;
        action.loading=[[self.model operationForPerson:person.identifier]isEqual:@"DELETE"];
        [action.widthAnchor constraintEqualToConstant:accepted ? 44 : 76].active = YES;
        [row addArrangedSubview:action];
    } else {
        UIStackView *decisions = NMStack(UILayoutConstraintAxisHorizontal, 9);
        decisions.distribution = UIStackViewDistributionFillEqually;
        for (NSNumber *accept in @[ @NO, @YES ]) {
            NMButton *button = [NMButton button:accept.boolValue ? NML(@"Accept") : NML(@"Decline")
                                         symbol:accept.boolValue ? @"checkmark" : @"xmark"
                                         action:^{
                                             [weakSelf act:person method:accept.boolValue ? @"PUT" : @"DELETE"];
                                         }];
            button.accessibilityLabel =
                [NSString stringWithFormat:accept.boolValue ? NML(@"Accept request from %@") : NML(@"Decline request from %@"),
                                           person.name];
            button.backgroundColor = accept.boolValue ? NMColor(0xe63179) : NMColor(0xf3f1ef);
            [button setTitleColor:accept.boolValue ? UIColor.whiteColor : NMColor(0x6e625d)
                         forState:UIControlStateNormal];
            button.tintColor = accept.boolValue ? UIColor.whiteColor : NMColor(0x6e625d);
            button.enabled = ![self.model isWorkingForPerson:person.identifier] && !self.model.loading;
            button.loading=[[self.model operationForPerson:person.identifier]isEqual:accept.boolValue?@"PUT":@"DELETE"];
            [decisions addArrangedSubview:button];
        }
        [stack addArrangedSubview:decisions];
    }
    return cell;
}
- (void)act:(NMPerson *)person method:(NSString *)method {
    __weak typeof(self) weakSelf = self;
    [self.model changeFriend:person
                      method:method
                  completion:^(NSError *error) {
                      if (error)
                          [NMToast show:error.localizedDescription inViewController:weakSelf];
                  }];
}
@end
