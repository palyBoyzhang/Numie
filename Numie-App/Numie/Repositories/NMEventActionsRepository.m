#import "NMEventActionsRepository.h"
#import "NMAPIClient.h"
#import "NMAccountRepository.h"
#import "NMAppStore.h"
@implementation NMEventActionsRepository
- (void)setBlocked:(BOOL)blocked event:(NSInteger)event completion:(NMCommunityResponse)c {
 NSUInteger version=NMAppStore.shared.version;[NMAPIClient requestPath:[NSString stringWithFormat:@"/api/v1/events/%ld/block",(long)event] method:blocked?@"PUT":@"DELETE" body:@{} completion:^(NSDictionary *r,NSInteger status,NSString *failure){NSError *e=NMAccountError(r,status,failure);if(!e)[NMAppStore.shared acceptServerSnapshot:r requestedAtVersion:version];c(r,e);}];
}
- (NSURLSessionDataTask *)blockedEvents:(NMCommunityResponse)c {return [NMAPIClient requestPath:@"/api/v1/me/blocked-events" method:@"GET" body:nil completion:^(NSDictionary *r,NSInteger status,NSString *failure){c(r,NMAccountError(r,status,failure));}];}
@end
