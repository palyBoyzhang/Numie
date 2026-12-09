#import "NMFormViewController.h"
@interface NMGroupWelcomeViewController : NMFormViewController
- (instancetype)initWithGroup:(NSInteger)group notification:(NSInteger)notice;
@end
@interface NMGroupWelcomeEditorViewController : NMFormViewController
- (instancetype)initWithGroup:(NSInteger)group;
@end
