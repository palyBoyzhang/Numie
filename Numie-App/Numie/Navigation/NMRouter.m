#import "NMLocalization.h"
#import "NMModels.h"
#import "NMCallPreviewViewController.h"
#import "NMGroupEventViews.h"
#import "NMLiveVideoViewController.h"
#import "NMBlockedEventsViewController.h"
#import "NMBlockedPeopleViewController.h"
#import "NMRouter.h"
#import "NMBlockedGroupsViewController.h"
#import "NMGroupWelcomeViewController.h"
#import "NMGroupAccessViewController.h"
#import "NMDataExportViewController.h"
#import "NMAPIClient.h"
#import "NMAccountSecurityViewController.h"
#import "NMAdmissionViewControllers.h"
#import "NMAuthViewControllers.h"
#import "NMCalendarViewController.h"
#import "NMCommunityViewControllers.h"
#import "NMContentViewControllers.h"
#import "NMExploreViewControllers.h"
#import "NMFriendsViewControllers.h"
#import "NMGroupManagementViewController.h"
#import "NMGroupSettingsViewController.h"
#import "NMGroupContentViewController.h"
#import "NMHomeViewController.h"
#import "NMLegalViewController.h"
#import "NMLiveViewController.h"
#import "NMMessagingViewControllers.h"
#import "NMNotificationsViewController.h"
#import "NMProfileEditControllers.h"
#import "NMProfileViewController.h"
#import "NMSettingsViewController.h"
#import "NMCoinsViewController.h"
#import "NMSettingsDetailViewController.h"
#import "NMTabBarController.h"
@interface NMRouteUnavailableViewController : NMNativeViewController
@end
@implementation NMRouteUnavailableViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.unavailable";
    [self configureTitle:NML(@"Page unavailable") close:NO];
    NMPageStateView *state = NMPageStateView.new;
    [state showMessage:NML(@"This page is unavailable. Please go back and try again.") retry:nil];
    [self.view addSubview:state];
    state.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [state.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:24],
        [state.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [state.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20]
    ]];
}
@end
@implementation NMRouter
+ (UIViewController *)controllerForRoute:(NSString *)route parameters:(NSDictionary *)parameters {
    BOOL publicRoute = [@[ @"welcome", @"login", @"onboarding", @"legal" ] containsObject:route] ||
        ([route isEqual:@"accountSecurity"] && [parameters[@"mode"] isEqual:@"reset"]);
    if (!publicRoute && ![NMAPIClient hasSession])
        route = @"login";
    if ([route isEqual:@"completeProfile"]) return [NMRegistrationViewController profileCompletionController];
    if ([route isEqual:@"groupEvents"]) return [[NMGroupEventsViewController alloc]initWithGroup:[parameters[@"id"]integerValue]];
    if ([route isEqual:@"callPreview"]) return [[NMCallPreviewViewController alloc]initWithPerson:[parameters[@"id"]integerValue]];
    if ([route isEqual:@"liveRoom"]) return [[NMLiveVideoViewController alloc]initWithRoom:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"blockedUsers"]) return [[NMBlockedPeopleViewController alloc]initWithLiveHosts:NO];
    if ([route isEqual:@"blockedLive"]) return [[NMBlockedPeopleViewController alloc]initWithLiveHosts:YES];
    if ([route isEqual:@"blockedEvents"]) return NMBlockedEventsViewController.new;
    if ([route isEqual:@"blockedGroups"]) return NMBlockedGroupsViewController.new;
    if ([route isEqual:@"groupWelcome"])
        return [[NMGroupWelcomeViewController alloc]initWithGroup:[parameters[@"id"]integerValue] notification:[parameters[@"notificationId"]integerValue]];
    if ([route isEqual:@"groupAccess"])
        return [[NMGroupAccessViewController alloc]initWithGroup:[parameters[@"id"]integerValue]];
    if ([route isEqual:@"dataExport"])
        return NMDataExportViewController.new;
    if ([route isEqual:@"groupManagement"])
        return [[NMGroupManagementViewController alloc] initWithGroup:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"groupSettings"])
        return [[NMGroupSettingsViewController alloc] initWithGroup:[parameters[@"id"] integerValue] mode:parameters[@"mode"]?:@"overview"];
    if ([route isEqual:@"groupFeatures"])
        return [[NMGroupContentViewController alloc] initWithGroup:[parameters[@"id"] integerValue] kind:parameters[@"kind"]?:@"board"];
    if ([route isEqual:@"waitlist"])
        return [[NMWaitlistViewController alloc] initWithEvent:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"admissions"])
        return [[NMAdmissionViewController alloc] initWithEvent:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"calendar"])
        return [[NMCalendarViewController alloc] initWithEvent:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"accountSecurity"])
        return [[NMAccountSecurityViewController alloc] initWithMode:parameters[@"mode"] ?: @"overview"];
    if ([route isEqual:@"legal"])
        return [[NMLegalViewController alloc] initWithDocument:parameters[@"document"] ?: @"terms"];
    if ([route isEqual:@"eventContent"])
        return [[NMEventContentViewController alloc] initWithEvent:[parameters[@"id"] integerValue]
                                                            photos:[parameters[@"kind"] isEqual:@"photos"]];
    if ([route isEqual:@"composeContent"]) {
        NMContentComposerViewController *composer=[[NMContentComposerViewController alloc] initWithMode:parameters[@"mode"] ?: @"feedback" target:parameters[@"target"] ?: @"event" identifier:[parameters[@"id"] integerValue]];
        composer.initialText=NMString(parameters[@"initialText"]);composer.replyName=NMString(parameters[@"replyName"]);return composer;
    }
    if ([route isEqual:@"archive"])
        return [[NMInboxViewController alloc] initWithArchived:YES];
    if ([route isEqual:@"messages"])
        return NMInboxViewController.new;
    if ([route isEqual:@"chat"])
        return [[NMChatViewController alloc] initWithID:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"live"])
        return NMLiveViewController.new;
    if ([route isEqual:@"settingsDetail"]) return [[NMSettingsDetailViewController alloc]initWithMode:parameters[@"mode"]?:@"about"];
    if ([route isEqual:@"wallet"]) return NMCoinsViewController.new;
    if ([route isEqual:@"settings"])
        return NMSettingsViewController.new;

    if ([route isEqual:@"event"])
        return [[NMEventViewController alloc] initWithID:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"group"])
        return [[NMGroupViewController alloc] initWithID:[parameters[@"id"] integerValue]
                                                    name:parameters[@"name"] ?: @""];
    if ([route isEqual:@"create"] && ![parameters[@"id"] integerValue])
        return [[NMEventStartViewController alloc] initWithGroupName:parameters[@"group"] ?: @""];
    if ([route isEqual:@"create"])
        return [[NMCommunityEditorViewController alloc] initWithGroup:NO
                                                           identifier:[parameters[@"id"] integerValue]
                                                                 name:parameters[@"group"] ?: @""];
    if ([route isEqual:@"createGroup"])
        return [[NMCommunityEditorViewController alloc] initWithGroup:YES
                                                           identifier:[parameters[@"id"] integerValue]
                                                                 name:parameters[@"name"] ?: @""];
    if ([route isEqual:@"registration"])
        return [[NMEventRegistrationViewController alloc] initWithID:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"registered"])
        return [[NMRegisteredViewController alloc] initWithID:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"ticket"])
        return [[NMTicketViewController alloc] initWithID:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"attendees"])
        return [[NMCommunityPeopleViewController alloc] initWithID:[parameters[@"id"] integerValue] group:NO];

    if ([route isEqual:@"friends"])
        return NMFriendsViewController.new;
    if ([route isEqual:@"myFriends"])
        return [[NMConnectionsViewController alloc] initWithTab:parameters[@"tab"] ?: @"Friends"];
    if ([route isEqual:@"person"])
        return [[NMPersonViewController alloc] initWithID:[parameters[@"id"] integerValue]];
    if ([route isEqual:@"explore"])
        return parameters[@"query"]?[[NMExploreViewController alloc]initWithQuery:NMString(parameters[@"query"]) city:NMString(parameters[@"city"])]:NMExploreViewController.new;
    if ([route isEqual:@"filters"])
        return [[NMExploreFiltersViewController alloc] initWithCount:[parameters[@"count"] integerValue]];
    if ([route isEqual:@"welcome"])
        return NMWelcomeViewController.new;
    if ([route isEqual:@"login"])
        return NMLoginViewController.new;
    if ([route isEqual:@"onboarding"])
        return NMRegistrationViewController.new;
    if ([route isEqual:@"profileEdit"])
        return NMProfileEditViewController.new;
    if ([route isEqual:@"profileAccount"])
        return [[NMProfileEditorViewController alloc] initWithField:@"account"];
    if ([route isEqual:@"profileField"])
        return [[NMProfileEditorViewController alloc] initWithField:parameters[@"field"] ?: @"bio"];
    if ([route isEqual:@"profileInterestsEdit"])
        return [[NMProfileEditorViewController alloc] initWithField:@"interests"];
    if ([route isEqual:@"profilePhoto"])
        return NMProfilePhotoViewController.new;
    if ([route isEqual:@"profileGroups"])
        return [[NMProfileCollectionViewController alloc] initWithKind:@"Groups"];
    if ([route isEqual:@"profileInterests"])
        return [[NMProfileCollectionViewController alloc] initWithKind:@"Interests"];
    if ([route isEqual:@"profileRSVPs"])
        return [[NMProfileCollectionViewController alloc] initWithKind:[parameters[@"upcoming"] boolValue] ? @"Coming up" : @"RSVPs"];
    if ([route isEqual:@"home"])
        return NMHomeViewController.new;
    if ([route isEqual:@"profile"])
        return NMProfileViewController.new;
    if ([route isEqual:@"notifications"])
        return NMNotificationsViewController.new;
    return NMRouteUnavailableViewController.new;
}
+ (void)pushController:(UIViewController *)controller from:(UIViewController *)source {
    if (source.navigationController.transitionCoordinator)
        return;
    controller.hidesBottomBarWhenPushed = YES;
    [source.navigationController pushViewController:controller animated:YES];
}
+ (void)openRoute:(NSString *)route
       parameters:(NSDictionary *)parameters
             from:(UIViewController *)source
            modal:(BOOL)modal {
    if (source.presentedViewController || source.navigationController.transitionCoordinator) {
        return;
    }
    UIViewController *page = [self controllerForRoute:route parameters:parameters];
    page.hidesBottomBarWhenPushed = YES;
    if (modal) {
        if ([page isKindOfClass:NMFormViewController.class])
            [(NMFormViewController *)page setRoutePresenter:source];
        page.modalPresentationStyle = UIModalPresentationPageSheet;
        page.sheetPresentationController.detents =
            [@[ @"profileAccount", @"profilePhoto", @"registration" ] containsObject:route]
                ? @[ UISheetPresentationControllerDetent.largeDetent ]
                : @[
                      UISheetPresentationControllerDetent.mediumDetent, UISheetPresentationControllerDetent.largeDetent
                  ];
        page.sheetPresentationController.prefersGrabberVisible = YES;
        page.sheetPresentationController.preferredCornerRadius = 28;
        [source presentViewController:page animated:YES completion:nil];
    } else
        [source.navigationController pushViewController:page animated:YES];
}
+ (void)selectTab:(NSUInteger)index from:(UIViewController *)source {
    UIViewController *parent = source;
    while (parent && ![parent isKindOfClass:NMTabBarController.class])
        parent = parent.parentViewController;
    if ([parent isKindOfClass:NMTabBarController.class])
        [(NMTabBarController *)parent setSelectedIndex:index];
}
@end
