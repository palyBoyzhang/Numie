#import "NMAccountSecurityRepository.h"
@interface NMDataExportRepository : NSObject
- (void)list:(NMAccountSecurityResponse)completion;
- (void)create:(NSDictionary *)values completion:(NMAccountSecurityResponse)completion;
- (void)grant:(NSString *)identifier values:(NSDictionary *)values completion:(NMAccountSecurityResponse)completion;
- (void)revoke:(NSString *)identifier completion:(NMAccountSecurityResponse)completion;
@end
