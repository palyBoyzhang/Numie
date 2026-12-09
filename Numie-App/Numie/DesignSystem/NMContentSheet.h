#import "NMFormViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMContentSheet : NMFormViewController
- (instancetype)initWithTitle:(NSString *)title build:(void (^)(NMContentSheet *sheet))build;
- (void)closeThen:(void (^)(void))completion;
@end
void NMPresentSheet(UIViewController *source, NMContentSheet *sheet);
void NMChoose(UIViewController *source, NSString *title, NSArray<NSString *> *labels, NSString *selected,
              void (^choose)(NSUInteger index));
NS_ASSUME_NONNULL_END
