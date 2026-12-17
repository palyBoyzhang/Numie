#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
FOUNDATION_EXPORT NSNotificationName const NMLanguageDidChangeNotification;
/// Only pass developer-authored interface text. Never pass user or server content.
FOUNDATION_EXPORT NSString *NML(NSString *source);
FOUNDATION_EXPORT NSString *NMAppLanguage(void);
FOUNDATION_EXPORT NSLocale *NMAppLocale(void);
FOUNDATION_EXPORT void NMSetAppLanguage(NSString *language);
NS_ASSUME_NONNULL_END
