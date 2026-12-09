#import "NMNativeViewController.h"
#import "NMNavigationGuard.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMFormViewController : NMNativeViewController <NMNavigationGuard, UIAdaptivePresentationControllerDelegate>
@property(nonatomic, strong, readonly) UIScrollView *scroll;
@property(nonatomic, strong, readonly) UIStackView *form, *footer;
@property(nonatomic, copy, nullable) BOOL (^dirtyCheck)(void);
@property(nonatomic) BOOL submitting;
@property(nonatomic, weak, nullable) UIViewController *routePresenter;
- (void)buildFormWithTitle:(NSString *)title close:(BOOL)close;
- (void)finishEditing;
- (void)revealFocusedInput;
- (void)keyboardChanged:(NSNotification *)notification;
@end
NS_ASSUME_NONNULL_END
