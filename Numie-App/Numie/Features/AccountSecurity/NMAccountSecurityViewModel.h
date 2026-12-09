#import "NMAccountSecurityRepository.h"
@interface NMAccountSecurityViewModel : NSObject
@property(nonatomic, copy) void (^onChange)(void);
@property(nonatomic, copy, readonly) NSString *mode, *email, *challengeID;
@property(nonatomic, strong, readonly) NSMutableDictionary<NSString *, NSString *> *values;
@property(nonatomic, readonly) BOOL working, loading, ready, verified, hasPassword, emailCodeAvailable, completed, valid, dirty;
@property(nonatomic, strong, readonly) NSError *error;
@property(nonatomic, strong, readonly) NSDate *resendAt;
- (instancetype)initWithMode:(NSString *)mode;
- (void)refresh;
- (void)change:(NSString *)key value:(NSString *)value;
- (void)requestCode;
- (void)submit:(void (^)(BOOL))completion;
@end
