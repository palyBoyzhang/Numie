#import "NMGroupAccessRepository.h"
@interface NMGroupFeaturesRepository : NSObject
- (NSURLSessionDataTask *)loadGroup:(NSInteger)group component:(NSString *)component query:(NSString *)query completion:(NMCommunityResponse)completion;
- (void)saveGroup:(NSInteger)group component:(NSString *)component method:(NSString *)method values:(NSDictionary *)values completion:(NMCommunityResponse)completion;
@end
