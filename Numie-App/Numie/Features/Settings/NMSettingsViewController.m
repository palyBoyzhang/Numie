#import "NMLocalization.h"
#import "NMLanguagePicker.h"
#import "NMSettingsViewController.h"
#import "NMAppCoordinator.h"
#import "NMActionSheet.h"
#import "NMImageView.h"
#import "NMRouter.h"
#import "NMSettingsViewModel.h"
#import <EventKit/EventKit.h>
#import <StoreKit/StoreKit.h>
@interface NMSettingsCoinButton : NMButton
@property(nonatomic,strong) CAGradientLayer *cardGradient;
@end
@implementation NMSettingsCoinButton
- (void)layoutSubviews {
    [super layoutSubviews];if(!self.cardGradient){self.cardGradient=CAGradientLayer.layer;self.cardGradient.colors=@[(id)NMColor(0xfff1e5).CGColor,(id)NMColor(0xfff0f7).CGColor];self.cardGradient.startPoint=CGPointMake(0,0);self.cardGradient.endPoint=CGPointMake(1,1);self.cardGradient.zPosition=-1;[self.layer insertSublayer:self.cardGradient atIndex:0];}
    [CATransaction begin];[CATransaction setDisableActions:YES];self.cardGradient.frame=self.bounds;[CATransaction commit];
}
@end
@interface NMSettingsViewController ()
@property(nonatomic,strong) NMSettingsViewModel *model;
@property(nonatomic,strong) UILabel *balanceLabel,*errorLabel,*notificationValue,*emailValue;
@property(nonatomic,strong) UIStackView *settingGroup;
@property(nonatomic,strong) UISwitch *calendar;
@property(nonatomic,strong) EKEventStore *eventStore;
@property(nonatomic) BOOL authorizing;
@end
@implementation NMSettingsViewController
- (void)viewDidLoad {
    [super viewDidLoad];self.view.accessibilityIdentifier=@"numie.native.settings";
    [self buildFormWithTitle:NML(@"Settings") close:NO];self.form.spacing=20;
    self.model=NMSettingsViewModel.new;__weak typeof(self) w=self;
    NMButton *wallet=[NMSettingsCoinButton button:@"" symbol:nil action:^{[NMRouter openRoute:@"wallet" parameters:@{} from:w modal:NO];}];
    wallet.accessibilityLabel=NML(@"Numie coins");wallet.backgroundColor=UIColor.clearColor;wallet.layer.cornerRadius=14;wallet.layer.borderWidth=1;wallet.layer.borderColor=NMColor(0xf2dfd5).CGColor;
    UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,10);row.alignment=UIStackViewAlignmentCenter;row.userInteractionEnabled=NO;
    NMImageView *coin=NMImageView.new;coin.backgroundColor=UIColor.clearColor;[coin loadPath:@"numie/coin-star.png"];[coin.widthAnchor constraintEqualToConstant:26].active=YES;[coin.heightAnchor constraintEqualToConstant:26].active=YES;[row addArrangedSubview:coin];
    UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,3);UILabel *title=NMLabel(NML(@"Numie coins"),14,UIFontWeightSemibold);title.textColor=NMAccent();[copy addArrangedSubview:title];
    self.balanceLabel=NMLabel(@"",11,UIFontWeightRegular);self.balanceLabel.textColor=NMColor(0x9b8580);self.balanceLabel.accessibilityIdentifier=@"numie.wallet.balance";[copy addArrangedSubview:self.balanceLabel];[row addArrangedSubview:copy];UILabel *chevron=NMLabel(@"›",22,UIFontWeightRegular);chevron.textColor=NMAccent();[chevron.widthAnchor constraintEqualToConstant:10].active=YES;[row addArrangedSubview:chevron];[wallet addSubview:row];NMPin(row,wallet,UIEdgeInsetsMake(12,14,12,14));[self.form addArrangedSubview:wallet];
    [self section:NML(@"Preferences")];
    UILabel *languageValue = [self item:NML(@"App language") icon:@"globe" action:^{[w chooseLanguage];}];
    languageValue.text = @{@"es":@"Español", @"en":@"English", @"zh-Hans":@"简体中文"}[NMAppLanguage()];
    self.notificationValue=[self item:NML(@"Push notifications") icon:@"bell" action:^{[w detail:@"notifications"];}];
    self.emailValue=[self item:NML(@"Email updates") icon:@"envelope" action:^{[w detail:@"emailUpdates"];}];
    [self separator];
    UIStackView *calendarRow=NMStack(UILayoutConstraintAxisHorizontal,10);calendarRow.alignment=UIStackViewAlignmentCenter;
    [calendarRow addArrangedSubview:[self icon:@"calendar"]];UILabel *calendarTitle=NMLabel(NML(@"Connect to calendar"),13,UIFontWeightRegular);calendarTitle.textColor=NMAccent();[calendarRow addArrangedSubview:calendarTitle];
    self.calendar=UISwitch.new;self.calendar.onTintColor=NMAccent();self.calendar.accessibilityLabel=NML(@"Connect to calendar");[self.calendar addTarget:self action:@selector(calendarChanged:) forControlEvents:UIControlEventValueChanged];[calendarRow addArrangedSubview:self.calendar];[calendarRow.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;[self.settingGroup addArrangedSubview:calendarRow];
    [self section:NML(@"Support & feedback")];
    [self item:NML(@"Help center") icon:@"info.circle" action:^{[w detail:@"help"];}];
    [self item:NML(@"Send us feedback") icon:@"bubble.left" action:^{[w route:@"composeContent" parameters:@{@"mode":@"feedback"}];}];
    [self item:NML(@"Rate Numie app") icon:@"star" action:^{if(w.view.window.windowScene)[SKStoreReviewController requestReviewInScene:w.view.window.windowScene];}];
    [self section:NML(@"Security & privacy")];
    [self item:NML(@"About Numie") icon:@"info.circle" action:^{[w detail:@"about"];}];
    [self item:NML(@"Cookie settings") icon:@"hand.raised" action:^{[w detail:@"cookies"];}];
    [self beginGroup];[self item:NML(@"Log out") icon:nil action:^{[w logout];}];
    [self beginGroup];[self item:NML(@"Submit GDPR request") icon:nil action:^{[w route:@"dataExport" parameters:@{}];}];[self item:NML(@"Delete account") icon:nil action:^{[w route:@"accountSecurity" parameters:@{@"mode":@"delete"}];}];
    [self section:NML(@"Account controls")];
    [self item:NML(@"Account security") icon:@"lock.shield" action:^{[w route:@"accountSecurity" parameters:@{@"mode":@"overview"}];}];
    [self item:NML(@"Privacy controls") icon:@"person.badge.shield.checkmark" action:^{[w detail:@"privacy"];}];
    [self item:NML(@"Calendar plans") icon:@"calendar" action:^{[w route:@"calendar" parameters:@{}];}];
    self.errorLabel=NMLabel(@"",13,UIFontWeightRegular);self.errorLabel.textColor=NMAccent();self.errorLabel.accessibilityIdentifier=@"numie.settings.error";[self.form addArrangedSubview:self.errorLabel];
    NSString *version=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]?:@"1.0",*build=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"]?:@"1";
    UILabel *footer=NMLabel([NSString stringWithFormat:@"Numie v.%@ (%@)\n©2026 Numie",version,build],11,UIFontWeightRegular);footer.textColor=NMColor(0xa9a09a);footer.textAlignment=NSTextAlignmentCenter;[self.form addArrangedSubview:footer];
    NMButton *replay=[NMButton button:NML(@"Replay onboarding") symbol:nil action:^{[w detail:@"tour"];}];replay.backgroundColor=UIColor.clearColor;replay.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;[self.form addArrangedSubview:replay];
    self.model.onChange=^{[w render];};[self render];[self.model refresh];
}
- (void)viewWillAppear:(BOOL)animated {[super viewWillAppear:animated];[self render];}
- (void)chooseLanguage {
    if (self.model.working || self.authorizing) return;
    NMPresentLanguagePicker(self);
}
- (void)detail:(NSString *)mode {[self route:@"settingsDetail" parameters:@{@"mode":mode}];}
- (void)route:(NSString *)route parameters:(NSDictionary *)parameters {if(self.model.working||self.authorizing)return;[NMRouter openRoute:route parameters:parameters from:self modal:NO];}
- (void)section:(NSString *)title {UILabel *label=NMLabel(title,12,UIFontWeightRegular);label.textColor=NMColor(0x6e6660);[self.form addArrangedSubview:label];[self.form setCustomSpacing:10 afterView:label];[self beginGroup];}
- (void)beginGroup {
    UIView *box=UIView.new;box.layer.cornerRadius=17;box.layer.borderColor=NMColor(0xeee6e1).CGColor;box.layer.borderWidth=1;
    self.settingGroup=NMStack(UILayoutConstraintAxisVertical,0);[box addSubview:self.settingGroup];NMPin(self.settingGroup,box,UIEdgeInsetsMake(0,12,0,12));[self.form addArrangedSubview:box];
}
- (UIView *)icon:(NSString *)symbol {UIImageView *v=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:symbol]];v.tintColor=NMColor(0x8a8987);v.contentMode=UIViewContentModeScaleAspectFit;[v.widthAnchor constraintEqualToConstant:16].active=YES;[v.heightAnchor constraintEqualToConstant:16].active=YES;return v;}
- (void)separator {if(!self.settingGroup.arrangedSubviews.count)return;UIView *line=UIView.new;line.backgroundColor=NMColor(0xf1ece8);[line.heightAnchor constraintEqualToConstant:.5].active=YES;[self.settingGroup addArrangedSubview:line];}
- (UILabel *)item:(NSString *)title icon:(NSString *)symbol action:(void (^)(void))action {
    [self separator];NMButton *button=[NMButton button:@"" symbol:nil action:action];button.accessibilityLabel=title;button.backgroundColor=UIColor.clearColor;button.layer.cornerRadius=0;button.clipsToBounds=NO;
    UIStackView *content=NMStack(UILayoutConstraintAxisHorizontal,10);content.alignment=UIStackViewAlignmentCenter;content.userInteractionEnabled=NO;if(symbol)[content addArrangedSubview:[self icon:symbol]];
    UILabel *text=NMLabel(title,13,UIFontWeightRegular);text.textColor=NMAccent();[content addArrangedSubview:text];UILabel *value=NMLabel(@"",11,UIFontWeightRegular);value.textColor=NMColor(0x9d948e);[value setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[content addArrangedSubview:value];
    UILabel *arrow=NMLabel(@"›",20,UIFontWeightRegular);arrow.textColor=NMAccent();[arrow.widthAnchor constraintEqualToConstant:10].active=YES;[content addArrangedSubview:arrow];[button addSubview:content];NMPin(content,button,UIEdgeInsetsMake(10,0,10,0));[button.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;[self.settingGroup addArrangedSubview:button];return value;
}
- (void)render {
    self.balanceLabel.text=[NSString stringWithFormat:NML(@"%ld coins available"),(long)self.model.balance];self.errorLabel.text=self.model.error.localizedDescription?:@"";self.errorLabel.hidden=!self.model.error;
    self.notificationValue.text=(!self.model.settings[@"notifications"]||[self.model.settings[@"notifications"]boolValue])?NML(@"On"):NML(@"Off");self.emailValue.text=(!self.model.settings[@"emailUpdates"]||[self.model.settings[@"emailUpdates"]boolValue])?NML(@"On"):NML(@"Off");
    EKAuthorizationStatus status=[EKEventStore authorizationStatusForEntityType:EKEntityTypeEvent];BOOL granted=status==EKAuthorizationStatusAuthorized;if(@available(iOS 17.0,*))granted|=status==EKAuthorizationStatusWriteOnly;
    self.calendar.on=granted&&[self.model.settings[@"calendarConnected"]boolValue];self.calendar.enabled=!self.model.working&&!self.authorizing;
}
- (void)calendarChanged:(UISwitch *)control {
    if(!control.on){[self.model setPreference:@"calendarConnected" value:NO];return;}
    self.authorizing=YES;self.calendar.enabled=NO;self.eventStore=EKEventStore.new;__weak typeof(self) w=self;
    void (^done)(BOOL,NSError *)=^(BOOL granted,NSError *error){dispatch_async(dispatch_get_main_queue(),^{w.authorizing=NO;if(granted)[w.model setPreference:@"calendarConnected" value:YES];else{[w render];[NMActionSheet presentFrom:w title:NML(@"Calendar access") subtitle:NML(@"Allow calendar access in iOS Settings to add your plans.") actions:@[[NMActionSheetAction action:NML(@"Open iOS Settings") detail:NML(@"Manage Numie's calendar permission.") symbol:@"gearshape" handler:^{[UIApplication.sharedApplication openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil];}]] identifier:@"numie.settings.calendarPermission"];}});};
    if(@available(iOS 17.0,*))[self.eventStore requestWriteOnlyAccessToEventsWithCompletion:done];else [self.eventStore requestAccessToEntityType:EKEntityTypeEvent completion:done];
}
- (BOOL)hasUnsavedChanges {return self.model.working||self.authorizing;}
- (void)requestBack {if(![self hasUnsavedChanges])[super requestBack];}
- (void)logout {
    if(self.model.working)return;__weak typeof(self) w=self;
    [NMActionSheet presentFrom:self title:NML(@"Log out?") subtitle:NML(@"You can log back in at any time.") actions:@[[NMActionSheetAction action:NML(@"Log out") detail:NML(@"End this device's session.") symbol:@"rectangle.portrait.and.arrow.right" handler:^{UIWindow *window=w.view.window;[w.model logout:^(NSError *error){if(!error)[NSNotificationCenter.defaultCenter postNotificationName:NMRootFlowRequested object:window userInfo:@{@"main":@NO}];}];}]] identifier:@"numie.settings.logout"];
}
@end
