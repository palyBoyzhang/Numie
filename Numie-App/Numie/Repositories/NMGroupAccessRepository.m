#import "NMGroupAccessRepository.h"
#import "NMAPIClient.h"
#import "NMAccountRepository.h"
#import "NMAppStore.h"
@implementation NMGroupAccessRepository
- (NSURLSessionDataTask *)load:(NSInteger)group
                           tab:(NSString *)tab
                          page:(NSInteger)page
                         query:(NSString *)query
                    completion:(NMCommunityResponse)c {
    NSURLComponents *url = NSURLComponents.new;
    url.path = [NSString stringWithFormat:@"/api/v1/groups/%ld/access", (long)group];
    url.queryItems = @[
        [NSURLQueryItem queryItemWithName:@"tab" value:tab],
        [NSURLQueryItem queryItemWithName:@"page" value:@(page).stringValue],
        [NSURLQueryItem queryItemWithName:@"q" value:query]
    ];
    return [NMAPIClient requestPath:url.string
                             method:@"GET"
                               body:nil
                         completion:^(NSDictionary *r, NSInteger status, NSString *failure) {
                             c(r, NMAccountError(r, status, failure));
                         }];
}
- (void)mutate:(NSString *)path method:(NSString *)method body:(NSDictionary *)body completion:(NMCommunityResponse)c {
    NSUInteger version = NMAppStore.shared.version;
    [NMAPIClient requestPath:path
                      method:method
                        body:body
                  completion:^(NSDictionary *r, NSInteger status, NSString *failure) {
                      NSError *e = NMAccountError(r, status, failure);
                      if (!e)
                          [NMAppStore.shared acceptServerSnapshot:r requestedAtVersion:version];
                      c(r, e);
                  }];
}
- (void)updateRules:(NSInteger)group values:(NSDictionary *)values completion:(NMCommunityResponse)c {
 [self mutate:[NSString stringWithFormat:@"/api/v1/groups/%ld/access",(long)group] method:@"PATCH" body:values completion:c];
}
- (NSURLSessionDataTask *)welcome:(NSInteger)group notification:(NSInteger)notice completion:(NMCommunityResponse)c {
    NSString *path=[NSString stringWithFormat:@"/api/v1/groups/%ld/welcome",(long)group];
    if (notice>0) path=[path stringByAppendingFormat:@"?notificationId=%ld",(long)notice];
    return [NMAPIClient requestPath:path method:@"GET" body:nil completion:^(NSDictionary *r,NSInteger status,NSString *failure) { c(r,NMAccountError(r,status,failure)); }];
}
- (void)markWelcomeRead:(NSInteger)notice completion:(void (^)(NSError *))c {
    [NMAPIClient requestPath:[NSString stringWithFormat:@"/api/v1/notifications/%ld/read",(long)notice] method:@"PATCH" body:@{} completion:^(NSDictionary *r,NSInteger status,NSString *failure) {
        NSError *e=NMAccountError(r,status,failure);
        if (!e) {
            NSMutableArray *items=NSMutableArray.new;
            for (NSDictionary *item in NMArray(NMAppStore.shared.snapshot[@"notificationItems"])) {
                NSMutableDictionary *copy=item.mutableCopy;
                if (NMInteger(item[@"id"])==notice) copy[@"readAt"]=@"read";
                [items addObject:copy];
            }
            [NMAppStore.shared acceptPatch:@{@"notificationUnread":r[@"unread"] ?: @0,@"notificationItems":items}];
        }
        c(e);
    }];
}
- (void)configure:(NSInteger)group approval:(BOOL)approval completion:(NMCommunityResponse)c {
    [self mutate:[NSString stringWithFormat:@"/api/v1/groups/%ld/access", (long)group]
            method:@"PATCH"
              body:@{@"approval" : @(approval)}
        completion:c];
}
- (void)action:(NSInteger)group
        person:(NSInteger)person
          kind:(NSString *)kind
     operation:(NSString *)operation
    completion:(NMCommunityResponse)c {
    [self mutate:[NSString stringWithFormat:@"/api/v1/groups/%ld/%@/%ld/%@", (long)group, kind, (long)person, operation]
            method:@"POST"
              body:@{}
        completion:c];
}
@end
