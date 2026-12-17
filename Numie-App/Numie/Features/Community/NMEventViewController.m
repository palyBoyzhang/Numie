#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMAvatarPicker.h"
#import "NMActionSheet.h"
#import "NMCommunityUI.h"
#import "NMCommunityViewControllers.h"
#import "NMCommunityViewModel.h"
#import "NMContentSheet.h"
#import "NMContentViewModels.h"
#import "NMExploreRepository.h"
#import "NMImageView.h"
#import "NMRouter.h"
#import "NMTagListView.h"
static NSString *NMEventTimeDescription(NMEvent *event) {
 if(!event.startAt)return event.timeText;
 NSTimeZone *zone=[NSTimeZone timeZoneWithName:event.timeZone]?:NSTimeZone.localTimeZone;NSDateFormatter *formatter=NSDateFormatter.new;formatter.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];formatter.timeZone=zone;formatter.locale=NMAppLocale();formatter.dateFormat=[NSDateFormatter dateFormatFromTemplate:@"jm" options:0 locale:NMAppLocale()];
 NSString *start=[formatter stringFromDate:event.startAt],*end=event.endAt?[formatter stringFromDate:event.endAt]:@"";
 return [NSString stringWithFormat:@"%@%@ %@",start,end.length?[@" – " stringByAppendingString:end]:@"",[zone abbreviationForDate:event.startAt]];
}
static UIView *NMEventInfoRow(NSString *symbol,NSString *title,NSString *subtitle) {
 UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,10);row.alignment=UIStackViewAlignmentCenter;
 UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16]]];icon.tintColor=NMAccent();icon.backgroundColor=NMColor(0xffeff2);icon.contentMode=UIViewContentModeCenter;icon.layer.cornerRadius=10;icon.clipsToBounds=YES;[icon.widthAnchor constraintEqualToConstant:32].active=YES;[icon.heightAnchor constraintEqualToConstant:32].active=YES;[row addArrangedSubview:icon];UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,4);[copy addArrangedSubview:NMLabel(title,13,UIFontWeightSemibold)];if(subtitle.length){UILabel *detail=NMLabel(subtitle,11,UIFontWeightRegular);detail.textColor=NMColor(0x94817a);[copy addArrangedSubview:detail];}[row addArrangedSubview:copy];return row;
}
@interface NMEventViewController ()
@property(nonatomic, strong) NMCommunityViewModel *model;
@property(nonatomic) BOOL descriptionExpanded,contentLoaded,attendeesLoaded,attendeesLoading,picking;
@property(nonatomic,strong) NSMutableSet<NSNumber *> *likingComments;
@property(nonatomic,strong) NSArray<NSDictionary *> *attendees;
@property(nonatomic,strong) NSURLSessionDataTask *attendeesTask;
@property(nonatomic,strong) NSError *attendeesError;
@property(nonatomic,strong) NMAvatarPicker *photoPicker;
@property(nonatomic, strong) NSDictionary *eventContent;
@property(nonatomic, strong) NSError *contentError;
@property(nonatomic) BOOL contentLoading, saving, hasRequested;
@property(nonatomic, strong) NSURLSessionDataTask *contentTask;
@property(nonatomic) NSUInteger contentGeneration;
@end
@implementation NMEventViewController
- (instancetype)initWithID:(NSInteger)identifier {
    if ((self = [super init])) {
        _model = [[NMCommunityViewModel alloc] initWithID:identifier groupName:@""];
        _attendees = @[];
        _likingComments = NSMutableSet.new;
        _eventContent = @{};
    }
    return self;
}
- (void)dealloc {
    [_contentTask cancel];[_attendeesTask cancel];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.event";
    [self buildFormWithTitle:NML(@"Event") close:NO];
    self.scroll.delaysContentTouches = NO;
    self.scroll.alwaysBounceVertical = YES;
    NMCommunityFullBleed(self);
    self.scroll.refreshControl = NMRefreshControl.new;
    [self.scroll.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    __weak typeof(self) weakSelf = self;
    NMButton *share = [NMButton
        button:@""
        symbol:@"square.and.arrow.up"
        action:^{
            NMEvent *e = weakSelf.model.event;
            if (e)
                NMCommunityShare(weakSelf, [NSString stringWithFormat:@"%@\n%@\n%@", e.title, e.dateText, e.location]);
        }];
    share.accessibilityLabel = NML(@"Share event");
    NMButton *options = [NMButton button:@""
                                  symbol:@"flag"
                                  action:^{
                                      [weakSelf options];
                                  }];
    options.accessibilityLabel = NML(@"Event options");options.backgroundColor=NMColor(0x171717);options.tintColor=UIColor.whiteColor;
    [self.toolbarActions addArrangedSubview:share];
    [self.toolbarActions addArrangedSubview:options];
    self.model.onChange = ^{
        [weakSelf render];[weakSelf loadSectionsIfNeeded];
    };
    [self render];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refresh];
}
- (BOOL)hasUnsavedChanges {
    return self.model.working || self.saving || self.likingComments.count > 0 || self.picking;
}
- (void)refresh {
 self.hasRequested=YES;self.contentLoaded=NO;self.attendeesLoaded=NO;[self.model refresh];[self loadSectionsIfNeeded];
}
- (void)loadSectionsIfNeeded {
 NMEvent *event=self.model.event;if(!event)return;
 if(!event.discussionLocked){if(!self.contentLoaded&&!self.contentLoading)[self loadContent];if(!self.attendeesLoaded&&!self.attendeesLoading)[self loadAttendees];}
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
    self.submitting = self.model.working || self.saving;
    NMEvent *event = self.model.event;
    __weak typeof(self) weakSelf = self;
    if (!event) {
        NMPageStateView *state = NMPageStateView.new;
        if ((!self.hasRequested || self.model.loading) && !self.model.error)
            [state showLoading];
        else
            [state showMessage:self.model.error                             ? self.model.error.localizedDescription
                           : (!self.hasRequested || self.model.loading) ? NML(@"Loading event…")
                                                                        : NML(@"Event unavailable")
                     retry:^{
                         [weakSelf refresh];
                     }];
        [self.form addArrangedSubview:state];
        if (!self.model.loading)
            [self.scroll.refreshControl endRefreshing];
        return;
    }
    if (event.contentLocked) {
        [self.form addArrangedSubview:NMCommunityCover(event.cover, event.coverURL, 225)];
        [self.form addArrangedSubview:NMLabel(event.title, 25, UIFontWeightBold)];
        [self.form addArrangedSubview:NMLabel([NSString stringWithFormat:@"%@ · %@", event.dateText, event.timeText],
                                              14, UIFontWeightRegular)];
        [self.form
            addArrangedSubview:
                NMLabel(NML(@"Private group event. Join the group to see the exact meeting place and detailed content."), 15,
                        UIFontWeightRegular)];
        [self.footer addArrangedSubview:[NMButton button:NML(@"View group")
                                                  symbol:@"lock"
                                                  action:^{
                                                      [NMRouter openRoute:@"group"
                                                               parameters:@{
                                                                   @"id" : @(event.groupID)
                                                               }
                                                                     from:weakSelf
                                                                    modal:NO];
                                                  }]];
        if (!self.model.loading)
            [self.scroll.refreshControl endRefreshing];
        return;
    }
    if (event.discussionLocked) {
        self.eventContent = @{};
    }
    UIView *hero = NMCommunityCover(event.cover, event.coverURL, round(self.view.bounds.size.width*.5));
    hero.layer.cornerRadius = 0;
    [self.form addArrangedSubview:hero];
    [self.form setCustomSpacing:-18 afterView:hero];
    UIView *panel = UIView.new;
    panel.backgroundColor = UIColor.whiteColor;
    panel.layer.cornerRadius = 24;
    panel.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    UIStackView *body = NMStack(UILayoutConstraintAxisVertical, 16);
    [panel addSubview:body];
    NMPin(body, panel, UIEdgeInsetsMake(18, 18, 28, 18));
    BOOL going = self.model.snapshot.going[@(event.identifier).stringValue] != nil;
    BOOL ended = event.endAt && [event.endAt compare:NSDate.date] != NSOrderedDescending,
         cancelled = [event.status isEqual:@"cancelled"];
    BOOL waitlisted = self.model.snapshot.waitlisted[@(event.identifier).stringValue] != nil;
    BOOL queued = event.waitlistCount > 0;
    BOOL full = event.capacity > 0 && event.count >= event.capacity;
    if (cancelled || ended || event.hosted || going) {
        UILabel *banner = NMLabel(cancelled      ? NML(@"This event was cancelled.")
                                  : ended        ? NML(@"This event has ended.")
                                  : event.hosted ? NML(@"You're hosting this event.")
                                                 : NML(@"You're going to this event!"),
                                  13, UIFontWeightSemibold);
        banner.textColor = NMAccent();
        [body addArrangedSubview:banner];
    }
    [body addArrangedSubview:NMLabel(event.title, 23, UIFontWeightBold)];
    NMGroup *group = nil;
    for (NMGroup *g in self.model.snapshot.groups)
        if (g.identifier == event.groupID || [g.name isEqual:event.groupName]) {
            group = g;
            break;
        }
    NMButton *community=[NMButton button:@"" symbol:nil action:^{[NMRouter openRoute:@"group" parameters:@{@"id":@(event.groupID),@"name":event.groupName} from:weakSelf modal:NO];}];community.backgroundColor=UIColor.clearColor;community.accessibilityLabel=event.groupName;
    UIStackView *groupRow=NMStack(UILayoutConstraintAxisHorizontal,10);groupRow.alignment=UIStackViewAlignmentCenter;groupRow.userInteractionEnabled=NO;NMImageView *groupPhoto=NMImageView.new;groupPhoto.layer.cornerRadius=19;groupPhoto.layer.borderWidth=1;groupPhoto.layer.borderColor=NMAccent().CGColor;[groupPhoto.widthAnchor constraintEqualToConstant:38].active=YES;[groupPhoto.heightAnchor constraintEqualToConstant:38].active=YES;[groupPhoto loadPath:NMCoverPath(group?group.cover:event.cover,group.coverURL?:@"")];[groupRow addArrangedSubview:groupPhoto];UILabel *groupName=NMLabel(event.groupName,13,UIFontWeightSemibold);groupName.textColor=NMAccent();[groupRow addArrangedSubview:groupName];[groupRow addArrangedSubview:UIView.new];[community addSubview:groupRow];NMPin(groupRow,community,UIEdgeInsetsZero);[body addArrangedSubview:community];
    UIStackView *actions=NMStack(UILayoutConstraintAxisHorizontal,9);actions.alignment=UIStackViewAlignmentFill;
    NMButton *attend = [NMButton
        button:going                       ? NML(@"View ticket")
               : event.canManageAttendance ? NML(@"Manage attendees")
               : cancelled                 ? NML(@"Cancelled")
               : ended                     ? NML(@"Event ended")
               : waitlisted                ? NML(@"Waitlisted")
               : (full || queued)          ? NML(@"Join waitlist")
                                           : NML(@"Attend")
        symbol:nil
        action:^{
            if (going)
                [NMRouter openRoute:@"ticket" parameters:@{@"id" : @(event.identifier)} from:weakSelf modal:NO];
            else if (event.canManageAttendance)
                [weakSelf openAttendees];
            else if (waitlisted || full || queued)
                [NMRouter openRoute:@"waitlist" parameters:@{@"id" : @(event.identifier)} from:weakSelf modal:NO];
            else
                [NMRouter openRoute:@"registration" parameters:@{@"id" : @(event.identifier)} from:weakSelf modal:YES];
        }];
    attend.gradient = YES;attend.layer.cornerRadius=12;
    attend.enabled =
        !self.submitting && (going || event.canManageAttendance || (!cancelled && !ended));
    [attend.widthAnchor constraintGreaterThanOrEqualToConstant:150].active = YES;

    [actions addArrangedSubview:attend];
    BOOL saved=[self.model.snapshot.saved containsObject:@(event.identifier)];NMButton *save=[NMButton button:saved?NML(@"Saved"):NML(@"Save") symbol:saved?@"heart.fill":@"heart" action:^{[weakSelf save];}];save.accessibilityLabel=saved?NML(@"Unsave event"):NML(@"Save event");save.layer.cornerRadius=12;save.backgroundColor=NMColor(0x171717);save.tintColor=UIColor.whiteColor;[save setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];save.enabled=!self.submitting;[save.widthAnchor constraintEqualToConstant:98].active=YES;[actions addArrangedSubview:save];[body addArrangedSubview:actions];
    UIStackView *dateRow = NMStack(UILayoutConstraintAxisHorizontal, 8);
    dateRow.alignment = UIStackViewAlignmentCenter;
    [dateRow addArrangedSubview:NMEventInfoRow(@"clock",event.dateText,NMEventTimeDescription(event))];
    NMButton *calendar =
        [NMButton button:@""
                  symbol:@"calendar.badge.plus"
                  action:^{
                      [NMRouter openRoute:@"calendar" parameters:@{@"id" : @(event.identifier)} from:weakSelf modal:NO];
                  }];
    calendar.accessibilityLabel = NML(@"Add to calendar");
    [calendar.widthAnchor constraintEqualToConstant:44].active = YES;
    calendar.enabled = ![event.status isEqual:@"cancelled"];
    [dateRow addArrangedSubview:calendar];
    [body addArrangedSubview:dateRow];
    [body addArrangedSubview:NMEventInfoRow(@"mappin", event.location, group.city?:@"")];
    [self addAttendeesTo:body event:event];
    UILabel *description=NMLabel(event.eventDescription.length?event.eventDescription:NML(@"No description provided."),14,UIFontWeightRegular);description.textColor=NMColor(0x665e59);description.numberOfLines=self.descriptionExpanded?0:5;[body addArrangedSubview:description];
    if(event.eventDescription.length>180){NMButton *readMore=[NMButton button:self.descriptionExpanded?NML(@"Read less"):NML(@"Read more") symbol:nil action:^{weakSelf.descriptionExpanded=!weakSelf.descriptionExpanded;[weakSelf render];}];readMore.backgroundColor=UIColor.clearColor;readMore.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;readMore.titleLabel.font=[UIFont systemFontOfSize:13];[body addArrangedSubview:readMore];}
    if(event.discussionLocked)[body addArrangedSubview:NMLabel(NML(@"Join the group to see its photos and conversations."),13,UIFontWeightRegular)];
    else {
      if(self.contentLoading&&!self.eventContent.count){NMPageStateView *state=NMPageStateView.new;[state showLoading];[body addArrangedSubview:state];}
      if(self.contentError){NMPageStateView *state=NMPageStateView.new;[state showMessage:self.contentError.localizedDescription retry:^{[weakSelf loadContent];}];[body addArrangedSubview:state];}
      [self addPhotosTo:body event:event];[self addCommentsTo:body event:event];
    }
    [self addUpcomingTo:body event:event];
    if (event.hosted) {
        UIStackView *owner = NMStack(UILayoutConstraintAxisHorizontal, 8);
        owner.distribution = UIStackViewDistributionFillEqually;
        [owner addArrangedSubview:[NMButton button:NML(@"Edit event")
                                            symbol:@"pencil"
                                            action:^{
                                                [NMRouter openRoute:@"create"
                                                         parameters:@{
                                                             @"id" : @(event.identifier)
                                                         }
                                                               from:weakSelf
                                                              modal:NO];
                                            }]];
        if (!cancelled) {
            NMButton *cancel = [NMButton button:NML(@"Cancel event")
                                         symbol:nil
                                         action:^{
                                             [weakSelf confirmCancel];
                                         }];
            cancel.enabled = !self.submitting;
            [owner addArrangedSubview:cancel];
        }
        [body addArrangedSubview:owner];
    }
    if (self.model.error) {
        NMPageStateView *state = NMPageStateView.new;
        [state showMessage:self.model.error.localizedDescription
                     retry:^{
                         [weakSelf refresh];
                     }];
        [body addArrangedSubview:state];
    }
    [self.form addArrangedSubview:panel];
    if (!self.model.loading)
        [self.scroll.refreshControl endRefreshing];
    [self.view layoutIfNeeded];
    self.scroll.contentOffset = offset;
}
- (UIStackView *)sectionHeading:(NSString *)title count:(NSString *)count actionTitle:(NSString *)actionTitle action:(void (^)(void))action {
 UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,7);row.alignment=UIStackViewAlignmentCenter;
 if(action){NMButton *heading=[NMButton button:title symbol:nil action:action];heading.backgroundColor=UIColor.clearColor;[heading setTitleColor:NMColor(0x242424) forState:UIControlStateNormal];heading.contentEdgeInsets=UIEdgeInsetsZero;heading.titleLabel.font=[UIFont systemFontOfSize:16 weight:UIFontWeightBold];[row addArrangedSubview:heading];}else [row addArrangedSubview:NMLabel(title,16,UIFontWeightBold)];
 if(count.length){BOOL comments=[title isEqual:NML(@"Comments")];UILabel *number=NMLabel(comments?[NSString stringWithFormat:@" %@ ",count]:count,11,UIFontWeightRegular);number.textColor=comments?NMAccent():NMColor(0x978780);if(comments){number.backgroundColor=NMColor(0xffefeb);number.layer.cornerRadius=9;number.clipsToBounds=YES;number.textAlignment=NSTextAlignmentCenter;[number.heightAnchor constraintEqualToConstant:20].active=YES;}[row addArrangedSubview:number];}
 [row addArrangedSubview:UIView.new];if(action){BOOL comments=[title isEqual:NML(@"Comments")];NMButton *more=[NMButton button:comments?@"":actionTitle symbol:comments?@"bubble.left":nil action:action];if(comments){more.accessibilityLabel=NML(@"View all comments");[more setPreferredSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16] forImageInState:UIControlStateNormal];}more.backgroundColor=UIColor.clearColor;more.titleLabel.font=[UIFont systemFontOfSize:12];[row addArrangedSubview:more];}return row;
}
- (void)openContent:(BOOL)photos {
 [NMRouter openRoute:@"eventContent" parameters:@{@"id":@(self.model.identifier),@"kind":photos?@"photos":@"comments"} from:self modal:NO];
}
- (void)composeComment:(NSString *)name {
 [NMRouter openRoute:@"composeContent" parameters:@{@"mode":@"comment",@"target":@"event",@"id":@(self.model.identifier),@"replyName":name?:@""} from:self modal:NO];
}
- (void)loadAttendees {
 NMEvent *event=self.model.event;if(!event||self.attendeesLoading||(event.discussionLocked&&!event.canManageAttendance))return;
 self.attendeesLoaded=YES;self.attendeesLoading=YES;self.attendeesError=nil;__weak typeof(self) w=self;
 self.attendeesTask=[NMCommunityRepository.shared resource:NMCommunityAttendees identifier:self.model.identifier completion:^(NSDictionary *json,NSError *error){w.attendeesLoading=NO;w.attendeesError=error;w.attendees=(w.model.event.discussionLocked&&!w.model.event.canManageAttendance)?@[]:NMArray(json[@"people"]);[w render];}];
}
- (NMImageView *)avatarFor:(NSDictionary *)person size:(CGFloat)size {
 NMImageView *image=NMImageView.new;image.layer.cornerRadius=size/2;image.layer.borderColor=NMColor(0xffc0ce).CGColor;image.layer.borderWidth=1;[image.widthAnchor constraintEqualToConstant:size].active=YES;[image.heightAnchor constraintEqualToConstant:size].active=YES;
 NSString *path=NMProfilePath(NMString(person[@"avatar"]),NMInteger(person[@"avatarPreset"]));[image loadPath:path];if(!path.length){image.image=[UIImage systemImageNamed:@"person.fill"];image.tintColor=NMColor(0xaa8a84);image.contentMode=UIViewContentModeCenter;image.backgroundColor=NMColor(0xfff0ea);}return image;
}
- (void)addAttendeesTo:(UIStackView *)body event:(NMEvent *)event {
 __weak typeof(self) w=self;
 if(event.discussionLocked&&!event.canManageAttendance)return;
 [body addArrangedSubview:[self sectionHeading:NML(@"Attendees") count:[NSString stringWithFormat:@"%ld",(long)event.count] actionTitle:NML(@"See all") action:^{[w openAttendees];}]];
 if(self.attendees.count){
  UIScrollView *rail=NMContentScrollView.new;rail.showsHorizontalScrollIndicator=NO;rail.accessibilityIdentifier=@"numie.event.attendees";[rail.heightAnchor constraintEqualToConstant:95].active=YES;
  UIStackView *people=NMStack(UILayoutConstraintAxisHorizontal,10);[rail addSubview:people];people.translatesAutoresizingMaskIntoConstraints=NO;
  [NSLayoutConstraint activateConstraints:@[[people.leadingAnchor constraintEqualToAnchor:rail.contentLayoutGuide.leadingAnchor],[people.trailingAnchor constraintEqualToAnchor:rail.contentLayoutGuide.trailingAnchor],[people.topAnchor constraintEqualToAnchor:rail.contentLayoutGuide.topAnchor],[people.bottomAnchor constraintEqualToAnchor:rail.contentLayoutGuide.bottomAnchor],[people.heightAnchor constraintEqualToAnchor:rail.frameLayoutGuide.heightAnchor]]];
  for(NSDictionary *person in [self.attendees subarrayWithRange:NSMakeRange(0,MIN(8,self.attendees.count))]){
   NMButton *open=[NMButton button:@"" symbol:nil action:^{[NMRouter openRoute:@"person" parameters:@{@"id":person[@"id"]?:@0} from:w modal:NO];}];open.backgroundColor=UIColor.clearColor;open.accessibilityLabel=[NML(@"View ") stringByAppendingString:NMString(person[@"name"])];[open.widthAnchor constraintEqualToConstant:76].active=YES;
   UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,6);copy.alignment=UIStackViewAlignmentCenter;copy.userInteractionEnabled=NO;[copy addArrangedSubview:[self avatarFor:person size:44]];UILabel *name=NMLabel(NMString(person[@"name"]),11,UIFontWeightMedium);name.textColor=NMAccent();name.numberOfLines=1;name.adjustsFontSizeToFitWidth=YES;[copy addArrangedSubview:name];[copy addArrangedSubview:NMLabel(NMInteger(person[@"id"])==event.hostID?NML(@"Event host"):NML(@"Member"),10,UIFontWeightRegular)];[open addSubview:copy];NMPin(copy,open,UIEdgeInsetsMake(0,0,3,0));[people addArrangedSubview:open];
  }[body addArrangedSubview:rail];
 }else if(self.attendeesLoading){UIView *placeholder=UIView.new;[placeholder.heightAnchor constraintEqualToConstant:95].active=YES;NMLoadingMark *mark=NMLoadingMark.new;mark.animating=YES;[placeholder addSubview:mark];mark.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[mark.centerXAnchor constraintEqualToAnchor:placeholder.centerXAnchor],[mark.centerYAnchor constraintEqualToAnchor:placeholder.centerYAnchor],[mark.widthAnchor constraintEqualToConstant:44],[mark.heightAnchor constraintEqualToConstant:32]]];[body addArrangedSubview:placeholder];}
 else if(self.attendeesError){NMButton *retry=[NMButton button:NML(@"Try loading attendees again") symbol:@"arrow.clockwise" action:^{[w loadAttendees];}];[body addArrangedSubview:retry];}
 else [body addArrangedSubview:NMLabel(event.count?NML(@"See who’s coming and meet the community."):NML(@"Be the first to join this plan."),13,UIFontWeightRegular)];
}
- (void)addPhotosTo:(UIStackView *)body event:(NMEvent *)event {
 __weak typeof(self) w=self;NSArray *photos=NMArray(self.eventContent[@"photos"]);
 [body addArrangedSubview:[self sectionHeading:NML(@"Photos") count:[NSString stringWithFormat:@"%lu%@",(unsigned long)photos.count,[self.eventContent[@"hasMorePhotos"]boolValue]?@"+":@""] actionTitle:NML(@"View all ›") action:^{[w openContent:YES];}]];
 NSMutableArray *tiles=NSMutableArray.new;CGFloat height=MAX(100,(self.view.bounds.size.width-48)/2*.82);
 for(NSDictionary *photo in [photos subarrayWithRange:NSMakeRange(0,MIN(3,photos.count))]){NMButton *tile=[NMButton button:@"" symbol:nil action:^{[w openContent:YES];}];tile.backgroundColor=UIColor.clearColor;tile.layer.cornerRadius=15;tile.accessibilityLabel=NML(@"View event photo");NMImageView *image=NMImageView.new;image.userInteractionEnabled=NO;[image loadPath:NMContentPhotoPath(photo)];[tile addSubview:image];NMPin(image,tile,UIEdgeInsetsZero);[tile.heightAnchor constraintEqualToConstant:height].active=YES;[tiles addObject:tile];}
 if(NMCanAddEventPhotos(event,self.model.snapshot)){
 NMButton *add=[NMButton button:@"" symbol:nil action:^{[w addEventPhoto];}];add.accessibilityLabel=NML(@"Add photos");add.backgroundColor=NMColor(0xfff6f1);add.layer.cornerRadius=15;add.layer.borderColor=NMColor(0xffd6c8).CGColor;add.layer.borderWidth=1;add.enabled=!self.picking;[add.heightAnchor constraintEqualToConstant:height].active=YES;
 UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,7);copy.alignment=UIStackViewAlignmentCenter;copy.userInteractionEnabled=NO;UIImageView *camera=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"camera" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:28]]];camera.tintColor=NMColor(0xb8567d);[copy addArrangedSubview:camera];UILabel *label=NMLabel(self.picking?NML(@"Uploading…"):NML(@"+ Add photos"),13,UIFontWeightMedium);label.textColor=NMAccent();[copy addArrangedSubview:label];UILabel *hint=NMLabel(NML(@"Share a moment"),11,UIFontWeightRegular);hint.textColor=NMColor(0x9a8076);[copy addArrangedSubview:hint];[add addSubview:copy];copy.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[copy.centerXAnchor constraintEqualToAnchor:add.centerXAnchor],[copy.centerYAnchor constraintEqualToAnchor:add.centerYAnchor],[copy.widthAnchor constraintLessThanOrEqualToAnchor:add.widthAnchor constant:-12]]];[tiles addObject:add];
 }
 if(!tiles.count){UILabel *empty=NMLabel(NML(@"No photos yet."),13,UIFontWeightRegular);empty.textColor=NMColor(0x9a8076);[body addArrangedSubview:empty];return;}
 UIStackView *grid=NMStack(UILayoutConstraintAxisVertical,10);grid.accessibilityIdentifier=@"numie.event.photos";
 for(NSUInteger i=0;i<tiles.count;i+=2){UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,10);row.distribution=UIStackViewDistributionFillEqually;[row addArrangedSubview:tiles[i]];[row addArrangedSubview:i+1<tiles.count?tiles[i+1]:UIView.new];[grid addArrangedSubview:row];}[body addArrangedSubview:grid];
}
- (void)addEventPhoto {
 NMEvent *event=self.model.event;if(!NMCanAddEventPhotos(event,self.model.snapshot)){[NMToast show:NML(@"Only organizers and registered attendees can add photos.") inViewController:self];return;}
 if(self.picking)return;self.picking=YES;[self render];if(!self.photoPicker)self.photoPicker=NMAvatarPicker.new;__weak typeof(self) w=self;
 [self.photoPicker startEventPhotoIn:self completion:^(NSDictionary *result,NSString *error){NSString *url=NMString(result[@"photoURL"]);if(error.length||!url.length){w.picking=NO;[w render];if(error.length)[NMToast show:error inViewController:w];return;}
  if(!NMCanAddEventPhotos(w.model.event,w.model.snapshot)){w.picking=NO;[w render];[NMToast show:NML(@"Photo uploads are not available for this event.") inViewController:w];return;}
  [NMContentRepository.new photo:w.model.identifier url:url caption:@"" clientID:NSUUID.UUID.UUIDString completion:^(NSDictionary *json,NSError *failure){w.picking=NO;if(failure)[NMToast show:failure.localizedDescription inViewController:w];else{w.eventContent=json;w.contentLoaded=YES;}[w render];}];
 }];
}
- (void)likeComment:(NSDictionary *)comment {
 NSNumber *identifier=@(NMInteger(comment[@"id"]));
 if(identifier.integerValue<=0||[self.likingComments containsObject:identifier])return;
 [self.likingComments addObject:identifier];++self.contentGeneration;[self.contentTask cancel];self.contentLoading=NO;[self render];
 __weak typeof(self) w=self;
 [NMContentRepository.new setLiked:![comment[@"liked"]boolValue] comment:identifier.integerValue completion:^(NSDictionary *json,NSError *error){
  if(!w)return;[w.likingComments removeObject:identifier];
  if(error)[NMToast show:error.localizedDescription inViewController:w];
  else {
   NSDictionary *updated=nil;for(NSDictionary *item in NMArray(json[@"comments"]))if(NMInteger(item[@"id"])==identifier.integerValue){updated=item;break;}
   if(updated){NSMutableDictionary *content=w.eventContent.mutableCopy;NSMutableArray *comments=[NMArray(content[@"comments"]) mutableCopy];
    for(NSUInteger i=0;i<comments.count;i++)if(NMInteger(comments[i][@"id"])==identifier.integerValue){NSMutableDictionary *item=[comments[i] mutableCopy];item[@"liked"]=updated[@"liked"]?:@NO;item[@"likeCount"]=updated[@"likeCount"]?:@0;comments[i]=item;break;}
    content[@"comments"]=comments;w.eventContent=content;
   }
  }[w render];
 }];
}
- (void)commentOptions:(NSDictionary *)comment {
 __weak typeof(self) w=self;NMActionSheetAction *report=[NMActionSheetAction action:NML(@"Report comment") detail:NML(@"Tell us about inappropriate content or behavior.") symbol:@"flag" handler:^{[NMRouter openRoute:@"composeContent" parameters:@{@"mode":@"report",@"target":@"comment",@"id":comment[@"id"]} from:w modal:NO];}];NSMutableArray *actions=[NSMutableArray arrayWithObject:report];
 if([comment[@"owned"]boolValue]){[actions addObject:[NMActionSheetAction action:NML(@"Delete comment") detail:NML(@"Remove your comment from this event.") symbol:@"trash" handler:^{[NMContentRepository.new remove:NMInteger(comment[@"id"]) photo:NO completion:^(NSDictionary *json,NSError *error){if(error)[NMToast show:error.localizedDescription inViewController:w];else[w loadContent];}];}]];}
 [NMActionSheet presentFrom:self title:NML(@"Comment options") subtitle:NMString(comment[@"name"]) actions:actions identifier:@"numie.event.commentOptions"];
}
- (void)addCommentsTo:(UIStackView *)body event:(NMEvent *)event {
 __weak typeof(self) w=self;NSArray *comments=NMArray(self.eventContent[@"comments"]);[body addArrangedSubview:NMCommunityDivider()];
 [body addArrangedSubview:[self sectionHeading:NML(@"Comments") count:[NSString stringWithFormat:@"%lu%@",(unsigned long)comments.count,[self.eventContent[@"hasMoreComments"]boolValue]?@"+":@""] actionTitle:NML(@"View all ›") action:^{[w openContent:NO];}]];
 UIStackView *list=NMStack(UILayoutConstraintAxisVertical,12);list.accessibilityIdentifier=@"numie.event.comments";
 for(NSDictionary *comment in [comments subarrayWithRange:NSMakeRange(0,MIN(4,comments.count))]){
  UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,8);row.alignment=UIStackViewAlignmentTop;[row addArrangedSubview:[self avatarFor:comment size:30]];
  UIView *bubble=UIView.new;bubble.accessibilityIdentifier=[NSString stringWithFormat:@"numie.event.comment.%@",comment[@"id"]];bubble.backgroundColor=NMColor(0xfaf7f5);bubble.layer.cornerRadius=16;bubble.layer.borderWidth=1;bubble.layer.borderColor=NMColor(0xf1e8e3).CGColor;UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,4);[bubble addSubview:copy];NMPin(copy,bubble,UIEdgeInsetsMake(6,10,6,10));
  UIStackView *heading=NMStack(UILayoutConstraintAxisHorizontal,5);heading.alignment=UIStackViewAlignmentCenter;[heading addArrangedSubview:NMLabel(NMString(comment[@"name"]),11,UIFontWeightSemibold)];NSDate *created=NMISODate(comment[@"createdAt"]);NSRelativeDateTimeFormatter *relative=NSRelativeDateTimeFormatter.new;relative.locale = NMAppLocale();relative.unitsStyle=NSRelativeDateTimeFormatterUnitsStyleShort;relative.locale=NMAppLocale();UILabel *time=NMLabel(created?[relative localizedStringForDate:created relativeToDate:NSDate.date]:@"",9,UIFontWeightRegular);time.textColor=NMColor(0x9a8780);[heading addArrangedSubview:time];[heading addArrangedSubview:UIView.new];NMButton *options=[NMButton button:@"" symbol:@"ellipsis" action:^{[w commentOptions:comment];}];options.backgroundColor=UIColor.clearColor;options.accessibilityLabel=[NSString stringWithFormat:NML(@"Comment options %@"),comment[@"id"]];[heading addArrangedSubview:options];[copy addArrangedSubview:heading];[copy addArrangedSubview:NMLabel(NMString(comment[@"text"]),13,UIFontWeightRegular)];
  UIStackView *actions=NMStack(UILayoutConstraintAxisHorizontal,5);NMButton *like=[NMButton button:[NSString stringWithFormat:@"%ld",(long)NMInteger(comment[@"likeCount"])] symbol:[comment[@"liked"]boolValue]?@"heart.fill":@"heart" action:^{[w likeComment:comment];}];like.backgroundColor=UIColor.clearColor;like.titleLabel.font=[UIFont systemFontOfSize:11];like.accessibilityLabel=[NSString stringWithFormat:NML(@"%@ comment %@"),[comment[@"liked"]boolValue]?NML(@"Unlike"):NML(@"Like"),comment[@"id"]];like.accessibilityValue=[NSString stringWithFormat:NML(@"%ld likes"),(long)NMInteger(comment[@"likeCount"])];like.enabled=![self.likingComments containsObject:@(NMInteger(comment[@"id"]))];[actions addArrangedSubview:like];NMButton *reply=[NMButton button:NML(@"Reply") symbol:nil action:^{[w composeComment:NMString(comment[@"name"])];}];reply.backgroundColor=UIColor.clearColor;reply.titleLabel.font=[UIFont systemFontOfSize:11];[actions addArrangedSubview:reply];[actions addArrangedSubview:UIView.new];[copy addArrangedSubview:actions];[row addArrangedSubview:bubble];[list addArrangedSubview:row];
 }
 if(!comments.count)[list addArrangedSubview:NMLabel(NML(@"Start a conversation about this plan."),13,UIFontWeightRegular)];[body addArrangedSubview:list];
 UIStackView *composer=NMStack(UILayoutConstraintAxisHorizontal,8);composer.alignment=UIStackViewAlignmentCenter;NMProfile *profile=self.model.snapshot.profile;[composer addArrangedSubview:[self avatarFor:@{@"avatar":profile.avatar?:@"",@"avatarPreset":@(profile.avatarPreset)} size:30]];
 NMButton *join=[NMButton button:@"" symbol:nil action:^{[w composeComment:@""];}];join.accessibilityLabel=NML(@"Write a comment");join.backgroundColor=UIColor.whiteColor;join.layer.borderWidth=1;join.layer.borderColor=NMColor(0xf0e5e0).CGColor;
 UILabel *placeholder=NMLabel(NML(@"Join the conversation…"),12,UIFontWeightRegular);placeholder.textColor=NMColor(0x9b918b);placeholder.userInteractionEnabled=NO;[join addSubview:placeholder];placeholder.translatesAutoresizingMaskIntoConstraints=NO;UIImageView *send=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"arrow.up.circle.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:28]]];send.tintColor=NMColor(0xd8d1cc);send.contentMode=UIViewContentModeCenter;send.userInteractionEnabled=NO;[join addSubview:send];send.translatesAutoresizingMaskIntoConstraints=NO;
 [NSLayoutConstraint activateConstraints:@[[placeholder.leadingAnchor constraintEqualToAnchor:join.leadingAnchor constant:12],[placeholder.centerYAnchor constraintEqualToAnchor:join.centerYAnchor],[placeholder.trailingAnchor constraintLessThanOrEqualToAnchor:send.leadingAnchor constant:-8],[send.trailingAnchor constraintEqualToAnchor:join.trailingAnchor constant:-6],[send.centerYAnchor constraintEqualToAnchor:join.centerYAnchor],[send.widthAnchor constraintEqualToConstant:30],[send.heightAnchor constraintEqualToConstant:30]]];[composer addArrangedSubview:join];[body addArrangedSubview:composer];
}
- (void)addUpcomingTo:(UIStackView *)body event:(NMEvent *)event {
 NSMutableArray<NMEvent *> *events=NSMutableArray.new;
 for(NMEvent *other in self.model.snapshot.events)if(other.identifier!=event.identifier&&other.groupID==event.groupID&&other.startAt&&[other.startAt compare:NSDate.date]==NSOrderedDescending&&![other.status isEqual:@"cancelled"])[events addObject:other];
 [events sortUsingComparator:^NSComparisonResult(NMEvent *a,NMEvent *b){return[a.startAt compare:b.startAt];}];
 [body addArrangedSubview:NMLabel(NML(@"Upcoming events"),16,UIFontWeightBold)];__weak typeof(self) w=self;
 for(NMEvent *other in [events subarrayWithRange:NSMakeRange(0,MIN(3,events.count))]){
  UIView *card=UIView.new;UIStackView *stack=NMStack(UILayoutConstraintAxisVertical,8);[card addSubview:stack];NMPin(stack,card,UIEdgeInsetsZero);
  NMButton *open=[NMButton button:@"" symbol:nil action:^{[NMRouter openRoute:@"event" parameters:@{@"id":@(other.identifier)} from:w modal:NO];}];open.backgroundColor=UIColor.clearColor;open.layer.cornerRadius=0;open.clipsToBounds=NO;open.accessibilityLabel=[NML(@"Open ") stringByAppendingString:other.title];
  UIStackView *main=NMStack(UILayoutConstraintAxisHorizontal,12);main.alignment=UIStackViewAlignmentTop;main.userInteractionEnabled=NO;UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,4);UILabel *title=NMLabel(other.title,14,UIFontWeightSemibold);title.textColor=NMAccent();[copy addArrangedSubview:title];UILabel *date=NMLabel([NSString stringWithFormat:@"%@ · %@",other.dateText,other.timeText],11,UIFontWeightRegular);date.textColor=NMColor(0x8e817b);[copy addArrangedSubview:date];UILabel *group=NMLabel([NML(@"by ") stringByAppendingString:other.groupName],11,UIFontWeightRegular);group.textColor=NMColor(0x8e817b);[copy addArrangedSubview:group];[main addArrangedSubview:copy];NMImageView *image=NMImageView.new;image.layer.cornerRadius=12;[image.widthAnchor constraintEqualToConstant:110].active=YES;[image.heightAnchor constraintEqualToConstant:68].active=YES;[image loadPath:NMCoverPath(other.cover,other.coverURL)];[main addArrangedSubview:image];[open addSubview:main];NMPin(main,open,UIEdgeInsetsZero);[stack addArrangedSubview:open];
  UIStackView *footer=NMStack(UILayoutConstraintAxisHorizontal,6);footer.alignment=UIStackViewAlignmentCenter;
  for(NSDictionary *person in [other.attendeePreviews subarrayWithRange:NSMakeRange(0,MIN(3,other.attendeePreviews.count))])[footer addArrangedSubview:[self avatarFor:person size:20]];
  [footer addArrangedSubview:NMLabel([NSString stringWithFormat:NML(@"%ld going"),(long)other.count],11,UIFontWeightSemibold)];[footer addArrangedSubview:UIView.new];BOOL saved=[self.model.snapshot.saved containsObject:@(other.identifier)];NMButton *save=[NMButton button:@"" symbol:saved?@"heart.fill":@"heart" action:^{[w saveEvent:other];}];save.accessibilityLabel=[NSString stringWithFormat:saved?NML(@"Unsave %@"):NML(@"Save %@"),other.title];save.backgroundColor=NMColor(0xf6f3f1);save.enabled=!self.saving;[save.widthAnchor constraintEqualToConstant:44].active=YES;[footer addArrangedSubview:save];[stack addArrangedSubview:footer];[body addArrangedSubview:card];[body addArrangedSubview:NMCommunityDivider()];
 }
 if(!events.count)[body addArrangedSubview:NMLabel(NML(@"More plans from this group will appear here."),13,UIFontWeightRegular)];
 NMButton *all=[NMButton button:NML(@"See all events from this group") symbol:nil action:^{[NMRouter openRoute:@"group" parameters:@{@"id":@(event.groupID)} from:w modal:NO];}];all.backgroundColor=NMColor(0x171717);[all setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];[body addArrangedSubview:all];
}

