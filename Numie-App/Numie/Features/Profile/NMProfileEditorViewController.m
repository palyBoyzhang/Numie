#import "NMLocalization.h"
#import "NMKeyboardAccessory.h"
#import "NMDateSheet.h"
#import "NMFormField.h"
#import "NMProfileEditControllers.h"
#import "NMProfileEditorViewModel.h"
#import "NMProfileOptions.h"
#import "NMTagListView.h"
@interface NMProfileEditorViewController () <UITextViewDelegate>
@property(nonatomic, strong) NMProfileEditorViewModel *model;
@property(nonatomic, strong) NMButton *saveButton, *birthdate, *gender, *secondarySave;
@property(nonatomic, strong) NMFormField *currentPassword;
@property(nonatomic, strong) UILabel *failure;
@property(nonatomic, strong) UIStackView *tagsContainer;
@property(nonatomic, strong) NMTagListView *tags;
@property(nonatomic, copy) NSString *query;
@property(nonatomic, strong) UITextView *bio;
@property(nonatomic, strong) UILabel *bioPlaceholder;
@end
@implementation NMProfileEditorViewController
- (instancetype)initWithField:(NSString *)field {
    if ((self = [super init])) {
        _model = [[NMProfileEditorViewModel alloc] initWithField:field repository:NMAccountRepository.new];
        _query = @"";
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    BOOL account = [self.model.field isEqual:@"account"];
    NSString *title = @{
        @"account" : NML(@"Account info"),
        @"interests" : @"Interests",
        @"looking" : NML(@"Looking to"),
        @"lifeStages" : NML(@"Life stages"),
        @"bio" : NML(@"Bio"),
        @"city" : @"Location"
    }[self.model.field]
                          ?: NML(@"Edit profile");
    [self buildFormWithTitle:NML(title) close:account];
    self.view.accessibilityIdentifier = [@"numie.native.profileEditor." stringByAppendingString:self.model.field];
    __weak typeof(self) weakSelf = self;
    self.dirtyCheck = ^BOOL {
        return weakSelf.model.dirty;
    };
    self.saveButton = [NMButton button:@""
                                symbol:@"checkmark"
                                action:^{
                                    [weakSelf save];
                                }];
    self.saveButton.gradient = YES;
    self.saveButton.accessibilityLabel = account ? NML(@"Save account info") : NML(@"Save changes");
    [self.toolbarActions addArrangedSubview:self.saveButton];
    if (account)
        [self buildAccount];
    else if ([self.model.value isKindOfClass:NSArray.class]) {
        UILabel *hint = NMLabel([self.model.field isEqual:@"interests"]
                                    ? NML(@"Introduce yourself to others on Numie. This can be short and simple.")
                                    : NML(@"Help people get to know you and find things you have in common."),
                                14, UIFontWeightRegular);
        hint.textColor = NMColor(0x999999);
        [self.form addArrangedSubview:hint];
        if ([self.model.field isEqual:@"interests"]) {
            NMFormField *search = [[NMFormField alloc] initWithLabel:NML(@"Search interests")
                                                         placeholder:NML(@"Search interests")
                                                            password:NO];
            search.onChange = ^(NSString *text) {
                weakSelf.query = text;
                [weakSelf renderTags];
            };
            [self.form addArrangedSubview:search];
        }
        self.tagsContainer = NMStack(UILayoutConstraintAxisVertical, 0);
        [self.form addArrangedSubview:self.tagsContainer];
        [self renderTags];
    } else if ([self.model.field isEqual:@"bio"]) {
        self.bio = UITextView.new;
        NMInstallKeyboardAccessory(self.bio);
        self.bio.font = [UIFont systemFontOfSize:16];
        self.bio.text = NMString(self.model.value);
        self.bio.accessibilityLabel = NML(@"Bio");
        self.bio.delegate = self;
        self.bio.textContainerInset = UIEdgeInsetsZero;
        self.bio.textContainer.lineFragmentPadding = 0;
        [self.bio.heightAnchor constraintEqualToConstant:240].active = YES;
        [self.form addArrangedSubview:self.bio];
        self.bioPlaceholder = NMLabel(NML(@"Introduce yourself to others on Numie."), 16, UIFontWeightRegular);
        self.bioPlaceholder.textColor = NMColor(0x999999);
        self.bioPlaceholder.userInteractionEnabled = NO;
        self.bioPlaceholder.isAccessibilityElement = NO;
        [self.bio addSubview:self.bioPlaceholder];
        self.bioPlaceholder.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [self.bioPlaceholder.topAnchor constraintEqualToAnchor:self.bio.topAnchor],
            [self.bioPlaceholder.leadingAnchor constraintEqualToAnchor:self.bio.leadingAnchor],
            [self.bioPlaceholder.widthAnchor constraintEqualToAnchor:self.bio.widthAnchor]
        ]];
    } else {
        [self.form addArrangedSubview:NMLabel(NML(@"Location"), 27, UIFontWeightBold)];
        NMFormField *city = [[NMFormField alloc] initWithLabel:NML(@"Location") placeholder:NML(@"Your city") password:NO];
        city.input.text = NMString(self.model.value);
        city.input.textContentType = UITextContentTypeAddressCity;
        city.maximumLength = 120;
        city.onChange = ^(NSString *text) {
            weakSelf.model.value = text;
            [weakSelf.model inputDidChange];
        };
        [self.form addArrangedSubview:city];
    }
    self.failure = NMLabel(@"", 13, UIFontWeightRegular);
    self.failure.textColor = NMAccent();
    [self.form addArrangedSubview:self.failure];
    if ([self.model.field isEqual:@"interests"] || [self.model.field isEqual:@"city"]) {
        NMButton *save = [NMButton button:[self.model.field isEqual:@"interests"] ? NML(@"Save interests") : NML(@"Save")
                                   symbol:nil
                                   action:^{
                                       [weakSelf save];
                                   }];
        save.gradient = YES;
        self.secondarySave = save;
        [self.form addArrangedSubview:save];
    }
    self.model.onChange = ^{
        [weakSelf updateControls];
    };
    [self updateControls];
}
- (void)buildAccount {
    self.view.backgroundColor = NMColor(0xf2f4f1);
    self.toolbar.backgroundColor = self.view.backgroundColor;
    __weak typeof(self) weakSelf = self;
    NMFormField *name = [[NMFormField alloc] initWithLabel:NML(@"Name") placeholder:NML(@"Your name") password:NO];
    name.input.text = self.model.account[@"name"];
    name.input.textContentType = UITextContentTypeName;
    name.maximumLength = 80;
    name.onChange = ^(NSString *value) {
        weakSelf.model.account[@"name"] = value;
        [weakSelf.model inputDidChange];
    };
    NMFormField *email = [[NMFormField alloc] initWithLabel:NML(@"Email address")
                                                placeholder:@"you@example.com"
                                                   password:NO];
    email.input.text = self.model.account[@"email"];
    email.input.enabled = self.model.hasPassword;
    email.input.keyboardType = UIKeyboardTypeEmailAddress;
    email.input.textContentType = UITextContentTypeUsername;
    email.input.autocapitalizationType = UITextAutocapitalizationTypeNone;
    email.input.autocorrectionType = UITextAutocorrectionTypeNo;
    email.onChange = ^(NSString *value) {
        weakSelf.model.account[@"email"] = value;
        [weakSelf.model inputDidChange];
    };
    name.nextInput = email.input;
    name.input.returnKeyType = UIReturnKeyNext;
    [self.form addArrangedSubview:name];
    [self.form addArrangedSubview:email];
    if (!self.model.hasPassword) {
        UILabel *help = NMLabel(NML(@"Contact support to update the email address for this account."), 12, UIFontWeightRegular);
        help.textColor = NMColor(0x999999);
        [self.form addArrangedSubview:help];
    }
    [self.form addArrangedSubview:NMLabel(NML(@"Birthdate"), 13, UIFontWeightSemibold)];
    self.birthdate = [NMButton button:@""
                               symbol:@"calendar"
                               action:^{
                                   [NMDateSheet presentFrom:weakSelf
                                                      value:weakSelf.model.account[@"birthdate"]
                                                 completion:^(NSString *date) {
                                                     weakSelf.model.account[@"birthdate"] = date;
                                                     [weakSelf.model inputDidChange];
                                                 }];
                               }];
    self.birthdate.accessibilityLabel = NML(@"Birthdate");
    [self.form addArrangedSubview:self.birthdate];
    [self.form addArrangedSubview:NMLabel(NML(@"Gender"), 13, UIFontWeightSemibold)];
    self.gender = [NMButton button:@""
                            symbol:@"chevron.up.chevron.down"
                            action:^{
                                [weakSelf chooseGender];
                            }];
    self.gender.accessibilityLabel = NML(@"Gender");
    [self.form addArrangedSubview:self.gender];
    self.currentPassword = [[NMFormField alloc] initWithLabel:NML(@"Current password")
                                                  placeholder:NML(@"Verify your current password")
                                                     password:YES];
    self.currentPassword.onChange = ^(NSString *value) {
        weakSelf.model.account[@"currentPassword"] = value;
        [weakSelf.model inputDidChange];
    };
    email.nextInput = self.currentPassword.input;
    [self.form addArrangedSubview:self.currentPassword];
}
- (void)chooseGender {
    [self.view endEditing:YES];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:NML(@"Gender")
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    for (NSString *gender in @[ @"Female", @"Male", @"Non-binary", @"Prefer not to say", @"Not specified" ])
        [sheet addAction:[UIAlertAction actionWithTitle:NML(gender)
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *a) {
                                                    weakSelf.model.account[@"gender"] =
                                                        [gender isEqual:@"Not specified"] ? @"" : gender;
                                                    [weakSelf.model inputDidChange];
                                                }]];
    [sheet addAction:[UIAlertAction actionWithTitle:NML(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.gender;
    [self presentViewController:sheet animated:YES completion:nil];
}
- (void)renderTags {
    for (UIView *view in self.tagsContainer.arrangedSubviews) {
        [self.tagsContainer removeArrangedSubview:view];
        [view removeFromSuperview];
    }
    NSArray *options = [self.model.field isEqual:@"looking"]      ? NMLookingOptions()
                       : [self.model.field isEqual:@"lifeStages"] ? NMLifeStageOptions()
                                                                  : NMInterestOptions();
    NSMutableOrderedSet *all = [NSMutableOrderedSet orderedSetWithArray:options];
    [all addObjectsFromArray:NMArray(self.model.value)];
    NSMutableArray *visible = NSMutableArray.new;
    for (NSString *s in all)
        if (!self.query.length || [s localizedCaseInsensitiveContainsString:self.query])
            [visible addObject:s];
    __weak typeof(self) weakSelf = self;
    self.tags =
        [[NMTagListView alloc] initWithTags:visible
                                     action:^(NSString *tag) {
                                         NSMutableArray *values = [NMArray(weakSelf.model.value) mutableCopy];
                                         if ([values containsObject:tag])
                                             [values removeObject:tag];
                                         else if (values.count < ([weakSelf.model.field isEqual:@"interests"] ? 20
                                                                  : [weakSelf.model.field isEqual:@"looking"] ? 5
                                                                                                              : 6))
                                             [values addObject:tag];
                                         weakSelf.model.value = values.copy;
                                         [weakSelf.model inputDidChange];
                                     }];
    self.tags.selectedTags = [NSSet setWithArray:NMArray(self.model.value)];
    [self.tagsContainer addArrangedSubview:self.tags];
}
- (void)updateControls {
    self.submitting = self.model.working;
    self.bioPlaceholder.hidden = self.bio.text.length > 0;
    self.form.userInteractionEnabled = !self.model.working;
    self.saveButton.enabled = self.model.valid && self.model.dirty && !self.model.working;
    self.secondarySave.enabled = self.saveButton.enabled;
    self.failure.hidden = !self.model.error;
    self.failure.text = self.model.error.localizedDescription;
    self.tags.selectedTags = [NSSet setWithArray:NMArray(self.model.value)];
    if ([self.model.field isEqual:@"account"]) {
        [self.birthdate setTitle:NMDisplayBirthdate(self.model.account[@"birthdate"]) forState:UIControlStateNormal];
        self.birthdate.accessibilityValue = NMDisplayBirthdate(self.model.account[@"birthdate"]);
        NSString *gender = self.model.account[@"gender"];
        [self.gender setTitle:[gender isEqual:@"Woman"] ? NML(@"Female")
                              : [gender isEqual:@"Man"] ? NML(@"Male")
                              : gender.length           ? NML(gender)
                                                        : NML(@"Not specified")
                     forState:UIControlStateNormal];
        self.currentPassword.hidden = !self.model.emailChanged;
    }
}
- (BOOL)textView:(UITextView *)textView shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    return NMTextReplacementAllowed(textView.text ?: @"", range, text, 2000, textView.markedTextRange != nil);
}
- (void)textViewDidChange:(UITextView *)textView {
    self.model.value = textView.text;
    [self.model inputDidChange];
}
- (void)save {
    if (!self.model.valid || !self.model.dirty || self.model.working)
        return;
    [self.view endEditing:YES];
    __weak typeof(self) weakSelf = self;
    [self.model save:^(NSError *error) {
        if (!error) {
            weakSelf.dirtyCheck = nil;
            [weakSelf finishEditing];
        }
    }];
}
@end
