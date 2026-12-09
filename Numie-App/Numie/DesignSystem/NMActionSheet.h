#import "NMDesign.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMActionSheetAction : NSObject
@property(nonatomic,copy) NSString *title,*detail,*symbol;
@property(nonatomic) BOOL enabled,primary;
@property(nonatomic,copy) void (^handler)(void);
+ (instancetype)action:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol handler:(void (^)(void))handler;
@end
/// App-owned presentation and motion; never uses UIAlertController or a system sheet.
@interface NMActionSheet : UIViewController
+ (void)presentFrom:(UIViewController *)source title:(NSString *)title subtitle:(NSString *)subtitle actions:(NSArray<NMActionSheetAction *> *)actions identifier:(NSString *)identifier;
+ (void)presentFrom:(UIViewController *)source title:(NSString *)title subtitle:(NSString *)subtitle actions:(NSArray<NMActionSheetAction *> *)actions identifier:(NSString *)identifier cancelled:(nullable void (^)(void))cancelled;
@end
NS_ASSUME_NONNULL_END
