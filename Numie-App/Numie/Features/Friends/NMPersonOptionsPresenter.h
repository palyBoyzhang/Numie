#import <UIKit/UIKit.h>
#import "NMPerson.h"
@interface NMPersonOptionsPresenter : NSObject
+ (void)presentFrom:(UIViewController *)source person:(NMPerson *)person busy:(BOOL)busy block:(void (^)(void))block remove:(void (^)(void))remove;
@end
