#import "NMLocalization.h"
#import "NMLanguagePicker.h"
#import "NMContentScrollView.h"
#import "NMAuthViewControllers.h"
#import "NMAppCoordinator.h"
#import "NMAppStore.h"
#import "NMAuthViewModel.h"
#import "NMDateSheet.h"
#import "NMFormField.h"
#import "NMImageView.h"
#import "NMLegalViewController.h"
#import "NMProfileOptions.h"
#import "NMRouter.h"
#import "NMTagListView.h"
static void NMEnterMain(UIViewController *source) {
    [source.view endEditing:YES];
    [NSNotificationCenter.defaultCenter postNotificationName:NMRootFlowRequested
                                                      object:source.view.window
                                                    userInfo:@{
                                                        @"main" : @YES
                                                    }];
}
@interface NMWelcomeViewController ()
@property(nonatomic, strong) UIScrollView *scroll;
@property(nonatomic, strong) CAGradientLayer *wash, *photoMask;
@property(nonatomic, strong) UIView *hero;
@end
@implementation NMWelcomeViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.welcome";
    self.view.backgroundColor = NMColor(0xe5d7fa);
    self.wash = CAGradientLayer.layer;
    self.wash.colors = @[ (id)NMColor(0xe5d7fa).CGColor, (id)UIColor.whiteColor.CGColor ];
    self.wash.locations = @[ @0, @.65 ];
    [self.view.layer insertSublayer:self.wash atIndex:0];
    self.scroll = NMContentScrollView.new;
    self.scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.view addSubview:self.scroll];
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.scroll.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [self.scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    UIStackView *stack = NMStack(UILayoutConstraintAxisVertical, 14);
    [self.scroll addSubview:stack];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-14],
        [stack.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],
        [stack.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]
    ]];
    UILabel *brand = NMLabel(@"Numie", 34, UIFontWeightHeavy);
    brand.textAlignment = NSTextAlignmentCenter;
    [brand.heightAnchor constraintEqualToConstant:48].active = YES;
    [stack addArrangedSubview:brand];
    self.hero = UIView.new;
    self.hero.clipsToBounds = YES;
    [self.hero.heightAnchor constraintEqualToAnchor:self.hero.widthAnchor multiplier:880.0 / 1179.0].active = YES;
    NMImageView *photo = NMImageView.new;
    photo.contentMode = UIViewContentModeScaleToFill;
    [photo loadPath:@"meetup/welcome.webp"];
    [self.hero addSubview:photo];
    photo.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [photo.leadingAnchor constraintEqualToAnchor:self.hero.leadingAnchor],
        [photo.trailingAnchor constraintEqualToAnchor:self.hero.trailingAnchor],
        [photo.bottomAnchor constraintEqualToAnchor:self.hero.bottomAnchor],
        [photo.heightAnchor constraintEqualToAnchor:self.hero.heightAnchor multiplier:1.2614]
    ]];
    self.photoMask = CAGradientLayer.layer;
    self.photoMask.colors =
        @[ (id)UIColor.clearColor.CGColor, (id)UIColor.blackColor.CGColor, (id)UIColor.blackColor.CGColor ];
    self.photoMask.locations = @[ @0, @.21, @1 ];
    self.hero.layer.mask = self.photoMask;
    [stack addArrangedSubview:self.hero];
    UIView *actions = UIView.new;
    UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 11);
    [actions addSubview:copy];
    NMPin(copy, actions, UIEdgeInsetsMake(0, 20, 0, 20));
    UILabel *plans = NMLabel(NML(@"Good plans."), 25, UIFontWeightBold);
    plans.textAlignment = NSTextAlignmentCenter;
    UILabel *company = NMLabel(NML(@"Great company."), 25, UIFontWeightBold);
    company.textColor = NMAccent();
    company.textAlignment = NSTextAlignmentCenter;
    UIStackView *headline = NMStack(UILayoutConstraintAxisVertical, 0);
    [headline addArrangedSubview:plans];
    [headline addArrangedSubview:company];
    [copy addArrangedSubview:headline];
    [copy setCustomSpacing:22 afterView:headline];
    __weak typeof(self) weakSelf = self;
    NMButton *loginButton = [NMButton button:NML(@"Log in")
                                 symbol:nil
                                 action:^{
                                     [NMRouter openRoute:@"login" parameters:@{} from:weakSelf modal:NO];
                                 }];
    loginButton.gradient = YES;
    [loginButton setTitleColor:NMColor(0x171717) forState:UIControlStateNormal];
    loginButton.tintColor = NMColor(0x171717);
    loginButton.accessibilityIdentifier = @"numie.welcome.login";
    NMButton *registerButton = [NMButton button:NML(@"Create an account") symbol:nil action:^{
        [NMRouter openRoute:@"onboarding" parameters:@{} from:weakSelf modal:NO];
    }];
    registerButton.accessibilityIdentifier = @"numie.welcome.register";
    registerButton.backgroundColor = NMColor(0x171717);
    [registerButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    for (NMButton *b in @[ loginButton, registerButton ]) {
        [b.heightAnchor constraintEqualToConstant:46].active = YES;
        [copy addArrangedSubview:b];
    }
    UILabel *consent = NMLabel(NML(@"By continuing, you agree to our User Agreement and acknowledge our Privacy Policy."),
                               11, UIFontWeightRegular);
    consent.textColor = NMColor(0x96857e);
    consent.textAlignment = NSTextAlignmentCenter;
    [copy addArrangedSubview:consent];
    [copy addArrangedSubview:NMLegalLinks(self)];
    NMButton *language = [NMButton button:@"Español · English · 简体中文" symbol:@"globe" action:^{ NMPresentLanguagePicker(weakSelf); }];
    language.backgroundColor = UIColor.clearColor;
    language.titleLabel.font = [UIFont systemFontOfSize:12];
    language.accessibilityIdentifier = @"numie.welcome.language";
    [copy addArrangedSubview:language];
    [stack addArrangedSubview:actions];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.wash.frame = self.view.bounds;
    self.photoMask.frame = self.hero.bounds;
}
@end
@interface NMLoginViewController ()
@property(nonatomic, strong) NMAuthViewModel *model;
@property(nonatomic, strong) NMButton *submit;
@property(nonatomic, strong) UILabel *failure;
@end
@implementation NMLoginViewController
- (instancetype)init {
    if ((self = [super init]))
        _model = [[NMAuthViewModel alloc] initWithRepository:NMAccountRepository.new];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.login";
    [self buildFormWithTitle:NML(@"Log in") close:NO];
    UILabel *eyebrow = NMLabel(NML(@"WELCOME BACK"), 11, UIFontWeightSemibold);
    eyebrow.textColor = NMAccent();
    [self.form addArrangedSubview:eyebrow];
    [self.form addArrangedSubview:NMLabel(NML(@"Your people are waiting."), 27, UIFontWeightBold)];
    UILabel *hint = NMLabel(NML(@"Log in to pick up where you left off."), 14, UIFontWeightRegular);
    hint.textColor = NMColor(0x96857e);
    [self.form addArrangedSubview:hint];
    NMFormField *email = [[NMFormField alloc] initWithLabel:NML(@"Email") placeholder:@"you@example.com" password:NO];
    email.input.keyboardType = UIKeyboardTypeEmailAddress;
    email.input.textContentType = UITextContentTypeUsername;
    email.input.autocapitalizationType = UITextAutocapitalizationTypeNone;
    email.input.autocorrectionType = UITextAutocorrectionTypeNo;
    email.input.returnKeyType = UIReturnKeyNext;
    NMFormField *password = [[NMFormField alloc] initWithLabel:NML(@"Password") placeholder:NML(@"Your password") password:YES];
    password.input.returnKeyType = UIReturnKeyGo;
    email.nextInput = password.input;
    __weak typeof(self) weakSelf = self;
    email.onChange = ^(NSString *text) {
        weakSelf.model.email = text;
        [weakSelf.model inputDidChange];
    };
    password.onChange = ^(NSString *text) {
        weakSelf.model.password = text;
        [weakSelf.model inputDidChange];
    };
    password.onReturn = ^{
        [weakSelf submitLogin];
    };
    [self.form addArrangedSubview:email];
    [self.form addArrangedSubview:password];
    self.failure = NMLabel(@"", 13, UIFontWeightRegular);
    self.failure.textColor = NMAccent();
    self.failure.hidden = YES;
    self.failure.accessibilityIdentifier = @"numie.auth.error";
    [self.form addArrangedSubview:self.failure];
    self.submit = [NMButton button:NML(@"Continue")
                            symbol:nil
                            action:^{
                                [weakSelf submitLogin];
                            }];
    self.submit.gradient = YES;
    [self.submit setTitleColor:NMColor(0x171717) forState:UIControlStateNormal];
    [self.form addArrangedSubview:self.submit];
    [self.form addArrangedSubview:[NMButton button:NML(@"Create an account")
                                            symbol:nil
                                            action:^{
                                                [NMRouter openRoute:@"onboarding"
                                                         parameters:@{}
                                                               from:weakSelf
                                                              modal:NO];
                                            }]];
    [self.form addArrangedSubview:[NMButton button:NML(@"Forgot password?")
                                            symbol:nil
                                            action:^{
                                                [NMRouter openRoute:@"accountSecurity"
                                                         parameters:@{@"mode" : @"reset"}
                                                               from:weakSelf
                                                              modal:NO];
                                            }]];
    self.model.onChange = ^{
        [weakSelf updateControls];
    };
    [self updateControls];
}
- (void)updateControls {
    self.submit.enabled = self.model.validLogin && !self.model.working;
    [self.submit setTitle:self.model.working ? NML(@"Logging in…") : NML(@"Continue") forState:UIControlStateNormal];
    self.submitting = self.model.working;
    self.form.userInteractionEnabled = !self.model.working;
    self.footer.userInteractionEnabled = !self.model.working;
    self.failure.hidden = !self.model.error;
    self.failure.text = self.model.error.localizedDescription;
}
- (void)submitLogin {
    if (!self.model.validLogin || self.model.working)
        return;
    [self.view endEditing:YES];
    __weak typeof(self) weakSelf = self;
    [self.model submitRegistration:NO
                        completion:^(NSError *error) {
                            if (!error)
                                NMEnterMain(weakSelf);
                        }];
}
@end
@interface NMRegistrationViewController ()
@property(nonatomic, strong) NMAuthViewModel *model;
@property(nonatomic) NSInteger step;
@property(nonatomic) BOOL completing;
@property(nonatomic, strong) NMButton *next, *dateButton;
@property(nonatomic, strong) UILabel *failure;
@property(nonatomic, strong) NSArray<NMButton *> *genderButtons;
@property(nonatomic, strong) NMTagListView *tags;
- (instancetype)initWithStep:(NSInteger)step model:(NMAuthViewModel *)model;
@end
@implementation NMRegistrationViewController
+ (UIViewController *)profileCompletionController {
    NMAuthViewModel *model=[[NMAuthViewModel alloc]initWithRepository:NMAccountRepository.new];
    NSDictionary *p=NMDictionary(NMAppStore.shared.snapshot[@"profile"]);
    model.name=NMString(p[@"name"]);model.birthdate=NMString(p[@"birthdate"]);model.gender=NMString(p[@"gender"]);model.city=NMString(p[@"city"]);model.interests=[NMArray(p[@"interests"])mutableCopy];
    if([model.gender isEqual:@"Female"])model.gender=@"Woman";
    if([model.gender isEqual:@"Male"])model.gender=@"Man";
    NSMutableArray *interests=NSMutableArray.new;
    for(id tag in model.interests)if([tag isKindOfClass:NSString.class]&&[tag length]&&[tag length]<=80&&interests.count<20)[interests addObject:tag];
    model.interests=interests;
    NMRegistrationViewController *page=[[self alloc]initWithStep:0 model:model];page.completing=YES;return page;
}
- (instancetype)init {
    return [self initWithStep:0 model:[[NMAuthViewModel alloc] initWithRepository:NMAccountRepository.new]];
}
- (instancetype)initWithStep:(NSInteger)step model:(NMAuthViewModel *)model {
    if ((self = [super init])) {
        _step = step;
        _model = model;
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.onboarding";
    [self buildFormWithTitle:self.completing?NML(@"Complete your profile"):NML(@"Create an account") close:NO];
    if(self.completing)self.view.accessibilityIdentifier=@"numie.native.profileCompletion";
    if(self.completing && self.step==0){
        for(UIView *v in self.toolbar.subviews)if([v.accessibilityLabel isEqual:NML(@"Back")])v.hidden=YES;
        __weak typeof(self) page=self;
        [self.toolbarActions addArrangedSubview:[NMButton button:NML(@"Log out") symbol:nil action:^{
            NMLogOutFromViewController(page);
        }]];
    }
    if(self.completing && self.step==0){
        __weak typeof(self) w=self;
        [self.form addArrangedSubview:[NMButton button:NML(@"Account security") symbol:@"lock.shield" action:^{
            [NMRouter openRoute:@"accountSecurity" parameters:@{} from:w modal:NO];
        }]];
    }
    NSInteger steps=self.completing?5:6;
    UIStackView *progress = NMStack(UILayoutConstraintAxisHorizontal, 5);
    progress.distribution = UIStackViewDistributionFillEqually;
    progress.isAccessibilityElement = YES;
    progress.accessibilityLabel = [NSString stringWithFormat:NML(@"Step %ld of %ld"), (long)self.step + 1,(long)steps];
    for (NSInteger i = 0; i < steps; i++) {
        UIView *bar = UIView.new;
        bar.backgroundColor = NMColor(i <= self.step ? 0xb33355 : 0xf2e9e6);
        bar.layer.cornerRadius = 2;
        [bar.heightAnchor constraintEqualToConstant:4].active = YES;
        [progress addArrangedSubview:bar];
    }
    [self.form addArrangedSubview:progress];
    NSArray *titles =
                @[
                    NML(@"What should we call you?"), NML(@"When’s your birthday?"), NML(@"How do you identify?"),
                    NML(@"Where are you based?"), NML(@"What are you interested in?"), NML(@"Create your account")
                ],
            *hints = @[
                NML(@"Your name helps people get to know you."), NML(@"Numie is for adults aged 18 and above. Confirm your birth date to continue."),
                NML(@"Choose what feels right for you."), NML(@"Discover good plans close to home."),
                NML(@"Pick a few things you love."), NML(@"Use your email and a password of at least 8 characters.")
            ];
    [self.form addArrangedSubview:NMLabel(titles[self.step], 27, UIFontWeightBold)];
    UILabel *hint = NMLabel(hints[self.step], 14, UIFontWeightRegular);
    hint.textColor = NMColor(0x96857e);
    [self.form addArrangedSubview:hint];
    __weak typeof(self) weakSelf = self;
    if (self.step == 0 || self.step == 3) {
        BOOL name = self.step == 0;
        NMFormField *field = [[NMFormField alloc] initWithLabel:name ? NML(@"Name") : NML(@"City")
                                                    placeholder:name ? NML(@"Your name") : NML(@"Your city")
                                                       password:NO];
        field.maximumLength = name ? 80 : 120;
        field.input.text = name ? self.model.name : self.model.city;
        field.input.textContentType = name ? UITextContentTypeName : UITextContentTypeAddressCity;
        field.onChange = ^(NSString *text) {
            if (name)
                weakSelf.model.name = text;
            else
                weakSelf.model.city = text;
            [weakSelf.model inputDidChange];
        };
        field.input.returnKeyType = UIReturnKeyDone;
        [self.form addArrangedSubview:field];
    }
    if (self.step == 1) {
        [self.form addArrangedSubview:NMLabel(NML(@"Birth date"), 13, UIFontWeightSemibold)];
        self.dateButton = [NMButton button:NMDisplayBirthdate(self.model.birthdate)
                                    symbol:@"calendar"
                                    action:^{
                                        [NMDateSheet presentFrom:weakSelf
                                                           value:weakSelf.model.birthdate
                                                      completion:^(NSString *date) {
                                                          weakSelf.model.birthdate = date;
                                                          [weakSelf.model inputDidChange];
                                                      }];
                                    }];
        self.dateButton.accessibilityLabel = NML(@"Birth date");
        self.dateButton.backgroundColor = NMColor(0xf5f4f4);
        [self.dateButton.heightAnchor constraintEqualToConstant:56].active = YES;
        [self.form addArrangedSubview:self.dateButton];
    }
    if (self.step == 2) {
        NSMutableArray *buttons = NSMutableArray.new;
        for (NSString *gender in @[ @"Woman", @"Man", @"Non-binary", @"Prefer not to say" ]) {
            NMButton *button = [NMButton button:NML(gender)
                                         symbol:nil
                                         action:^{
                                             weakSelf.model.gender = gender;
                                             [weakSelf.model inputDidChange];
                                         }];
            [button.heightAnchor constraintEqualToConstant:52].active = YES;
            [self.form addArrangedSubview:button];
            [buttons addObject:button];
        }
        self.genderButtons = buttons;
    }
    if (self.step == 4) {
        self.tags = [[NMTagListView alloc] initWithTags:NMInterestOptions()
                                                 action:^(NSString *tag) {
                                                     if ([weakSelf.model.interests containsObject:tag])
                                                         [weakSelf.model.interests removeObject:tag];
                                                     else if (weakSelf.model.interests.count < 20)
                                                         [weakSelf.model.interests addObject:tag];
                                                     [weakSelf.model inputDidChange];
                                                 }];
        [self.form addArrangedSubview:self.tags];
    }
    if (self.step == 5) {
        NMFormField *email = [[NMFormField alloc] initWithLabel:NML(@"Email") placeholder:@"you@example.com" password:NO];
        email.input.keyboardType = UIKeyboardTypeEmailAddress;
        email.input.textContentType = UITextContentTypeUsername;
        email.input.autocapitalizationType = UITextAutocapitalizationTypeNone;
        email.input.autocorrectionType = UITextAutocorrectionTypeNo;
        email.input.returnKeyType = UIReturnKeyNext;
        email.input.text = self.model.email;
        NMFormField *password = [[NMFormField alloc] initWithLabel:NML(@"Password")
                                                       placeholder:NML(@"At least 8 characters")
                                                          password:YES];
        // Offer password generation once a username exists. An empty username can
        // activate the system-generated-password overlay while typing manually.
        password.input.textContentType = NMValidEmail(self.model.email) ? UITextContentTypeNewPassword : UITextContentTypePassword;
        password.input.passwordRules = [UITextInputPasswordRules passwordRulesWithDescriptor:@"minlength: 8; maxlength: 128;"];
        password.input.text = self.model.password;
        email.nextInput = password.input;
        email.onChange = ^(NSString *value) {
            weakSelf.model.email = value;
            if (!password.input.isFirstResponder && !password.input.text.length)
                password.input.textContentType = NMValidEmail(value) ? UITextContentTypeNewPassword : UITextContentTypePassword;
            [weakSelf.model inputDidChange];
        };
        password.onChange = ^(NSString *value) {
            weakSelf.model.password = value;
            [weakSelf.model inputDidChange];
        };
        password.onReturn = ^{
            [weakSelf advance];
        };
        [self.form addArrangedSubview:email];
        [self.form addArrangedSubview:password];
        [self.form
            addArrangedSubview:
                NMLabel(
                    NML(@"By creating an account, you agree to the Terms of Service and acknowledge the Privacy Policy."),
                    11, UIFontWeightRegular)];
        [self.form addArrangedSubview:NMLegalLinks(self)];
    }
    self.failure = NMLabel(@"", 13, UIFontWeightRegular);
    self.failure.textColor = NMAccent();
    [self.form addArrangedSubview:self.failure];
    self.next = [NMButton button:self.completing && self.step==4 ? NML(@"Finish profile") : self.step == 5 ? NML(@"Create account") : NML(@"Next")
                          symbol:nil
                          action:^{
                              [weakSelf advance];
                          }];
    self.next.gradient = YES;
    [self.next setTitleColor:NMColor(0x171717) forState:UIControlStateNormal];
    [self.footer addArrangedSubview:self.next];
    if (self.step > 0) {
        NMButton *previous = [NMButton button:NML(@"Previous step")
                                       symbol:nil
                                       action:^{
                                           [weakSelf requestBack];
                                       }];
        previous.backgroundColor = UIColor.clearColor;
        [self.footer addArrangedSubview:previous];
    } else
        self.dirtyCheck = ^BOOL {
            NMAuthViewModel *model = weakSelf.model;
            return model.name.length || model.birthdate.length || model.gender.length || model.city.length ||
                   model.interests.count || model.email.length || model.password.length;
        };
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    __weak typeof(self) weakSelf = self;
    self.model.onChange = ^{
        [weakSelf updateControls];
    };
    [self updateControls];
}
- (void)updateControls {
    self.next.enabled = [self.model validStep:self.step] && !self.model.working;
    self.submitting = self.model.working;
    self.form.userInteractionEnabled = !self.model.working;
    self.footer.userInteractionEnabled = !self.model.working;
    self.failure.hidden = !self.model.error;
    self.failure.text = self.model.error.localizedDescription;
    [self.dateButton setTitle:NMDisplayBirthdate(self.model.birthdate) forState:UIControlStateNormal];
    self.dateButton.accessibilityValue = NMDisplayBirthdate(self.model.birthdate);
    self.tags.selectedTags = [NSSet setWithArray:self.model.interests];
    for (NMButton *button in self.genderButtons) {
        BOOL selected = [[button titleForState:UIControlStateNormal] isEqual:self.model.gender];
        button.gradient = selected;
        button.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
    }
}
- (void)advance {
    if (![self.model validStep:self.step] || self.model.working)
        return;
    if (self.step < (self.completing?4:5)) {
        [self.view endEditing:YES];
        NMRegistrationViewController *next=[[NMRegistrationViewController alloc]initWithStep:self.step+1 model:self.model];next.completing=self.completing;
        [NMRouter pushController:next from:self];
        return;
    }
    [self.view endEditing:YES];
    __weak typeof(self) weakSelf = self;
    if(self.completing){[self.model completeProfile:^(NSError *error){if(!error)NMEnterMain(weakSelf);}];return;}
    [self.model submitRegistration:YES
                        completion:^(NSError *error) {
                            if (!error)
                                NMEnterMain(weakSelf);
                        }];
}
@end
