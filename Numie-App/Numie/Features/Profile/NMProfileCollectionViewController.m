#import "NMLocalization.h"
#import "NMSharePresenter.h"
#import "NMImageView.h"
#import "NMProfileEditControllers.h"
#import "NMRouter.h"
#import "NMSnapshotViewModel.h"
#import "NMTagListView.h"
#import "NMActionSheet.h"
#import "NMContentScrollView.h"
#import "NMEventActionsRepository.h"
@interface NMRSVPEventCell : UITableViewCell <UIGestureRecognizerDelegate>
@property(nonatomic,strong) NMEventCardView *card;
@property(nonatomic,strong) NMButton *more;
@property(nonatomic,copy) void (^moreAction)(void), (^openAction)(void);
@property(nonatomic,strong) UITapGestureRecognizer *openTap;
@property(nonatomic,weak) UIScrollView *containingScroll;
- (void)configure:(NMEvent *)event share:(void (^)(void))share more:(void (^)(void))more;
@end
@implementation NMRSVPEventCell
- (void)configure:(NMEvent *)event share:(void (^)(void))share more:(void (^)(void))more {
 self.selectionStyle=UITableViewCellSelectionStyleNone;self.backgroundColor=UIColor.clearColor;self.moreAction=more;
 if(!self.card){self.openTap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(openEvent)];self.openTap.delegate=self;self.openTap.cancelsTouchesInView=NO;[self.contentView addGestureRecognizer:self.openTap];self.card=[[NMEventCardView alloc]initWithEvent:event open:nil share:share];[self.contentView addSubview:self.card];NMPin(self.card,self.contentView,UIEdgeInsetsMake(8,20,8,20));__weak typeof(self) w=self;self.more=[NMButton button:@"" symbol:@"ellipsis" action:^{if(w.moreAction)w.moreAction();}];self.more.backgroundColor=NMColor(0xfff0ea);[self.contentView addSubview:self.more];self.more.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[self.more.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-78],[self.more.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-18],[self.more.widthAnchor constraintEqualToConstant:44]]];}
 else[self.card configureWithEvent:event share:share];
 self.more.accessibilityLabel=[NML(@"Options for ") stringByAppendingString:event.title];self.isAccessibilityElement=YES;self.accessibilityTraits=UIAccessibilityTraitButton;self.accessibilityLabel=[NML(@"Open ") stringByAppendingString:event.title];self.accessibilityIdentifier=[NSString stringWithFormat:@"numie.rsvp.event.%ld",(long)event.identifier];
 self.accessibilityCustomActions=@[[[UIAccessibilityCustomAction alloc]initWithName:NML(@"Event options") actionHandler:^BOOL(UIAccessibilityCustomAction *a){more();return YES;}],[[UIAccessibilityCustomAction alloc]initWithName:NML(@"Share event") actionHandler:^BOOL(UIAccessibilityCustomAction *a){share();return YES;}]];
}
- (void)openEvent {if(self.openAction)self.openAction();}
- (BOOL)accessibilityActivate {if(!self.openAction)return NO;self.openAction();return YES;}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldReceiveTouch:(UITouch *)touch {
 if(self.containingScroll.dragging||self.containingScroll.decelerating)return NO;
 for(UIView *v=touch.view;v&&v!=self.contentView;v=v.superview)if([v isKindOfClass:UIControl.class])return NO;
 return YES;
}
- (void)setHighlighted:(BOOL)highlighted animated:(BOOL)animated {[super setHighlighted:highlighted animated:animated];self.card.alpha=highlighted?.75:1;}
@end
@interface NMProfileCollectionViewController () <UITableViewDataSource,UITableViewDelegate>
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,copy) NSArray<NMEvent *> *events;
@property(nonatomic,strong) NMEventActionsRepository *eventActions;
@property(nonatomic) BOOL mutating;
@property(nonatomic, copy) NSString *kind;
@property(nonatomic, strong) NMSnapshotViewModel *model;
@end
@implementation NMProfileCollectionViewController
- (instancetype)initWithKind:(NSString *)kind {
    if ((self = [super init])) {
        _kind = kind.copy;
        _model = [kind isEqual:@"Coming up"] ? [[NMHomeViewModel alloc] initWithRepository:NMAppRepository.shared] : [[NMSnapshotViewModel alloc] initWithRepository:NMAppRepository.shared];
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildFormWithTitle:NML(self.kind) close:NO];
    self.view.accessibilityIdentifier = [@"numie.native.profileCollection." stringByAppendingString:self.kind];
    if([self.kind isEqual:@"RSVPs"] || [self.kind isEqual:@"Coming up"]){
        self.scroll.hidden=YES;self.eventActions=NMEventActionsRepository.new;self.events=@[];
        self.table=[[NMContentTableView alloc]initWithFrame:CGRectZero style:UITableViewStylePlain];self.table.accessibilityIdentifier=@"numie.rsvp.table";self.table.dataSource=self;self.table.delegate=self;self.table.allowsSelection=NO;self.table.rowHeight=262;self.table.separatorStyle=UITableViewCellSeparatorStyleNone;self.table.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;[self.table registerClass:NMRSVPEventCell.class forCellReuseIdentifier:@"rsvp"];
        [self.view addSubview:self.table];self.table.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[self.table.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],[self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[self.table.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]]];
        UIView *header=UIView.new;UILabel *title=NMLabel(NML(@"Your upcoming plans"),25,UIFontWeightBold);[header addSubview:title];NMPin(title,header,UIEdgeInsetsMake(20,20,12,20));header.frame=CGRectMake(0,0,self.view.bounds.size.width,70);self.table.tableHeaderView=header;
        self.table.refreshControl=NMRefreshControl.new;[self.table.refreshControl addTarget:self.model action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    }
    __weak typeof(self) weakSelf = self;
    self.model.onChange = ^{
        [weakSelf render];
    };
    [self render];
    [self.model refresh];
}
- (void)render {
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        [weakSelf renderContent];
    }];
}
- (void)renderContent {
    if (!self.isViewLoaded)
        return;
    for (UIView *v in self.form.arrangedSubviews) {
        [self.form removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    NMSnapshot *snapshot = self.model.snapshot;
    if(self.table){
        NSMutableArray *rows=NSMutableArray.new;
        if ([self.kind isEqual:@"Coming up"]) [rows addObjectsFromArray:((NMHomeViewModel *)self.model).upcoming];
        else for(NMEvent *e in snapshot.events)if(snapshot.going[@(e.identifier).stringValue])[rows addObject:e];
        self.events=rows;[self.table reloadData];if(!self.model.loading)[self.table.refreshControl endRefreshing];
        if(!rows.count){NMPageStateView *state=NMPageStateView.new;__weak typeof(self) w=self;if(self.model.loading)[state showLoading];else[state showMessage:self.model.error?self.model.error.localizedDescription:NML(@"No plans yet.\nEvents you attend will appear here.") retry:self.model.error?^{[w.model refresh];}:nil];self.table.backgroundView=state;}else self.table.backgroundView=nil;return;
    }
    __weak typeof(self) weakSelf = self;
    if ([self.kind isEqual:@"Interests"]) {
        [self.form addArrangedSubview:NMLabel(NML(@"What you love"), 25, UIFontWeightBold)];
        UILabel *hint = NMLabel(NML(@"Shared interests start great conversations."), 13, UIFontWeightRegular);
        hint.textColor = NMColor(0x96857e);
        [self.form addArrangedSubview:hint];
        [self.form addArrangedSubview:[[NMTagListView alloc] initWithTags:snapshot.profile.interests
                                                                   action:^(NSString *tag) {
                                                                       [NMRouter openRoute:@"profileInterestsEdit"
                                                                                parameters:@{}
                                                                                      from:weakSelf
                                                                                     modal:NO];
                                                                   }]];
        NMButton *edit = [NMButton button:NML(@"Edit interests")
                                   symbol:@"pencil"
                                   action:^{
                                       [NMRouter openRoute:@"profileInterestsEdit"
                                                parameters:@{}
                                                      from:weakSelf
                                                     modal:NO];
                                   }];
        edit.gradient = YES;
        [self.form addArrangedSubview:edit];
        return;
    }
    if ([self.kind isEqual:@"Groups"]) {
        NSMutableArray *groups = NSMutableArray.new;
        for (NMGroup *group in snapshot.groups)
            if ([snapshot.joined containsObject:group.name])
                [groups addObject:group];
        [self.form addArrangedSubview:NMLabel(NML(@"Your communities"), 25, UIFontWeightBold)];
        UILabel *hint = NMLabel([NSString stringWithFormat:NML(@"%lu groups you're part of"), (unsigned long)groups.count],
                                13, UIFontWeightRegular);
        hint.textColor = NMColor(0x96857e);
        [self.form addArrangedSubview:hint];
        for (NMGroup *group in groups) {
            NMButton *button = [NMButton button:@""
                                         symbol:nil
                                         action:^{
                                             [NMRouter openRoute:@"group"
                                                      parameters:@{
                                                          @"id" : @(group.identifier),
                                                          @"name" : group.name
                                                      }
                                                            from:weakSelf
                                                           modal:NO];
                                         }];
            button.accessibilityLabel = [NML(@"Open ") stringByAppendingString:group.name];
            button.backgroundColor = UIColor.whiteColor;
            button.layer.borderWidth = 1;
            button.layer.borderColor = NMColor(0xf0e5df).CGColor;
            button.layer.cornerRadius = 18;
            NMImageView *image = NMImageView.new;
            image.layer.cornerRadius = 14;
            [image.widthAnchor constraintEqualToConstant:56].active = YES;
            [image.heightAnchor constraintEqualToConstant:56].active = YES;
            [image loadPath:NMCoverPath(group.cover, group.coverURL)];
            UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 5);
            UILabel *name = NMLabel(group.name, 14, UIFontWeightSemibold);
            name.textColor = NMAccent();
            [copy addArrangedSubview:name];
            UILabel *members =
                NMLabel([NSString stringWithFormat:NML(@"%@ · %ld members"),
                                                   group.ownerID == snapshot.userID ? NML(@"Organizer") : NML(@"Member"),
                                                   (long)group.members],
                        11, UIFontWeightRegular);
            members.textColor = NMColor(0x96857e);
            [copy addArrangedSubview:members];
            UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 12);
            row.alignment = UIStackViewAlignmentCenter;
            row.userInteractionEnabled = NO;
            [row addArrangedSubview:image];
            [row addArrangedSubview:copy];
            [row addArrangedSubview:NMLabel(@"›", 18, UIFontWeightRegular)];
            [button addSubview:row];
            NMPin(row, button, UIEdgeInsetsMake(13, 13, 13, 13));
            [self.form addArrangedSubview:button];
        }
        if (!groups.count)
            [self empty:NML(@"Find your people.\nThe groups you join will appear here.")];
        return;
    }
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {return self.events.count;}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
 NMRSVPEventCell *cell=[table dequeueReusableCellWithIdentifier:@"rsvp" forIndexPath:path];NMEvent *event=self.events[path.row];__weak typeof(self) w=self;
 [cell configure:event share:^{[NMSharePresenter presentItems:@[event.title] from:w identifier:nil completion:nil];} more:^{[w showOptions:event];}];cell.openAction=^{[NMRouter openRoute:@"event" parameters:@{@"id":@(event.identifier)} from:w modal:NO];};cell.containingScroll=table;[cell.openTap requireGestureRecognizerToFail:table.panGestureRecognizer];return cell;
}
- (void)showOptions:(NMEvent *)event {
 __weak typeof(self) w=self;
 NMActionSheetAction *report=[NMActionSheetAction action:NML(@"Report event") detail:NML(@"Tell us about a problem with this event.") symbol:@"flag" handler:^{[NMRouter openRoute:@"composeContent" parameters:@{@"mode":@"report",@"target":@"event",@"id":@(event.identifier)} from:w modal:NO];}];report.enabled=!event.hosted&&!self.mutating;
 NMActionSheetAction *block=[NMActionSheetAction action:NML(@"Block event") detail:event.hosted?NML(@"Events you organize can’t be blocked."):NML(@"Hide this event. Your registration and ticket stay valid.") symbol:@"hand.raised" handler:^{
  if(w.mutating)return;w.mutating=YES;[w.eventActions setBlocked:YES event:event.identifier completion:^(NSDictionary *r,NSError *e){w.mutating=NO;if(e)[NMToast show:e.localizedDescription inViewController:w];else[NMToast show:NML(@"Event blocked. Your registration is preserved.") inViewController:w];}];
 }];block.enabled=!event.hosted&&!self.mutating;
 [NMActionSheet presentFrom:self title:NML(@"Event options") subtitle:event.title actions:@[report,block] identifier:@"numie.rsvp.options"];
}
- (void)empty:(NSString *)message {
    NMPageStateView *empty = NMPageStateView.new;
    [empty showMessage:message retry:nil];
    [self.form addArrangedSubview:empty];
}
@end
