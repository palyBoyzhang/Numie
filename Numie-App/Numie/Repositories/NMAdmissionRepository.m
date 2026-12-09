#import "NMAdmissionRepository.h"
#import "NMAPIClient.h"
#import "NMAccountRepository.h"
#import "NMAppStore.h"
@implementation NMAdmissionRepository
- (NSURLSessionDataTask *)request:(NSString *)path
                           method:(NSString *)method
                             body:(NSDictionary *)body
                       completion:(NMCommunityResponse)completion {
    NSUInteger version = NMAppStore.shared.version;
    return [NMAPIClient requestPath:path
                             method:method
                               body:body
                         completion:^(NSDictionary *r, NSInteger status, NSString *failure) {
                             NSError *e = NMAccountError(r, status, failure);
                             if (!e && r[@"authenticated"])
                                 [NMAppStore.shared acceptServerSnapshot:r requestedAtVersion:version];
                             completion(r, e);
                         }];
}
- (NSURLSessionDataTask *)waitlist:(NSInteger)event completion:(NMCommunityResponse)completion {
    return [self request:[NSString stringWithFormat:@"/api/v1/events/%ld/waitlist", (long)event]
                  method:@"GET"
                    body:nil
              completion:completion];
}
- (void)waitlist:(NSInteger)event
          guests:(NSInteger)guests
           leave:(BOOL)leave
      completion:(NMCommunityResponse)completion {
    [self request:[NSString stringWithFormat:@"/api/v1/events/%ld/waitlist", (long)event]
            method:leave ? @"DELETE" : @"PUT"
              body:leave ? @{} : @{@"guests" : @(guests)}
        completion:completion];
}
- (NSURLSessionDataTask *)roster:(NSInteger)event
                             tab:(NSString *)tab
                            page:(NSInteger)page
                           query:(NSString *)query
                      completion:(NMCommunityResponse)completion {
    NSURLComponents *c = NSURLComponents.new;
    c.path = [NSString stringWithFormat:@"/api/v1/events/%ld/manage", (long)event];
    c.queryItems = @[
        [NSURLQueryItem queryItemWithName:@"tab" value:tab],
        [NSURLQueryItem queryItemWithName:@"page" value:@(page).stringValue],
        [NSURLQueryItem queryItemWithName:@"q" value:query ?: @""]
    ];
    return [self request:c.string method:@"GET" body:nil completion:completion];
}
- (void)check:(NSInteger)event code:(NSString *)code undo:(BOOL)undo completion:(NMCommunityResponse)completion {
    [self request:[NSString stringWithFormat:@"/api/v1/events/%ld/check-in", (long)event]
            method:undo ? @"DELETE" : @"POST"
              body:@{@"code" : code}
        completion:completion];
}
- (void)promote:(NSInteger)person event:(NSInteger)event completion:(NMCommunityResponse)completion {
    [self request:[NSString stringWithFormat:@"/api/v1/events/%ld/waitlist/%ld/confirm", (long)event, (long)person]
            method:@"POST"
              body:@{}
        completion:completion];
}
@end
