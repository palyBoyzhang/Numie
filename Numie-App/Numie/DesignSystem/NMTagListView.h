#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface NMTagListView : UIView
@property(nonatomic, copy, nullable) NSSet<NSString *> *selectedTags;
- (instancetype)initWithTags:(NSArray<NSString *> *)tags action:(void (^_Nullable)(NSString *tag))action;
@end
NS_ASSUME_NONNULL_END
