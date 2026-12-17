#import "NMSocialRepository.h"
#import "NMAPIClient.h"
#import "NMAccountRepository.h"
#import "NMAppStore.h"
@implementation NMSocialRepository
- (NSURLSessionDataTask *)list:(NSString *)path
                           key:(NSString *)key
                    completion:(void (^)(NSArray<NMPerson *> *, NSError *))completion {
    return [NMAPIClient requestPath:path
                             method:@"GET"
                               body:nil
                         completion:^(NSDictionary *json, NSInteger status, NSString *failure) {
                             NSError *error = NMAccountError(json, status, failure);
                             NSMutableArray *people = NSMutableArray.new;
                             if (!error)
                                 for (NSDictionary *p in NMArray(json[key]))
                                     [people addObject:[[NMPerson alloc] initWithJSON:p]];
                             completion(people, error);
                         }];
}
- (NSURLSessionDataTask *)discover:(NSDictionary *)filters
                        completion:(void (^)(NSArray<NMPerson *> *, NSError *))completion {
    NSURLComponents *url = NSURLComponents.new;
    NSMutableArray *query = NSMutableArray.new;
    for (NSString *key in filters)
        [query addObject:[NSURLQueryItem queryItemWithName:key value:filters[key]]];
    url.queryItems = query;
    return [self list:[@"/api/v1/people/discover?" stringByAppendingString:url.percentEncodedQuery ?: @""]
                  key:@"people"
           completion:completion];
}
- (NSURLSessionDataTask *)connections:(void (^)(NSArray<NMPerson *> *, NSError *))completion {
    return [self list:@"/api/v1/people/connections" key:@"connections" completion:completion];
}
- (NSURLSessionDataTask *)profile:(NSInteger)identifier completion:(void (^)(NMPerson *, NSError *))completion {
    return [NMAPIClient
        requestPath:[NSString stringWithFormat:@"/api/v1/people/%ld/profile", (long)identifier]
             method:@"GET"
               body:nil
         completion:^(NSDictionary *json, NSInteger status, NSString *failure) {
             NSError *error = NMAccountError(json, status, failure);
             completion(error ? nil : [[NMPerson alloc] initWithJSON:NMDictionary(json[@"person"])], error);
         }];
}
- (void)mutate:(NSInteger)identifier
      resource:(NSString *)resource
        method:(NSString *)method
    completion:(NMRepositoryCompletion)completion {
    [NMAPIClient requestPath:[NSString stringWithFormat:@"/api/v1/people/%ld/%@", (long)identifier, resource]
                      method:method
                        body:@{}
                  completion:^(NSDictionary *json, NSInteger status, NSString *failure) {
                      NSError *error = NMAccountError(json, status, failure);
                      if (!error)
                          [NMAppStore.shared acceptPatch:json];
                      completion(error);
                  }];
}
- (void)changeFriend:(NSInteger)identifier method:(NSString *)method completion:(NMRepositoryCompletion)completion {
    [self mutate:identifier resource:@"friend" method:method completion:completion];
}
- (void)block:(NSInteger)identifier completion:(NMRepositoryCompletion)completion {
    [self mutate:identifier resource:@"block" method:@"PUT" completion:completion];
}
- (NSURLSessionDataTask *)blockedPeople:(BOOL)hostsOnly before:(NSString *)cursor completion:(void (^)(NSDictionary *,NSError *))completion {
 NSString *path=hostsOnly?@"/api/v1/me/blocked-live":@"/api/v1/me/blocked-users";
 if(cursor.length) {NSURLComponents *components=NSURLComponents.new;components.queryItems=@[[NSURLQueryItem queryItemWithName:@"before" value:cursor]];path=[path stringByAppendingFormat:@"?%@",components.percentEncodedQuery];}
 return [NMAPIClient requestPath:path method:@"GET" body:nil completion:^(NSDictionary *json,NSInteger status,NSString *failure){completion(json,NMAccountError(json,status,failure));}];
}
- (void)unblock:(NSInteger)identifier completion:(NMRepositoryCompletion)completion {
 [self mutate:identifier resource:@"block" method:@"DELETE" completion:completion];
}
@end
