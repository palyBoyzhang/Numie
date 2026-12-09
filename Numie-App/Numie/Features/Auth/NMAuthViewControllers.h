#import "NMFormViewController.h"
@interface NMWelcomeViewController : NMNativeViewController
@end
@interface NMLoginViewController : NMFormViewController
@end
@interface NMRegistrationViewController : NMFormViewController
+ (UIViewController *)profileCompletionController;
@end
