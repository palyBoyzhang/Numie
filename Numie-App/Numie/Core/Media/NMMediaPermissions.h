#import <UIKit/UIKit.h>
@interface NMMediaPermissions : NSObject
+ (BOOL)isCaptureAuthorized:(NSString *)kind;
+ (void)request:(NSString *)kind presenter:(UIViewController *)presenter completion:(void (^)(NSDictionary *result))completion;
@end
