#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMActionSheet.h"
#import "NMAppStore.h"
#import "NMChatMessageCell.h"
#import "NMPersonOptionsPresenter.h"
#import "NMSocialRepository.h"
#import "NMImageView.h"
#import "NMMessagingViewControllers.h"
#import "NMMessagingViewModel.h"
#import "NMRouter.h"
@interface NMChatRoundButton : NMButton
@property(nonatomic,strong) UIView *disc;
@property(nonatomic,strong) UIImageView *glyph;
@property(nonatomic,strong) CAGradientLayer *fill;
@property(nonatomic) BOOL composerSend;
- (void)decorate:(NSString *)symbol color:(UIColor *)color;
@end
@implementation NMChatRoundButton
- (void)decorate:(NSString *)symbol color:(UIColor *)color {
    self.backgroundColor=UIColor.clearColor;self.clipsToBounds=NO;self.disc=UIView.new;self.disc.backgroundColor=color;self.disc.layer.cornerRadius=18;self.disc.clipsToBounds=YES;self.disc.userInteractionEnabled=NO;[self addSubview:self.disc];self.disc.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[[self.disc.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],[self.disc.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],[self.disc.widthAnchor constraintEqualToConstant:36],[self.disc.heightAnchor constraintEqualToConstant:36]]];
    self.glyph=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIFontWeightMedium]]];self.glyph.tintColor=UIColor.whiteColor;self.glyph.contentMode=UIViewContentModeCenter;[self.disc addSubview:self.glyph];NMPin(self.glyph,self.disc,UIEdgeInsetsZero);
}
- (void)setEnabled:(BOOL)enabled {
    [super setEnabled:enabled];if(!self.composerSend)return;
    if(!self.fill){self.fill=CAGradientLayer.layer;self.fill.colors=@[(id)NMColor(0xffb58f).CGColor,(id)NMColor(0xffc1de).CGColor];self.fill.zPosition=-1;[self.disc.layer insertSublayer:self.fill atIndex:0];}
    self.disc.backgroundColor=enabled?UIColor.clearColor:NMColor(0xf2efed);self.glyph.tintColor=enabled?NMColor(0x51413a):NMColor(0xb5aaa2);self.fill.hidden=!enabled;self.alpha=1;
}
- (void)layoutSubviews {[super layoutSubviews];[CATransaction begin];[CATransaction setDisableActions:YES];self.fill.frame=self.disc.bounds;[CATransaction commit];}
@end
@interface NMChatBackdrop : UIView
@property(nonatomic,strong) CAGradientLayer *fade;
@end
@implementation NMChatBackdrop
- (instancetype)initWithFrame:(CGRect)frame {if((self=[super initWithFrame:frame])){self.backgroundColor=UIColor.whiteColor;self.userInteractionEnabled=NO;self.fade=CAGradientLayer.layer;self.fade.colors=@[(id)NMColor(0xfffaf7).CGColor,(id)UIColor.whiteColor.CGColor];[self.layer addSublayer:self.fade];}return self;}
- (void)layoutSubviews {[super layoutSubviews];[CATransaction begin];[CATransaction setDisableActions:YES];self.fade.frame=CGRectMake(0,0,self.bounds.size.width,MIN(260,self.bounds.size.height));[CATransaction commit];}
@end
@interface NMChatViewController () <UITableViewDataSource, UITableViewDelegate, UITextViewDelegate>
@property(nonatomic, strong) NMChatViewModel *model;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) UITextView *input;
@property(nonatomic, strong) NMButton *sendButton;
@property(nonatomic, strong) NMLoadFooterView *olderButton;
@property(nonatomic, strong) UILabel *errorLabel, *placeholder,*contactName,*relationship;
@property(nonatomic,strong) NMImageView *contactAvatar;
@property(nonatomic,strong) NMButton *profileButton,*moreButton,*videoButton;
@property(nonatomic) BOOL moderating;
@property(nonatomic,strong) NMConversation *contactPreview;
@property(nonatomic, strong) NSLayoutConstraint *inputHeight;
@property(nonatomic, copy) NSArray<NMChatMessage *> *shown;
@property(nonatomic) BOOL initialScroll, forceBottom;
@end
@implementation NMChatViewController
- (instancetype)initWithID:(NSInteger)i {
    if ((self = [super init])) {
        _model = [[NMChatViewModel alloc] initWithID:i repository:NMCommunicationRepository.new];
        for(NSDictionary *entry in NMArray(NMAppStore.shared.snapshot[@"conversations"]))if(NMInteger(entry[@"id"])==i){_contactPreview=[[NMConversation alloc]initWithJSON:entry];break;}
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.chat";
    [self buildFormWithTitle:NML(@"Conversation") close:NO];
    self.scroll.hidden = YES;
    __weak typeof(self) w = self;
    for(UIView *v in self.toolbar.subviews)if([v isKindOfClass:UILabel.class])v.hidden=YES;
    self.profileButton=[NMButton button:@"" symbol:nil action:^{[NMRouter openRoute:@"person" parameters:@{@"id":@(w.model.identifier)} from:w modal:NO];}];
    self.profileButton.backgroundColor=UIColor.clearColor;self.profileButton.clipsToBounds=NO;self.profileButton.accessibilityLabel=NML(@"View contact profile");
    UIStackView *contact=NMStack(UILayoutConstraintAxisHorizontal,9);contact.alignment=UIStackViewAlignmentCenter;contact.userInteractionEnabled=NO;
    self.contactAvatar=NMImageView.new;self.contactAvatar.layer.cornerRadius=15;[self.contactAvatar.widthAnchor constraintEqualToConstant:30].active=YES;[self.contactAvatar.heightAnchor constraintEqualToConstant:30].active=YES;[contact addArrangedSubview:self.contactAvatar];
    UIStackView *names=NMStack(UILayoutConstraintAxisVertical,1);self.contactName=NMLabel(NML(@"Conversation"),14,UIFontWeightSemibold);self.contactName.numberOfLines=1;self.contactName.lineBreakMode=NSLineBreakByTruncatingTail;
    self.relationship=NMLabel(@"",10,UIFontWeightRegular);self.relationship.textColor=NMColor(0x9b8980);[names addArrangedSubview:self.contactName];[names addArrangedSubview:self.relationship];[contact addArrangedSubview:names];
    [self.profileButton addSubview:contact];NMPin(contact,self.profileButton,UIEdgeInsetsMake(0,0,0,0));[self.toolbar addSubview:self.profileButton];self.profileButton.translatesAutoresizingMaskIntoConstraints=NO;
    NMChatRoundButton *video=[NMChatRoundButton button:@"" symbol:nil action:^{[NMRouter openRoute:@"callPreview" parameters:@{@"id":@(w.model.identifier)} from:w modal:NO];}];[video decorate:@"video" color:NMColor(0xe5397f)];video.accessibilityLabel=NML(@"Video call");self.videoButton=video;[video.widthAnchor constraintEqualToConstant:44].active=YES;[self.toolbarActions addArrangedSubview:video];
    NMChatRoundButton *more=[NMChatRoundButton button:@"" symbol:nil action:^{[w more];}];[more decorate:@"ellipsis" color:NMColor(0x191919)];more.accessibilityLabel=NML(@"More conversation options");self.moreButton=more;[more.widthAnchor constraintEqualToConstant:44].active=YES;[self.toolbarActions addArrangedSubview:more];self.toolbarActions.spacing=0;
    [NSLayoutConstraint activateConstraints:@[[self.profileButton.leadingAnchor constraintEqualToAnchor:self.toolbar.leadingAnchor constant:58],[self.profileButton.trailingAnchor constraintEqualToAnchor:self.toolbarActions.leadingAnchor constant:-4],[self.profileButton.centerYAnchor constraintEqualToAnchor:self.toolbar.centerYAnchor],[self.profileButton.heightAnchor constraintEqualToConstant:44]]];
    UIView *line=UIView.new;line.backgroundColor=NMColor(0xf1e8e2);[self.toolbar addSubview:line];line.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[line.leadingAnchor constraintEqualToAnchor:self.toolbar.leadingAnchor],[line.trailingAnchor constraintEqualToAnchor:self.toolbar.trailingAnchor],[line.bottomAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],[line.heightAnchor constraintEqualToConstant:.5]]];
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.backgroundColor = UIColor.clearColor;
    self.table.accessibilityIdentifier=@"numie.chat.messages";
    [self.table registerClass:NMChatMessageCell.class forCellReuseIdentifier:@"bubble"];
    self.table.contentInset=UIEdgeInsetsMake(0,0,16,0);
    self.table.sectionHeaderTopPadding=0;
    self.table.rowHeight = UITableViewAutomaticDimension;
    self.table.estimatedRowHeight = 72;
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.delaysContentTouches = NO;
    self.table.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.table.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    NMChatBackdrop *backdrop=NMChatBackdrop.new;[self.view addSubview:backdrop];backdrop.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[[backdrop.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],[backdrop.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[backdrop.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[backdrop.bottomAnchor constraintEqualToAnchor:self.footer.topAnchor]]];
    [self.view addSubview:self.table];
    [NSLayoutConstraint activateConstraints:@[
        [self.table.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:self.footer.topAnchor constant:-8]
    ]];
    self.olderButton = NMLoadFooterView.new;
    self.olderButton.action = ^{ [w.model older]; };
    self.olderButton.frame = CGRectMake(0, 0, 300, 64);
    self.errorLabel = NMLabel(@"", 12, UIFontWeightRegular);
    self.errorLabel.accessibilityIdentifier = @"numie.chat.error";
    self.errorLabel.textColor = NMAccent();
    self.errorLabel.hidden = YES;
    [self.footer addArrangedSubview:self.errorLabel];
    UIView *outline=UIView.new;outline.backgroundColor=UIColor.whiteColor;outline.layer.borderWidth=1;outline.layer.borderColor=NMColor(0xeee6e0).CGColor;outline.layer.cornerRadius=25;outline.accessibilityIdentifier=@"numie.chat.composer";
    UIStackView *composer = NMStack(UILayoutConstraintAxisHorizontal, 0);composer.alignment = UIStackViewAlignmentBottom;
    NMChatRoundButton *options=[NMChatRoundButton button:@"" symbol:nil action:^{[w chatOptions];}];[options decorate:@"plus" color:NMColor(0xfff0e8)];options.glyph.tintColor=NMAccent();options.accessibilityLabel=NML(@"Chat options");[options.widthAnchor constraintEqualToConstant:44].active=YES;[composer addArrangedSubview:options];
    self.input = UITextView.new;
    self.input.delegate = self;
    self.input.font = [UIFont systemFontOfSize:14];
    self.input.backgroundColor = UIColor.clearColor;
    self.input.layer.cornerRadius = 21;
    self.input.textContainerInset = UIEdgeInsetsMake(12, 0, 10, 0);
    self.input.accessibilityLabel = NML(@"Message");
    self.input.returnKeyType = UIReturnKeyDefault;
    self.placeholder = NMLabel(NML(@"Message…"), 14, UIFontWeightRegular);
    self.placeholder.textColor = NMColor(0xa1968f);
    self.placeholder.userInteractionEnabled = NO;
    self.placeholder.isAccessibilityElement = NO;
    [self.input addSubview:self.placeholder];
    self.placeholder.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.placeholder.leadingAnchor constraintEqualToAnchor:self.input.leadingAnchor constant:5],
        [self.placeholder.topAnchor constraintEqualToAnchor:self.input.topAnchor constant:12]
    ]];
    self.inputHeight = [self.input.heightAnchor constraintEqualToConstant:44];
    self.inputHeight.active = YES;
    [composer addArrangedSubview:self.input];
    NMChatRoundButton *send=[NMChatRoundButton button:@"" symbol:nil action:^{[w send];}];[send decorate:@"arrow.up" color:NMColor(0xf2efed)];send.composerSend=YES;self.sendButton=send;self.sendButton.accessibilityLabel=NML(@"Send message");[self.sendButton.widthAnchor constraintEqualToConstant:44].active=YES;[composer addArrangedSubview:self.sendButton];
    [outline addSubview:composer];NMPin(composer,outline,UIEdgeInsetsMake(3,3,3,3));[self.footer addArrangedSubview:outline];
    for(NSLayoutConstraint *c in self.view.constraints)if(c.firstItem==self.footer){if(c.firstAttribute==NSLayoutAttributeLeading)c.constant=16;if(c.firstAttribute==NSLayoutAttributeTrailing)c.constant=-16;if(c.firstAttribute==NSLayoutAttributeBottom)c.constant=-8;}
    self.model.onChange = ^{
        [w render];
    };
    self.table.refreshControl = NMRefreshControl.new;
    [self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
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
- (BOOL)hasUnsavedChanges {
    return (self.model.sending || self.model.archiving || self.moderating) || self.input.text.length > 0;
}
- (void)requestBack {
    if ((self.model.sending || self.model.archiving || self.moderating)) {
        [NMToast show:NML(@"Your message is being sent.") inViewController:self];
        return;
    }
    [super requestBack];
}
- (void)textViewDidChange:(UITextView *)textView {
    self.placeholder.hidden = textView.text.length > 0;
    CGFloat h =
        MIN(110, MAX(44, [textView sizeThatFits:CGSizeMake(MAX(60, textView.bounds.size.width), CGFLOAT_MAX)].height));
    self.inputHeight.constant = h;
    self.sendButton.enabled =
        [textView.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length > 0 &&
        textView.text.length <= 4000 && !(self.model.sending || self.model.archiving || self.moderating) && self.input.editable;
}
- (void)send {
    self.forceBottom = YES;
    __weak typeof(self) w = self;
    [self.model send:self.input.text
          completion:^(BOOL ok) {
              if (ok) {
                  w.input.text = @"";
                  [w textViewDidChange:w.input];
                  UISelectionFeedbackGenerator *feedback = UISelectionFeedbackGenerator.new;
                  [feedback selectionChanged];
              }
          }];
}
- (void)render {
    __weak typeof(self) w = self;
    [self performContentUpdate:^{
        [w renderContent];
    }];
}
- (void)renderContent {
    if (!self.isViewLoaded)
        return;
    CGFloat oldHeight = self.table.contentSize.height;
    CGPoint oldOffset = self.table.contentOffset;
    BOOL bottom =
        self.forceBottom || !self.initialScroll || oldHeight - oldOffset.y - self.table.bounds.size.height < 90;
    NSString *oldFirst = self.shown.firstObject.identifier;
    NSString *oldLast = self.shown.lastObject.identifier;
    self.shown = self.model.items.copy;
    self.contactName.text=self.model.person.name.length?self.model.person.name:self.contactPreview.name.length?self.contactPreview.name:NML(@"Conversation");
    self.relationship.text=[self.model.person.relationship isEqual:@"friends"]?NML(@"Friends"):NML(@"Conversation");
    [self.contactAvatar loadPath:self.model.person?NMProfilePath(self.model.person.avatar,self.model.person.avatarPreset):NMProfilePath(self.contactPreview.avatar,self.contactPreview.avatarPreset)];
    self.profileButton.accessibilityValue=[NSString stringWithFormat:@"%@, %@",self.contactName.text,self.relationship.text];
    self.moreButton.enabled=self.model.person!=nil&&!self.moderating;
    self.videoButton.enabled=[self.model.person.relationship isEqual:@"friends"]&&!self.moderating;
    self.errorLabel.text = self.model.error.localizedDescription ?: @"";
    self.errorLabel.hidden = !self.model.error || !self.shown.count;
    self.input.editable =
        !(self.model.sending || self.model.archiving || self.moderating) && self.model.error.code != 403 && self.model.error.code != 404;
    [self textViewDidChange:self.input];
    [self.olderButton setState:self.model.loadingOlder ? NMLoadFooterStateLoading
        : self.model.error ? NMLoadFooterStateRetry : NMLoadFooterStateMore];
    self.table.tableHeaderView = self.model.hasMore ? self.olderButton : nil;
    [self.table reloadData];
    [self.table layoutIfNeeded];
    if (!self.model.loading)
        [self.table.refreshControl endRefreshing];
    if (!self.shown.count) {
        NMPageStateView *state = NMPageStateView.new;
        __weak typeof(self) w = self;
        if (self.model.loading && !self.model.error)
            [state showLoading];
        else
            [state showMessage:self.model.error?self.model.error.localizedDescription:self.model.loading?NML(@"Loading messages…"):NML(@"Start with a hello.") retry:self.model.error?^{[w.model refresh];}:nil];
        self.table.backgroundView = state;
    } else {
        self.table.backgroundView = nil;
        if (oldFirst && ![oldFirst isEqual:self.shown.firstObject.identifier])
            self.table.contentOffset =
                CGPointMake(oldOffset.x, oldOffset.y + self.table.contentSize.height - oldHeight);
        else if (bottom) {
            BOOL newMessage = oldLast && ![oldLast isEqual:self.shown.lastObject.identifier];
            [self.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:self.shown.count - 1 inSection:0]
                              atScrollPosition:UITableViewScrollPositionBottom
                                      animated:newMessage && !UIAccessibilityIsReduceMotionEnabled()];
            self.initialScroll = YES;
        }
        self.forceBottom = NO;
    }
}
- (void)keyboardChanged:(NSNotification *)notification {
    BOOL bottom = self.table.contentSize.height - self.table.contentOffset.y - self.table.bounds.size.height < 90;
    [super keyboardChanged:notification];
    if (bottom && self.shown.count)
        [self.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:self.shown.count - 1 inSection:0]
                          atScrollPosition:UITableViewScrollPositionBottom
                                  animated:NO];
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return self.shown.count;
}
- (BOOL)sameGroup:(NMChatMessage *)a other:(NMChatMessage *)b {
    NSDate *first=NMISODate(a.createdAt),*second=NMISODate(b.createdAt);
    return a&&b&&a.incoming==b.incoming&&first&&second&&[NSCalendar.currentCalendar isDate:first inSameDayAsDate:second]&&fabs([first timeIntervalSinceDate:second])<300;
}
- (NSString *)dayLabel:(NSDate *)date {
    if(!date)return @"";NSCalendar *calendar=NSCalendar.currentCalendar;
    if([calendar isDateInToday:date])return NML(@"Today");if([calendar isDateInYesterday:date])return NML(@"Yesterday");
    NSDateFormatter *format=NSDateFormatter.new;format.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];format.calendar=[[NSCalendar alloc]initWithCalendarIdentifier:NSCalendarIdentifierGregorian];format.locale=NMAppLocale();format.dateFormat=[NSDateFormatter dateFormatFromTemplate:@"yyyyMMMd" options:0 locale:NMAppLocale()];return [format stringFromDate:date];
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    NMChatMessageCell *cell=[table dequeueReusableCellWithIdentifier:@"bubble" forIndexPath:path];
    NMChatMessage *message=self.shown[path.row],*previous=path.row>0?self.shown[path.row-1]:nil,*next=path.row+1<self.shown.count?self.shown[path.row+1]:nil;
    NSDate *date=NMISODate(message.createdAt),*before=NMISODate(previous.createdAt);BOOL newDay=!previous||(date&&before&&![NSCalendar.currentCalendar isDate:date inSameDayAsDate:before]);
    [cell configure:message person:self.model.person day:newDay?[self dayLabel:date]:@"" groupStart:![self sameGroup:message other:previous] groupEnd:![self sameGroup:message other:next]];
    return cell;
}
- (void)chatOptions {
    [self.view endEditing:YES];__weak typeof(self) w=self;
    NMActionSheetAction *refresh=[NMActionSheetAction action:NML(@"Refresh messages") detail:NML(@"Load the latest messages in this conversation.") symbol:@"arrow.clockwise" handler:^{[w.model refresh];}];
    NMActionSheetAction *archive=[NMActionSheetAction action:self.model.archived?NML(@"Unarchive conversation"):NML(@"Archive conversation") detail:NML(@"Manage this conversation in your inbox.") symbol:@"archivebox" handler:^{[w.model setArchived:!w.model.archived completion:^(BOOL ok){if(ok)[NMToast show:w.model.archived?NML(@"Conversation archived"):NML(@"Conversation unarchived") inViewController:w];}];}];
    refresh.enabled=archive.enabled=!(self.model.sending||self.model.archiving||self.moderating);
    [NMActionSheet presentFrom:self title:NML(@"Conversation") subtitle:self.model.person.name?:@"" actions:@[refresh,archive] identifier:@"numie.chat.options"];
}
- (void)more {
    [self.view endEditing:YES];__weak typeof(self) w=self;
    [NMPersonOptionsPresenter presentFrom:self person:self.model.person busy:self.model.sending||self.model.archiving||self.moderating block:^{[w moderate:YES];} remove:^{[w moderate:NO];}];
}
- (void)moderate:(BOOL)block {
    if(self.moderating||self.model.sending||self.model.archiving)return;
    if(self.input.text.length){[NMToast show:NML(@"Send or clear your draft before changing this conversation.") inViewController:self];return;}
    [self.model cancel];self.moderating=YES;[self render];__weak typeof(self) w=self;
    void (^done)(NSError *)=^(NSError *error){w.moderating=NO;if(error){[w render];[NMToast show:error.localizedDescription inViewController:w];}else[w finishEditing];};
    if(block)[NMSocialRepository.new block:self.model.identifier completion:done];else [NMSocialRepository.new changeFriend:self.model.identifier method:@"DELETE" completion:done];
}
@end
