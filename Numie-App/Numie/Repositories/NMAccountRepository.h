#import "NMAppRepository.h"
NS_ASSUME_NONNULL_BEGIN
NSError *_Nullable NMAccountError(NSDictionary *_Nullable result, NSInteger status, NSString *_Nullable failure);
@protocol NMAccountRepositoryProtocol <NSObject>
- (void)authenticateEmail:(NSString *)email
                 password:(NSString *)password
                  profile:(nullable NSDictionary *)profile
               completion:(NMRepositoryCompletion)completion;
- (void)completeProfile:(NSDictionary *)profile completion:(NMRepositoryCompletion)completion;
- (void)saveField:(NSString *)field value:(id)value completion:(NMRepositoryCompletion)completion;
- (void)saveAccount:(NSDictionary *)account completion:(NMRepositoryCompletion)completion;
- (void)saveSettings:(NSDictionary *)settings completion:(NMRepositoryCompletion)completion;
- (void)choosePortrait:(NSInteger)preset completion:(NMRepositoryCompletion)completion;
- (void)removePortrait:(NMRepositoryCompletion)completion;
@end
@interface NMAccountRepository : NSObject <NMAccountRepositoryProtocol>
@end
NS_ASSUME_NONNULL_END
