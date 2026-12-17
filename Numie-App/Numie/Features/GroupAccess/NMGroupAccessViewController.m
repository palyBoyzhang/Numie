#import "NMLocalization.h"
#import "NMGroupAccessViewController.h"
#import "NMAppRepository.h"
#import "NMContentScrollView.h"
#import "NMGroupAccessViewModel.h"
#import "NMRouter.h"
#import "NMGroupWelcomeViewController.h"
@interface NMGroupAccessViewController () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property(nonatomic, strong) NMGroupAccessViewModel *model;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) UIStackView *head, *ownerControls, *policyControls;
@property(nonatomic, strong) UIView *policyHeader;
@property(nonatomic, strong) UILabel *summary, *errorLabel;
@property(nonatomic, strong) UISegmentedControl *tabs;
@property(nonatomic, strong) UISwitch *approval, *photoRequired;
@property(nonatomic, strong) UITextField *search;
@property(nonatomic, strong) NMButton *previous, *privacy, *welcome;
@property(nonatomic, strong) NMLoadFooterView *next;
@property(nonatomic, copy) NSArray *shown;
@end
@implementation NMGroupAccessViewController
- (instancetype)initWithGroup:(NSInteger)group {
    if ((self = [super init]))
        _model = [[NMGroupAccessViewModel alloc] initWithGroup:group];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildFormWithTitle:NML(@"Requests & invitations") close:NO];
    self.view.accessibilityIdentifier = @"numie.native.groupAccess";
    self.scroll.hidden = YES;
    self.head = NMStack(UILayoutConstraintAxisVertical, 16);
    self.summary = NMLabel(NML(@"Loading group…"), 15, UIFontWeightSemibold);
    self.summary.accessibilityIdentifier=@"numie.groupAccess.summary";
    [self.head addArrangedSubview:self.summary];
    self.ownerControls = NMStack(UILayoutConstraintAxisVertical, 12);
    self.policyControls = NMStack(UILayoutConstraintAxisVertical, 12);
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 8);
    [row addArrangedSubview:NMLabel(NML(@"Require approval for new members"), 14, UIFontWeightMedium)];
    self.approval = UISwitch.new;
    self.approval.accessibilityLabel = NML(@"Require approval for new members");
    [self.approval addTarget:self action:@selector(toggleApproval) forControlEvents:UIControlEventValueChanged];
    row.alignment=UIStackViewAlignmentCenter;
    [self.approval setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [row addArrangedSubview:self.approval];
    [self.policyControls addArrangedSubview:row];
    [self.policyControls addArrangedSubview:NMLabel(NML(@"Existing requests stay pending until reviewed. Invitations let your friends confirm membership directly."),
                                                    12, UIFontWeightRegular)];
    UIStackView *photoRow = NMStack(UILayoutConstraintAxisHorizontal, 8);
    [photoRow addArrangedSubview:NMLabel(NML(@"Require profile photo"), 14, UIFontWeightMedium)];
    self.photoRequired = UISwitch.new;
    self.photoRequired.accessibilityLabel = NML(@"Require profile photo");
    [self.photoRequired addTarget:self action:@selector(togglePhoto) forControlEvents:UIControlEventValueChanged];
    photoRow.alignment=UIStackViewAlignmentCenter;
    [self.photoRequired setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [photoRow addArrangedSubview:self.photoRequired];
    [self.policyControls addArrangedSubview:photoRow];
    __weak typeof(self) privacySelf = self;
    self.privacy = [NMButton button:NML(@"Make group private")
                             symbol:@"lock"
                             action:^{
                                 [privacySelf makePrivate];
                             }];
    [self.policyControls addArrangedSubview:self.privacy];
    self.welcome=[NMButton button:NML(@"Welcome message to new members") symbol:@"sparkles" action:^{
        [NMRouter pushController:[[NMGroupWelcomeEditorViewController alloc]initWithGroup:privacySelf.model.groupID] from:privacySelf];
    }];
    [self.policyControls addArrangedSubview:self.welcome];
    self.tabs = [[UISegmentedControl alloc] initWithItems:@[ NML(@"Requests"), NML(@"Invite friends"), NML(@"Invitations") ]];
    self.tabs.selectedSegmentIndex = 0;
    self.tabs.selectedSegmentTintColor=NMColor(0xffd4df);
    [self.tabs.heightAnchor constraintEqualToConstant:44].active=YES;
    [self.tabs setTitleTextAttributes:@{NSFontAttributeName:[UIFont systemFontOfSize:12 weight:UIFontWeightMedium]} forState:UIControlStateNormal];
    [self.tabs addTarget:self action:@selector(changeTab) forControlEvents:UIControlEventValueChanged];
    [self.ownerControls addArrangedSubview:self.tabs];
    self.search = UITextField.new;
    self.search.placeholder = NML(@"Search people");
    self.search.accessibilityLabel = NML(@"Search people");
    self.search.borderStyle = UITextBorderStyleRoundedRect;
    self.search.delegate = self;
    self.search.returnKeyType = UIReturnKeySearch;
    [self.search.heightAnchor constraintEqualToConstant:44].active = YES;
    [self.ownerControls addArrangedSubview:self.search];
    [self.head addArrangedSubview:self.ownerControls];
    [self.view addSubview:self.head];
    self.head.translatesAutoresizingMaskIntoConstraints = NO;
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.policyHeader = UIView.new;
    [self.policyHeader addSubview:self.policyControls];
    NMPin(self.policyControls, self.policyHeader, UIEdgeInsetsMake(16, 20, 24, 20));
    self.table.backgroundColor=UIColor.whiteColor;
    self.table.separatorInset=UIEdgeInsetsMake(0,20,0,20);
    self.table.cellLayoutMarginsFollowReadableWidth=YES;
    self.table.delegate = self;
    self.table.dataSource = self;
    self.table.rowHeight = 72;
    self.table.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.table];
    [NSLayoutConstraint activateConstraints:@[
        [self.head.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:12],
        [self.head.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [self.head.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [self.table.topAnchor constraintEqualToAnchor:self.head.bottomAnchor constant:12],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:self.footer.topAnchor constant:-8]
    ]];
    self.table.refreshControl = NMRefreshControl.new;
    [self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    __weak typeof(self) w = self;
    self.model.onChange = ^{
        [w render];
    };
    self.model.onJoined=^(NSDictionary *welcome) {
        if (welcome.count) [NMRouter openRoute:@"groupWelcome" parameters:@{@"id":@(w.model.groupID),@"notificationId":welcome[@"notificationId"] ?: @0} from:w modal:NO];
        else { [NMToast show:NML(@"You're in!") inViewController:w]; [NMRouter openRoute:@"group" parameters:@{@"id":@(w.model.groupID)} from:w modal:NO]; }
    };
    [self render];
}
- (BOOL)owner {
    return NMAppRepository.shared.current.authenticated &&
           NMInteger(self.model.result[@"group"][@"ownerId"]) == NMAppRepository.shared.current.userID;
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
        [NMToast show:NML(@"Please wait for the current request to finish.") inViewController:self];
        return;
    }
    [super requestBack];
}
- (void)refresh {
    [self.model load:1];
}
- (void)changeTab {
    self.model.tab = @[ @"requests", @"friends", @"invitations" ][self.tabs.selectedSegmentIndex];
    [self.model load:1];
}
- (BOOL)textFieldShouldReturn:(UITextField *)field {
    [field resignFirstResponder];
    self.model.query = field.text ?: @"";
    [self.model load:1];
    return YES;
}
- (void)toggleApproval {
    BOOL selected = self.approval.on;
    self.approval.on = !selected;
    __weak typeof(self) w = self;
    UIAlertController *a = [UIAlertController
        alertControllerWithTitle:selected ? NML(@"Require approval?") : NML(@"Allow anyone to join?")
                         message:NML(@"Existing requests will remain pending until you approve or decline them.")
                  preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:NML(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:NML(@"Confirm")
                                          style:UIAlertActionStyleDefault
                                        handler:^(UIAlertAction *x) {
                                            [w.model setApproval:selected];
                                        }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)togglePhoto {
    BOOL value = self.photoRequired.on;
    self.photoRequired.on = !value;
    __weak typeof(self) w = self;
    UIAlertController *a = [UIAlertController
        alertControllerWithTitle:value ? NML(@"Require a profile photo?") : NML(@"Make profile photos optional?")
                         message:NML(@"This applies when people request to join, are approved, or accept an invitation. Existing members stay in the group.")
                  preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:NML(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:NML(@"Confirm")
                                          style:UIAlertActionStyleDefault
                                        handler:^(UIAlertAction *x) {
                                            [w.model updateRules:@{@"requirePhoto" : @(value)}];
                                        }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)makePrivate {
    __weak typeof(self) w = self;
    UIAlertController *a = [UIAlertController
        alertControllerWithTitle:NML(@"Make group private?")
                         message:NML(@"This cannot be undone. The name, cover and introduction stay public. Members, discussions and exact event details are restricted. Existing tickets remain valid.")
                  preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:NML(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:NML(@"Make private")
                                          style:UIAlertActionStyleDestructive
                                        handler:^(UIAlertAction *x) {
                                            [w.model updateRules:@{@"private" : @YES, @"confirmation" : @"PRIVATE"}];
                                        }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)render {
    BOOL busy = self.model.working || self.model.loading, owner = self.owner,
         manager = owner || [self.model.result[@"group"][@"canReview"] boolValue];
    self.ownerControls.hidden = !manager;
    self.policyControls.hidden = !owner;
    BOOL privateGroup = [self.model.result[@"group"][@"private"] boolValue];
    [self.privacy setTitle:privateGroup ? NML(@"Private group") : NML(@"Make group private") forState:UIControlStateNormal];
    self.privacy.enabled = owner && !busy && !privateGroup;
    self.welcome.enabled = owner && !busy;
    self.photoRequired.on = [self.model.result[@"group"][@"requirePhoto"] boolValue];
    self.photoRequired.enabled = owner && !busy;
    self.tabs.enabled = !busy;
    self.approval.enabled = !busy;
    self.search.enabled = !busy;
    self.approval.on = [self.model.result[@"group"][@"approval"] boolValue];
    self.shown = self.model.people.copy;
    NSString *name = NMString(self.model.result[@"group"][@"name"]);
    BOOL invite = [self.model.result[@"invitation"] isEqual:@"pending"],
         pending = [self.model.result[@"request"] isEqual:@"pending"],
         joined = [NMAppRepository.shared.current.joined containsObject:name];
    self.summary.text =
        self.model.result.count
            ? [NSString
                  stringWithFormat:@"%@\n%@", name,
                                   manager  ? [NSString stringWithFormat:NML(@"People in this list: %ld"), (long)self.model.total]
                                   : joined ? NML(@"You're a member of this group.")
                                   : invite ? NML(@"The organizer invited you. Accept to join, or decline the invitation.")
                                   : pending ? NML(@"Your request is pending organizer approval.")
                                             : NML(@"No pending invitation. Visit the group to join.")]
            : NML(@"Loading group…");
    for (UIView *v in self.footer.arrangedSubviews) {
        [self.footer removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    UILabel *error = NMLabel(self.model.error.localizedDescription ?: (self.model.working?NML(@"Updating group…"):self.model.loading?NML(@"Refreshing…"):@""), 12, UIFontWeightRegular);
    error.textColor = NMAccent();
    [error.heightAnchor constraintGreaterThanOrEqualToConstant:20].active=YES;
    [self.footer addArrangedSubview:error];
    __weak typeof(self) w = self;
    if (manager && (self.model.hasMore || self.model.page > 1 || self.model.error)) {
        UIStackView *pages = NMStack(UILayoutConstraintAxisHorizontal, 12);
        pages.distribution = UIStackViewDistributionFillEqually;
        self.previous = [NMButton button:NML(@"Previous")
                                  symbol:nil
                                  action:^{
                                      [w.model load:w.model.page - 1];
                                  }];
        self.next = NMLoadFooterView.new;
        self.next.action = ^{ [w.model load:w.model.error ? MAX(1, w.model.requestedPage) : w.model.page + 1]; };
        self.previous.enabled = !busy && self.model.page > 1;
        [self.next setState:self.model.loading ? NMLoadFooterStateLoading
            : self.model.error ? NMLoadFooterStateRetry
            : self.model.hasMore ? NMLoadFooterStateMore : NMLoadFooterStateEnd];
        self.next.userInteractionEnabled = !self.model.working;
        [pages addArrangedSubview:self.previous];
        [pages addArrangedSubview:self.next];
        [self.footer addArrangedSubview:pages];
    } else if (!manager) {
        NMProfile *profile = NMAppRepository.shared.current.profile;
        if ([self.model.result[@"group"][@"requirePhoto"] boolValue] && !profile.avatar.length &&
            profile.avatarPreset < 1) {
            [self.footer addArrangedSubview:[NMButton button:NML(@"Add profile photo")
                                                      symbol:@"camera"
                                                      action:^{
                                                          [NMRouter openRoute:@"profilePhoto"
                                                                   parameters:@{}
                                                                         from:w
                                                                        modal:NO];
                                                      }]];
        }
        if (invite && !joined) {
            for (NSString *operation in @[ @"accept", @"decline" ]) {
                NMButton *b =
                    [NMButton button:[operation isEqual:@"accept"] ? NML(@"Accept invitation") : NML(@"Decline invitation")
                              symbol:nil
                              action:^{
                                  [w confirm:operation
                                        kind:@"invitations"
                                      person:NMAppRepository.shared.current.userID
                                        name:name];
                              }];
                b.enabled = !busy;
                [self.footer addArrangedSubview:b];
            }
        }
        NMButton *open =
            [NMButton button:NML(@"View group")
                      symbol:nil
                      action:^{
                          [NMRouter openRoute:@"group" parameters:@{@"id" : @(w.model.groupID)} from:w modal:NO];
                      }];
        open.enabled = !busy;
        [self.footer addArrangedSubview:open];
    }
    if (owner) {
        self.table.tableHeaderView = self.policyHeader;
        [self sizePolicyHeader];
    } else
        self.table.tableHeaderView = nil;
    [self.table reloadData];
    if (!self.model.loading)
        [self.table.refreshControl endRefreshing];
    self.table.tableFooterView=nil;
    if (!self.shown.count) {
        NMPageStateView *state = NMPageStateView.new;
        if (self.model.loading)
            [state showLoading];
        else
            [state showMessage:self.model.loading ? NML(@"Loading…")
                           : self.model.error ? self.model.error.localizedDescription
                           : owner            ? ([self.model.tab isEqual:@"requests"] ? NML(@"No pending join requests.")
                                                 : [self.model.tab isEqual:@"friends"]
                                                     ? NML(@"No eligible friends. Add friends before inviting them.")
                                                     : NML(@"No pending invitations."))
                                              : @""
                     retry:nil];
        if(owner){state.frame=CGRectMake(0,0,MAX(1,self.table.bounds.size.width),140);self.table.tableFooterView=state;self.table.backgroundView=nil;}
        else self.table.backgroundView = state;
    } else
        self.table.backgroundView = nil;
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self sizePolicyHeader];
}
- (void)sizePolicyHeader {
    if (!self.owner || self.table.bounds.size.width <= 0)
        return;
    CGFloat width = self.table.bounds.size.width;
    CGSize size = [self.policyHeader systemLayoutSizeFittingSize:CGSizeMake(width, UILayoutFittingCompressedSize.height)
                                   withHorizontalFittingPriority:UILayoutPriorityRequired
                                         verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    if (fabs(self.policyHeader.frame.size.width - width) > .5 ||
        fabs(self.policyHeader.frame.size.height - size.height) > .5) {
        self.policyHeader.frame = CGRectMake(0, 0, width, size.height);
        self.table.tableHeaderView = self.policyHeader;
    }
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return self.shown.count;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"person"]
                                ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                                                          reuseIdentifier:@"person"];
    NSDictionary *p = self.shown[path.row];
    cell.textLabel.text = NMString(p[@"name"]);
    cell.textLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    cell.detailTextLabel.text = [p[@"state"] isEqual:@"pending"]   ? NML(@"Review join request")
                                : [p[@"state"] isEqual:@"invited"] ? NML(@"Invitation pending")
                                                                   : NML(@"Invite to group");
    cell.detailTextLabel.textColor = NMAccent();
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.accessibilityIdentifier = [NSString stringWithFormat:@"numie.groupAccess.person.%@", p[@"id"]];
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    if (self.model.working || self.model.loading)
        return;
    NSDictionary *p = self.shown[path.row];
    NSArray *operations = [self.model.tab isEqual:@"requests"] ? @[ @"approve", @"decline" ]
                          : [p[@"state"] isEqual:@"invited"]   ? @[ @"revoke" ]
                                                               : @[ @"invite" ];
    NSDictionary *labels = @{
        @"approve" : NML(@"Approve request"),
        @"decline" : NML(@"Decline request"),
        @"revoke" : NML(@"Revoke invitation"),
        @"invite" : NML(@"Invite friend")
    };
    UIAlertController *a =
        [UIAlertController alertControllerWithTitle:NMString(p[@"name"])
                                            message:NML(@"Invitations expire in 7 days. Declined requests or invitations cannot be repeated for 24 hours.")
                                     preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) w = self;
    for (NSString *operation in operations)
        [a addAction:[UIAlertAction actionWithTitle:labels[operation]
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *x) {
                                                [w.model action:operation
                                                           kind:[w.model.tab isEqual:@"requests"] ? @"requests"
                                                                                                  : @"invitations"
                                                         person:NMInteger(p[@"id"])];
                                            }]];
    [a addAction:[UIAlertAction actionWithTitle:NML(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = [table cellForRowAtIndexPath:path];
    a.popoverPresentationController.sourceRect = [table cellForRowAtIndexPath:path].bounds;
    [self presentViewController:a animated:YES completion:nil];
}
- (void)confirm:(NSString *)operation kind:(NSString *)kind person:(NSInteger)person name:(NSString *)name {
    NSDictionary *titles = @{
        @"approve" : NML(@"Approve request?"),
        @"decline" : NML(@"Decline?"),
        @"revoke" : NML(@"Revoke invitation?"),
        @"invite" : NML(@"Invite friend?"),
        @"accept" : NML(@"Accept invitation?")
    };
    UIAlertController *a = [UIAlertController
        alertControllerWithTitle:titles[operation]
                         message:[NSString
                                     stringWithFormat:@"%@ · %@", name,
                                                      [operation isEqual:@"approve"] || [operation isEqual:@"accept"]
                                                          ? NML(@"Membership will be confirmed.")
                                                      : [operation isEqual:@"invite"]
                                                          ? NML(@"This invitation expires in 7 days.")
                                                          : NML(@"The pending request or invitation will be closed.")]
                  preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) w = self;
    [a addAction:[UIAlertAction actionWithTitle:NML(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:NML(@"Confirm")
                                          style:UIAlertActionStyleDefault
                                        handler:^(UIAlertAction *x) {
                                            [w.model action:operation kind:kind person:person];
                                        }]];
    [self presentViewController:a animated:YES completion:nil];
}
@end
