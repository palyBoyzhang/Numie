#import "NMCommunityRepository.h"
@interface NMGroupAccessRepository : NSObject
- (NSURLSessionDataTask *)load:(NSInteger)group
                           tab:(NSString *)tab
                          page:(NSInteger)page
                         query:(NSString *)query
                    completion:(NMCommunityResponse)completion;
- (void)updateRules:(NSInteger)group values:(NSDictionary *)values completion:(NMCommunityResponse)completion;
- (NSURLSessionDataTask *)welcome:(NSInteger)group notification:(NSInteger)notice completion:(NMCommunityResponse)completion;
- (void)markWelcomeRead:(NSInteger)notice completion:(void (^)(NSError *))completion;
- (void)configure:(NSInteger)group approval:(BOOL)approval completion:(NMCommunityResponse)completion;
- (void)action:(NSInteger)group
        person:(NSInteger)person
          kind:(NSString *)kind
     operation:(NSString *)operation
    completion:(NMCommunityResponse)completion;
@end
