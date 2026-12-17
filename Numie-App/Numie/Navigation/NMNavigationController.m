#import "NMNavigationController.h"
#import "NMTabBarController.h"
#import "NMNavigationGuard.h"

@interface NMNavigationController () <UIGestureRecognizerDelegate, UINavigationControllerDelegate>
@property (nonatomic) BOOL transitioning;
@end

@implementation NMNavigationController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationBarHidden = YES;
    self.delegate = self;
    self.interactivePopGestureRecognizer.delegate = self;
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (self.viewControllers.count < 2 || self.transitioning || self.presentedViewController) return NO;
    UIViewController *page = self.topViewController;
    [page.viewIfLoaded endEditing:YES];
    if ([page conformsToProtocol:@protocol(NMNavigationGuard)] && [(id<NMNavigationGuard>)page hasUnsavedChanges]) {
        [(id<NMNavigationGuard>)page requestBack];
        return NO;
    }
    return YES;
}
- (void)navigationController:(UINavigationController *)navigationController willShowViewController:(UIViewController *)viewController animated:(BOOL)animated {
    self.transitioning = YES;
    UIViewController *leaving=[self.transitionCoordinator viewControllerForKey:UITransitionContextFromViewControllerKey];
    [leaving.viewIfLoaded endEditing:YES];
    NMTabBarController *tabs = (NMTabBarController *)self.parentViewController;
    if ([tabs isKindOfClass:NMTabBarController.class]) [tabs navigationController:self willShowPage:viewController animated:animated];
}
- (void)navigationController:(UINavigationController *)navigationController didShowViewController:(UIViewController *)viewController animated:(BOOL)animated {
    self.transitioning = NO;
    NMTabBarController *tabs = (NMTabBarController *)self.parentViewController;
    if ([tabs isKindOfClass:NMTabBarController.class]) [tabs navigationControllerDidFinish:self];
}
@end
