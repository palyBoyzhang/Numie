#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Install at construction time, before focus, so switching fields never changes accessory height.
void NMInstallKeyboardAccessory(UIResponder *input);
// UTF-16 limits match server string.length. Keep IME composition and deletion usable at the limit.
BOOL NMTextReplacementAllowed(NSString *value, NSRange range, NSString *replacement, NSUInteger maximum, BOOL composing);
NS_ASSUME_NONNULL_END
