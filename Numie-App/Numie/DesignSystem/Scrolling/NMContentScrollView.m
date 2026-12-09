#import "NMContentScrollView.h"
static NSInteger NMContentTouchPolicy(UIView *view) {
 BOOL control=NO;
 for(UIView *v=view;v;v=v.superview){
  if([v isKindOfClass:UITextField.class]||[v isKindOfClass:UITextView.class]||[v isKindOfClass:UISwitch.class]||[v isKindOfClass:UISlider.class]||[v isKindOfClass:UIStepper.class]||[v isKindOfClass:UIDatePicker.class])return -1;
  if([v isKindOfClass:UIScrollView.class])break;
  if([v isKindOfClass:UIControl.class])control=YES;
 }
 return control?1:0;
}
static void NMConfigureContentScroll(UIScrollView *view){view.canCancelContentTouches=YES;view.delaysContentTouches=NO;}
@implementation NMContentScrollView
- (instancetype)initWithFrame:(CGRect)frame {if((self=[super initWithFrame:frame]))NMConfigureContentScroll(self);return self;}
- (instancetype)initWithCoder:(NSCoder *)coder {if((self=[super initWithCoder:coder]))NMConfigureContentScroll(self);return self;}
- (BOOL)touchesShouldCancelInContentView:(UIView *)view {NSInteger policy=NMContentTouchPolicy(view);return policy?policy>0:[super touchesShouldCancelInContentView:view];}
@end
@implementation NMContentTableView
- (instancetype)initWithFrame:(CGRect)frame style:(UITableViewStyle)style {if((self=[super initWithFrame:frame style:style]))NMConfigureContentScroll(self);return self;}
- (instancetype)initWithCoder:(NSCoder *)coder {if((self=[super initWithCoder:coder]))NMConfigureContentScroll(self);return self;}
- (BOOL)touchesShouldCancelInContentView:(UIView *)view {NSInteger policy=NMContentTouchPolicy(view);return policy?policy>0:[super touchesShouldCancelInContentView:view];}
@end
@implementation NMContentCollectionView
- (instancetype)initWithFrame:(CGRect)frame collectionViewLayout:(UICollectionViewLayout *)layout {if((self=[super initWithFrame:frame collectionViewLayout:layout]))NMConfigureContentScroll(self);return self;}
- (instancetype)initWithCoder:(NSCoder *)coder {if((self=[super initWithCoder:coder]))NMConfigureContentScroll(self);return self;}
- (BOOL)touchesShouldCancelInContentView:(UIView *)view {NSInteger policy=NMContentTouchPolicy(view);return policy?policy>0:[super touchesShouldCancelInContentView:view];}
@end
