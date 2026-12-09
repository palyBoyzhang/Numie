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
    NSDictionary *titles=@{@"notifications":@"Push notifications",@"emailUpdates":@"Email updates",@"privacy":@"Privacy controls",@"help":@"Help center",@"about":@"About Numie",@"cookies":@"Cookie settings",@"tour":@"Welcome to Numie"};
    [self buildFormWithTitle:titles[self.mode]?:@"Settings" close:NO];self.view.accessibilityIdentifier=[@"numie.native.settings." stringByAppendingString:self.mode];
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
    [row addArrangedSubview:NMLabel(title,14,UIFontWeightRegular)];UISwitch *control=UISwitch.new;control.onTintColor=NMAccent();control.accessibilityLabel=title;control.accessibilityIdentifier=key;control.on=self.model.settings[key]?[self.model.settings[key]boolValue]:fallback;control.enabled=!self.model.working&&!self.authorizing;
    [control addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];[row addArrangedSubview:control];[row.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;[self.form addArrangedSubview:row];
}
- (void)toggleChanged:(UISwitch *)control {
    NSString *key=control.accessibilityIdentifier;
    if([key isEqual:@"notifications"]&&control.on){
        self.authorizing=YES;[self render];__weak typeof(self) w=self;
        [UNUserNotificationCenter.currentNotificationCenter requestAuthorizationWithOptions:UNAuthorizationOptionAlert|UNAuthorizationOptionSound|UNAuthorizationOptionBadge completionHandler:^(BOOL granted,NSError *error){dispatch_async(dispatch_get_main_queue(),^{w.authorizing=NO;if(granted)[w.model setPreference:key value:YES];else{[w render];[NMToast show:@"Notifications are disabled in iOS Settings." inViewController:w];}});}];
    }else [self.model setPreference:key value:control.on];
}
- (BOOL)hasUnsavedChanges {return self.model.working||self.authorizing;}
- (void)render {
    for(UIView *v in self.form.arrangedSubviews)[v removeFromSuperview];
    for(UIView *v in self.footer.arrangedSubviews)[v removeFromSuperview];
    __weak typeof(self) w=self;
    if([self.mode isEqual:@"notifications"]){
        [self paragraph:@"Stay in the loop" text:@"Choose whether Numie can send you updates about your plans, groups and friend requests. Device permission and notification delivery must also be enabled in iOS Settings."];
        [self toggle:@"notifications" title:@"Push notifications" fallback:YES];
        [self.form addArrangedSubview:[NMButton button:@"Open iOS Settings" symbol:@"gearshape" action:^{[UIApplication.sharedApplication openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil];}]];
    }else if([self.mode isEqual:@"emailUpdates"]){
        [self paragraph:@"News from Numie" text:@"Manage your preference for activity and community updates by email. Essential account and security messages are separate from this preference."];
        [self toggle:@"emailUpdates" title:@"Email updates" fallback:YES];
    }else if([self.mode isEqual:@"privacy"]){
        [self paragraph:@"Make yourself comfortable" text:@"Choose what others can see and how they can connect with you."];
        [self toggle:@"privateProfile" title:@"Private profile" fallback:NO];[self toggle:@"allowFriendRequests" title:@"Allow friend requests" fallback:YES];[self toggle:@"showGroupsOnProfile" title:@"Show groups on profile" fallback:NO];[self toggle:@"showInterestsOnProfile" title:@"Show interests on profile" fallback:YES];
        [self route:@"blockedGroups" title:@"Blocked groups" parameters:@{}];[self route:@"blockedEvents" title:@"Blocked events" parameters:@{}];
    }else if([self.mode isEqual:@"help"]){
        [self paragraph:@"Find your next good plan" text:@"Browse Explore to find events or groups that match your interests. Open an event to see its time, location and organizer before choosing Attend."];
        [self paragraph:@"Friends and messages" text:@"Accept a friend request to unlock private messaging. Messages load when you open the conversation or send a message."];
        [self paragraph:@"Coins and payments" text:@"Open Numie coins to view your balance and available coin packs. Payment is handled by the App Store. If coins are pending after payment, reopen that page to retry delivery. Do not purchase again while delivery is pending."];
        [self paragraph:@"Safety and account help" text:@"Use the more menu on a profile, event, group or Live room to report content or block it. Account security includes password changes and account deletion."];
        [self route:@"composeContent" title:@"Send us feedback" parameters:@{@"mode":@"feedback"}];[self contact];
    }else if([self.mode isEqual:@"cookies"]){
        [self paragraph:@"Your storage choices" text:@"Numie uses native app storage for essential account access, preferences and cached images. This app does not use browser cookies, advertising cookies or optional analytics cookies."];
        [self paragraph:@"Essential storage" text:@"Secure sign-in information is required to keep your account accessible. Logging out removes this device's session. Clearing image caches does not delete your account, photos or messages."];
        [self.form addArrangedSubview:[NMButton button:@"Clear cached images" symbol:@"trash" action:^{[NMImageView clearCache];[NMToast show:@"Image cache cleared." inViewController:w];}]];
        [self route:@"legal" title:@"Privacy Policy" parameters:@{@"document":@"privacy"}];
    }else if([self.mode isEqual:@"tour"]){
        NSArray *titles=@[@"Good plans. Great company.",@"Find your kind of people",@"Make every plan a good one"];
        NSArray *texts=@[@"Discover activities, communities and shared interests around you.",@"Explore profiles, send a friend request and start a conversation when you connect.",@"Check event details before attending. Be respectful, protect your privacy and report anything that feels unsafe."];
        NMImageView *image=NMImageView.new;[image loadPath:[NSString stringWithFormat:@"numie/cover-%02ld.webp",(long)self.tourStep+1]];image.layer.cornerRadius=24;[image.heightAnchor constraintEqualToAnchor:image.widthAnchor multiplier:.7].active=YES;[self.form addArrangedSubview:image];
        [self paragraph:titles[self.tourStep] text:texts[self.tourStep]];[self.form addArrangedSubview:NMLabel([NSString stringWithFormat:@"%ld of 3",(long)self.tourStep+1],12,UIFontWeightRegular)];
        NMButton *next=[NMButton button:self.tourStep==2?@"Done":@"Next" symbol:nil action:^{if(w.tourStep==2)[w requestBack];else{w.tourStep++;[UIView transitionWithView:w.view duration:.25 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{[w render];} completion:nil];}}];next.gradient=YES;[self.footer addArrangedSubview:next];
    }else{
        [self paragraph:@"Numie" text:@"Good plans. Great company. Connect through shared interests, groups and activities."];
        [self route:@"legal" title:@"Terms of Service" parameters:@{@"document":@"terms"}];[self route:@"legal" title:@"Privacy Policy" parameters:@{@"document":@"privacy"}];[self contact];
    }
    if(self.model.error)[self.form addArrangedSubview:NMLabel(self.model.error.localizedDescription,13,UIFontWeightRegular)];
}
- (void)contact {
    __weak typeof(self) w=self;[self.form addArrangedSubview:[NMButton button:@"numieSupport@gmail.com" symbol:@"envelope" action:^{[UIApplication.sharedApplication openURL:[NSURL URLWithString:@"mailto:numieSupport@gmail.com"] options:@{} completionHandler:^(BOOL success){if(!success)dispatch_async(dispatch_get_main_queue(),^{[NMToast show:@"Email us at numieSupport@gmail.com." inViewController:w];});}];}]];
}
@end
