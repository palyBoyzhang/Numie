#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface NMRouter : NSObject
+ (void)pushController:(UIViewController *)controller from:(UIViewController *)source;
+ (UIViewController *)controllerForRoute:(NSString *)route parameters:(NSDictionary *)parameters;
+ (void)openRoute:(NSString *)route
       parameters:(NSDictionary *)parameters
             from:(UIViewController *)source
            modal:(BOOL)modal;
+ (void)selectTab:(NSUInteger)index from:(UIViewController *)source;
@end
NS_ASSUME_NONNULL_END
