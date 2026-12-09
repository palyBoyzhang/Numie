#import "NMContentRepository.h"
#import "NMAPIClient.h"
@implementation NMContentRepository
- (NSURLSessionDataTask *)request:(NSString *)path
                           method:(NSString *)method
                             body:(NSDictionary *)body
                       completion:(NMContentResponse)c {
    return [NMAPIClient requestPath:path
                             method:method
                               body:body
                         completion:^(NSDictionary *r, NSInteger status, NSString *e) {
                             c(r, NMAccountError(r, status, e));
                         }];
}
- (NSURLSessionDataTask *)content:(NSInteger)event
                           before:(NSString *)before
                           photos:(BOOL)photos
                       completion:(NMContentResponse)c {
    NSString *path = [NSString stringWithFormat:@"/api/v1/events/%ld/content", (long)event];
    if (before.length)
        path = [path stringByAppendingFormat:@"?%@=%@", photos ? @"beforePhoto" : @"beforeComment",
                                             [before stringByAddingPercentEncodingWithAllowedCharacters:
                                                         NSCharacterSet.URLQueryAllowedCharacterSet]];
    return [self request:path method:@"GET" body:nil completion:c];
}
- (void)setLiked:(BOOL)liked comment:(NSInteger)identifier completion:(NMContentResponse)c {
 [self request:[NSString stringWithFormat:@"/api/v1/comments/%ld/like",(long)identifier] method:liked?@"PUT":@"DELETE" body:@{} completion:c];
}
- (void)comment:(NSInteger)event text:(NSString *)text clientID:(NSString *)clientID completion:(NMContentResponse)c {
    [self request:[NSString stringWithFormat:@"/api/v1/events/%ld/comments", (long)event]
            method:@"POST"
              body:@{@"text" : text, @"clientId" : clientID}
        completion:c];
}
- (void)photo:(NSInteger)event
           url:(NSString *)url
       caption:(NSString *)caption
      clientID:(NSString *)clientID
    completion:(NMContentResponse)c {
    [self request:[NSString stringWithFormat:@"/api/v1/events/%ld/photos", (long)event]
            method:@"POST"
              body:@{@"url" : url, @"caption" : caption, @"clientId" : clientID}
        completion:c];
}
- (void)remove:(NSInteger)i photo:(BOOL)p completion:(NMContentResponse)c {
    [self request:[NSString stringWithFormat:@"/api/v1/%@/%ld", p ? @"photos" : @"comments", (long)i]
            method:@"DELETE"
              body:@{}
        completion:c];
}
- (void)report:(NSString *)type
    identifier:(NSInteger)i
        reason:(NSString *)reason
          text:(NSString *)text
      clientID:(NSString *)clientID
    completion:(NMContentResponse)c {
    [self request:@"/api/v1/reports"
            method:@"POST"
              body:@{
                  @"entityType" : type,
                  @"entityId" : @(i),
                  @"reason" : reason,
                  @"body" : text,
                  @"clientId" : clientID
              }
        completion:c];
}
- (void)feedback:(NSString *)text clientID:(NSString *)clientID completion:(NMContentResponse)c {
    [self request:@"/api/v1/feedback" method:@"POST" body:@{@"body" : text, @"clientId" : clientID} completion:c];
}
@end
