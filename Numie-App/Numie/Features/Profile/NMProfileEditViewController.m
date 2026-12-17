#import "NMLocalization.h"
#import "NMAppStore.h"
#import "NMImageView.h"
#import "NMProfileEditControllers.h"
#import "NMProfileEditorViewModel.h"
#import "NMRouter.h"
@interface NMProfileEditViewController ()
@property(nonatomic, strong) NMProfileSettingsViewModel *model;
@end
@implementation NMProfileEditViewController
- (instancetype)init {
    if ((self = [super init]))
        _model = NMProfileSettingsViewModel.new;
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildFormWithTitle:NML(@"Edit profile") close:NO];
    self.view.accessibilityIdentifier = @"numie.native.profileEdit";
    __weak typeof(self) weakSelf = self;
    self.model.onChange = ^{
        [weakSelf render];
    };
    [self render];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self render];
}
- (void)open:(NSString *)route parameters:(NSDictionary *)parameters modal:(BOOL)modal {
    [NMRouter openRoute:route parameters:parameters from:self modal:modal];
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
    for (UIView *v in self.form.arrangedSubviews) {
        [self.form removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    NMProfile *p = self.model.snapshot.profile;
    __weak typeof(self) weakSelf = self;
    UIStackView *identity = NMStack(UILayoutConstraintAxisVertical, 12);
    identity.alignment = UIStackViewAlignmentCenter;
    identity.layoutMargins = UIEdgeInsetsMake(12, 0, 30, 0);
    identity.layoutMarginsRelativeArrangement = YES;
    NMButton *photo = [NMButton button:@""
                                symbol:nil
                                action:^{
                                    [weakSelf open:@"profilePhoto" parameters:@{} modal:YES];
                                }];
    photo.accessibilityLabel = NML(@"Change profile photo");
    photo.layer.cornerRadius = 43;
    photo.clipsToBounds = NO;
    [photo.widthAnchor constraintEqualToConstant:86].active = YES;
    [photo.heightAnchor constraintEqualToConstant:86].active = YES;
    NMImageView *image = NMImageView.new;
    image.layer.cornerRadius = 43;
    image.userInteractionEnabled = NO;
    [photo addSubview:image];
    NMPin(image, photo, UIEdgeInsetsZero);
    [image loadPath:NMProfilePath(p.avatar, p.avatarPreset)];
    UIImageView *camera = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"camera.circle.fill"]];
    camera.tintColor = NMColor(0x171717);
    camera.backgroundColor = UIColor.whiteColor;
    camera.layer.cornerRadius = 13;
    [photo addSubview:camera];
    camera.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [camera.widthAnchor constraintEqualToConstant:26], [camera.heightAnchor constraintEqualToConstant:26],
        [camera.trailingAnchor constraintEqualToAnchor:photo.trailingAnchor],
        [camera.bottomAnchor constraintEqualToAnchor:photo.bottomAnchor]
    ]];
    [identity addArrangedSubview:photo];
    [identity addArrangedSubview:NMLabel(p.name, 26, UIFontWeightBold)];
    NMButton *city =
        [NMButton button:[NSString stringWithFormat:NML(@"%@  Change"), p.city.length ? p.city : NML(@"Location not set")]
                  symbol:@"mappin.circle"
                  action:^{
                      [weakSelf open:@"profileField" parameters:@{@"field" : @"city"} modal:NO];
                  }];
    city.backgroundColor = UIColor.clearColor;
    [identity addArrangedSubview:city];
    [self.form addArrangedSubview:identity];
    UIStackView *tiles = NMStack(UILayoutConstraintAxisHorizontal, 12);
    tiles.distribution = UIStackViewDistributionFillEqually;
    NMButton *account = [NMButton button:NML(@"Account info  ›")
                                  symbol:@"person.badge.plus"
                                  action:^{
                                      [weakSelf open:@"profileAccount" parameters:@{} modal:YES];
                                  }];
    account.accessibilityLabel = NML(@"Account info");
    account.backgroundColor = NMColor(0xe2edfa);
    [account setTitleColor:NMColor(0x274b71) forState:UIControlStateNormal];
    account.tintColor = NMColor(0x274b71);
    NMButton *interests = [NMButton button:NML(@"Interests  ›")
                                    symbol:@"star"
                                    action:^{
                                        [weakSelf open:@"profileInterestsEdit" parameters:@{} modal:NO];
                                    }];
    interests.accessibilityLabel = NML(@"Interests");
    interests.backgroundColor = NMColor(0xfff0cc);
    [interests setTitleColor:NMColor(0x6c511d) forState:UIControlStateNormal];
    for (NMButton *b in @[ account, interests ]) {
        b.layer.cornerRadius = 18;
        [b.heightAnchor constraintEqualToConstant:56].active = YES;
        [tiles addArrangedSubview:b];
    }
    [self.form addArrangedSubview:tiles];
    UIStackView *links = NMStack(UILayoutConstraintAxisVertical, 1);
    links.backgroundColor = NMColor(0xf2eeee);
    links.layer.cornerRadius = 20;
    links.clipsToBounds = YES;
    links.layer.borderWidth = 1;
    links.layer.borderColor = NMColor(0xf0e5df).CGColor;
    NSArray *labels = @[ NML(@"Looking to"), NML(@"Life stages"), NML(@"Bio") ], *fields = @[ @"looking", @"lifeStages", @"bio" ],
            *symbols = @[ @"person.2", @"leaf", @"book" ];
    for (NSUInteger i = 0; i < labels.count; i++) {
        NSString *field = fields[i];
        NMButton *link = [NMButton button:[labels[i] stringByAppendingString:@"  ›"]
                                   symbol:symbols[i]
                                   action:^{
                                       [weakSelf open:@"profileField" parameters:@{@"field" : field} modal:NO];
                                   }];
        link.accessibilityLabel = labels[i];
        link.backgroundColor = UIColor.whiteColor;
        link.layer.cornerRadius = 0;
        link.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        [link.heightAnchor constraintEqualToConstant:58].active = YES;
        [links addArrangedSubview:link];
    }
    [self.form addArrangedSubview:links];
    NSDictionary *settings = self.model.settings;
    NSArray *labelsSettings = @[ NML(@"Allow friend requests"), NML(@"Show groups on profile"), NML(@"Show interests on profile") ],
            *keys = @[ @"allowFriendRequests", @"showGroupsOnProfile", @"showInterestsOnProfile" ],
            *defaults = @[ @YES, @NO, @YES ];
    for (NSUInteger i = 0; i < keys.count; i++) {
        NSString *key = keys[i];
        UIView *box = UIView.new;
        box.layer.cornerRadius = 20;
        box.layer.borderWidth = 1;
        box.layer.borderColor = NMColor(0xf0e5df).CGColor;
        UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 10);
        row.alignment = UIStackViewAlignmentCenter;
        [row addArrangedSubview:NMLabel(labelsSettings[i], 14, UIFontWeightRegular)];
        UISwitch *toggle = UISwitch.new;
        toggle.on = settings[key] ? [settings[key] boolValue] : [defaults[i] boolValue];
        toggle.accessibilityLabel = labelsSettings[i];
        toggle.enabled = ![self.model isSavingPreference:key];
        [toggle setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [toggle addAction:[UIAction actionWithHandler:^(__kindof UIAction *action) {
                    UISwitch *control = (UISwitch *)action.sender;
                    [weakSelf.model setPreference:key
                                            value:control.isOn
                                       completion:^(NSError *error) {
                                           if (error)
                                               [NMToast show:error.localizedDescription inViewController:weakSelf];
                                       }];
                }]
            forControlEvents:UIControlEventValueChanged];
        [row addArrangedSubview:toggle];
        [box addSubview:row];
        NMPin(row, box, UIEdgeInsetsMake(16, 14, 16, 14));
        [self.form addArrangedSubview:box];
        UILabel *help =
            NMLabel(i == 0 ? NML(@"Let people send you a friend request. Only friends can message or video call you.")
                           : NML(@"Choose what other people can see on your profile."),
                    12, UIFontWeightRegular);
        help.textColor = NMColor(0x999999);
        [self.form addArrangedSubview:help];
    }
    [self.view layoutIfNeeded];
    self.scroll.contentOffset = offset;
}
@end
