#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMArchiveEmptyView.h"
#import "NMImageView.h"
#import "NMMessagingViewControllers.h"
#import "NMMessagingViewModel.h"
#import "NMRouter.h"
#import "NMFriendsViewModel.h"
#import "NMFormField.h"

// Choosing a recipient only opens a chat. A message is created by the existing send flow.
@interface NMMessageRecipientViewController : NMNativeViewController <UITableViewDataSource, UITableViewDelegate>
@property(nonatomic, strong) NMFriendsViewModel *model;
@property(nonatomic, strong) NMFormField *search;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, copy) NSArray<NMPerson *> *people;
@end
@implementation NMMessageRecipientViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    [self configureTitle:NML(@"New message") close:NO];
    self.view.accessibilityIdentifier = @"numie.native.messageRecipients";
    self.model = [[NMFriendsViewModel alloc] initWithRepository:NMSocialRepository.new];
    self.search = [[NMFormField alloc] initWithLabel:NML(@"To") placeholder:NML(@"Search friends") password:NO];
    self.search.input.accessibilityLabel = NML(@"Search friends");
    self.search.input.returnKeyType = UIReturnKeyDone;
    __weak typeof(self) w = self;
    self.search.onChange = ^(NSString *text) { [w render]; };
    self.search.onReturn = ^{ [w.view endEditing:YES]; };
    [self.view addSubview:self.search];
    self.search.translatesAutoresizingMaskIntoConstraints = NO;
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.rowHeight = 76;
    self.table.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.table.backgroundColor = UIColor.whiteColor;
    self.table.separatorColor = NMColor(0xf1e9e4);
    self.table.accessibilityIdentifier = @"numie.messages.recipients";
    [self.view addSubview:self.table];
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.search.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:16],
        [self.search.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [self.search.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [self.table.topAnchor constraintEqualToAnchor:self.search.bottomAnchor constant:16],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [self.table.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor]
    ]];
    self.table.refreshControl = NMRefreshControl.new;
    [self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    self.model.onChange = ^{ [w render]; };
    [self refresh];
}
- (void)refresh { [self.model refreshDiscover:NO]; }
- (void)render {
    NSString *query = [self.search.input.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    self.people = [self.model.accepted filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NMPerson *person, NSDictionary *bindings) {
        return !query.length || [person.name rangeOfString:query options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location != NSNotFound;
    }]];
    [self.table reloadData];
    if (!self.model.loading) [self.table.refreshControl endRefreshing];
    if (self.people.count) { self.table.backgroundView = nil; return; }
    NMPageStateView *state = NMPageStateView.new;
    __weak typeof(self) w = self;
    if (self.model.loading) [state showLoading];
    else [state showMessage:self.model.error ? self.model.error.localizedDescription : query.length ? NML(@"No friends match your search.") : NML(@"Your friends will appear here. Connect with someone in Friends to start a conversation.")
                      retry:self.model.error ? ^{ [w refresh]; } : nil];
    self.table.backgroundView = state;
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return self.people.count; }
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"recipient"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"recipient"];
    for (UIView *view in cell.contentView.subviews) [view removeFromSuperview];
    NMPerson *person = self.people[path.row];
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 12);
    row.alignment = UIStackViewAlignmentCenter;
    row.userInteractionEnabled = NO;
    NMImageView *avatar = NMImageView.new;
    avatar.layer.cornerRadius = 18;
    [avatar.widthAnchor constraintEqualToConstant:48].active = YES;
    [avatar.heightAnchor constraintEqualToConstant:48].active = YES;
    [avatar loadPath:person.imagePath];
    [row addArrangedSubview:avatar];
    UILabel *name = NMLabel(person.name, 15, UIFontWeightSemibold);
    name.textColor = NMColor(0x9c3c50);
    [row addArrangedSubview:name];
    [cell.contentView addSubview:row];
    NMPin(row, cell.contentView, UIEdgeInsetsMake(10, 0, 10, 8));
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.backgroundColor = UIColor.whiteColor;
    cell.accessibilityLabel = [NML(@"Message ") stringByAppendingString:person.name];
    cell.accessibilityTraits = UIAccessibilityTraitButton;
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    [self.view endEditing:YES];
    [NMRouter openRoute:@"chat" parameters:@{@"id":@(self.people[path.row].identifier)} from:self modal:NO];
}
@end

