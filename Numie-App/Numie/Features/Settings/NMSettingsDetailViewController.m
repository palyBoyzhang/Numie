#import "NMLocalization.h"
#import "NMSettingsDetailViewController.h"
#import "NMSettingsViewModel.h"
#import "NMRouter.h"
#import "NMImageView.h"
#import <UserNotifications/UserNotifications.h>
@interface NMSettingsDetailViewController ()
@property(nonatomic,copy) NSString *mode;
@property(nonatomic,strong) NMSettingsViewModel *model;
@property(nonatomic) NSInteger tourStep;
@property(nonatomic) BOOL authorizing;
@end
@implementation NMSettingsDetailViewController
- (instancetype)initWithMode:(NSString *)mode {if((self=[super init]))_mode=mode;return self;}
- (void)viewDidLoad {
    [super viewDidLoad];self.model=NMSettingsViewModel.new;
    NSDictionary *titles=@{@"notifications":NML(@"Push notifications"),@"emailUpdates":NML(@"Email updates"),@"privacy":NML(@"Privacy controls"),@"help":NML(@"Help center"),@"about":NML(@"About Numie"),@"cookies":NML(@"Cookie settings"),@"tour":NML(@"Welcome to Numie")};
    [self buildFormWithTitle:titles[self.mode]?:NML(@"Settings") close:NO];self.view.accessibilityIdentifier=[@"numie.native.settings." stringByAppendingString:self.mode];
    __weak typeof(self) w=self;self.model.onChange=^{[w render];};[self render];
}
- (void)paragraph:(NSString *)title text:(NSString *)text {
    [self.form addArrangedSubview:NMLabel(title,17,UIFontWeightSemibold)];UILabel *body=NMLabel(text,14,UIFontWeightRegular);body.textColor=NMColor(0x8c7e78);[self.form addArrangedSubview:body];
}
- (void)route:(NSString *)route title:(NSString *)title parameters:(NSDictionary *)parameters {
    __weak typeof(self) w=self;[self.form addArrangedSubview:[NMButton button:title symbol:nil action:^{[NMRouter openRoute:route parameters:parameters from:w modal:NO];}]];
}
- (void)toggle:(NSString *)key title:(NSString *)title fallback:(BOOL)fallback {
    UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,12);row.alignment=UIStackViewAlignmentCenter;
    [row addArrangedSubview:NMLabel(title,14,UIFontWeightRegular)];UISwitch *control=UISwitch.new;control.onTintColor=NMAccent();control.accessibilityLabel=title;control.accessibilityIdentifier=key;control.on=self.model.settings[key]?[self.model.settings[key]boolValue]:fallback;control.enabled=![self.model isSavingPreference:key]&&!self.authorizing;
    [control setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [control addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];[row addArrangedSubview:control];[row.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;
    if([self.mode isEqual:@"emailUpdates"]&&![key isEqual:@"emailUpdates"]&&self.model.settings[@"emailUpdates"]&&![self.model.settings[@"emailUpdates"]boolValue])control.enabled=NO;
    if([self.mode isEqual:@"notifications"]||[self.mode isEqual:@"emailUpdates"]){
        if([self.mode isEqual:@"notifications"]&&![key isEqual:@"notifications"]&&self.model.settings[@"notifications"]&&![self.model.settings[@"notifications"]boolValue])control.enabled=NO;
        control.onTintColor=NMColor(0x34c759);UIView *box=UIView.new;box.layer.cornerRadius=22;box.layer.borderColor=NMColor(0xeeeeee).CGColor;box.layer.borderWidth=1;[box addSubview:row];NMPin(row,box,UIEdgeInsetsMake(14,16,14,16));[self.form addArrangedSubview:box];
    }else [self.form addArrangedSubview:row];
}
- (void)toggleChanged:(UISwitch *)control {
    NSString *key=control.accessibilityIdentifier;
    if([key isEqual:@"notifications"]&&control.on){
        self.authorizing=YES;[self render];__weak typeof(self) w=self;
        [UNUserNotificationCenter.currentNotificationCenter requestAuthorizationWithOptions:UNAuthorizationOptionAlert|UNAuthorizationOptionSound|UNAuthorizationOptionBadge completionHandler:^(BOOL granted,NSError *error){dispatch_async(dispatch_get_main_queue(),^{w.authorizing=NO;if(granted)[w.model setPreference:key value:YES];else{[w render];[NMToast show:NML(@"Notifications are disabled in iOS Settings.") inViewController:w];}});}];
    }else [self.model setPreference:key value:control.on];
}
- (BOOL)hasUnsavedChanges {return self.model.working||self.authorizing;}
- (void)render {
    for(UIView *v in self.form.arrangedSubviews)[v removeFromSuperview];
    for(UIView *v in self.footer.arrangedSubviews)[v removeFromSuperview];
    __weak typeof(self) w=self;
    if([self.mode isEqual:@"notifications"]){
        [self toggle:@"notifications" title:NML(@"Push notifications") fallback:YES];
        [self toggle:@"eventReminders" title:NML(@"Event reminders") fallback:YES];
        [self toggle:@"newEventAnnouncements" title:NML(@"New event announcements") fallback:YES];
        [self toggle:@"messages" title:NML(@"Messages") fallback:YES];
        [self toggle:@"friendRequests" title:NML(@"Friend requests") fallback:YES];
        [self toggle:@"photosComments" title:NML(@"Photos and comments") fallback:YES];
        [self.form addArrangedSubview:[NMButton button:NML(@"Open iOS Settings") symbol:@"gearshape" action:^{[UIApplication.sharedApplication openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil];}]];
    }else if([self.mode isEqual:@"emailUpdates"]){
        [self toggle:@"emailUpdates" title:NML(@"Email updates") fallback:YES];
        UILabel *detail=NMLabel(NML(@"Manage all email updates from Numie. You can still customize specific notification types below."),13,UIFontWeightRegular);detail.textColor=NMColor(0x999999);[self.form addArrangedSubview:detail];
        [self.form setCustomSpacing:28 afterView:detail];
        [self toggle:@"emailMessages" title:NML(@"Messages and replies") fallback:NO];
        [self toggle:@"emailComments" title:NML(@"Comments") fallback:NO];
        [self toggle:@"emailPhotos" title:NML(@"Photos you are tagged in") fallback:NO];
        [self toggle:@"emailProductNews" title:NML(@"Product news and suggestions") fallback:NO];
    }else if([self.mode isEqual:@"privacy"]){
        [self paragraph:NML(@"Make yourself comfortable") text:NML(@"Choose what others can see and how they can connect with you.")];
        [self toggle:@"privateProfile" title:NML(@"Private profile") fallback:NO];[self toggle:@"allowFriendRequests" title:NML(@"Allow friend requests") fallback:YES];[self toggle:@"showGroupsOnProfile" title:NML(@"Show groups on profile") fallback:NO];[self toggle:@"showInterestsOnProfile" title:NML(@"Show interests on profile") fallback:YES];
        [self route:@"blockedUsers" title:NML(@"Blocked users") parameters:@{}];[self route:@"blockedLive" title:NML(@"Blocked Live hosts") parameters:@{}];
        [self route:@"blockedGroups" title:NML(@"Blocked groups") parameters:@{}];[self route:@"blockedEvents" title:NML(@"Blocked events") parameters:@{}];
    }else if([self.mode isEqual:@"help"]){
        [self paragraph:NML(@"Find your next good plan") text:NML(@"Browse Explore to find events or groups that match your interests. Open an event to see its time, location and organizer before choosing Attend.")];
        [self paragraph:NML(@"Friends and messages") text:NML(@"Accept a friend request to unlock private messaging. Messages load when you open the conversation or send a message.")];
        [self paragraph:NML(@"Coins and payments") text:NML(@"Open Numie coins to view your balance and available coin packs. Payment is handled by the App Store. If coins are pending after payment, reopen that page to retry delivery. Do not purchase again while delivery is pending.")];
        [self paragraph:NML(@"Safety and account help") text:NML(@"Use the more menu on a profile, event, group or Live room to report content or block it. Account security includes password changes and account deletion.")];
        [self route:@"composeContent" title:NML(@"Send us feedback") parameters:@{@"mode":@"feedback"}];[self contact];
    }else if([self.mode isEqual:@"cookies"]){
        [self paragraph:NML(@"Your storage choices") text:NML(@"Numie uses native app storage for essential account access, preferences and cached images. This app does not use browser cookies, advertising cookies or optional analytics cookies.")];
        [self paragraph:NML(@"Essential storage") text:NML(@"Secure sign-in information is required to keep your account accessible. Logging out removes this device's session. Clearing image caches does not delete your account, photos or messages.")];
        [self.form addArrangedSubview:[NMButton button:NML(@"Clear cached images") symbol:@"trash" action:^{[NMImageView clearCache];[NMToast show:NML(@"Image cache cleared.") inViewController:w];}]];
        [self route:@"legal" title:NML(@"Privacy Policy") parameters:@{@"document":@"privacy"}];
    }else if([self.mode isEqual:@"tour"]){
        NSArray *titles=@[NML(@"Good plans. Great company."),NML(@"Find your kind of people"),NML(@"Make every plan a good one")];
        NSArray *texts=@[NML(@"Discover activities, communities and shared interests around you."),NML(@"Explore profiles, send a friend request and start a conversation when you connect."),NML(@"Check event details before attending. Be respectful, protect your privacy and report anything that feels unsafe.")];
        NMImageView *image=NMImageView.new;[image loadPath:[NSString stringWithFormat:@"numie/cover-%02ld.webp",(long)self.tourStep+1]];image.layer.cornerRadius=24;[image.heightAnchor constraintEqualToAnchor:image.widthAnchor multiplier:.7].active=YES;[self.form addArrangedSubview:image];
        [self paragraph:titles[self.tourStep] text:texts[self.tourStep]];[self.form addArrangedSubview:NMLabel([NSString stringWithFormat:NML(@"%ld of 3"),(long)self.tourStep+1],12,UIFontWeightRegular)];
        NMButton *next=[NMButton button:self.tourStep==2?NML(@"Done"):NML(@"Next") symbol:nil action:^{if(w.tourStep==2)[w requestBack];else{w.tourStep++;[UIView transitionWithView:w.view duration:.25 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{[w render];} completion:nil];}}];next.gradient=YES;[self.footer addArrangedSubview:next];
    }else{
        [self paragraph:@"Numie" text:NML(@"Good plans. Great company. Connect through shared interests, groups and activities.")];
        [self route:@"legal" title:NML(@"Terms of Service") parameters:@{@"document":@"terms"}];[self route:@"legal" title:NML(@"Privacy Policy") parameters:@{@"document":@"privacy"}];[self contact];
    }
    if(self.model.error)[self.form addArrangedSubview:NMLabel(self.model.error.localizedDescription,13,UIFontWeightRegular)];
}
- (void)contact {
    __weak typeof(self) w=self;[self.form addArrangedSubview:[NMButton button:@"numieSupport@gmail.com" symbol:@"envelope" action:^{[UIApplication.sharedApplication openURL:[NSURL URLWithString:@"mailto:numieSupport@gmail.com"] options:@{} completionHandler:^(BOOL success){if(!success)dispatch_async(dispatch_get_main_queue(),^{[NMToast show:NML(@"Email us at numieSupport@gmail.com.") inViewController:w];});}];}]];
}
@end
