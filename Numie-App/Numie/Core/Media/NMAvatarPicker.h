#import <UIKit/UIKit.h>
@interface NMAvatarPicker : NSObject
- (void)startIn:(UIViewController *)presenter completion:(void (^)(NSDictionary *result, NSString *error))completion;
- (void)startCoverIn:(UIViewController *)presenter completion:(void (^)(NSDictionary *result, NSString *error))completion;
- (void)startEventPhotoIn:(UIViewController *)presenter completion:(void (^)(NSDictionary *result, NSString *error))completion;
@end
