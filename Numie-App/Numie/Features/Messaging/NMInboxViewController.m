#import "NMContentScrollView.h"
#import "NMArchiveEmptyView.h"
#import "NMImageView.h"
#import "NMMessagingViewControllers.h"
#import "NMMessagingViewModel.h"
#import "NMRouter.h"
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
        [self configureTitle:@"Archive" close:NO];
    self.model = [[NMInboxViewModel alloc] initWithRepository:NMCommunicationRepository.new];
    UIStackView *header = NMStack(UILayoutConstraintAxisVertical, 16);
    UIStackView *title = NMStack(UILayoutConstraintAxisHorizontal, 8);
    title.alignment = UIStackViewAlignmentCenter;
    [title addArrangedSubview:NMLabel(@"Messages", 24, UIFontWeightBold)];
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
    compose.accessibilityLabel = @"Archive";
    [compose.widthAnchor constraintEqualToConstant:44].active = YES;
    [title addArrangedSubview:compose];
    [header addArrangedSubview:title];
    UIStackView *tabs = NMStack(UILayoutConstraintAxisHorizontal, 8);
    tabs.distribution = UIStackViewDistributionFillEqually;
    self.allButton = [NMButton button:@"All messages"
                               symbol:nil
                               action:^{
                                   w.unreadOnly = NO;
                                   [w render];
                               }];
    self.unreadButton = [NMButton button:@"Unread"
                                  symbol:nil
                                  action:^{
                                      w.unreadOnly = YES;
                                      [w render];
                                  }];
    [tabs addArrangedSubview:self.allButton];
    [tabs addArrangedSubview:self.unreadButton];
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
    [self.table reloadData];
    if (!self.model.loading)
        [self.table.refreshControl endRefreshing];
    if (!self.shown.count && self.archived && !self.model.loading && !self.model.error) {
        self.table.backgroundView=NMArchiveEmptyView.new;
    } else if (!self.shown.count) {
        NMPageStateView *state = NMPageStateView.new;
        __weak typeof(self) w = self;
        NSString *message = self.model.error   ? self.model.error.localizedDescription
                            : self.model.loading ? @"Loading messages…"
                            : self.unreadOnly ? @"All caught up! You’ve read all your messages."
                                              : @"No conversations yet. Say hello to a friend.";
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
    cell.accessibilityLabel = [@"Chat with " stringByAppendingString:c.name];
    cell.accessibilityValue =
        c.unread ? [NSString stringWithFormat:@"%ld unread messages", (long)MAX(1, c.unreadCount)] : @"Read";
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
    [copy addArrangedSubview:NMLabel(c.name, 15, c.unread ? UIFontWeightBold : UIFontWeightSemibold)];
    UILabel *preview = NMLabel(c.text, 13, UIFontWeightRegular);
    preview.textColor = NMColor(0x95867e);
    preview.numberOfLines = 1;
    [copy addArrangedSubview:preview];
    [row addArrangedSubview:copy];
    UIStackView *status = NMStack(UILayoutConstraintAxisVertical, 8);
    status.alignment = UIStackViewAlignmentTrailing;
    NSDateFormatter *f = NSDateFormatter.new;
    f.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US"];
    f.dateFormat = @"MMM d";
    UILabel *time =
        NMLabel(NMISODate(c.createdAt) ? [f stringFromDate:NMISODate(c.createdAt)] : @"", 10, UIFontWeightRegular);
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
                                           ?: @"Unable to update this conversation. Please try again."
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
                                                title:self.archived ? @"Unarchive" : @"Archive"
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
                             [UIAction actionWithTitle:w.archived ? @"Unarchive conversation" : @"Archive conversation"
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
