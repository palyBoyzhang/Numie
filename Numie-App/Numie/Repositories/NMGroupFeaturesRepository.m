#import "NMGroupFeaturesRepository.h"
#import "NMAPIClient.h"
#import "NMAccountRepository.h"
@implementation NMGroupFeaturesRepository
- (NSURLSessionDataTask *)loadGroup:(NSInteger)group component:(NSString *)component query:(NSString *)query completion:(NMCommunityResponse)c {
    return [NMAPIClient requestPath:[NSString stringWithFormat:@"/api/v1/groups/%ld/%@%@",(long)group,component,query?:@""] method:@"GET" body:nil completion:^(NSDictionary *r,NSInteger status,NSString *failure){c(r,NMAccountError(r,status,failure));}];
}
- (void)saveGroup:(NSInteger)group component:(NSString *)component method:(NSString *)method values:(NSDictionary *)values completion:(NMCommunityResponse)c {
    [NMAPIClient requestPath:[NSString stringWithFormat:@"/api/v1/groups/%ld/%@",(long)group,component] method:method body:values completion:^(NSDictionary *r,NSInteger status,NSString *failure){c(r,NMAccountError(r,status,failure));}];
}
@end
