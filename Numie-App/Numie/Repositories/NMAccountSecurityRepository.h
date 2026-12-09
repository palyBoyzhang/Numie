#import "NMAccountRepository.h"
NS_ASSUME_NONNULL_BEGIN
typedef void (^NMAccountSecurityResponse)(NSDictionary *_Nullable, NSError *_Nullable);
@interface NMAccountSecurityRepository : NSObject
- (void)status:(NMAccountSecurityResponse)completion;
- (void)requestCode:(NSString *)purpose email:(NSString *)email completion:(NMAccountSecurityResponse)completion;
- (void)confirmCode:(NSString *)purpose values:(NSDictionary *)values completion:(NMAccountSecurityResponse)completion;
- (void)changePassword:(NSDictionary *)values completion:(NMAccountSecurityResponse)completion;
- (void)deleteAccount:(NSDictionary *)values completion:(NMAccountSecurityResponse)completion;
@end
NS_ASSUME_NONNULL_END
