#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface NMFormField : UIStackView <UITextFieldDelegate>
@property(nonatomic, strong, readonly) UITextField *input;
@property(nonatomic, copy, nullable) void (^onChange)(NSString *text);
@property(nonatomic, copy, nullable) void (^onReturn)(void);
@property(nonatomic, weak, nullable) UIResponder *nextInput;
@property(nonatomic) NSUInteger maximumLength;
- (instancetype)initWithLabel:(NSString *)label placeholder:(NSString *)placeholder password:(BOOL)password;
@end
NS_ASSUME_NONNULL_END
