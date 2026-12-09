#import <UIKit/UIKit.h>

// Custom native bar; each tab retains a UIKit navigation stack.
@interface NMTabBarController : UIViewController
@property (nonatomic) NSUInteger selectedIndex;
@property (nonatomic, readonly) NSArray<UINavigationController *> *viewControllers;
- (void)navigationController:(UINavigationController *)navigationController willShowPage:(UIViewController *)page animated:(BOOL)animated;
- (void)navigationControllerDidFinish:(UINavigationController *)navigationController;
@end
