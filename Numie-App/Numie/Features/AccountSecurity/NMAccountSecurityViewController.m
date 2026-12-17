#import "NMLocalization.h"
#import "NMAccountSecurityViewController.h"
#import "NMAccountSecurityViewModel.h"
#import "NMAppCoordinator.h"
#import "NMFormField.h"
#import "NMRouter.h"
@interface NMAccountSecurityViewController ()
@property(nonatomic, strong) NMAccountSecurityViewModel *model;
@property(nonatomic, strong) NSMutableDictionary<NSString *, NMFormField *> *fields;
@property(nonatomic, strong) UILabel *statusLabel, *failure, *success;
@property(nonatomic, strong) NMButton *requestButton, *submitButton, *verifyButton, *changeButton, *supportButton;
@property(nonatomic, strong) NSTimer *countdown;
@property(nonatomic, strong) NMPageStateView *loadingState;
@end
@implementation NMAccountSecurityViewController
- (instancetype)initWithMode:(NSString *)mode {
    if ((self = [super init]))
        _model = [[NMAccountSecurityViewModel alloc] initWithMode:mode];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    NSString *mode = self.model.mode;
    self.view.accessibilityIdentifier = [@"numie.native.security." stringByAppendingString:mode];
    NSDictionary *titles = @{
        @"overview" : NML(@"Account security"),
        @"reset" : NML(@"Reset password"),
        @"verify" : NML(@"Verify email"),
        @"change" : NML(@"Change password"),
        @"delete" : NML(@"Delete account")
    };
    [self buildFormWithTitle:titles[mode] close:NO];
    self.scroll.delaysContentTouches = NO;
    self.fields = NSMutableDictionary.new;
    __weak typeof(self) w = self;
    self.model.onChange = ^{
        [w updateControls];
    };
    self.loadingState = NMPageStateView.new;
    self.loadingState.hidden = YES;
    [self.form addArrangedSubview:self.loadingState];
    self.statusLabel = NMLabel(@"", 15, UIFontWeightSemibold);
    [self.form addArrangedSubview:self.statusLabel];
    self.supportButton=[NMButton button:NML(@"Contact support") symbol:@"envelope" action:^{[UIApplication.sharedApplication openURL:[NSURL URLWithString:@"mailto:numieSupport@gmail.com"] options:@{} completionHandler:nil];}];self.supportButton.hidden=YES;[self.form addArrangedSubview:self.supportButton];
    if ([mode isEqual:@"overview"]) {
        for (NSArray *pair in @[
                 @[ @"verify", NML(@"Verify email") ], @[ @"change", NML(@"Change password") ], @[ @"delete", NML(@"Delete account") ]
             ]) {
            NMButton *b = [NMButton button:pair[1]
                                    symbol:nil
                                    action:^{
                                        [NMRouter openRoute:@"accountSecurity"
                                                 parameters:@{@"mode" : pair[0]}
                                                       from:w
                                                      modal:NO];
                                    }];
            [self.form addArrangedSubview:b];
            if ([pair[0] isEqual:@"verify"])self.verifyButton = b;
            if ([pair[0] isEqual:@"change"])self.changeButton = b;
        }
    [self.form addArrangedSubview:[NMButton button:NML(@"Download your data") symbol:@"arrow.down.doc" action:^{[NMRouter openRoute:@"dataExport" parameters:@{} from:w modal:NO];}]];
    } else {
        if ([mode isEqual:@"delete"])
            [self.form
                addArrangedSubview:NMLabel(
                                       NML(@"This permanently removes your profile, private conversations and memberships. Your groups and upcoming events will be closed. Remaining coins will no longer be usable. Transaction records are retained for reconciliation."),
                                       14, UIFontWeightRegular)];
        if ([mode isEqual:@"reset"])
            [self field:@"email" label:NML(@"Email") secret:NO];
        if ([@[ @"change", @"delete" ] containsObject:mode])
            [self field:@"currentPassword" label:NML(@"Current password") secret:YES];
        if (![mode isEqual:@"change"]) {
            self.requestButton = [NMButton button:NML(@"Get verification code")
                                           symbol:@"envelope"
                                           action:^{
                                               [w.view endEditing:YES];
                                               [w.model requestCode];
                                           }];
            [self.form addArrangedSubview:self.requestButton];
            [self field:@"code" label:NML(@"Verification code") secret:NO];
        }
        if ([@[ @"change", @"reset" ] containsObject:mode]) {
            [self field:@"newPassword" label:NML(@"New password") secret:YES];
            [self field:@"confirmPassword" label:NML(@"Confirm password") secret:YES];
            [self.form addArrangedSubview:NMLabel(NML(@"Use 8–128 characters. Choose a password you do not use elsewhere."),
                                                  12, UIFontWeightRegular)];
        }
        NSString *title = [mode isEqual:@"verify"]   ? NML(@"Verify email")
                          : [mode isEqual:@"change"] ? NML(@"Update password")
                          : [mode isEqual:@"delete"] ? NML(@"Delete account")
                                                     : NML(@"Reset password");
        self.submitButton = [NMButton button:title
                                      symbol:nil
                                      action:^{
                                          [w submit];
                                      }];
        self.submitButton.accessibilityLabel = title;
        self.submitButton.gradient = YES;
        [self.footer addArrangedSubview:self.submitButton];
    }
    self.failure = NMLabel(@"", 13, UIFontWeightRegular);
    self.failure.textColor = NMAccent();
    self.failure.accessibilityIdentifier = @"numie.security.error";
    [self.form addArrangedSubview:self.failure];
    self.success = NMLabel(NML(@"Password updated. Log in with your new password."), 17, UIFontWeightSemibold);
    self.success.hidden = YES;
    [self.form addArrangedSubview:self.success];
    [self updateControls];
}
- (void)field:(NSString *)key label:(NSString *)label secret:(BOOL)secret {
    NMFormField *field = [[NMFormField alloc] initWithLabel:label placeholder:label password:secret];
    self.fields[key] = field;
    if ([key isEqual:@"email"]) {
        field.input.keyboardType = UIKeyboardTypeEmailAddress;
        field.input.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.input.autocorrectionType = UITextAutocorrectionTypeNo;
    }
    if ([key isEqual:@"code"]) {
        field.input.keyboardType = UIKeyboardTypeNumberPad;
        field.input.textContentType = UITextContentTypeOneTimeCode;
    }
    if ([key containsString:NML(@"Password")] && ![key isEqual:@"currentPassword"])
        field.input.textContentType = UITextContentTypeNewPassword;
    __weak typeof(self) w = self;
    field.onChange = ^(NSString *value) {
        [w.model change:key value:value];
    };
    [self.form addArrangedSubview:field];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.model refresh];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    __weak typeof(self) w = self;
    self.countdown = [NSTimer scheduledTimerWithTimeInterval:1
                                                     repeats:YES
                                                       block:^(NSTimer *t) {
                                                           [w updateControls];
                                                       }];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.countdown invalidate];
    self.countdown = nil;
}
- (void)dealloc {
    [_countdown invalidate];
}
- (BOOL)hasUnsavedChanges {
    return self.model.working || self.model.dirty;
}
- (void)requestBack {
    if (self.model.working) {
        [NMToast show:NML(@"Please wait for the request to finish.") inViewController:self];
        return;
    }
    [super requestBack];
}
- (void)updateControls {
    if (!self.isViewLoaded)
        return;
    self.submitting=self.model.working;
    BOOL waiting=self.model.loading||!self.model.ready;
    for(UIView *part in self.form.arrangedSubviews)if(part!=self.loadingState){part.hidden=waiting;if([part isKindOfClass:UIControl.class])((UIControl *)part).enabled=!waiting&&!self.model.working;}
    self.submitButton.hidden=waiting;
    if(waiting){
        self.submitButton.enabled=NO;
        self.loadingState.hidden=NO;
        if(self.model.loading||!self.model.error)[self.loadingState showLoading];
        else {__weak typeof(self) w=self;[self.loadingState showMessage:self.model.error.localizedDescription retry:^{[w.model refresh];}];}
        return;
    }

    if (self.model.loading) [self.loadingState showLoading];
    else [self.loadingState showMessage:@"" retry:nil];
    self.loadingState.hidden = !self.model.loading;
    self.statusLabel.hidden = self.model.loading;
    NSString *mode = self.model.mode;
    BOOL overview = [mode isEqual:@"overview"], reset = [mode isEqual:@"reset"], deletion = [mode isEqual:@"delete"];
    self.statusLabel.text =
        reset ? NML(@"Recover your account")
        : self.model.loading
            ? NML(@"Loading account…")
            : [NSString stringWithFormat:@"%@\n%@", self.model.email.length ? self.model.email : NML(@"No email address"),
                                         self.model.verified ? NML(@"Email verified") : NML(@"Email not verified")];
    BOOL needsSupport = !reset && !self.model.hasPassword && !self.model.emailCodeAvailable;
    self.supportButton.hidden = !needsSupport;
    if(needsSupport)self.statusLabel.text=NML(@"Contact support to recover access or verify this account.");
    self.changeButton.enabled=self.model.hasPassword&&!self.model.loading&&!self.model.working;
    self.verifyButton.enabled = !self.model.verified && !self.model.loading && self.model.emailCodeAvailable;
    self.fields[@"code"].hidden = !self.model.challengeID.length;
    self.fields[@"currentPassword"].hidden = deletion && (!self.model.hasPassword || self.model.challengeID.length);
    for (NMFormField *f in self.fields.allValues)
        f.input.enabled = !self.model.working && !self.model.completed;
    self.fields[@"email"].input.enabled = !self.model.working && !self.model.challengeID.length;
    NSTimeInterval left = MAX(0, ceil([self.model.resendAt timeIntervalSinceNow]));
    [self.requestButton setTitle:left > 0                        ? [NSString stringWithFormat:NML(@"Resend in %.0fs"), left]
                                 : self.model.challengeID.length ? NML(@"Resend code")
                                 : deletion                      ? NML(@"Use verification code")
                                                                 : NML(@"Get verification code")
                        forState:UIControlStateNormal];
    self.requestButton.enabled =
        !self.model.working && !self.model.loading && left == 0 &&
        (reset ? [self.model.values[@"email"] containsString:@"@"] : self.model.emailCodeAvailable);
    self.failure.text = self.model.error.localizedDescription ?: @"";
    self.failure.hidden = !self.model.error;
    self.submitButton.enabled = self.model.valid;
    self.success.hidden = !(self.model.completed && reset);
    if (self.model.completed && reset) {
        self.statusLabel.hidden = YES;
        for (NMFormField *f in self.fields.allValues)
            f.hidden = YES;
        self.requestButton.hidden = YES;
        self.submitButton.enabled = YES;
        [self.submitButton setTitle:NML(@"Back to log in") forState:UIControlStateNormal];
        self.submitButton.accessibilityLabel = NML(@"Back to log in");
    }
    if (overview)
        self.failure.hidden = !self.model.error;
}
- (void)submit {
    if (self.model.completed) {
        [self finishEditing];
        return;
    }
    [self.view endEditing:YES];
    if ([self.model.mode isEqual:@"delete"]) {
        __weak typeof(self) w = self;
        UIAlertController *a = [UIAlertController alertControllerWithTitle:NML(@"Delete account permanently?")
                                                                   message:NML(@"This cannot be undone.")
                                                            preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:NML(@"Keep account") style:UIAlertActionStyleCancel handler:nil]];
        [a addAction:[UIAlertAction actionWithTitle:NML(@"Delete account")
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *action) {
                                                [w performSubmit];
                                            }]];
        [self presentViewController:a animated:YES completion:nil];
    } else
        [self performSubmit];
}
- (void)performSubmit {
    UIWindow *window = self.view.window;
    __weak typeof(self) w = self;
    [self.model submit:^(BOOL ok) {
        if (!ok)
            return;
        if ([w.model.mode isEqual:@"delete"])
            [NSNotificationCenter.defaultCenter postNotificationName:NMRootFlowRequested
                                                              object:window
                                                            userInfo:@{
                                                                @"main" : @NO
                                                            }];
        else if (![w.model.mode isEqual:@"reset"])
            [w finishEditing];
    }];
}
@end
