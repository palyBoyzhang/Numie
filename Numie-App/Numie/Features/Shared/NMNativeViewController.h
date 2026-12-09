#import "NMDesign.h"
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface NMNativeViewController : UIViewController
@property(nonatomic, strong, readonly) UIView *toolbar;
@property(nonatomic, strong, readonly) UIStackView *toolbarActions;
- (void)configureTitle:(NSString *)title close:(BOOL)close;
- (void)goBack;
- (void)performContentUpdate:(void (^)(void))update;
@end
@interface NMEventCardView : UIView
- (void)setMoreAction:(void (^)(void))action;
- (void)configureWithEvent:(id)event share:(void (^)(void))share;
- (instancetype)initWithEvent:(id)event open:(void (^_Nullable)(void))open share:(void (^)(void))share;
@end
NS_ASSUME_NONNULL_END
