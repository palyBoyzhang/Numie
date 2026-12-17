#import "NMLocalization.h"
#import "NMTabBarController.h"
#import "NMNavigationController.h"
#import "NMRouter.h"

@interface NMTabBarController ()
@property (nonatomic, readwrite) NSArray<UINavigationController *> *viewControllers;
@property (nonatomic, strong) UIView *pill;
@property (nonatomic, strong) UIVisualEffectView *material;
@property (nonatomic, strong) NSArray<UIButton *> *buttons;
@property (nonatomic, strong) UIView *messageDot;
@property(nonatomic) BOOL hasUnread;
@end

@implementation NMTabBarController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.whiteColor;
    NSMutableArray *controllers = NSMutableArray.array;
    for (NSString *route in @[@"home", @"live", @"friends", @"explore", @"messages"]) {
        UIViewController *root = [NMRouter controllerForRoute:route parameters:@{}];
        root.additionalSafeAreaInsets = UIEdgeInsetsMake(0, 0, 73, 0); // 65pt pill + 8pt gap.
        [controllers addObject:[[NMNavigationController alloc] initWithRootViewController:root]];
    }
    self.viewControllers = controllers;
    [self buildBar];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(stateChanged:) name:@"Numie.StateChanged" object:nil];
    _selectedIndex = NSNotFound;
    self.selectedIndex = 0;
}
- (void)buildBar {
    self.pill = UIView.new;
    self.pill.layer.cornerRadius = 32.5;
    self.pill.layer.shadowColor = UIColor.blackColor.CGColor;
    self.pill.layer.shadowOpacity = 0.05;
    self.pill.layer.shadowRadius = 14;
    self.pill.layer.shadowOffset = CGSizeMake(0, 3);
    [self.view addSubview:self.pill];
    self.material = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialLight]];
    self.material.layer.cornerRadius = 32.5;
    self.material.clipsToBounds = YES;
    self.material.contentView.backgroundColor = [UIColor colorWithWhite:1 alpha:0.85];
    self.material.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.85].CGColor;
    self.material.layer.borderWidth = 1;
    [self.pill addSubview:self.material];
    NSArray *titles = @[NML(@"Home"), NML(@"Live"), NML(@"Friends"), NML(@"Explore"), NML(@"Messages")];
    NSMutableArray *buttons = NSMutableArray.array;
    for (NSUInteger index = 0; index < titles.count; index++) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = index;
        button.accessibilityLabel = titles[index];
        button.accessibilityIdentifier = [@"numie.tab." stringByAppendingString:@[@"home", @"live", @"friends", @"explore", @"messages"][index]];
        [button addTarget:self action:@selector(selectTab:) forControlEvents:UIControlEventTouchUpInside];
        [button addTarget:self action:@selector(pressTab:) forControlEvents:UIControlEventTouchDown];
        [button addTarget:self action:@selector(releaseTab:) forControlEvents:UIControlEventTouchCancel | UIControlEventTouchUpOutside];
        [self.pill addSubview:button];
        UIView *circle = UIView.new;
        circle.tag = 100;
        circle.userInteractionEnabled = NO;
        circle.backgroundColor = UIColor.whiteColor;
        circle.layer.cornerRadius = 23;
        circle.layer.shadowColor = UIColor.blackColor.CGColor;
        circle.layer.shadowOpacity = 0.02;
        circle.layer.shadowRadius = 6;
        circle.layer.shadowOffset = CGSizeMake(0, 2);
        [button addSubview:circle];
        UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(6, 6, 34, 34)];
        icon.tag = 101;
        [circle addSubview:icon];
        [buttons addObject:button];
    }
    self.buttons = buttons;
    self.messageDot = UIView.new;
    self.messageDot.backgroundColor = [UIColor colorWithRed:0.953 green:0.118 blue:0.333 alpha:1];
    self.messageDot.layer.cornerRadius = 6.5;
    self.messageDot.layer.borderWidth = 2;
    self.messageDot.layer.borderColor = UIColor.whiteColor.CGColor;
    self.messageDot.userInteractionEnabled = NO;
    self.messageDot.hidden=YES;
    [self.buttons[4] addSubview:self.messageDot];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = self.view.bounds.size.width - 36;
    self.pill.bounds = CGRectMake(0, 0, width, 65);
    self.pill.center = CGPointMake(self.view.bounds.size.width / 2, self.view.bounds.size.height - self.view.safeAreaInsets.bottom - 32.5);
    self.material.frame = self.pill.bounds;
    CGFloat slot = (width - 12) / 5;
    for (NSUInteger index = 0; index < self.buttons.count; index++) {
        UIButton *button = self.buttons[index];
        button.frame = CGRectMake(6 + slot * index, 5, slot, 55);
        [button viewWithTag:100].frame = CGRectMake((slot - 46) / 2, 4.5, 46, 46);
    }
    self.messageDot.frame = CGRectMake(slot * 0.75 - 13, 8, 13, 13);
    self.pill.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.pill.bounds cornerRadius:32.5].CGPath;
}
- (void)setSelectedIndex:(NSUInteger)selectedIndex {
    if (selectedIndex >= self.viewControllers.count || selectedIndex == _selectedIndex) return;
    if (_selectedIndex != NSNotFound) {
        UINavigationController *old = self.viewControllers[_selectedIndex];
        [old willMoveToParentViewController:nil];
        [old.view removeFromSuperview];
        [old removeFromParentViewController];
    }
    _selectedIndex = selectedIndex;
    UINavigationController *next = self.viewControllers[selectedIndex];
    [self addChildViewController:next];
    next.view.frame = self.view.bounds;
    next.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view insertSubview:next.view belowSubview:self.pill];
    [next didMoveToParentViewController:self];
    NSArray *iconNames = @[
        @[@"TabHome", @"TabHomeSelected"],
        @[@"TabLive", @"TabLiveSelected"],
        @[@"TabFriends", @"TabFriendsSelected"],
        @[@"TabExplore", @"TabExploreSelected"],
        @[@"TabMessages", @"TabMessagesSelected"]
    ];
    for (NSUInteger index = 0; index < self.buttons.count; index++) {
        BOOL selected = index == selectedIndex;
        self.buttons[index].accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
        UIImageView *icon = (UIImageView *)[self.buttons[index] viewWithTag:101];
        icon.image = [UIImage imageNamed:iconNames[index][selected ? 1 : 0]];
    }
    self.messageDot.hidden = !self.hasUnread || selectedIndex == 4;
    [self navigationControllerDidFinish:next];
    [self setNeedsStatusBarAppearanceUpdate];
}
- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; }
- (void)stateChanged:(NSNotification *)notification {
 NSArray *conversations=notification.userInfo[@"conversations"];if(![conversations isKindOfClass:NSArray.class])return;
 self.hasUnread=NO;for(NSDictionary *item in conversations)if([item[@"unread"] boolValue] && ![item[@"archived"] boolValue])self.hasUnread=YES;
 self.messageDot.hidden=!self.hasUnread||self.selectedIndex==4;
}
- (void)selectTab:(UIButton *)button { [self releaseTab:button]; self.selectedIndex = button.tag; }
- (void)pressTab:(UIButton *)button {
    if (UIAccessibilityIsReduceMotionEnabled()) return;
    [UIView animateWithDuration:0.1 animations:^{ [button viewWithTag:101].transform = CGAffineTransformMakeScale(0.92, 0.92); }];
}
- (void)releaseTab:(UIButton *)button {
    [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled() ? 0 : 0.2 delay:0 usingSpringWithDamping:1 initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ [button viewWithTag:101].transform = CGAffineTransformIdentity; } completion:nil];
}
- (void)setBarVisible:(BOOL)visible {
    self.pill.alpha = visible ? 1 : 0;
    self.pill.transform = visible ? CGAffineTransformIdentity : CGAffineTransformMakeTranslation(0, 100);
    self.pill.userInteractionEnabled = visible;
}
- (void)navigationController:(UINavigationController *)navigationController willShowPage:(UIViewController *)page animated:(BOOL)animated {
    BOOL visible = page == navigationController.viewControllers.firstObject;
    id<UIViewControllerTransitionCoordinator> transition = navigationController.transitionCoordinator;
    if (animated && transition) {
        [transition animateAlongsideTransition:^(id<UIViewControllerTransitionCoordinatorContext> context) { [self setBarVisible:visible]; } completion:nil];
    } else [self setBarVisible:visible];
}
- (void)navigationControllerDidFinish:(UINavigationController *)navigationController {
    // Reconcile to the actual stack after either completing or cancelling edge-pop.
    [self setBarVisible:navigationController.topViewController == navigationController.viewControllers.firstObject];
}
- (UIViewController *)childViewControllerForStatusBarStyle {
    return self.selectedIndex < self.viewControllers.count ? self.viewControllers[self.selectedIndex] : nil;
}
@end
