#import "NMContentScrollView.h"
#import "NMAdmissionViewControllers.h"
#import "NMAdmissionViewModel.h"
#import "NMContentSheet.h"
#import "NMFormField.h"
#import "NMImageView.h"
#import "NMQRCodeScannerViewController.h"
#import "NMRouter.h"
@interface NMAdmissionViewController () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property(nonatomic, strong) NMAdmissionViewModel *model;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) UILabel *summaryLabel, *errorLabel;
@property(nonatomic, strong) UISegmentedControl *tabs;
@property(nonatomic, strong) UITextField *search;
@property(nonatomic, strong) NMButton *previous;
@property(nonatomic, strong) NMLoadFooterView *next;
@property(nonatomic, copy) NSArray *shown;
@end
@implementation NMAdmissionViewController
- (instancetype)initWithEvent:(NSInteger)identifier {
    if ((self = [super init]))
        _model = [[NMAdmissionViewModel alloc] initWithEvent:identifier];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildFormWithTitle:@"Manage attendees" close:NO];
    self.view.accessibilityIdentifier = @"numie.native.admissions";
    self.scroll.hidden = YES;
    __weak typeof(self) w = self;
    NMButton *scan = [NMButton button:@""
                               symbol:@"qrcode.viewfinder"
                               action:^{
                                   [w scan];
                               }];
    scan.accessibilityLabel = @"Scan ticket";
    [scan.widthAnchor constraintEqualToConstant:44].active = YES;
    [self.toolbarActions addArrangedSubview:scan];
    NMButton *manual = [NMButton button:@""
                                 symbol:@"keyboard"
                                 action:^{
                                     [w manual];
                                 }];
    manual.accessibilityLabel = @"Enter ticket code";
    [manual.widthAnchor constraintEqualToConstant:44].active = YES;
    [self.toolbarActions addArrangedSubview:manual];
    UIStackView *head = NMStack(UILayoutConstraintAxisVertical, 12);
    self.summaryLabel = NMLabel(@"Loading guest list…", 13, UIFontWeightRegular);
    self.summaryLabel.accessibilityIdentifier = @"numie.admissions.summary";
    [head addArrangedSubview:self.summaryLabel];
    self.tabs = [[UISegmentedControl alloc] initWithItems:@[ @"Attendees", @"Checked in", @"Waitlist" ]];
    self.tabs.selectedSegmentIndex = 0;
    [self.tabs addTarget:self action:@selector(changeTab) forControlEvents:UIControlEventValueChanged];
    [head addArrangedSubview:self.tabs];
    self.search = UITextField.new;
    self.search.placeholder = @"Search guests";
    self.search.accessibilityLabel = @"Search guests";
    self.search.borderStyle = UITextBorderStyleRoundedRect;
    self.search.returnKeyType = UIReturnKeySearch;
    self.search.delegate = self;
    [self.search.heightAnchor constraintEqualToConstant:44].active = YES;
    [head addArrangedSubview:self.search];
    [self.view addSubview:head];
    head.translatesAutoresizingMaskIntoConstraints = NO;
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.rowHeight = 94;
    self.table.delaysContentTouches = NO;
    self.table.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.table];
    [NSLayoutConstraint activateConstraints:@[
        [head.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:12],
        [head.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [head.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [self.table.topAnchor constraintEqualToAnchor:head.bottomAnchor constant:10],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [self.table.bottomAnchor constraintEqualToAnchor:self.footer.topAnchor constant:-8]
    ]];
    self.errorLabel = NMLabel(@"", 12, UIFontWeightRegular);
    self.errorLabel.textColor = NMAccent();
    self.errorLabel.accessibilityIdentifier = @"numie.admissions.error";
    [self.footer addArrangedSubview:self.errorLabel];
    UIStackView *pages = NMStack(UILayoutConstraintAxisHorizontal, 10);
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
    self.model.tab = @[ @"attendees", @"checked", @"waitlist" ][self.tabs.selectedSegmentIndex];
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
    NSDictionary *s = self.model.summary;
    self.summaryLabel.text =
        s.count ? [NSString stringWithFormat:@"%@\n%@ checked in · %@ registered · %@ seats · %@ waiting\n%@ places "
                                             @"available. Check-in includes the ticket’s guests.",
                                             NMString(self.model.event[@"title"]), s[@"checkedIn"], s[@"registered"],
                                             s[@"seats"], s[@"waiting"], s[@"available"]]
                : @"Loading guest list…";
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
            [state showMessage:self.model.loading?@"Loading…":self.model.error?self.model.error.localizedDescription:@"No guests match this list." retry:self.model.error?^{[w refresh];}:nil];
        self.table.backgroundView = state;
    } else
        self.table.backgroundView = nil;
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return self.shown.count;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"guest"]
                                ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                                          reuseIdentifier:@"guest"];
    for (UIView *v in cell.contentView.subviews)
        [v removeFromSuperview];
    NSDictionary *person = self.shown[path.row];
    BOOL waiting = [self.model.tab isEqual:@"waitlist"], checked = NMString(person[@"checkedAt"]).length > 0;
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 9);
    row.alignment = UIStackViewAlignmentCenter;
    NMImageView *avatar = NMImageView.new;
    [avatar.widthAnchor constraintEqualToConstant:44].active = YES;
    [avatar.heightAnchor constraintEqualToConstant:44].active = YES;
    avatar.layer.cornerRadius = 22;
    [avatar loadPath:NMProfilePath(person[@"avatar"], NMInteger(person[@"avatarPreset"]))];
    [row addArrangedSubview:avatar];
    UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 4);
    [copy addArrangedSubview:NMLabel(NMString(person[@"name"]), 14, UIFontWeightSemibold)];
    [copy
        addArrangedSubview:NMLabel([NSString stringWithFormat:@"%@%@ · %ld %@",
                                                              waiting ? [NSString stringWithFormat:@"#%@ · ",
                                                                                                   person[@"position"]]
                                                                      : @"",
                                                              waiting   ? @"Waiting"
                                                              : checked ? @"Checked in"
                                                                        : @"Not checked in",
                                                              (long)NMInteger(person[@"guests"]) + 1, @"seats"],
                                   11, UIFontWeightRegular)];
    [row addArrangedSubview:copy];
    __weak typeof(self) w = self;
    NMButton *action = [NMButton button:waiting   ? @"Confirm"
                                        : checked ? @"Undo"
                                                  : @"Check in"
                                 symbol:nil
                                 action:^{
                                     if (waiting)
                                         [w confirmPromotion:person];
                                     else
                                         [w.model check:NMString(person[@"ticketCode"])
                                                   undo:checked
                                             completion:^(BOOL ok, NSDictionary *result) {
                                                 if (ok)
                                                     [NMToast show:checked ? @"Check-in removed" : @"User checked in"
                                                         inViewController:w];
                                             }];
                                 }];
    action.accessibilityLabel = [NSString stringWithFormat:@"%@ %@",
                                                           waiting   ? @"Confirm waitlist for"
                                                           : checked ? @"Undo check-in for"
                                                                     : @"Check in",
                                                           NMString(person[@"name"])];
    action.enabled = !self.model.working && !self.model.loading && (!waiting || [person[@"canPromote"] boolValue]);
    [action.widthAnchor constraintEqualToConstant:100].active = YES;
    [row addArrangedSubview:action];
    [cell.contentView addSubview:row];
    NMPin(row, cell.contentView, UIEdgeInsetsMake(10, 0, 10, 0));
    return cell;
}
- (void)confirmPromotion:(NSDictionary *)person {
    __weak typeof(self) w = self;
    UIAlertController *a = [UIAlertController
        alertControllerWithTitle:@"Confirm this place?"
                         message:@"This creates a ticket for this person and their guests. No coins are charged."
                  preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction
                     actionWithTitle:@"Confirm"
                               style:UIAlertActionStyleDefault
                             handler:^(UIAlertAction *x) {
                                 [w.model promote:NMInteger(person[@"id"])
                                       completion:^(BOOL ok) {
                                           if (ok)
                                               [NMToast show:@"Place confirmed. The attendee has been notified."
                                                   inViewController:w];
                                       }];
                             }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)manual {
    if (self.model.working || self.presentedViewController)
        return;
    __weak typeof(self) w = self;
    NMContentSheet *sheet = [[NMContentSheet alloc]
        initWithTitle:@"Enter ticket code"
                build:^(NMContentSheet *s) {
                    __weak NMContentSheet *weakSheet = s;
                    NMFormField *field = [[NMFormField alloc] initWithLabel:@"Ticket code"
                                                                placeholder:@"Full ticket code"
                                                                   password:NO];
                    field.input.clearButtonMode = UITextFieldViewModeWhileEditing;
                    field.input.autocorrectionType = UITextAutocorrectionTypeNo;
                    field.input.autocapitalizationType = UITextAutocapitalizationTypeNone;
                    [s.form addArrangedSubview:field];
                    UILabel *error = NMLabel(@"", 13, UIFontWeightRegular);
                    error.textColor = NMAccent();
                    [s.form addArrangedSubview:error];
                    NMButton *check = [NMButton button:@"Check in ticket"
                                                symbol:@"checkmark"
                                                action:^{
                                                }];
                    __weak NMButton *weakButton = check;
                    [check addAction:[UIAction actionWithHandler:^(UIAction *action) {
                               [weakSheet.view endEditing:YES];
                               weakButton.enabled = NO;
                               [w.model check:field.input.text ?: @""
                                         undo:NO
                                   completion:^(BOOL ok, NSDictionary *result) {
                                       weakButton.enabled = YES;
                                       if (ok)
                                           [weakSheet closeThen:^{
                                               [NMToast show:[result[@"alreadyCheckedIn"] boolValue]
                                                                 ? @"This ticket is already checked in."
                                                                 : @"Ticket checked in"
                                                   inViewController:w];
                                           }];
                                       else
                                           error.text = w.model.error.localizedDescription;
                                   }];
                           }]
                        forControlEvents:UIControlEventTouchUpInside];
                    check.gradient = YES;
                    [s.footer addArrangedSubview:check];
                    s.dirtyCheck = ^BOOL {
                        return w.model.working;
                    };
                }];
    NMPresentSheet(self, sheet);
}
- (void)scan {
    if (self.model.working || self.presentedViewController)
        return;
    NMQRCodeScannerViewController *scanner = NMQRCodeScannerViewController.new;
    __weak typeof(self) w = self;
    scanner.completion = ^(NSString *code) {
        [w.model check:code
                  undo:NO
            completion:^(BOOL ok, NSDictionary *result) {
                [NMToast show:ok ? ([result[@"alreadyCheckedIn"] boolValue] ? @"This ticket is already checked in."
                                                                            : @"Ticket checked in")
                                 : w.model.error.localizedDescription
                    inViewController:w];
            }];
    };
    [self presentViewController:scanner animated:YES completion:nil];
}
@end
