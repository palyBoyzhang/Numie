#import "NMLocalization.h"
#import "NMSharePresenter.h"
#import "NMCalendarViewController.h"
#import "NMCalendarViewModel.h"
#import "NMCommunityUI.h"
#import "NMRouter.h"
#import <EventKit/EventKit.h>
#import <EventKitUI/EventKitUI.h>
@interface NMCalendarViewController () <EKEventEditViewDelegate>
@property(nonatomic, strong) NMCalendarViewModel *model;
@property(nonatomic, strong) EKEventStore *eventStore;
@property(nonatomic, strong) UIViewController *editorContainer;
@property(nonatomic) BOOL authorizing;
@end
@implementation NMCalendarViewController
- (instancetype)initWithEvent:(NSInteger)identifier {
    if ((self = [super init]))
        _model = [[NMCalendarViewModel alloc] initWithEvent:identifier];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier =
        self.model.eventID > 0 ? @"numie.native.calendarEvent" : @"numie.native.calendarPlans";
    [self buildFormWithTitle:self.model.eventID > 0 ? NML(@"Add to calendar") : NML(@"Calendar") close:NO];
    self.scroll.delaysContentTouches = NO;
    self.scroll.refreshControl = NMRefreshControl.new;
    [self.scroll.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    __weak typeof(self) w = self;
    self.model.onChange = ^{
        [w render];
    };
    [self render];
    [self refresh];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.isMovingFromParentViewController || self.isBeingDismissed)
        [self.model cancel];
}
- (BOOL)hasUnsavedChanges {
    return self.authorizing;
}
- (void)requestBack {
    if (self.authorizing)
        return;
    [super requestBack];
}
- (void)refresh {
    if (!self.authorizing && !self.presentedViewController)
        [self.model refresh];
}
- (NSString *)timeSummary:(NSDictionary *)event {
    NSDateFormatter *f = NSDateFormatter.new;
    f.locale = NMAppLocale();
    f.timeZone = [NSTimeZone timeZoneWithName:NMString(event[@"timeZone"])];
    f.dateStyle = NSDateFormatterMediumStyle;
    f.timeStyle = NSDateFormatterShortStyle;
    NSDate *start = NMISODate(event[@"startAt"]), *end = NMISODate(event[@"endAt"]);
    return start && end ? [NSString stringWithFormat:@"%@ – %@\n%@", [f stringFromDate:start], [f stringFromDate:end],
                                                     NMString(event[@"timeZone"])]
                        : NML(@"Time unavailable");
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
    if (!self.model.loading)
        [self.scroll.refreshControl endRefreshing];
    __weak typeof(self) w = self;
    if (self.model.loading || self.model.error) {
        NMPageStateView *state = NMPageStateView.new;
        if (self.model.loading && !self.model.error)
            [state showLoading];
        else
            [state showMessage:self.model.error?self.model.error.localizedDescription:NML(@"Loading calendar details…") retry:self.model.error?^{[w refresh];}:nil];
        [self.form addArrangedSubview:state];
        return;
    }
    if (self.model.eventID <= 0) {
        [self.form addArrangedSubview:NMLabel(NML(@"Your upcoming plans"), 23, UIFontWeightBold)];
        [self.form addArrangedSubview:NMLabel(NML(@"Choose a confirmed or hosted event to add a copy to your calendar."), 14,
                                              UIFontWeightRegular)];
        for (NSDictionary *event in self.model.plans) {
            NMButton *button = [NMButton button:@""
                                         symbol:nil
                                         action:^{
                                             [NMRouter openRoute:@"calendar"
                                                      parameters:@{@"id" : event[@"id"]}
                                                            from:w
                                                           modal:NO];
                                         }];
            button.accessibilityLabel = [NML(@"Calendar for ") stringByAppendingString:NMString(event[@"title"])];
            UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 8);
            copy.userInteractionEnabled = NO;
            [copy addArrangedSubview:NMLabel(NMString(event[@"title"]), 16, UIFontWeightSemibold)];
            [copy addArrangedSubview:NMLabel([self timeSummary:event], 12, UIFontWeightRegular)];
            [button addSubview:copy];
            NMPin(copy, button, UIEdgeInsetsMake(15, 14, 15, 14));
            [self.form addArrangedSubview:button];
        }
        if (!self.model.plans.count)
            [self.form addArrangedSubview:
                           NMLabel(NML(@"No upcoming confirmed plans yet. Join an event or create your own group activity."),
                                   15, UIFontWeightRegular)];
        if (self.model.unscheduled)
            [self.form
                addArrangedSubview:
                    NMLabel(
                        NML(@"Some plans need confirmed start and end times from the organizer before they can be added."),
                        12, UIFontWeightRegular)];
        if (self.model.hasMore)
            [self.form addArrangedSubview:NMLabel(NML(@"Showing plans from your 200 most recent events. You can also add any event from its details page."),
                                                  12, UIFontWeightRegular)];
        return;
    }
    NSDictionary *event = self.model.event;
    if (!event.count)
        return;
    [self.form addArrangedSubview:NMLabel(NMString(event[@"title"]), 25, UIFontWeightBold)];
    [self.form addArrangedSubview:NMCommunityInfo(@"calendar", [self timeSummary:event], @"")];
    [self.form addArrangedSubview:NMCommunityInfo(@"mappin.and.ellipse", NMString(event[@"location"]), @"")];
    [self.form addArrangedSubview:NMLabel(NML(@"Save a calendar copy"), 18, UIFontWeightSemibold)];
    [self.form
        addArrangedSubview:
            NMLabel(NML(@"Review the details in the system editor before saving. Changes or cancellations in Numie won’t update an existing calendar copy automatically. Adding the event again may create another copy."),
                    14, UIFontWeightRegular)];
    NMButton *add = [NMButton button:NML(@"Add to Apple Calendar")
                              symbol:@"calendar.badge.plus"
                              action:^{
                                  [w addToCalendar];
                              }];
    add.gradient = YES;
    add.enabled = !self.authorizing;
    [self.footer addArrangedSubview:add];
    NMButton *share = [NMButton button:NML(@"Share calendar file")
                                symbol:@"square.and.arrow.up"
                                action:^{
                                    [w shareCalendar];
                                }];
    share.enabled = !self.authorizing;
    [self.footer addArrangedSubview:share];
}
- (void)addToCalendar {
    if (self.authorizing || self.presentedViewController || !self.model.event.count)
        return;
    self.eventStore = EKEventStore.new;
    // iOS 17+ uses the isolated system editor without calendar read access.
    if (@available(iOS 17.0, *)) {
        [self presentEditor];
        return;
    }
    self.authorizing = YES;
    [self render];
    __weak typeof(self) w = self;
    [self.eventStore
        requestAccessToEntityType:EKEntityTypeEvent
                       completion:^(BOOL granted, NSError *error) {
                           dispatch_async(dispatch_get_main_queue(), ^{
                               w.authorizing = NO;
                               [w render];
                               if (!w.view.window)
                                   return;
                               if (granted) {
                                   [w presentEditor];
                                   return;
                               }
                               UIAlertController *alert = [UIAlertController
                                   alertControllerWithTitle:NML(@"Calendar access")
                                                    message:NML(@"Allow calendar access in Settings, or use Share calendar file to save a copy without granting access.")
                                             preferredStyle:UIAlertControllerStyleAlert];
                               [alert addAction:[UIAlertAction actionWithTitle:NML(@"Not now")
                                                                         style:UIAlertActionStyleCancel
                                                                       handler:nil]];
                               [alert
                                   addAction:
                                       [UIAlertAction
                                           actionWithTitle:NML(@"Open Settings")
                                                     style:UIAlertActionStyleDefault
                                                   handler:^(UIAlertAction *a) {
                                                       [UIApplication.sharedApplication
                                                                     openURL:[NSURL
                                                                                 URLWithString:
                                                                                     UIApplicationOpenSettingsURLString]
                                                                     options:@{}
                                                           completionHandler:nil];
                                                   }]];
                               [w presentViewController:alert animated:YES completion:nil];
                           });
                       }];
}
- (void)presentEditor {
    if (!self.view.window || self.presentedViewController)
        return;
    NSDictionary *data = self.model.event;
    EKEvent *event = [EKEvent eventWithEventStore:self.eventStore];
    event.title = NMString(data[@"title"]);
    event.location = NMString(data[@"location"]);
    event.notes = [NMString(data[@"description"])
        stringByAppendingString:NML(@"\n\nCheck Numie for activity changes or cancellations.")];
    event.startDate = NMISODate(data[@"startAt"]);
    event.endDate = NMISODate(data[@"endAt"]);
    event.timeZone = [NSTimeZone timeZoneWithName:NMString(data[@"timeZone"])];
    EKEventEditViewController *editor = EKEventEditViewController.new;
    editor.eventStore = self.eventStore;
    editor.event = event;
    editor.editViewDelegate = self;
    // Keep an App-owned exit outside the remote system editor, which may fail to load.
    UIViewController *host=UIViewController.new;host.modalPresentationStyle=UIModalPresentationFullScreen;
    host.view.backgroundColor=UIColor.systemBackgroundColor;
    host.view.accessibilityIdentifier=@"numie.calendar.systemEditor";
    self.editorContainer=host;__weak typeof(self) w=self;
    NMButton *close=[NMButton button:NML(@"Close") symbol:@"xmark" action:^{[w closeCalendarEditor:NO];}];
    close.accessibilityIdentifier=@"numie.calendar.closeEditor";
    UILabel *hint=NMLabel(NML(@"If the editor is unavailable, close this window and use Share calendar file."),12,UIFontWeightRegular);
    [host.view addSubview:close];[host.view addSubview:hint];
    close.translatesAutoresizingMaskIntoConstraints=NO;hint.translatesAutoresizingMaskIntoConstraints=NO;
    [host addChildViewController:editor];[host.view addSubview:editor.view];editor.view.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[
      [close.topAnchor constraintEqualToAnchor:host.view.safeAreaLayoutGuide.topAnchor constant:8],
      [close.leadingAnchor constraintEqualToAnchor:host.view.leadingAnchor constant:16],
      [close.heightAnchor constraintEqualToConstant:44],[close.widthAnchor constraintEqualToConstant:96],
      [hint.topAnchor constraintEqualToAnchor:close.bottomAnchor constant:8],
      [hint.leadingAnchor constraintEqualToAnchor:host.view.leadingAnchor constant:16],
      [hint.trailingAnchor constraintEqualToAnchor:host.view.trailingAnchor constant:-16],
      [editor.view.topAnchor constraintEqualToAnchor:hint.bottomAnchor constant:12],
      [editor.view.leadingAnchor constraintEqualToAnchor:host.view.leadingAnchor],
      [editor.view.trailingAnchor constraintEqualToAnchor:host.view.trailingAnchor],
      [editor.view.bottomAnchor constraintEqualToAnchor:host.view.bottomAnchor]
    ]];[editor didMoveToParentViewController:host];
    [self presentViewController:host animated:YES completion:nil];
}
- (void)eventEditViewController:(EKEventEditViewController *)controller
          didCompleteWithAction:(EKEventEditViewAction)action {
    [self closeCalendarEditor:action==EKEventEditViewActionSaved];
}
- (void)closeCalendarEditor:(BOOL)saved {
    UIViewController *host=self.editorContainer;if(!host)return;
    self.editorContainer=nil;__weak typeof(self) w=self;
    [host dismissViewControllerAnimated:YES completion:^{w.eventStore=nil;if(saved)[NMToast show:NML(@"Calendar event saved") inViewController:w];}];
}
- (void)shareCalendar {
    if (self.presentedViewController || !self.model.ics.length)
        return;
    NSURL *directory =
        [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]
                   isDirectory:YES];
    NSError *error = nil;
    [NSFileManager.defaultManager createDirectoryAtURL:directory
                           withIntermediateDirectories:YES
                                            attributes:nil
                                                 error:&error];
    NSURL *file = [directory
        URLByAppendingPathComponent:[NSString stringWithFormat:@"numie-event-%ld.ics", (long)self.model.eventID]];
    if (error || ![self.model.ics writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:&error]) {
        [NSFileManager.defaultManager removeItemAtURL:directory error:nil];
        [NMToast show:NML(@"Unable to prepare the calendar file. Please try again.") inViewController:self];
        return;
    }
    [NMSharePresenter presentItems:@[file] from:self identifier:@"numie.calendar.share" completion:^{
        [NSFileManager.defaultManager removeItemAtURL:directory error:nil];
    }];
}
@end
