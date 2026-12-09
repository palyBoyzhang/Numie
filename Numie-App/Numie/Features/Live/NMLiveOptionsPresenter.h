#import <UIKit/UIKit.h>
FOUNDATION_EXPORT NSNotificationName const NMLiveHostBlockedNotification;
@interface NMLiveOptionsPresenter : NSObject
+ (void)presentFrom:(UIViewController *)source room:(NSInteger)room host:(NSInteger)host title:(NSString *)title blocked:(void (^)(void))blocked;
@end
