#import "NMFormViewController.h"
@interface NMProfileEditViewController : NMFormViewController
@end
@interface NMProfileEditorViewController : NMFormViewController
- (instancetype)initWithField:(NSString *)field;
@end
@interface NMProfileCollectionViewController : NMFormViewController
- (instancetype)initWithKind:(NSString *)kind;
@end
@interface NMProfilePhotoViewController : NMNativeViewController
@end
