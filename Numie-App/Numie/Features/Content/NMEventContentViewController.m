#import "NMLocalization.h"
#import "NMActionSheet.h"
#import "NMContentScrollView.h"
#import "NMAvatarPicker.h"
#import "NMContentSheet.h"
#import "NMContentViewControllers.h"
#import "NMContentViewModels.h"
#import "NMFormField.h"
#import "NMImageView.h"
#import "NMRouter.h"
@interface NMEventContentViewController () <UITableViewDataSource, UITableViewDelegate>
@property(nonatomic, strong) NMEventContentViewModel *model;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, copy) NSArray<NSDictionary *> *shown;
@property(nonatomic, strong) NMAvatarPicker *picker;
@property(nonatomic, strong) NMButton *addButton;
@property(nonatomic, strong) NMLoadFooterView *moreButton;
@property(nonatomic, strong) UILabel *errorLabel;
@property(nonatomic) BOOL picking;
@end
@implementation NMEventContentViewController
- (instancetype)initWithEvent:(NSInteger)e photos:(BOOL)p {
    if ((self = [super init]))
        _model = [[NMEventContentViewModel alloc] initWithEvent:e photos:p];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = self.model.photos ? @"numie.native.eventPhotos" : @"numie.native.eventComments";
    [self buildFormWithTitle:self.model.photos ? NML(@"Photos") : NML(@"Comments") close:NO];
    self.scroll.hidden = YES;
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.rowHeight = UITableViewAutomaticDimension;
    self.table.estimatedRowHeight = self.model.photos ? 280 : 100;
    self.table.delaysContentTouches = NO;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.backgroundColor = UIColor.whiteColor;
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.table];
    [NSLayoutConstraint activateConstraints:@[
        [self.table.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],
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
    self.errorLabel = NMLabel(@"", 12, UIFontWeightRegular);
    self.errorLabel.textColor = NMAccent();
    self.errorLabel.accessibilityIdentifier = @"numie.content.listError";
    [self.footer addArrangedSubview:self.errorLabel];
    self.addButton = [NMButton button:self.model.photos ? NML(@"Add photo") : NML(@"Write a comment")
                               symbol:self.model.photos ? @"photo.badge.plus" : @"bubble.left"
                               action:^{
                                   if (w.model.photos)
                                       [w addPhoto];
                                   else
                                       [NMRouter openRoute:@"composeContent"
                                                parameters:@{
                                                    @"mode" : @"comment",
                                                    @"id" : @(w.model.eventID),
                                                    @"target" : @"event"
                                                }
                                                      from:w
                                                     modal:NO];
                               }];
    self.addButton.gradient = YES;
    [self.footer addArrangedSubview:self.addButton];
    self.moreButton = NMLoadFooterView.new;
    self.moreButton.action = ^{ if (w.model.error) [w.model retry]; else [w.model more]; };
    self.moreButton.frame = CGRectMake(0, 0, 300, 64);
    [self render];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refresh];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.model cancel];
}
- (void)refresh {
    [self.model refresh];
}
- (BOOL)hasUnsavedChanges {
    return self.model.working || self.picking;
}
- (void)requestBack {
    if (self.hasUnsavedChanges) {
        [NMToast show:NML(@"Please wait for the current request to finish.") inViewController:self];
        return;
    }
    [super requestBack];
}
- (void)render {
    __weak typeof(self) w = self;
    [self performContentUpdate:^{
        [w renderContent];
    }];
}
- (void)renderContent {
    self.shown = self.model.items.copy;
    self.addButton.hidden = self.model.photos && !self.model.canAddPhotos;
    self.addButton.enabled = !self.model.working && !self.picking && (!self.model.photos || self.model.canAddPhotos);
    [self.moreButton setState:self.model.loading ? NMLoadFooterStateLoading
        : self.model.error ? NMLoadFooterStateRetry
        : self.model.hasMore ? NMLoadFooterStateMore : NMLoadFooterStateEnd];
    self.moreButton.userInteractionEnabled = !self.model.working;
    self.table.tableFooterView = self.shown.count ? self.moreButton : nil;
    self.errorLabel.text = self.model.error.localizedDescription ?: @"";
    self.errorLabel.hidden = !self.model.error;
    [self.table reloadData];
    if (!self.model.loading)
        [self.table.refreshControl endRefreshing];
    if (!self.shown.count) {
        NMPageStateView *state = NMPageStateView.new;
        __weak typeof(self) w = self;
        if (self.model.loading && !self.model.error)
            [state showLoading];
        else
            [state showMessage:self.model.error?self.model.error.localizedDescription:self.model.loading?NML(@"Loading…"):self.model.photos?NML(@"No photos yet."):NML(@"No comments yet.") retry:self.model.error?^{[w refresh];}:nil];
        self.table.backgroundView = state;
    } else
        self.table.backgroundView = nil;
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return self.shown.count;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"content"]
                                ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                                          reuseIdentifier:@"content"];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    for (UIView *v in cell.contentView.subviews)
        [v removeFromSuperview];
    NSDictionary *item = self.shown[path.row];
    UIStackView *stack = NMStack(UILayoutConstraintAxisVertical, 9);
    UIStackView *head = NMStack(UILayoutConstraintAxisHorizontal, 8);
    head.alignment = UIStackViewAlignmentCenter;
    [head addArrangedSubview:NMLabel(NMString(item[@"name"]).length ? item[@"name"] : NML(@"Community"), 14,
                                     UIFontWeightSemibold)];
    [head addArrangedSubview:UIView.new];
    __weak typeof(self) w = self;
    NMButton *options = [NMButton button:@""
                                  symbol:@"ellipsis"
                                  action:^{
                                      [w options:item];
                                  }];
    options.accessibilityLabel =
        [NSString stringWithFormat:NML(@"%@ options %@"), self.model.photos ? NML(@"Photo") : NML(@"Comment"), item[@"id"]];
    [options.widthAnchor constraintEqualToConstant:44].active = YES;
    [head addArrangedSubview:options];
    [stack addArrangedSubview:head];
    if (self.model.photos) {
        NMImageView *image = NMImageView.new;
        image.layer.cornerRadius = 16;
        [image.heightAnchor constraintEqualToConstant:220].active = YES;
        [image loadPath:NMContentPhotoPath(item)];
        [stack addArrangedSubview:image];
    }
    NSString *body = NMString(item[self.model.photos ? @"caption" : @"text"]);
    if (body.length)
        [stack addArrangedSubview:NMLabel(body, 15, UIFontWeightRegular)];
    NSDate *date = NMISODate(item[@"createdAt"]);
    NSDateFormatter *f = NSDateFormatter.new;
    f.locale = NMAppLocale();
    f.dateStyle = NSDateFormatterMediumStyle;
    f.timeStyle = NSDateFormatterShortStyle;
    UILabel *time = NMLabel(date ? [f stringFromDate:date] : @"", 10, UIFontWeightRegular);
    time.textColor = NMColor(0x9a8a81);
    [stack addArrangedSubview:time];
    UIView *line = UIView.new;
    line.backgroundColor = NMColor(0xf1e9e4);
    [line.heightAnchor constraintEqualToConstant:1].active = YES;
    [stack addArrangedSubview:line];
    [cell.contentView addSubview:stack];
    NMPin(stack, cell.contentView, UIEdgeInsetsMake(10, 20, 10, 20));
    return cell;
}
- (void)options:(NSDictionary *)item {
    BOOL owned = [item[@"owned"] boolValue];
    __weak typeof(self) w = self;
    NSArray *menuLabels=owned ? @[ @"Delete", @"Report" ] : @[ @"Report" ];
    NSMutableArray *actions=NSMutableArray.new;
    for(NSUInteger i=0;i<menuLabels.count;i++){
     NSString *label=menuLabels[i];NSString *symbol=[label hasPrefix:@"Report"]?@"flag":[label hasPrefix:@"Delete"]?@"trash":@"ellipsis";
     NMActionSheetAction *option=[NMActionSheetAction action:NML(label) detail:[label hasPrefix:@"Report"]?NML(@"Tell us about inappropriate content or behavior."):@"" symbol:symbol handler:^{
        if (owned && i == 0) {
            UIAlertController *a = [UIAlertController alertControllerWithTitle:NML(@"Delete this content?")
                                                                       message:NML(@"This cannot be undone.")
                                                                preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:NML(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
            [a addAction:[UIAlertAction actionWithTitle:NML(@"Delete")
                                                  style:UIAlertActionStyleDestructive
                                                handler:^(UIAlertAction *x) {
                                                    [w.model remove:NMInteger(item[@"id"])];
                                                }]];
            [w presentViewController:a animated:YES completion:nil];
        } else
            [NMRouter openRoute:@"composeContent"
                     parameters:@{
                         @"mode" : @"report",
                         @"target" : w.model.photos ? @"photo" : @"comment",
                         @"id" : item[@"id"]
                     }
                           from:w
                          modal:NO];
     }];[actions addObject:option];
    }
    [NMActionSheet presentFrom:self title:NML(@"Content options") subtitle:@"" actions:actions identifier:@"numie.content.options"];
}
- (void)addPhoto {
    if(!self.model.canAddPhotos){[self render];return;}
    if (self.picking || self.model.working)
        return;
    self.picking = YES;
    [self render];
    if (!self.picker)
        self.picker = NMAvatarPicker.new;
    __weak typeof(self) w = self;
    [self.picker startEventPhotoIn:self
                        completion:^(NSDictionary *r, NSString *error) {
                            w.picking = NO;
                            [w render];
                            if (error.length) {
                                [NMToast show:error inViewController:w];
                                return;
                            }
                            NSString *url = NMString(r[@"photoURL"]);
                            if (!url.length)
                                return;
                            [w preview:url];
                        }];
}
- (void)preview:(NSString *)url {
    __weak typeof(self) w = self;
    NMContentSheet *sheet = [[NMContentSheet alloc]
        initWithTitle:NML(@"Publish photo")
                build:^(NMContentSheet *s) {
                    NMImageView *image = NMImageView.new;
                    [image.heightAnchor constraintEqualToConstant:180].active = YES;
                    image.layer.cornerRadius = 18;
                    [image loadPath:url];
                    [s.form addArrangedSubview:image];
                    NMFormField *caption = [[NMFormField alloc] initWithLabel:NML(@"Caption")
                                                                  placeholder:NML(@"Optional caption")
                                                                     password:NO];
                    [s.form addArrangedSubview:caption];
                    UILabel *failure = NMLabel(@"", 12, UIFontWeightRegular);
                    failure.textColor = NMAccent();
                    [s.form addArrangedSubview:failure];
                    NMButton *post = [NMButton button:NML(@"Publish photo")
                                               symbol:nil
                                               action:^{
                                               }];
                    __weak NMButton *weakPost = post;
                    __weak NMContentSheet *weakSheet = s;
                    [post addAction:[UIAction actionWithHandler:^(UIAction *a) {
                              [weakSheet.view endEditing:YES];
                              weakPost.enabled = NO;
                              [w.model postPhoto:url
                                         caption:caption.input.text ?: @""
                                      completion:^(BOOL ok) {
                                          weakPost.enabled = YES;
                                          if (ok)
                                              [weakSheet closeThen:^{
                                                  [w refresh];
                                              }];
                                          else
                                              failure.text = w.model.error.localizedDescription;
                                      }];
                          }]
                        forControlEvents:UIControlEventTouchUpInside];
                    post.gradient = YES;
                    [s.footer addArrangedSubview:post];
                    s.dirtyCheck = ^BOOL {
                        return w.model.working;
                    };
                }];
    NMPresentSheet(self, sheet);
}
@end
