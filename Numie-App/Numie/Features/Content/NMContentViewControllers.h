#import "NMFormViewController.h"
@interface NMEventContentViewController : NMFormViewController
- (instancetype)initWithEvent:(NSInteger)event photos:(BOOL)photos;
@end
@interface NMContentComposerViewController : NMFormViewController
@property(nonatomic,copy) NSString *initialText;
- (instancetype)initWithMode:(NSString *)mode target:(NSString *)target identifier:(NSInteger)identifier;
@end
