#import <UIKit/UIKit.h>
#import "NMLocalization.h"
NS_ASSUME_NONNULL_BEGIN
UIColor *NMColor(NSInteger hex);
UIColor *NMAccent(void);
UILabel *NMLabel(NSString *text, CGFloat size, UIFontWeight weight);
NSAttributedString *NMSymbolText(NSString *symbol, NSString *text, CGFloat size, UIColor *color);
UIStackView *NMStack(UILayoutConstraintAxis axis, CGFloat spacing);
void NMPin(UIView *child, UIView *parent, UIEdgeInsets insets);
@interface NMButton : UIButton
@property(nonatomic) BOOL gradient;
@property(nonatomic,getter=isLoading) BOOL loading;
+ (instancetype)button:(NSString *)title symbol:(nullable NSString *)symbol action:(void (^)(void))action;
@end
@interface NMToast : NSObject
+ (void)show:(NSString *)message inViewController:(UIViewController *)controller;
@end
// One visual language, three placements. No component performs network requests.
@interface NMLoadingMark : UIView
@property(nonatomic, getter=isAnimating) BOOL animating;
@end
@interface NMRefreshControl : UIRefreshControl
@end
typedef NS_ENUM(NSInteger, NMLoadFooterState) {
    NMLoadFooterStateLoading, NMLoadFooterStateMore,
    NMLoadFooterStateEnd, NMLoadFooterStateRetry
};
@interface NMLoadFooterView : UIView
@property(nonatomic, copy, nullable) void (^action)(void);
- (void)setState:(NMLoadFooterState)state;
@end
@interface NMPageStateView : UIStackView
@property(nonatomic,strong) UIColor *foregroundColor;
- (void)showLoading;
- (void)showMessage:(NSString *)message retry:(nullable void (^)(void))retry;
@end
NS_ASSUME_NONNULL_END
