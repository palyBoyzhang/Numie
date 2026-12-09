#import "NMContentScrollView.h"
#import "NMGroupManagementViewController.h"
#import "NMContentSheet.h"
#import "NMFormField.h"
#import "NMGroupManagementViewModel.h"
#import "NMImageView.h"
#import "NMRouter.h"
@interface NMGroupManagementViewController () <UITableViewDelegate, UITableViewDataSource, UITextFieldDelegate>
@property(nonatomic, strong) NMGroupManagementViewModel *model;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) UISegmentedControl *tabs;
@property(nonatomic, strong) UITextField *search;
@property(nonatomic, strong) UILabel *summary, *errorLabel;
@property(nonatomic, strong) NMButton *previous;
@property(nonatomic, strong) NMLoadFooterView *next;
@property(nonatomic, copy) NSArray *shown;
@end
@implementation NMGroupManagementViewController
- (instancetype)initWithGroup:(NSInteger)identifier {
    if ((self = [super init]))
        _model = [[NMGroupManagementViewModel alloc] initWithGroup:identifier];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildFormWithTitle:@"Manage group" close:NO];
    self.view.accessibilityIdentifier = @"numie.native.groupManagement";
    self.scroll.hidden = YES;
    __weak typeof(self) w = self;
    UIStackView *head = NMStack(UILayoutConstraintAxisVertical, 12);
    self.summary = NMLabel(@"Loading group…", 14, UIFontWeightRegular);
    self.summary.accessibilityIdentifier = @"numie.groupManagement.summary";
    [head addArrangedSubview:self.summary];
    [head addArrangedSubview:[NMButton button:@"Requests & invitations"
                                       symbol:@"person.badge.plus"
                                       action:^{
                                           [NMRouter openRoute:@"groupAccess"
                                                    parameters:@{
                                                        @"id" : @(w.model.groupID)
                                                    }
                                                          from:w
                                                         modal:NO];
                                       }]];
    self.tabs = [[UISegmentedControl alloc] initWithItems:@[ @"Members", @"Banned" ]];
    self.tabs.selectedSegmentIndex = 0;
    [self.tabs addTarget:self action:@selector(changeTab) forControlEvents:UIControlEventValueChanged];
    [head addArrangedSubview:self.tabs];
    self.search = UITextField.new;
    self.search.borderStyle = UITextBorderStyleRoundedRect;
    self.search.placeholder = @"Search members";
    self.search.accessibilityLabel = @"Search members";
    self.search.returnKeyType = UIReturnKeySearch;
    self.search.delegate = self;
    self.search.clearButtonMode = UITextFieldViewModeWhileEditing;
    [self.search.heightAnchor constraintEqualToConstant:44].active = YES;
    [head addArrangedSubview:self.search];
    [self.view addSubview:head];
    head.translatesAutoresizingMaskIntoConstraints = NO;
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.rowHeight = 92;
    self.table.delaysContentTouches = NO;
    self.table.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.table];
    [NSLayoutConstraint activateConstraints:@[
        [head.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:12],
        [head.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [head.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [self.table.topAnchor constraintEqualToAnchor:head.bottomAnchor constant:12],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [self.table.bottomAnchor constraintEqualToAnchor:self.footer.topAnchor constant:-8]
    ]];
    self.errorLabel = NMLabel(@"", 12, UIFontWeightRegular);
    self.errorLabel.textColor = NMAccent();
    self.errorLabel.accessibilityIdentifier = @"numie.groupManagement.error";
    [self.footer addArrangedSubview:self.errorLabel];
    UIStackView *pages = NMStack(UILayoutConstraintAxisHorizontal, 12);
    pages.distribution = UIStackViewDistributionFillEqually;
    self.previous = [NMButton button:@"Previous"
                              symbol:@"chevron.left"
                              action:^{
                                  [w.model loadPage:w.model.page - 1];
                              }];
    self.next = NMLoadFooterView.new;
        self.next.action = ^{ [w.model loadPage:w.model.error ? MAX(1, w.model.requestedPage) : w.model.page + 1]; };
    [pages addArrangedSubview:self.previous];
    [pages addArrangedSubview:self.next];
    [self.footer addArrangedSubview:pages];
    self.table.refreshControl = NMRefreshControl.new;
    [self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    self.model.onChange = ^{
        [w render];
    };
    [self render];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refresh];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.isMovingFromParentViewController)
        [self.model cancel];
}
- (BOOL)hasUnsavedChanges {
    return self.model.working;
}
- (void)requestBack {
    if (self.model.working) {
        [NMToast show:@"Please wait for the current request to finish." inViewController:self];
        return;
    }
    [super requestBack];
}
- (void)refresh {
    [self.model refresh];
}
- (void)changeTab {
    self.model.tab = self.tabs.selectedSegmentIndex ? @"banned" : @"members";
    [self.model refresh];
}
- (BOOL)textFieldShouldReturn:(UITextField *)field {
    [field resignFirstResponder];
    self.model.query = field.text ?: @"";
    [self.model refresh];
    return YES;
}
- (void)render {
    __weak typeof(self) w = self;
    [self performContentUpdate:^{
        [w renderContent];
    }];
}
- (void)renderContent {
    self.shown = self.model.people.copy;
    self.summary.text =
        self.model.group.count
            ? [NSString stringWithFormat:@"%@\n%ld members · %ld restricted", NMString(self.model.group[@"name"]),
                                         (long)self.model.members, (long)self.model.banned]
            : @"Loading group…";
    self.tabs.enabled = !self.model.working;
    self.search.enabled = !self.model.working;
    self.previous.enabled = self.model.page > 1 && !self.model.loading && !self.model.working;
    [self.next setState:self.model.loading ? NMLoadFooterStateLoading
            : self.model.error ? NMLoadFooterStateRetry
            : self.model.hasMore ? NMLoadFooterStateMore : NMLoadFooterStateEnd];
        self.next.userInteractionEnabled = !self.model.working;
    self.errorLabel.text = self.model.error.localizedDescription ?: @"";
    self.errorLabel.hidden = !self.model.error;
    [self.table reloadData];
    if (!self.model.loading)
        [self.table.refreshControl endRefreshing];
    if (!self.shown.count) {
        NMPageStateView *state = NMPageStateView.new;
        __weak typeof(self) w = self;
        if (self.model.loading)
            [state showLoading];
        else
            [state showMessage:self.model.loading?@"Loading members…":self.model.error?self.model.error.localizedDescription:@"No members match this list." retry:self.model.error?^{[w refresh];}:nil];
        self.table.backgroundView = state;
    } else
        self.table.backgroundView = nil;
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return self.shown.count;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"member"]
                                ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                                          reuseIdentifier:@"member"];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    for (UIView *v in cell.contentView.subviews)
        [v removeFromSuperview];
    NSDictionary *p = self.shown[path.row];
    BOOL owner = [NMString(p[@"role"]) isEqual:@"owner"], banned = [self.model.tab isEqual:@"banned"];
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 12);
    row.alignment = UIStackViewAlignmentCenter;
    NMImageView *avatar = NMImageView.new;
    avatar.layer.cornerRadius = 24;
    [avatar.widthAnchor constraintEqualToConstant:48].active = YES;
    [avatar.heightAnchor constraintEqualToConstant:48].active = YES;
    [avatar loadPath:NMProfilePath(p[@"avatar"], NMInteger(p[@"avatarPreset"]))];
    [row addArrangedSubview:avatar];
    UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 4);
    [copy addArrangedSubview:NMLabel(NMString(p[@"name"]), 15, UIFontWeightSemibold)];
    [copy addArrangedSubview:NMLabel(owner                                 ? @"Organizer"
                                     : [p[@"role"] isEqual:@"coorganizer"] ? @"Co-organizer"
                                     : banned                              ? @"Restricted from joining"
                                                                           : @"Member",
                                     12, UIFontWeightRegular)];
    [row addArrangedSubview:copy];
    __weak typeof(self) w = self;
    NMButton *options = [NMButton button:@""
                                  symbol:@"ellipsis"
                                  action:^{
                                      [w options:p];
                                  }];
    options.accessibilityLabel = [@"Member options for " stringByAppendingString:NMString(p[@"name"])];
    options.enabled = !self.model.working && !self.model.loading;
    [options.widthAnchor constraintEqualToConstant:44].active = YES;
    [row addArrangedSubview:options];
    [cell.contentView addSubview:row];
    NMPin(row, cell.contentView, UIEdgeInsetsMake(10, 0, 10, 0));
    return cell;
}
- (void)options:(NSDictionary *)person {
    if (self.model.working)
        return;
    BOOL owner = [NMString(person[@"role"]) isEqual:@"owner"], banned = [self.model.tab isEqual:@"banned"];
    NSArray *labels = owner ? @[ @"View profile" ]
                      : banned
                          ? @[ @"View profile", @"Lift restriction" ]
                          : @[
                                @"View profile", @"Remove member", @"Ban from group", @"Transfer ownership",
                                [person[@"role"] isEqual:@"coorganizer"] ? @"Remove co-organizer" : @"Make co-organizer"
                            ];
    __weak typeof(self) w = self;
    NMChoose(self, NMString(person[@"name"]), labels, @"", ^(NSUInteger i) {
        if (i == 0) {
            [NMRouter
                 openRoute:NMInteger(person[@"id"]) == NMAppRepository.shared.current.userID ? @"profile" : @"person"
                parameters:@{@"id" : person[@"id"]}
                      from:w
                     modal:NO];
            return;
        }
        NSString *action = banned ? @"unban" : @[
            @"remove", @"ban", @"transfer", [person[@"role"] isEqual:@"coorganizer"] ? @"revoke-role" : @"grant-role"
        ][i - 1];
        [w confirm:action person:person];
    });
}
- (void)confirm:(NSString *)action person:(NSDictionary *)person {
    __weak typeof(self) w = self;
    BOOL transfer = [action isEqual:@"transfer"];
    BOOL role = [action isEqual:@"grant-role"] || [action isEqual:@"revoke-role"];
    NSString *title = role       ? ([action isEqual:@"grant-role"] ? @"Make co-organizer" : @"Remove co-organizer")
                      : transfer ? @"Transfer ownership"
                      : [action isEqual:@"ban"]   ? @"Ban from group"
                      : [action isEqual:@"unban"] ? @"Lift restriction"
                                                  : @"Remove member";
    NMContentSheet *sheet = [[NMContentSheet alloc]
        initWithTitle:title
                build:^(NMContentSheet *s) {
                    __weak NMContentSheet *weakSheet = s;
                    [s.form addArrangedSubview:NMLabel(NMString(person[@"name"]), 19, UIFontWeightBold)];
                    NSString *message =
                        role ? ([action isEqual:@"grant-role"]
                                    ? @"This member can review join requests, invite their friends and manage event "
                                      @"attendance. Only the owner can change privacy, appoint roles or transfer "
                                      @"ownership."
                                    : @"This removes delegated permissions and revokes pending invitations they sent. "
                                      @"Membership and existing tickets remain.")
                        : transfer ? @"This transfers the group and all its events to this member. You'll remain a "
                                     @"member and lose organizer controls. Tickets and messages stay unchanged."
                        : [action isEqual:@"ban"] ? @"This removes membership and prevents new group memberships and "
                                                    @"bookings. Existing tickets remain valid."
                        : [action isEqual:@"unban"]
                            ? @"This person can join the group again. Membership is not restored automatically."
                            : @"This person can join again. Existing event tickets remain valid.";
                    [s.form addArrangedSubview:NMLabel(message, 14, UIFontWeightRegular)];
                    NMFormField *reason = [[NMFormField alloc] initWithLabel:@"Note"
                                                                 placeholder:@"Optional note (up to 500 characters)"
                                                                    password:NO];
                    [s.form addArrangedSubview:reason];
                    UILabel *error = NMLabel(@"", 12, UIFontWeightRegular);
                    error.textColor = NMAccent();
                    [s.form addArrangedSubview:error];
                    NMButton *button = [NMButton button:@"Confirm"
                                                 symbol:nil
                                                 action:^{
                                                 }];
                    __weak NMButton *weakButton = button;
                    [button addAction:[UIAction actionWithHandler:^(UIAction *a) {
                                [weakSheet.view endEditing:YES];
                                weakButton.enabled = NO;
                                [w.model action:action
                                         member:NMInteger(person[@"id"])
                                         reason:reason.input.text ?: @""
                                     completion:^(BOOL ok) {
                                         weakButton.enabled = YES;
                                         if (ok)
                                             [weakSheet closeThen:^{
                                                 if (transfer) {
                                                     [w finishEditing];
                                                 } else
                                                     [NMToast show:@"Group membership updated" inViewController:w];
                                             }];
                                         else
                                             error.text = w.model.error.localizedDescription;
                                     }];
                            }]
                        forControlEvents:UIControlEventTouchUpInside];
                    button.gradient = YES;
                    [s.footer addArrangedSubview:button];
                    s.dirtyCheck = ^BOOL {
                        return w.model.working;
                    };
                }];
    NMPresentSheet(self, sheet);
}
@end
