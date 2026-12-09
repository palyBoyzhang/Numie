#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
NSDate *NMAdultBirthdateCutoff(NSDate *today);
BOOL NMAdultBirthdateValid(NSString *value);
NSString *NMDisplayBirthdate(NSString *value);
@interface NMDateSheet : UIViewController
+ (void)presentFrom:(UIViewController *)source value:(NSString *)value completion:(void (^)(NSString *date))completion;
@end
NS_ASSUME_NONNULL_END
