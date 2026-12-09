#import "NMDataExportRepository.h"
#import "NMAPIClient.h"
@implementation NMDataExportRepository
- (void)request:(NSString *)path
         method:(NSString *)method
         values:(NSDictionary *)values
     completion:(NMAccountSecurityResponse)c {
    [NMAPIClient requestPath:path
                      method:method
                        body:values
                  completion:^(NSDictionary *r, NSInteger status, NSString *failure) {
                      c(r, NMAccountError(r, status, failure));
                  }];
}
- (void)list:(NMAccountSecurityResponse)c {
    [self request:@"/api/v1/me/exports" method:@"GET" values:nil completion:c];
}
- (void)create:(NSDictionary *)v completion:(NMAccountSecurityResponse)c {
    [self request:@"/api/v1/me/exports" method:@"POST" values:v completion:c];
}
- (void)grant:(NSString *)identifier values:(NSDictionary *)v completion:(NMAccountSecurityResponse)c {
    [self request:[NSString stringWithFormat:@"/api/v1/me/exports/%@/access", identifier]
            method:@"POST"
            values:v
        completion:c];
}
- (void)revoke:(NSString *)identifier completion:(NMAccountSecurityResponse)c {
    [self request:[@"/api/v1/me/exports/" stringByAppendingString:identifier] method:@"DELETE" values:@{} completion:c];
}
@end
