#import <UIKit/UIKit.h>
FOUNDATION_EXPORT NSNotificationName const NMRootFlowRequested;
FOUNDATION_EXPORT NSNotificationName const NMSessionExpired;
FOUNDATION_EXPORT NSNotificationName const NMProfileCompletionRequired;
void NMLogOutFromViewController(UIViewController *source);
@interface NMAppCoordinator : NSObject
- (instancetype)initWithWindow:(UIWindow *)window;
- (void)startWithMain:(BOOL)main;
@end
