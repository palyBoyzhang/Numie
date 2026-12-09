#import "NMCommunityRepository.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMAdmissionRepository : NSObject
- (NSURLSessionDataTask *)waitlist:(NSInteger)event completion:(NMCommunityResponse)completion;
- (void)waitlist:(NSInteger)event guests:(NSInteger)guests leave:(BOOL)leave completion:(NMCommunityResponse)completion;
- (NSURLSessionDataTask *)roster:(NSInteger)event tab:(NSString *)tab page:(NSInteger)page query:(NSString *)query completion:(NMCommunityResponse)completion;
- (void)check:(NSInteger)event code:(NSString *)code undo:(BOOL)undo completion:(NMCommunityResponse)completion;
- (void)promote:(NSInteger)person event:(NSInteger)event completion:(NMCommunityResponse)completion;
@end
NS_ASSUME_NONNULL_END
