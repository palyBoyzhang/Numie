#import "NMGroupManagementRepository.h"
#import "NMAPIClient.h"
#import "NMAccountRepository.h"
#import "NMAppStore.h"
@implementation NMGroupManagementRepository
- (NSURLSessionDataTask *)members:(NSInteger)group
                              tab:(NSString *)tab
                             page:(NSInteger)page
                            query:(NSString *)query
                       completion:(NMCommunityResponse)completion {
    NSURLComponents *c = NSURLComponents.new;
    c.path = [NSString stringWithFormat:@"/api/v1/groups/%ld/manage", (long)group];
    c.queryItems = @[
        [NSURLQueryItem queryItemWithName:@"tab" value:tab],
        [NSURLQueryItem queryItemWithName:@"page" value:@(page).stringValue],
        [NSURLQueryItem queryItemWithName:@"q" value:query]
    ];
    return [NMAPIClient requestPath:c.string
                             method:@"GET"
                               body:nil
                         completion:^(NSDictionary *r, NSInteger status, NSString *failure) {
                             completion(r, NMAccountError(r, status, failure));
                         }];
}
- (void)action:(NSString *)action
        member:(NSInteger)person
         group:(NSInteger)group
        reason:(NSString *)reason
    completion:(NMCommunityResponse)completion {
    NSUInteger version = NMAppStore.shared.version;
    NSMutableDictionary *body = [@{@"reason" : reason ?: @""} mutableCopy];
    if ([action isEqual:@"transfer"])
        body[@"confirmation"] = @"TRANSFER";
    [NMAPIClient
        requestPath:[NSString stringWithFormat:@"/api/v1/groups/%ld/members/%ld/%@", (long)group, (long)person, action]
             method:@"POST"
               body:body
         completion:^(NSDictionary *r, NSInteger status, NSString *failure) {
             NSError *e = NMAccountError(r, status, failure);
             if (!e)
                 [NMAppStore.shared acceptServerSnapshot:r requestedAtVersion:version];
             completion(r, e);
         }];
}
@end
