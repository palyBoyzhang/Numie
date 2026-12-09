#import "NMCommunicationRepository.h"
#import "NMAPIClient.h"
#import "NMAppStore.h"
@implementation NMCommunicationRepository
- (NSURLSessionDataTask *)request:(NSString *)path
                           method:(NSString *)method
                             body:(NSDictionary *)body
                       completion:(NMCommunicationResponse)completion {
    NSUInteger version = NMAppStore.shared.version;
    return [NMAPIClient requestPath:path
                             method:method
                               body:body
                         completion:^(NSDictionary *r, NSInteger status, NSString *failure) {
                             NSError *error = NMAccountError(r, status, failure);
                             if (!error && r[@"conversations"])
                                 [NMAppStore.shared acceptServerSnapshot:@{@"conversations" : r[@"conversations"]}
                                                      requestedAtVersion:version];
                             completion(r, error);
                         }];
}
- (void)setArchived:(BOOL)archived person:(NSInteger)person completion:(NMCommunicationResponse)completion {
    [self request:[NSString stringWithFormat:@"/api/v1/conversations/%ld/archive", (long)person]
            method:archived ? @"PUT" : @"DELETE"
              body:@{}
        completion:completion];
}
- (NSURLSessionDataTask *)inbox:(NMCommunicationResponse)completion {
    return [self request:@"/api/v1/conversations" method:@"GET" body:nil completion:completion];
}
- (NSURLSessionDataTask *)messages:(NSInteger)person
                            before:(NSString *)before
                        completion:(NMCommunicationResponse)completion {
    NSString *path = [NSString stringWithFormat:@"/api/v1/people/%ld/messages", (long)person];
    if (before.length)
        path = [path stringByAppendingFormat:@"?before=%@", [before stringByAddingPercentEncodingWithAllowedCharacters:
                                                                        NSCharacterSet.URLQueryAllowedCharacterSet]];
    return [self request:path method:@"GET" body:nil completion:completion];
}
- (void)send:(NSString *)text
            to:(NSInteger)person
      clientID:(NSString *)clientID
    completion:(NMCommunicationResponse)completion {
    [self request:[NSString stringWithFormat:@"/api/v1/people/%ld/messages", (long)person]
            method:@"POST"
              body:@{@"text" : text, @"clientId" : clientID}
        completion:completion];
}
- (NSURLSessionDataTask *)liveFeed:(NSString *)scope
                          category:(NSString *)category
                        completion:(NMCommunicationResponse)completion {
    NSString *path = [NSString
        stringWithFormat:@"/api/v1/live-rooms?scope=%@&category=%@",
                         [scope stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet
                                                                                       .URLQueryAllowedCharacterSet],
                         [category
                             stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet
                                                                                    .URLQueryAllowedCharacterSet]];
    return [self request:path method:@"GET" body:nil completion:completion];
}
- (NSURLSessionDataTask *)roomComments:(NSInteger)identifier completion:(NMCommunicationResponse)c {return [self request:[NSString stringWithFormat:@"/api/v1/live-rooms/%ld/comments",(long)identifier] method:@"GET" body:nil completion:c];}
- (void)sendRoomComment:(NSString *)text room:(NSInteger)identifier clientID:(NSString *)client completion:(NMCommunicationResponse)c {[self request:[NSString stringWithFormat:@"/api/v1/live-rooms/%ld/comments",(long)identifier] method:@"POST" body:@{@"text":text,@"clientId":client} completion:c];}
- (NSURLSessionDataTask *)liveRoom:(NSInteger)identifier completion:(NMCommunicationResponse)c {return [self request:[NSString stringWithFormat:@"/api/v1/live-rooms/%ld",(long)identifier] method:@"GET" body:nil completion:c];}
- (void)wallet:(NMCommunicationResponse)completion {
    NSUInteger version = NMAppStore.shared.version;
    [self request:@"/api/v1/wallet"
            method:@"GET"
              body:nil
        completion:^(NSDictionary *r, NSError *e) {
            if (!e)
                [NMAppStore.shared acceptServerSnapshot:@{@"balance" : r[@"balance"] ?: @0} requestedAtVersion:version];
            completion(r, e);
        }];
}
- (void)logout:(NMRepositoryCompletion)completion {
    [self request:@"/api/v1/auth/logout"
            method:@"POST"
              body:@{}
        completion:^(NSDictionary *r, NSError *e) {
            if (!e)
                [NMAppStore.shared reset];
            completion(e);
        }];
}
@end
