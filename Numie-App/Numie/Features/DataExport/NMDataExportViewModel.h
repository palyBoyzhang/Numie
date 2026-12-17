#import "NMDataExportRepository.h"
@interface NMDataExportViewModel : NSObject
@property(nonatomic, copy) void (^onChange)(void);
@property(nonatomic, strong, readonly) NSArray<NSDictionary *> *jobs;
@property(nonatomic, strong, readonly) NSError *error;
@property(nonatomic, readonly) BOOL working, hasPassword, emailCodeAvailable;
@property(nonatomic,copy,readonly) NSString *email;
- (BOOL)hasGrant:(NSString *)identifier;
- (BOOL)canVerifyWithPassword:(NSString *)password code:(NSString *)code;
- (void)refresh;
- (void)requestCode;
- (void)createWithPassword:(NSString *)password code:(NSString *)code completion:(void (^)(BOOL))completion;
- (void)authorize:(NSString *)identifier
         password:(NSString *)password
             code:(NSString *)code
       completion:(void (^)(NSString *access))completion;
- (void)revoke:(NSString *)identifier;
@end