@interface NMInboxViewController () <UITableViewDataSource, UITableViewDelegate>
@property(nonatomic, strong) NMInboxViewModel *model;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) NMButton *allButton, *unreadButton;
@property(nonatomic, strong) UILabel *countLabel;
@property(nonatomic, copy) NSArray<NMConversation *> *shown;
@property(nonatomic) BOOL unreadOnly, archived;

@end
@implementation NMInboxViewController
- (instancetype)init {
    return [self initWithArchived:NO];
}
- (instancetype)initWithArchived:(BOOL)archived {
    if ((self = [super init]))
        _archived = archived;
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = self.archived ? @"numie.native.archive" : @"numie.native.messages";
    if (self.archived)
        [self configureTitle:NML(@"Archive") close:NO];
    self.model = [[NMInboxViewModel alloc] initWithRepository:NMCommunicationRepository.new];
    UIStackView *header = NMStack(UILayoutConstraintAxisVertical, 16);
    UIStackView *title = NMStack(UILayoutConstraintAxisHorizontal, 8);
    title.alignment = UIStackViewAlignmentCenter;
    [title addArrangedSubview:NMLabel(NML(@"Messages"), 24, UIFontWeightBold)];
    UIImageView *mark = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"bubble.left.and.bubble.right"]];
    mark.tintColor = NMAccent();
    mark.contentMode = UIViewContentModeScaleAspectFit;
    [mark.widthAnchor constraintEqualToConstant:21].active = YES;
    [mark.heightAnchor constraintEqualToConstant:21].active = YES;
    [title addArrangedSubview:mark];
    self.countLabel = NMLabel(@"", 12, UIFontWeightSemibold);
    self.countLabel.textColor = NMAccent();
    [title addArrangedSubview:self.countLabel];
    [title addArrangedSubview:UIView.new];
    __weak typeof(self) w = self;
    NMButton *compose = [NMButton button:@""
                                  symbol:@"archivebox"
                                  action:^{
                                      [NMRouter openRoute:@"archive" parameters:@{} from:w modal:NO];
                                  }];
    compose.accessibilityLabel = NML(@"Archive");
    [compose.widthAnchor constraintEqualToConstant:44].active = YES;
    [title addArrangedSubview:compose];
    [header addArrangedSubview:title];
    UIStackView *tabs = NMStack(UILayoutConstraintAxisHorizontal, 8);
    tabs.alignment = UIStackViewAlignmentCenter;
    self.allButton = [NMButton button:NML(@"All messages")
                               symbol:nil
                               action:^{
                                   w.unreadOnly = NO;
                                   [w render];
                               }];
    self.unreadButton = [NMButton button:NML(@"Unread")
                                  symbol:nil
                                  action:^{
                                      w.unreadOnly = YES;
                                      [w render];
                                  }];
    [tabs addArrangedSubview:self.allButton];
    [tabs addArrangedSubview:self.unreadButton];
    [tabs addArrangedSubview:UIView.new];
    [header addArrangedSubview:tabs];
    if (self.archived) {
        [title removeFromSuperview];
        [tabs removeFromSuperview];
        [header.heightAnchor constraintEqualToConstant:0].active = YES;
    }
    [self.view addSubview:header];
    header.translatesAutoresizingMaskIntoConstraints = NO;
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.delaysContentTouches = NO;
    self.table.rowHeight = 86;
    self.table.backgroundColor = UIColor.whiteColor;
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.table];
    [NSLayoutConstraint activateConstraints:@[
        [header.topAnchor
            constraintEqualToAnchor:self.archived ? self.toolbar.bottomAnchor : self.view.safeAreaLayoutGuide.topAnchor
                           constant:14],
        [header.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:18],
        [header.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-18],
        [self.table.topAnchor constraintEqualToAnchor:self.archived?self.toolbar.bottomAnchor:header.bottomAnchor constant:self.archived?0:14],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:18],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-18],
        [self.table.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]
    ]];
    if (!self.archived) {
        NMButton *newMessage = [NMButton button:@"" symbol:@"square.and.pencil" action:^{
            [NMRouter pushController:NMMessageRecipientViewController.new from:w];
        }];
        newMessage.gradient = YES;
        newMessage.tintColor = NMColor(0x171717);
        newMessage.accessibilityLabel = NML(@"New message");
        newMessage.accessibilityIdentifier = @"numie.messages.compose";
        newMessage.layer.cornerRadius = 26;
        [self.view addSubview:newMessage];
        newMessage.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [newMessage.widthAnchor constraintEqualToConstant:52],
            [newMessage.heightAnchor constraintEqualToConstant:52],
            [newMessage.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24],
            [newMessage.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-20]
        ]];
        self.table.contentInset = UIEdgeInsetsMake(0, 0, 80, 0);
    }
    self.table.refreshControl = NMRefreshControl.new;
    [self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    self.model.onChange = ^{
        [w render];
    };
    [self render];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.model refresh];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.model cancel];
}
- (void)refresh {
    [self.model refresh];
}
- (void)render {
    __weak typeof(self) w = self;
    [self performContentUpdate:^{
        [w renderContent];
    }];
}
- (void)renderContent {
    self.shown = [self.model.items
        filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NMConversation *c, NSDictionary *b) {
            return c.archived == self.archived && (!self.unreadOnly || c.unread);
        }]];
    NSInteger total = 0;
    for (NMConversation *c in self.model.items)
        if (!c.archived)
            total += MAX(c.unreadCount, c.unread ? 1 : 0);
    self.countLabel.text = total ? @(total).stringValue : @"";
    self.allButton.gradient = !self.unreadOnly;
    self.unreadButton.gradient = self.unreadOnly;
    self.allButton.accessibilityTraits = UIAccessibilityTraitButton | (!self.unreadOnly ? UIAccessibilityTraitSelected : 0);
    self.unreadButton.accessibilityTraits = UIAccessibilityTraitButton | (self.unreadOnly ? UIAccessibilityTraitSelected : 0);
    [self.table reloadData];
    if (!self.model.loading)
        [self.table.refreshControl endRefreshing];
    if (!self.shown.count && self.archived && !self.model.loading && !self.model.error) {
        self.table.backgroundView=NMArchiveEmptyView.new;
    } else if (!self.shown.count) {
        NMPageStateView *state = NMPageStateView.new;
        __weak typeof(self) w = self;
        NSString *message = self.model.error   ? self.model.error.localizedDescription
                            : self.model.loading ? NML(@"Loading messages…")
                            : self.unreadOnly ? NML(@"All caught up! You’ve read all your messages.")
                                              : NML(@"No conversations yet. Say hello to a friend.");
        if (self.model.loading && !self.model.error)
            [state showLoading];
        else
            [state showMessage:message retry:self.model.error?^{[w refresh];}:nil];
        self.table.backgroundView = state;
    } else
        self.table.backgroundView = nil;
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.shown.count;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"conversation"]
                                ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                                          reuseIdentifier:@"conversation"];
    for (UIView *v in cell.contentView.subviews)
        [v removeFromSuperview];
    NMConversation *c = self.shown[path.row];
    cell.backgroundColor = UIColor.whiteColor;
    cell.accessibilityLabel = [NML(@"Chat with ") stringByAppendingString:c.name];
    cell.accessibilityValue =
        c.unread ? [NSString stringWithFormat:NML(@"%ld unread messages"), (long)MAX(1, c.unreadCount)] : NML(@"Read");
    cell.accessibilityTraits = UIAccessibilityTraitButton;
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 12);
    row.alignment = UIStackViewAlignmentCenter;
    NMImageView *avatar = NMImageView.new;
    avatar.layer.cornerRadius = 26;
    [avatar.widthAnchor constraintEqualToConstant:52].active = YES;
    [avatar.heightAnchor constraintEqualToConstant:52].active = YES;
    [avatar loadPath:NMProfilePath(c.avatar, c.avatarPreset)];
    [row addArrangedSubview:avatar];
    UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 5);
    UILabel *name = NMLabel(c.name, 15, c.unread ? UIFontWeightBold : UIFontWeightSemibold);
    name.textColor = NMColor(0x9c3c50);
    [copy addArrangedSubview:name];
    UILabel *preview = NMLabel(c.text, 13, UIFontWeightRegular);
    preview.textColor = NMColor(0x95867e);
    preview.numberOfLines = 1;
    [copy addArrangedSubview:preview];
    [row addArrangedSubview:copy];
    UIStackView *status = NMStack(UILayoutConstraintAxisVertical, 8);
    status.alignment = UIStackViewAlignmentTrailing;
    NSDateFormatter *f = NSDateFormatter.new;
    f.locale = NMAppLocale();
    NSDate *date = NMISODate(c.createdAt);
    NSCalendar *calendar = NSCalendar.currentCalendar;
    f.dateFormat = [calendar isDateInToday:date ?: NSDate.distantPast] ? @"h:mm a" : @"MMM d";
    NSString *timeText = !date ? @"" : [calendar isDateInYesterday:date] ? NML(@"Yesterday") : [f stringFromDate:date];
    UILabel *time = NMLabel(timeText, 10, UIFontWeightRegular);
    time.textColor = NMColor(0x998b83);
    [status addArrangedSubview:time];
    if (c.unread) {
        UIView *dot = UIView.new;
        dot.backgroundColor = NMAccent();
        dot.layer.cornerRadius = 4;
        [dot.widthAnchor constraintEqualToConstant:8].active = YES;
        [dot.heightAnchor constraintEqualToConstant:8].active = YES;
        [status addArrangedSubview:dot];
    }
    [row addArrangedSubview:status];
    [status setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [cell.contentView addSubview:row];
    NMPin(row, cell.contentView, UIEdgeInsetsMake(12, 0, 12, 0));
    row.userInteractionEnabled = NO;
    UIView *separator = UIView.new;
    separator.backgroundColor = NMColor(0xf1e9e4);
    [cell.contentView addSubview:separator];
    separator.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [separator.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor],
        [separator.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor],
        [separator.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor],
        [separator.heightAnchor constraintEqualToConstant:.5]
    ]];
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    if (self.model.working)
        return;
    NMConversation *c = self.shown[path.row];
    [NMRouter openRoute:@"chat" parameters:@{@"id" : @(c.identifier)} from:self modal:NO];
}
- (void)archiveConversation:(NMConversation *)conversation completion:(void (^)(BOOL))completion {
    if (self.model.working) {
        completion(NO);
        return;
    }
    __weak typeof(self) w = self;
    [self.model setArchived:!self.archived
                     person:conversation.identifier
                 completion:^(BOOL ok) {
                     completion(ok);
                     if (!ok)
                         [NMToast show:w.model.error.localizedDescription
                                           ?: NML(@"Unable to update this conversation. Please try again.")
                             inViewController:w];
                 }];
}
- (UISwipeActionsConfiguration *)tableView:(UITableView *)table
    trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)path {
    if (self.model.working || path.row >= self.shown.count)
        return nil;
    NMConversation *conversation = self.shown[path.row];
    __weak typeof(self) w = self;
    UIContextualAction *action =
        [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
                                                title:self.archived ? NML(@"Unarchive") : NML(@"Archive")
                                              handler:^(UIContextualAction *a, UIView *view, void (^done)(BOOL)) {
                                                  [w archiveConversation:conversation completion:done];
                                              }];
    action.image = [UIImage systemImageNamed:self.archived ? @"tray.and.arrow.down" : @"archivebox"];
    action.backgroundColor = NMAccent();
    UISwipeActionsConfiguration *configuration = [UISwipeActionsConfiguration configurationWithActions:@[ action ]];
    configuration.performsFirstActionWithFullSwipe = NO;
    return configuration;
}
- (UIContextMenuConfiguration *)tableView:(UITableView *)table
    contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)path
                                        point:(CGPoint)point {
    if (self.model.working || path.row >= self.shown.count)
        return nil;
    NMConversation *conversation = self.shown[path.row];
    __weak typeof(self) w = self;
    return [UIContextMenuConfiguration
        configurationWithIdentifier:nil
                    previewProvider:nil
                     actionProvider:^UIMenu *(NSArray *suggested) {
                         UIAction *action =
                             [UIAction actionWithTitle:w.archived ? NML(@"Unarchive conversation") : NML(@"Archive conversation")
                                                 image:[UIImage systemImageNamed:@"archivebox"]
                                            identifier:nil
                                               handler:^(UIAction *a) {
                                                   [w archiveConversation:conversation
                                                               completion:^(BOOL ok){
                                                               }];
                                               }];
                         return [UIMenu menuWithTitle:@"" children:@[ action ]];
                     }];
}
@end
