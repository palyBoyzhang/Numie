#import "NMCommunityRepository.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMGroupManagementRepository : NSObject
- (NSURLSessionDataTask *)members:(NSInteger)group tab:(NSString *)tab page:(NSInteger)page query:(NSString *)query completion:(NMCommunityResponse)completion;
- (void)action:(NSString *)action member:(NSInteger)person group:(NSInteger)group reason:(NSString *)reason completion:(NMCommunityResponse)completion;
@end
NS_ASSUME_NONNULL_END
