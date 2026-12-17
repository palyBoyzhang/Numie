#import "NMLocalization.h"
#import "NMActionSheet.h"
#import "NMGroupActionsRepository.h"
#import "NMCommunityUI.h"
#import "NMCommunityViewControllers.h"
#import "NMCommunityViewModel.h"
#import "NMContentSheet.h"
#import "NMImageView.h"
#import "NMPerson.h"
#import "NMRouter.h"
#import "NMTagListView.h"
#import "NMGroupEventViews.h"
#import "NMExploreRepository.h"
#import "NMAppStore.h"
@interface NMGroupViewController ()
@property(nonatomic, strong) NMCommunityViewModel *model;
@property(nonatomic, strong) NSArray<NMPerson *> *members;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic) BOOL expanded, hasRequested, groupActionWorking;
@property(nonatomic) NSInteger membersRequestedID;
@property(nonatomic) NSUInteger membersGeneration;
@property(nonatomic,strong) NSMutableSet<NSNumber *> *savingEvents;
@end
@implementation NMGroupViewController
- (instancetype)initWithID:(NSInteger)identifier name:(NSString *)name {
    if ((self = [super init])) {
        _model = [[NMCommunityViewModel alloc] initWithID:identifier groupName:name];
        _members = @[];
        _savingEvents=NSMutableSet.new;
    }
    return self;
}
- (void)dealloc {
    [_task cancel];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.group";
    [self buildFormWithTitle:NML(@"Group") close:NO];
    self.scroll.delaysContentTouches = NO;
    self.scroll.alwaysBounceVertical = YES;
    NMCommunityFullBleed(self);
    self.scroll.refreshControl = NMRefreshControl.new;
    [self.scroll.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    __weak typeof(self) weakSelf = self;
    NMButton *share = [NMButton button:@""
                                symbol:@"square.and.arrow.up"
                                action:^{
                                    if (weakSelf.model.group)
                                        NMCommunityShare(weakSelf, weakSelf.model.group.name);
                                }];
    share.accessibilityLabel = NML(@"Share group");
    [self.toolbarActions addArrangedSubview:share];
    NMButton *more=[NMButton button:@"" symbol:@"ellipsis" action:^{ [weakSelf showGroupOptions]; }];
    more.accessibilityLabel=NML(@"Group options");more.backgroundColor=NMColor(0x191919);more.tintColor=UIColor.whiteColor;[self.toolbarActions addArrangedSubview:more];
    self.model.onChange = ^{
        [weakSelf render];
        if (weakSelf.model.group && weakSelf.membersRequestedID != weakSelf.model.group.identifier)
            [weakSelf loadMembers];
    };
    [self render];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refresh];
}
- (BOOL)hasUnsavedChanges {
    return self.model.working || self.groupActionWorking;
}
- (void)refresh {
    self.hasRequested = YES;
    self.membersRequestedID = 0;
    [self.model refresh];
}
- (void)loadMembers {
    NMGroup *g = self.model.group;
    if (!g || g.contentLocked)
        return;
    self.membersRequestedID = g.identifier;
    NSUInteger generation = ++self.membersGeneration;
    [self.task cancel];
    __weak typeof(self) weakSelf = self;
    self.task = [NMCommunityRepository.shared resource:NMCommunityMembers
                                            identifier:g.identifier
                                            completion:^(NSDictionary *json, NSError *error) {
                                                if (generation != weakSelf.membersGeneration)
                                                    return;
                                                if (error || weakSelf.model.group.contentLocked)
                                                    return;
                                                NSMutableArray *members = NSMutableArray.new;
                                                for (NSDictionary *p in NMArray(json[@"people"]))
                                                    [members addObject:[[NMPerson alloc] initWithJSON:p]];
                                                weakSelf.members = members;
                                                [weakSelf render];
                                            }];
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
    CGPoint offset = self.scroll.contentOffset;
    for (UIView *v in self.form.arrangedSubviews)
        [v removeFromSuperview];
    for (UIView *v in self.footer.arrangedSubviews)
        [v removeFromSuperview];
    self.submitting = self.model.working;
    __weak typeof(self) weakSelf = self;
    NMGroup *g = self.model.group;
    if (!g) {
        NMPageStateView *state = NMPageStateView.new;
        if ((!self.hasRequested || self.model.loading) && !self.model.error)
            [state showLoading];
        else
            [state showMessage:self.model.error                             ? self.model.error.localizedDescription
                           : (!self.hasRequested || self.model.loading) ? NML(@"Loading group…")
                                                                        : NML(@"Group unavailable")
                     retry:^{
                         [weakSelf refresh];
                     }];
        [self.form addArrangedSubview:state];
        if (!self.model.loading)
            [self.scroll.refreshControl endRefreshing];
        return;
    }
    if(g.contentLocked)self.members=@[];
    BOOL owner=self.model.snapshot.authenticated&&g.ownerID>0&&g.ownerID==self.model.snapshot.userID;
    BOOL joined=[self.model.snapshot.joined containsObject:g.name];
    UIView *hero=NMCommunityCover(g.cover,g.coverURL,self.view.bounds.size.width*186.0/428);hero.layer.cornerRadius=0;
    if(owner){hero.userInteractionEnabled=YES;NMButton *edit=[NMButton button:@"" symbol:@"pencil" action:^{[weakSelf editGroup];}];edit.accessibilityLabel=NML(@"Edit group");edit.backgroundColor=[UIColor.whiteColor colorWithAlphaComponent:.95];[hero addSubview:edit];edit.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[edit.topAnchor constraintEqualToAnchor:hero.topAnchor constant:10],[edit.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor constant:-12],[edit.widthAnchor constraintEqualToConstant:44]]];}
    [self.form addArrangedSubview:hero];[self.form setCustomSpacing:-18 afterView:hero];
    UIView *panel=UIView.new;panel.backgroundColor=UIColor.whiteColor;panel.layer.cornerRadius=24;panel.layer.maskedCorners=kCALayerMinXMinYCorner|kCALayerMaxXMinYCorner;
    UIStackView *body=NMStack(UILayoutConstraintAxisVertical,14);[panel addSubview:body];NMPin(body,panel,UIEdgeInsetsMake(20,20,24,20));
    [body addArrangedSubview:NMLabel(g.name,24,UIFontWeightBold)];
    UIStackView *metadata=NMStack(UILayoutConstraintAxisHorizontal,4);metadata.alignment=UIStackViewAlignmentCenter;
    UILabel *city=NMLabel([NSString stringWithFormat:NML(@"%@ · %@ group"),g.city.length?g.city:NML(@"Community"),g.privateGroup?NML(@"Private"):NML(@"Public")],12,UIFontWeightRegular);city.textColor=NMColor(0x938680);[metadata addArrangedSubview:city];
    UIButton *privacy=[UIButton buttonWithType:UIButtonTypeSystem];[privacy setImage:[UIImage systemImageNamed:@"info.circle" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13]] forState:UIControlStateNormal];privacy.tintColor=NMAccent();[privacy addAction:[UIAction actionWithHandler:^(UIAction *action){[NMActionSheet presentFrom:weakSelf title:g.privateGroup?NML(@"Private group"):NML(@"Public group") subtitle:g.privateGroup?NML(@"Only members can see the full group content."):NML(@"Anyone can discover this group and its events.") actions:@[[NMActionSheetAction action:NML(@"Done") detail:@"" symbol:@"checkmark" handler:^{}]] identifier:@"numie.group.privacyInfo"];}] forControlEvents:UIControlEventTouchUpInside];privacy.accessibilityLabel=NML(@"Group privacy information");[privacy.widthAnchor constraintEqualToConstant:24].active=YES;[privacy.heightAnchor constraintEqualToConstant:24].active=YES;[metadata addArrangedSubview:privacy];[metadata addArrangedSubview:UIView.new];[body setCustomSpacing:2 afterView:body.arrangedSubviews.firstObject];[body addArrangedSubview:metadata];[body setCustomSpacing:6 afterView:metadata];
    [body addArrangedSubview:[self membersEntry:g]];
    if(g.contentLocked){self.members=@[];[body addArrangedSubview:NMLabel(NML(@"Join this private group to see members, discussions and full event details."),14,UIFontWeightRegular)];}
    if(owner){UIStackView *actions=NMStack(UILayoutConstraintAxisHorizontal,10);actions.distribution=UIStackViewDistributionFillEqually;
        [actions addArrangedSubview:[self actionTile:NML(@"New event") symbol:@"calendar" color:NMColor(0xdff3e9) action:^{[NMRouter openRoute:@"create" parameters:@{@"group":g.name} from:weakSelf modal:NO];}]];
        [actions addArrangedSubview:[self actionTile:NML(@"Contact") symbol:@"envelope" color:NMColor(0xe2edfb) action:^{[weakSelf openMembers];}]];[body addArrangedSubview:actions];}
    [body addArrangedSubview:NMCommunityDivider()];
    UILabel *aboutTitle=NMLabel(NML(@"About this group"),16,UIFontWeightSemibold);[body addArrangedSubview:aboutTitle];[body setCustomSpacing:8 afterView:aboutTitle];
    UILabel *about=NMLabel(g.groupDescription.length?g.groupDescription:NML(@"No description provided."),14,UIFontWeightRegular);about.textColor=NMColor(0x70665f);about.numberOfLines=self.expanded?0:3;NSMutableParagraphStyle *paragraph=NSMutableParagraphStyle.new;paragraph.lineSpacing=4;about.attributedText=[[NSAttributedString alloc]initWithString:about.text attributes:@{NSFontAttributeName:about.font,NSForegroundColorAttributeName:about.textColor,NSParagraphStyleAttributeName:paragraph}];[body addArrangedSubview:about];
    if(!owner||g.groupDescription.length>180){UIButton *read=[UIButton buttonWithType:UIButtonTypeSystem];[read setTitle:self.expanded?NML(@"Read less"):NML(@"Read more") forState:UIControlStateNormal];read.titleLabel.font=[UIFont systemFontOfSize:12];read.tintColor=NMAccent();read.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;[read.heightAnchor constraintEqualToConstant:28].active=YES;[read addAction:[UIAction actionWithHandler:^(UIAction *action){weakSelf.expanded=!weakSelf.expanded;[weakSelf render];}] forControlEvents:UIControlEventTouchUpInside];[body setCustomSpacing:0 afterView:about];[body addArrangedSubview:read];}
    NMPerson *organizer=nil;for(NMPerson *person in self.members)if(person.identifier==g.ownerID){organizer=person;break;}
    if(owner&&!organizer){NSMutableDictionary *json=[NMAppStore.shared.snapshot[@"profile"]mutableCopy];json[@"id"]=@(g.ownerID);organizer=[[NMPerson alloc]initWithJSON:json];}
    if(organizer&&!g.contentLocked)[body addArrangedSubview:[self organizerCard:organizer owner:owner]];
    UIStackView *eventsTitle=NMStack(UILayoutConstraintAxisHorizontal,4);eventsTitle.alignment=UIStackViewAlignmentCenter;[eventsTitle addArrangedSubview:NMLabel(NML(@"Events"),16,UIFontWeightBold)];[eventsTitle addArrangedSubview:UIView.new];
    NMButton *all=[NMButton button:NML(@"See all") symbol:nil action:^{[NMRouter openRoute:@"groupEvents" parameters:@{@"id":@(g.identifier)} from:weakSelf modal:NO];}];all.accessibilityLabel=NML(@"See all group events");all.backgroundColor=UIColor.clearColor;all.titleLabel.font=[UIFont systemFontOfSize:12];all.enabled=!g.contentLocked;[eventsTitle addArrangedSubview:all];[body addArrangedSubview:eventsTitle];[body setCustomSpacing:0 afterView:eventsTitle];
    NSArray *events=NMEventsForGroup(self.model.snapshot,g.identifier);
    for(NMEvent *event in [events subarrayWithRange:NSMakeRange(0,MIN(3,events.count))]){
        NMGroupEventRow *row=[[NMGroupEventRow alloc]initWithEvent:event saved:[self.model.snapshot.saved containsObject:@(event.identifier)] busy:[self.savingEvents containsObject:@(event.identifier)] open:^{[NMRouter openRoute:@"event" parameters:@{@"id":@(event.identifier)} from:weakSelf modal:NO];} save:^{[weakSelf saveEvent:event];}];[body addArrangedSubview:row];[body setCustomSpacing:0 afterView:row];[body addArrangedSubview:NMCommunityDivider()];
    }
    if(!events.count)[body addArrangedSubview:NMLabel(NML(@"More good plans coming soon."),14,UIFontWeightRegular)];
    if(g.topics.count){[body addArrangedSubview:NMLabel(NML(@"Related topics"),16,UIFontWeightSemibold)];[body addArrangedSubview:[[NMTagListView alloc]initWithTags:g.topics action:^(NSString *topic){[NMRouter openRoute:@"explore" parameters:@{@"query":topic,@"city":g.city?:@""} from:weakSelf modal:NO];}]];}
    if(!g.contentLocked && (joined||owner)){
        [body addArrangedSubview:NMLabel(NML(@"Community"),16,UIFontWeightSemibold)];
        for(NSArray *entry in @[@[NML(@"Message board"),@"messageBoard",@"board"],@[NML(@"Photo albums"),@"photoAlbums",@"photo"],@[NML(@"Mailing list"),@"mailingList",@"announcement"],@[NML(@"Member introductions"),@"memberIntroductions",@"introduction"]])if([g.features[entry[1]]boolValue]){
            NMButton *feature=[NMButton button:entry[0] symbol:@"chevron.right" action:^{[NMRouter openRoute:@"groupFeatures" parameters:@{@"id":@(g.identifier),@"kind":entry[2]} from:weakSelf modal:NO];}];[body addArrangedSubview:feature];
        }
    }
    NSString *rules=[g.rules stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(rules.length){[body addArrangedSubview:NMLabel(NML(@"Group rules"),16,UIFontWeightSemibold)];UILabel *label=NMLabel(rules,14,UIFontWeightRegular);label.textColor=NMColor(0x81746c);[body addArrangedSubview:label];}
    if (self.model.error) {
        NMPageStateView *state = NMPageStateView.new;
        [state showMessage:self.model.error.localizedDescription
                     retry:^{
                         [weakSelf refresh];
                     }];
        [body addArrangedSubview:state];
    }
    [self.form addArrangedSubview:panel];
    NMButton *join = [NMButton
        button:owner          ? NML(@"Manage group")
               : joined       ? NML(@"Joined · Tap to leave")
               : g.invitation ? NML(@"View invitation")
               : g.pending    ? NML(@"Request pending · Tap to cancel")
               : g.approval   ? NML(@"Request to join")
                              : NML(@"Join this group")
        symbol:joined ? @"checkmark" : nil
        action:^{
            if (owner) {
                [NMRouter openRoute:@"groupManagement" parameters:@{@"id" : @(g.identifier)} from:weakSelf modal:NO];
                return;
            }
            if (g.invitation && !joined) {
                [NMRouter openRoute:@"groupAccess" parameters:@{@"id" : @(g.identifier)} from:weakSelf modal:NO];
                return;
            }
            if (g.pending && !joined) {
                UIAlertController *a =
                    [UIAlertController alertControllerWithTitle:NML(@"Cancel join request?")
                                                        message:NML(@"You can request to join again later.")
                                                 preferredStyle:UIAlertControllerStyleAlert];
                [a addAction:[UIAlertAction actionWithTitle:NML(@"Keep request")
                                                      style:UIAlertActionStyleCancel
                                                    handler:nil]];
                [a addAction:[UIAlertAction actionWithTitle:NML(@"Cancel request")
                                                      style:UIAlertActionStyleDestructive
                                                    handler:^(UIAlertAction *x) {
                                                        [weakSelf membership:NO];
                                                    }]];
                [weakSelf presentViewController:a animated:YES completion:nil];
                return;
            }
            if (joined)
                [weakSelf confirmLeave];
            else
                [weakSelf membership:YES];
        }];
    if (g.requirePhoto && !joined && !self.model.snapshot.profile.avatar.length &&
        self.model.snapshot.profile.avatarPreset < 1) {
        [self.footer addArrangedSubview:[NMButton button:NML(@"Add profile photo")
                                                  symbol:@"camera"
                                                  action:^{
                                                      [NMRouter openRoute:@"profilePhoto"
                                                               parameters:@{}
                                                                     from:weakSelf
                                                                    modal:NO];
                                                  }]];
    }
    join.accessibilityLabel=owner?NML(@"Manage group"):joined?NML(@"Joined · Tap to leave"):join.currentTitle;
    if(joined&&!owner){[join setTitle:NML(@"Joined") forState:UIControlStateNormal];[join setImage:nil forState:UIControlStateNormal];}
    join.gradient = YES;
    join.tintColor=NMColor(0x202124);[join setTitleColor:NMColor(0x202124) forState:UIControlStateNormal];
    join.enabled = !self.model.working;
    [self.footer addArrangedSubview:join];
    if (g.canReview)
        [self.footer addArrangedSubview:[NMButton button:NML(@"Requests & invitations")
                                                  symbol:@"person.badge.plus"
                                                  action:^{
                                                      [NMRouter openRoute:@"groupAccess"
                                                               parameters:@{
                                                                   @"id" : @(g.identifier)
                                                               }
                                                                     from:weakSelf
                                                                    modal:NO];
                                                  }]];
    if (!self.model.loading)
        [self.scroll.refreshControl endRefreshing];
    [self.view layoutIfNeeded];
    self.scroll.contentOffset = offset;
}
- (void)editGroup {NMGroup *g=self.model.group;if(g.ownerID!=self.model.snapshot.userID)return;[NMRouter openRoute:@"createGroup" parameters:@{@"id":@(g.identifier),@"name":g.name} from:self modal:NO];}
- (void)openMembers {[NMRouter pushController:[[NMCommunityPeopleViewController alloc]initWithID:self.model.identifier group:YES] from:self];}
- (NMButton *)membersEntry:(NMGroup *)group {
    __weak typeof(self) w=self;NMButton *button=[NMButton button:@"" symbol:nil action:^{[w openMembers];}];button.accessibilityLabel=NML(@"View group members");button.enabled=!group.contentLocked;button.backgroundColor=NMColor(0xfffaf7);button.layer.cornerRadius=14;button.layer.borderWidth=1;button.layer.borderColor=NMColor(0xf1e5dd).CGColor;
    UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,9);row.alignment=UIStackViewAlignmentCenter;row.userInteractionEnabled=NO;NSUInteger count=MIN(3,self.members.count);
    if(count){UIView *avatars=UIView.new;[avatars.widthAnchor constraintEqualToConstant:28+(count-1)*20].active=YES;[avatars.heightAnchor constraintEqualToConstant:28].active=YES;for(NSUInteger i=0;i<count;i++){NMPerson *p=self.members[i];NMImageView *a=NMImageView.new;a.frame=CGRectMake(i*20,0,28,28);a.layer.cornerRadius=14;a.layer.borderColor=UIColor.whiteColor.CGColor;a.layer.borderWidth=1.5;[a loadPath:p.imagePath];[avatars addSubview:a];}[row addArrangedSubview:avatars];}
    UILabel *text=NMLabel([NSString stringWithFormat:NML(@"%ld members"),(long)group.members],12,UIFontWeightMedium);text.textColor=NMColor(0x35302c);[row addArrangedSubview:text];[row addArrangedSubview:UIView.new];UILabel *arrow=NMLabel(@"›",20,UIFontWeightRegular);arrow.textColor=NMColor(0x9c8174);[row addArrangedSubview:arrow];[button addSubview:row];NMPin(row,button,UIEdgeInsetsMake(8,10,8,10));return button;
}
- (NMButton *)actionTile:(NSString *)title symbol:(NSString *)symbol color:(UIColor *)color action:(void (^)(void))action {
    NMButton *button=[NMButton button:@"" symbol:nil action:action];button.backgroundColor=color;button.layer.cornerRadius=16;button.accessibilityLabel=title;
    UIStackView *content=NMStack(UILayoutConstraintAxisVertical,5);content.alignment=UIStackViewAlignmentCenter;content.userInteractionEnabled=NO;UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:symbol]];icon.tintColor=NMColor(0x302c29);[icon.widthAnchor constraintEqualToConstant:18].active=YES;[icon.heightAnchor constraintEqualToConstant:18].active=YES;[content addArrangedSubview:icon];[content addArrangedSubview:NMLabel(title,11,UIFontWeightSemibold)];[button addSubview:content];NMPin(content,button,UIEdgeInsetsMake(10,4,10,4));return button;
}
- (UIView *)organizerCard:(NMPerson *)person owner:(BOOL)owner {
    __weak typeof(self) w=self;UIView *card=UIView.new;card.backgroundColor=NMColor(0xfaf8f5);card.layer.cornerRadius=17;card.layer.borderWidth=1;card.layer.borderColor=NMColor(0xece6e0).CGColor;
    UIStackView *stack=NMStack(UILayoutConstraintAxisVertical,10);[card addSubview:stack];NMPin(stack,card,UIEdgeInsetsMake(13,14,13,14));UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,11);row.alignment=UIStackViewAlignmentCenter;
    NMButton *avatarButton=[NMButton button:@"" symbol:nil action:^{[NMRouter openRoute:owner?@"profile":@"person" parameters:@{@"id":@(person.identifier)} from:w modal:NO];}];avatarButton.accessibilityLabel=[NML(@"Organizer ") stringByAppendingString:person.name];avatarButton.backgroundColor=UIColor.clearColor;[avatarButton.widthAnchor constraintEqualToConstant:44].active=YES;NMImageView *a=NMImageView.new;a.layer.cornerRadius=19;[a loadPath:person.imagePath];a.userInteractionEnabled=NO;[avatarButton addSubview:a];NMPin(a,avatarButton,UIEdgeInsetsMake(3,3,3,3));[row addArrangedSubview:avatarButton];
    UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,3);UILabel *label=NMLabel(NML(@"Organizers"),11,UIFontWeightRegular);label.textColor=NMColor(0x95867d);[copy addArrangedSubview:label];[copy addArrangedSubview:NMLabel(owner?NML(@"You"):person.name,13,UIFontWeightSemibold)];
    if(!owner){UIButton *message=[UIButton buttonWithType:UIButtonTypeSystem];[message setTitle:NML(@"Message") forState:UIControlStateNormal];message.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];message.tintColor=NMAccent();message.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;[message.heightAnchor constraintEqualToConstant:28].active=YES;message.accessibilityLabel=NML(@"Message organizer");[message addAction:[UIAction actionWithHandler:^(UIAction *action){BOOL friends=NO;for(NSDictionary *p in NMArray(NMAppStore.shared.snapshot[@"people"]))if(NMInteger(p[@"id"])==person.identifier&&[p[@"relationship"]isEqual:@"friends"])friends=YES;[NMRouter openRoute:friends?@"chat":@"person" parameters:@{@"id":@(person.identifier)} from:w modal:NO];}] forControlEvents:UIControlEventTouchUpInside];[copy addArrangedSubview:message];}
    [row addArrangedSubview:copy];[stack addArrangedSubview:row];
    if(!owner){UIView *role=UIView.new;role.backgroundColor=UIColor.whiteColor;role.layer.cornerRadius=12;UILabel *roleText=NMLabel(@"",11,UIFontWeightRegular);roleText.attributedText=NMSymbolText(@"person.crop.circle",[NSString stringWithFormat:NML(@"%@ organizes this group"),person.name],11,NMColor(0x70665f));[role addSubview:roleText];NMPin(roleText,role,UIEdgeInsetsMake(10,10,10,10));[stack addArrangedSubview:role];}return card;
}
- (void)saveEvent:(NMEvent *)event {NSNumber *key=@(event.identifier);if([self.savingEvents containsObject:key])return;[self.savingEvents addObject:key];[self render];__weak typeof(self) w=self;
    [NMExploreRepository.new setSaved:![self.model.snapshot.saved containsObject:key] event:event.identifier completion:^(NSError *error){[w.savingEvents removeObject:key];[w render];if(error)[NMToast show:error.localizedDescription inViewController:w];}];
}
- (void)showGroupOptions {
    if(self.groupActionWorking || !self.model.group)return;
    NMGroup *g=self.model.group;BOOL owner=g.ownerID==self.model.snapshot.userID && self.model.snapshot.authenticated;
    __weak typeof(self) w=self;
    NSMutableArray *actions=NSMutableArray.new;
    if(owner)[actions addObject:[NMActionSheetAction action:NML(@"Group settings") detail:NML(@"Manage information, membership, privacy and optional features.") symbol:@"gearshape" handler:^{[NMRouter openRoute:@"groupSettings" parameters:@{@"id":@(g.identifier)} from:w modal:NO];}]];
    if(owner||[self.model.snapshot.joined containsObject:g.name])[actions addObject:[NMActionSheetAction action:NML(@"Group notifications") detail:NML(@"Choose updates from this group.") symbol:@"bell" handler:^{[NMRouter openRoute:@"groupSettings" parameters:@{@"id":@(g.identifier),@"mode":@"notifications"} from:w modal:NO];}]];
    if(owner){[actions addObject:[NMActionSheetAction action:NML(@"Edit group") detail:NML(@"Update the cover and group details.") symbol:@"pencil" handler:^{[w editGroup];}]];[actions addObject:[NMActionSheetAction action:NML(@"Manage group") detail:NML(@"Manage members and organizer roles.") symbol:@"person.3" handler:^{[NMRouter openRoute:@"groupManagement" parameters:@{@"id":@(g.identifier)} from:w modal:NO];}]];[actions addObject:[NMActionSheetAction action:NML(@"Dissolve group") detail:NML(@"Remove the group and cancel upcoming activities.") symbol:@"trash" handler:^{[w confirmGroupAction:YES];}]];}
    else {
     [actions addObject:[NMActionSheetAction action:NML(@"Report group") detail:NML(@"Tell us about a problem with this group.") symbol:@"flag" handler:^{[NMRouter openRoute:@"composeContent" parameters:@{@"mode":@"report",@"target":@"group",@"id":@(g.identifier)} from:w modal:NO];}]];
     [actions addObject:[NMActionSheetAction action:NML(@"Block group") detail:NML(@"Hide this group and its events from your feeds.") symbol:@"hand.raised" handler:^{[w confirmGroupAction:NO];}]];
    }
    [NMActionSheet presentFrom:self title:NML(@"Group options") subtitle:g.name actions:actions identifier:@"numie.group.options"];
}
- (void)confirmGroupAction:(BOOL)dissolve {
    __weak typeof(self) w=self;
    NSString *detail=dissolve?NML(@"This cannot be undone. The group will be removed and upcoming activities cancelled. Membership and ticket history will stay on record."):NML(@"Hide this group and its events. Memberships and bookings stay on record. You can unblock it in Settings → Blocked groups.");
    NMActionSheetAction *confirm=[NMActionSheetAction action:dissolve?NML(@"Dissolve group"):NML(@"Block group") detail:detail symbol:dissolve?@"trash":@"hand.raised" handler:^{
        if(w.groupActionWorking)return;w.groupActionWorking=YES;w.submitting=YES;
        w.form.userInteractionEnabled=NO;w.footer.userInteractionEnabled=NO;w.toolbarActions.userInteractionEnabled=NO;
        NMPageStateView *pending=NMPageStateView.new;[pending showLoading];pending.backgroundColor=UIColor.systemBackgroundColor;pending.layer.cornerRadius=20;
        [w.view addSubview:pending];pending.translatesAutoresizingMaskIntoConstraints=NO;
        [NSLayoutConstraint activateConstraints:@[[pending.centerXAnchor constraintEqualToAnchor:w.view.centerXAnchor],[pending.centerYAnchor constraintEqualToAnchor:w.view.centerYAnchor],[pending.widthAnchor constraintEqualToConstant:160]]];
        NMCommunityResponse done=^(NSDictionary *r,NSError *e){
            [pending removeFromSuperview];w.form.userInteractionEnabled=YES;w.footer.userInteractionEnabled=YES;w.toolbarActions.userInteractionEnabled=YES;w.groupActionWorking=NO;w.submitting=NO;if(e)[NMToast show:e.localizedDescription inViewController:w];else{[NMToast show:dissolve?NML(@"Group dissolved"):NML(@"Group blocked") inViewController:w];NMCommunityHome(w);}};
        NMGroupActionsRepository *repository=NMGroupActionsRepository.new;
        if(dissolve)[repository dissolve:w.model.identifier completion:done];else[repository setBlocked:YES group:w.model.identifier completion:done];
    }];[NMActionSheet presentFrom:self title:dissolve?NML(@"Dissolve this group?"):NML(@"Block this group?") subtitle:w.model.group.name actions:@[confirm] identifier:@"numie.group.confirm"];
}
- (BOOL)showsGroup:(NSInteger)identifier { return self.model.identifier==identifier; }
- (void)membership:(BOOL)join {
    BOOL wasPending=self.model.group.pending;
    __weak typeof(self) weakSelf = self;
    [self.model setJoined:join
               completion:^(NSDictionary *r, NSError *e) {
                   if (e)
                       [NMToast show:e.localizedDescription inViewController:weakSelf];
                   else {
                       [weakSelf loadMembers];
                       NSDictionary *welcome=NMDictionary(r[@"welcome"]);
                       if (join && welcome.count) [NMRouter openRoute:@"groupWelcome" parameters:@{@"id":@(weakSelf.model.identifier),@"notificationId":welcome[@"notificationId"] ?: @0} from:weakSelf modal:NO];
                       else [NMToast show:join?(weakSelf.model.group.pending?NML(@"Request sent. We'll notify you when it's approved."):NML(@"You're in!")):(wasPending?NML(@"Join request cancelled"):NML(@"You left the group")) inViewController:weakSelf];
                   }
               }];
}
- (void)confirmLeave {
    __weak typeof(self) weakSelf = self;
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:NML(@"Leave this group?")
                                            message:NML(@"Your existing event registrations will stay on record.")
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:NML(@"Stay") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:NML(@"Leave group")
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *a) {
                                                [weakSelf membership:NO];
                                            }]];
    [self presentViewController:alert animated:YES completion:nil];
}
@end
