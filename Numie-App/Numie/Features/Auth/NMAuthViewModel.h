#import "NMAccountRepository.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMAuthViewModel : NSObject
@property(nonatomic, copy) NSString *email, *password, *name, *birthdate, *gender, *city;
@property(nonatomic, strong) NSMutableArray<NSString *> *interests;
@property(nonatomic, readonly) BOOL working;
@property(nonatomic, strong, readonly, nullable) NSError *error;
@property(nonatomic, copy, nullable) void (^onChange)(void);
- (instancetype)initWithRepository:(id<NMAccountRepositoryProtocol>)repository;
- (void)inputDidChange;
- (BOOL)validLogin;
- (BOOL)validStep:(NSInteger)step;
- (void)completeProfile:(NMRepositoryCompletion)completion;
- (void)submitRegistration:(BOOL)registration completion:(NMRepositoryCompletion)completion;
@end
BOOL NMValidEmail(NSString *email);
NS_ASSUME_NONNULL_END
