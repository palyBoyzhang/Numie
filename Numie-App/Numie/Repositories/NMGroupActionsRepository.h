#import "NMCommunityRepository.h"
@interface NMGroupActionsRepository : NSObject
- (void)setBlocked:(BOOL)blocked group:(NSInteger)group completion:(NMCommunityResponse)completion;
- (void)dissolve:(NSInteger)group completion:(NMCommunityResponse)completion;
- (NSURLSessionDataTask *)blockedGroups:(NMCommunityResponse)completion;
@end
