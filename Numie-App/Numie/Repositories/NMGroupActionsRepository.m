#import "NMGroupActionsRepository.h"
#import "NMAPIClient.h"
#import "NMAccountRepository.h"
#import "NMAppStore.h"
@implementation NMGroupActionsRepository
- (void)mutate:(NSInteger)group action:(NSString *)action method:(NSString *)method body:(NSDictionary *)body completion:(NMCommunityResponse)c {
    NSUInteger version=NMAppStore.shared.version;
    [NMAPIClient requestPath:[NSString stringWithFormat:@"/api/v1/groups/%ld/%@",(long)group,action] method:method body:body completion:^(NSDictionary *r,NSInteger status,NSString *failure){
        NSError *e=NMAccountError(r,status,failure);if(!e)[NMAppStore.shared acceptServerSnapshot:r requestedAtVersion:version];c(r,e);
    }];
}
- (void)setBlocked:(BOOL)blocked group:(NSInteger)group completion:(NMCommunityResponse)c { [self mutate:group action:@"block" method:blocked?@"PUT":@"DELETE" body:@{} completion:c]; }
- (void)dissolve:(NSInteger)group completion:(NMCommunityResponse)c { [self mutate:group action:@"dissolve" method:@"POST" body:@{@"confirmation":@"DISSOLVE"} completion:c]; }
- (NSURLSessionDataTask *)blockedGroups:(NMCommunityResponse)c {
    return [NMAPIClient requestPath:@"/api/v1/me/blocked-groups" method:@"GET" body:nil completion:^(NSDictionary *r,NSInteger status,NSString *failure){c(r,NMAccountError(r,status,failure));}];
}
@end
