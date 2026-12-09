#import <UIKit/UIKit.h>
@interface NMSharePresenter : NSObject
+ (void)presentItems:(NSArray *)items from:(UIViewController *)source identifier:(NSString *)identifier completion:(void (^)(void))completion;
@end
