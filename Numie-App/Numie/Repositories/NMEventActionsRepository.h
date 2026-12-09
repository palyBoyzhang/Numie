#import "NMCommunityRepository.h"
@interface NMEventActionsRepository : NSObject
- (void)setBlocked:(BOOL)blocked event:(NSInteger)event completion:(NMCommunityResponse)completion;
- (NSURLSessionDataTask *)blockedEvents:(NMCommunityResponse)completion;
@end
