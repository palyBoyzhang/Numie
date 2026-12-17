#import "NMLocalization.h"
#import "NMAdmissionRepository.h"
#import "NMAdmissionViewControllers.h"
#import "NMCommunityUI.h"
#import "NMCommunityViewModel.h"
#import "NMRouter.h"
@interface NMWaitlistViewController ()
@property(nonatomic, strong) NMCommunityViewModel *model;
@property(nonatomic, strong) NMAdmissionRepository *repository;
@property(nonatomic, strong) NSDictionary *state;
@property(nonatomic, strong) NSError *error;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic) NSInteger guests;
@property(nonatomic) BOOL loading, working, touched, registered;
@property(nonatomic) NSUInteger generation;
@end
@implementation NMWaitlistViewController
- (instancetype)initWithEvent:(NSInteger)identifier {
    if ((self = [super init])) {
        _model = [[NMCommunityViewModel alloc] initWithID:identifier groupName:@""];
        _repository = NMAdmissionRepository.new;
        _loading = YES;
        _guests = NMInteger(_model.snapshot.waitlisted[@(identifier).stringValue]);
    }
    return self;
}
- (void)dealloc {
    [_task cancel];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildFormWithTitle:NML(@"Waitlist") close:NO];
    self.view.accessibilityIdentifier = @"numie.native.waitlist";
    self.scroll.delaysContentTouches = NO;
    __weak typeof(self) w = self;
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
    if (self.isMovingFromParentViewController) {
        ++self.generation;
        [self.task cancel];
    }
}
- (BOOL)hasUnsavedChanges {
    return self.working;
}
- (void)requestBack {
    if (self.working)
        return;
    [super requestBack];
}
- (void)refresh {
    if (self.working)
        return;
    [self.model refresh];
    self.loading = YES;
    self.error = nil;
    [self render];
    NSUInteger g = ++self.generation;
    [self.task cancel];
    __weak typeof(self) w = self;
    self.task = [self.repository waitlist:self.model.identifier
                               completion:^(NSDictionary *r, NSError *e) {
                                   if (g != w.generation)
                                       return;
                                   w.loading = NO;
                                   w.error = e;
                                   if (!e) {
                                       w.state = NMDictionary(r[@"waitlist"]);
                                       w.registered = [r[@"registered"] boolValue];
                                       if (w.state.count && !w.touched)
                                           w.guests = NMInteger(w.state[@"guests"]);
                                   }
                                   [w render];
                               }];
}
- (void)render {
    __weak typeof(self) w = self;
    [self performContentUpdate:^{
        [w renderContent];
    }];
}
- (void)renderContent {
    for (UIView *v in self.form.arrangedSubviews)
        [v removeFromSuperview];
    for (UIView *v in self.footer.arrangedSubviews)
        [v removeFromSuperview];
    __weak typeof(self) w = self;
    NMEvent *e = self.model.event;
    if (!e) {
        NMPageStateView *loading = NMPageStateView.new;
        if (self.model.loading) [loading showLoading];
        else [loading showMessage:self.model.error.localizedDescription ?: NML(@"Event unavailable") retry:nil];
        [self.form addArrangedSubview:loading];
        return;
    }
    [self.form addArrangedSubview:NMCommunityCover(e.cover, e.coverURL, 180)];
    [self.form addArrangedSubview:NMLabel(e.title, 24, UIFontWeightBold)];
    [self.form addArrangedSubview:NMCommunityInfo(@"calendar", e.dateText, e.timeText)];
    [self.form addArrangedSubview:NMCommunityInfo(@"mappin.and.ellipse", e.location, @"")];
    if (self.loading && !self.state) {
        NMPageStateView *loading = NMPageStateView.new;
        [loading showLoading];
        [self.form addArrangedSubview:loading];
        return;
    }
    if (self.registered) {
        [self.form addArrangedSubview:NMLabel(NML(@"Your place is confirmed!"), 22, UIFontWeightBold)];
        NMButton *ticket =
            [NMButton button:NML(@"View your ticket")
                      symbol:@"ticket"
                      action:^{
                          [NMRouter openRoute:@"ticket" parameters:@{@"id" : @(e.identifier)} from:w modal:NO];
                      }];
        ticket.gradient = YES;
        [self.footer addArrangedSubview:ticket];
        return;
    }
    if (self.state.count) {
        [self.form addArrangedSubview:NMLabel(NML(@"You're on the waitlist"), 22, UIFontWeightBold)];
        UILabel *position =
            NMLabel([NSString stringWithFormat:NML(@"Position %@ · %ld seats requested"), self.state[@"position"],
                                               (long)NMInteger(self.state[@"guests"]) + 1],
                    15, UIFontWeightSemibold);
        position.accessibilityIdentifier = @"numie.waitlist.position";
        [self.form addArrangedSubview:position];
    }
    [self.form
        addArrangedSubview:
            NMLabel(NML(@"The organizer confirms requests in order when enough places are available. Joining does not reserve a place or charge coins. You'll receive a notification when your place is confirmed."),
                    14, UIFontWeightRegular)];
    if (self.state.count) {
        [self.form addArrangedSubview:[NMButton button:NML(@"Refresh status")
                                                symbol:@"arrow.clockwise"
                                                action:^{
                                                    [w refresh];
                                                }]];
        [self.form addArrangedSubview:[NMButton button:NML(@"Add to calendar")
                                                symbol:@"calendar.badge.plus"
                                                action:^{
                                                    [NMRouter openRoute:@"calendar"
                                                             parameters:@{
                                                                 @"id" : @(e.identifier)
                                                             }
                                                                   from:w
                                                                  modal:NO];
                                                }]];
        [self.form addArrangedSubview:[NMButton button:NML(@"Forward to a friend")
                                                symbol:@"square.and.arrow.up"
                                                action:^{
                                                    NMCommunityShare(w, e.title);
                                                }]];
    }
    [self.form addArrangedSubview:NMLabel(NML(@"Bring a guest"), 17, UIFontWeightSemibold)];
    UIStackView *stepper = NMStack(UILayoutConstraintAxisHorizontal, 16);
    stepper.distribution = UIStackViewDistributionFillEqually;
    NMButton *minus = [NMButton button:@"−"
                                symbol:nil
                                action:^{
                                    w.guests = MAX(0, w.guests - 1);
                                    w.touched = YES;
                                    [w render];
                                }];
    minus.accessibilityLabel = NML(@"Remove waitlist guest");
    minus.enabled = self.guests > 0 && !self.working;
    [stepper addArrangedSubview:minus];
    UILabel *count = NMLabel(@(self.guests).stringValue, 22, UIFontWeightBold);
    count.textAlignment = NSTextAlignmentCenter;
    [stepper addArrangedSubview:count];
    NMButton *plus = [NMButton button:@"+"
                               symbol:nil
                               action:^{
                                   w.guests++;
                                   w.touched = YES;
                                   [w render];
                               }];
    plus.accessibilityLabel = NML(@"Add waitlist guest");
    plus.enabled = self.guests < MIN(3, e.capacity - 1) && !self.working;
    [stepper addArrangedSubview:plus];
    [self.form addArrangedSubview:stepper];
    if (self.error) {
        NMPageStateView *state = NMPageStateView.new;
        [state showMessage:self.error.localizedDescription
                     retry:^{
                         [w refresh];
                     }];
        [self.form addArrangedSubview:state];
    }
    NMButton *join = [NMButton button:self.state.count ? NML(@"Update waitlist request") : NML(@"Join waitlist")
                               symbol:nil
                               action:^{
                                   [w submit:NO];
                               }];
    join.gradient = YES;
    join.enabled = !self.working && !self.loading && ![e.status isEqual:@"cancelled"] &&
                   (!e.endAt || [e.endAt compare:NSDate.date] == NSOrderedDescending);
    [self.footer addArrangedSubview:join];
    if (self.state.count) {
        [self.footer
            addArrangedSubview:
                [NMButton button:NML(@"Leave waitlist")
                          symbol:nil
                          action:^{
                              if (w.working)
                                  return;
                              UIAlertController *a = [UIAlertController
                                  alertControllerWithTitle:NML(@"Leave the waitlist?")
                                                   message:NML(@"Joining again will place you at the end of the queue.")
                                            preferredStyle:UIAlertControllerStyleAlert];
                              [a addAction:[UIAlertAction actionWithTitle:NML(@"Stay")
                                                                    style:UIAlertActionStyleCancel
                                                                  handler:nil]];
                              [a addAction:[UIAlertAction actionWithTitle:NML(@"Leave")
                                                                    style:UIAlertActionStyleDestructive
                                                                  handler:^(UIAlertAction *x) {
                                                                      [w submit:YES];
                                                                  }]];
                              [w presentViewController:a animated:YES completion:nil];
                          }]];
    }
}
- (void)submit:(BOOL)leave {
    if (self.working)
        return;
    self.working = YES;
    self.error = nil;
    [self render];
    __weak typeof(self) w = self;
    [self.repository waitlist:self.model.identifier
                       guests:self.guests
                        leave:leave
                   completion:^(NSDictionary *r, NSError *e) {
                       w.working = NO;
                       w.error = e;
                       if (!e) {
                           w.state = NMDictionary(r[@"waitlist"]);
                           w.registered = [r[@"registered"] boolValue];
                           w.touched = NO;
                           [NMToast show:leave ? NML(@"You left the waitlist.") : NML(@"Waitlist request saved")
                               inViewController:w];
                       }
                       [w render];
                   }];
}
@end
