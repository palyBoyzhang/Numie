#import "NMAccountSecurityRepository.h"
#import "NMAPIClient.h"
#import "NMAppStore.h"
@implementation NMAccountSecurityRepository
- (void)request:(NSString *)path
         method:(NSString *)method
           body:(NSDictionary *)body
         rotate:(BOOL)rotate
     completion:(NMAccountSecurityResponse)completion {
    NSString *identity = [NMAPIClient token] ?: @"";
    NSDictionary *previous = NMAppStore.shared.snapshot;
    [NMAPIClient requestPath:path
                      method:method
                        body:body
                  completion:^(NSDictionary *r, NSInteger status, NSString *failure) {
                      NSError *error = NMAccountError(r, status, failure);
                      if (!error) {
                          if (rotate && ![identity isEqual:([NMAPIClient token] ?: @"")]) {
                              if (![NMAppStore.shared adoptCredentialAfterAccountUpdateFrom:identity])
                                  [NMAppStore.shared acceptPatch:previous];
                          }
                          if(r[@"authentication"])[NMAppStore.shared acceptPatch:@{@"authentication":r[@"authentication"]}];
                          if (r[@"emailVerified"])
                              [NMAppStore.shared acceptPatch:@{@"emailVerified" : r[@"emailVerified"]}];
                      }
                      completion(r, error);
                  }];
}
- (void)status:(NMAccountSecurityResponse)c {
    [self request:@"/api/v1/me/security/status" method:@"GET" body:nil rotate:NO completion:c];
}
- (void)requestCode:(NSString *)purpose email:(NSString *)email completion:(NMAccountSecurityResponse)c {
    NSString *path = [purpose isEqual:@"reset"]    ? @"/api/v1/auth/password/reset/request"
                     : [purpose isEqual:@"export"] ? @"/api/v1/me/security/export/request"
                     : [purpose isEqual:@"delete"] ? @"/api/v1/me/security/deletion/request"
                                                   : @"/api/v1/me/security/email/request";
    [self request:path
            method:@"POST"
              body:[purpose isEqual:@"reset"] ? @{@"email" : email} : @{}
            rotate:NO
        completion:c];
}
- (void)confirmCode:(NSString *)purpose values:(NSDictionary *)v completion:(NMAccountSecurityResponse)c {
    [self request:[purpose isEqual:@"reset"] ? @"/api/v1/auth/password/reset/confirm"
                                             : @"/api/v1/me/security/email/confirm"
            method:@"POST"
              body:v
            rotate:NO
        completion:c];
}
- (void)changePassword:(NSDictionary *)v completion:(NMAccountSecurityResponse)c {
    [self request:@"/api/v1/me/password" method:@"PATCH" body:v rotate:YES completion:c];
}
- (void)deleteAccount:(NSDictionary *)v completion:(NMAccountSecurityResponse)c {
    [self request:@"/api/v1/me/account"
            method:@"DELETE"
              body:v
            rotate:NO
        completion:^(NSDictionary *r, NSError *e) {
            if (!e) {
                [NMAPIClient clearSession];
                [NMAppStore.shared reset];
            }
            c(r, e);
        }];
}
@end