- (void)loadContent {
    if (!self.model.event || self.contentLoading) return;
    if (self.model.event.discussionLocked) {
        self.eventContent = @{};
        return;
    }
    NSUInteger generation = ++self.contentGeneration;
    [self.contentTask cancel];
    self.contentLoading = YES;self.contentLoaded=YES;
    self.contentError = nil;
    [self render];
    __weak typeof(self) weakSelf = self;
    self.contentTask = [NMCommunityRepository.shared resource:NMCommunityEventContent
                                                   identifier:self.model.identifier
                                                   completion:^(NSDictionary *json, NSError *error) {
                                                       if (generation != weakSelf.contentGeneration)
                                                           return;
                                                       weakSelf.contentLoading = NO;
                                                       weakSelf.contentError = error;
                                                       weakSelf.eventContent =
                                                           error || weakSelf.model.event.discussionLocked ? @{} : json;
                                                       [weakSelf render];
                                                   }];
}
- (void)openAttendees {
    [NMRouter openRoute:self.model.event.canManageAttendance ? @"admissions" : @"attendees"
             parameters:@{@"id" : @(self.model.identifier)}
                   from:self
                  modal:NO];
}
- (void)save {[self saveEvent:self.model.event];}
- (void)saveEvent:(NMEvent *)event {
    if (self.saving)
        return;
    self.saving = YES;
    [self render];
    __weak typeof(self) weakSelf = self;
    [[NMExploreRepository new] setSaved:![self.model.snapshot.saved containsObject:@(event.identifier)]
                                  event:event.identifier
                             completion:^(NSError *error) {
                                 weakSelf.saving = NO;
                                 [weakSelf render];
                                 if (error)
                                     [NMToast show:error.localizedDescription inViewController:weakSelf];
                             }];
}
- (void)options {
    NSMutableArray *labels =
        [NSMutableArray arrayWithObjects:@"View attendees", @"Add to calendar", @"Report event", nil];
    if (self.model.event.discussionLocked && !self.model.event.canManageAttendance)
        [labels removeObject:@"View attendees"];
    if (self.model.event.contentLocked) {
        [labels removeObject:@"Add to calendar"];
        [labels addObject:@"View group"];
    }
    if (self.model.event.hosted) {
        [labels addObject:@"Edit event"];
        if (![self.model.event.status isEqual:@"cancelled"])
            [labels addObject:@"Cancel event"];
    } else if (self.model.snapshot.going[@(self.model.identifier).stringValue])
        [labels addObject:@"Cancel registration"];
    __weak typeof(self) weakSelf = self;
    NSArray *menuLabels=labels;
    NSMutableArray *actions=NSMutableArray.new;
    for(NSUInteger i=0;i<menuLabels.count;i++){
     NSString *label=menuLabels[i];NSString *symbol=[label hasPrefix:@"Report"]?@"flag":[label hasPrefix:@"Delete"]?@"trash":@"ellipsis";
     NMActionSheetAction *option=[NMActionSheetAction action:NML(label) detail:[label hasPrefix:@"Report"]?NML(@"Tell us about inappropriate content or behavior."):@"" symbol:symbol handler:^{
        NSString *action = labels[i];
        if ([action isEqual:@"View group"])
            [NMRouter openRoute:@"group" parameters:@{@"id" : @(weakSelf.model.event.groupID)} from:weakSelf modal:NO];
        else if ([action isEqual:@"Add to calendar"])
            [NMRouter openRoute:@"calendar" parameters:@{@"id" : @(weakSelf.model.identifier)} from:weakSelf modal:NO];
        else if ([action isEqual:@"Report event"])
            [NMRouter openRoute:@"composeContent"
                     parameters:@{
                         @"mode" : @"report",
                         @"target" : @"event",
                         @"id" : @(weakSelf.model.identifier)
                     }
                           from:weakSelf
                          modal:NO];
        else if ([action isEqual:@"View attendees"])
            [weakSelf openAttendees];
        else if ([action isEqual:@"Edit event"])
            [NMRouter openRoute:@"create" parameters:@{@"id" : @(weakSelf.model.identifier)} from:weakSelf modal:NO];
        else if ([action isEqual:@"Cancel event"])
            [weakSelf confirmCancel];
        else
            [weakSelf confirmRegistrationCancellation];
     }];[actions addObject:option];
    }
    [NMActionSheet presentFrom:self title:NML(@"Event options") subtitle:@"" actions:actions identifier:@"numie.event.options"];
}
- (void)confirmCancel {
    __weak typeof(self) weakSelf = self;
    UIAlertController *alert = [UIAlertController
        alertControllerWithTitle:NML(@"Cancel this event?")
                         message:NML(@"Attendees will be notified. Their registrations will remain on record.")
                  preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:NML(@"Keep event") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:NML(@"Cancel event")
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *a) {
                                                [weakSelf.model cancelEvent:^(NSDictionary *r, NSError *e) {
                                                    if (e)
                                                        [NMToast show:e.localizedDescription inViewController:weakSelf];
                                                }];
                                            }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)confirmRegistrationCancellation {
    __weak typeof(self) weakSelf = self;
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:NML(@"Cancel your registration?")
                                            message:NML(@"Your place and any guest places will be released.")
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:NML(@"Keep registration") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:NML(@"Cancel registration")
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *a) {
                                                [weakSelf.model cancelRegistration:^(NSDictionary *r, NSError *e) {
                                                    if (e)
                                                        [NMToast show:e.localizedDescription inViewController:weakSelf];
                                                }];
                                            }]];
    [self presentViewController:alert animated:YES completion:nil];
}
@end
