#import "NMLocalization.h"
#import "NMAccountRepository.h"
#import "NMAPIClient.h"
#import "NMAppStore.h"
NSError *NMAccountError(NSDictionary *result, NSInteger status, NSString *failure) {
    if (!failure.length && status >= 200 && status < 300)
        return nil;
    NSString *text = failure.length ? failure : NMString(result[@"error"]);
    return [NSError
        errorWithDomain:@"Numie.Account"
                   code:status
               userInfo:@{NSLocalizedDescriptionKey : text.length ? text : NML(@"Something went wrong. Please try again.")}];
}
@implementation NMAccountRepository
- (void)request:(NSString *)path
         method:(NSString *)method
           body:(NSDictionary *)body
     completion:(NMRepositoryCompletion)completion {
    [NMAPIClient requestPath:path
                      method:method
                        body:body
                  completion:^(NSDictionary *result, NSInteger status, NSString *failure) {
                      NSError *error = NMAccountError(result, status, failure);
                      if (!error)
                          [NMAppStore.shared acceptPatch:result];
                      completion(error);
                  }];
}
- (void)authenticateEmail:(NSString *)email
                 password:(NSString *)password
                  profile:(NSDictionary *)profile
               completion:(NMRepositoryCompletion)completion {
    NSMutableDictionary *body = [@{
        @"email" : [email stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]
            .lowercaseString,
        @"password" : password
    } mutableCopy];
    if (profile)
        body[@"profile"] = profile;
    [self request:profile ? @"/api/v1/auth/register" : @"/api/v1/auth/login"
            method:@"POST"
              body:body
        completion:completion];
}
- (void)completeProfile:(NSDictionary *)profile completion:(NMRepositoryCompletion)completion {
    [self request:@"/api/v1/me/onboarding" method:@"PATCH" body:@{@"profile":profile} completion:completion];
}
- (void)saveField:(NSString *)field value:(id)value completion:(NMRepositoryCompletion)completion {
    [self request:@"/api/v1/me/profile"
            method:@"PATCH"
              body:@{@"field" : field, @"value" : value}
        completion:completion];
}
- (void)saveAccount:(NSDictionary *)account completion:(NMRepositoryCompletion)completion {
    NSString *identity = [NMAPIClient token] ?: @"";
    NSDictionary *previous = NMAppStore.shared.snapshot;
    [NMAPIClient requestPath:@"/api/v1/me/account"
                      method:@"PATCH"
                        body:account
                  completion:^(NSDictionary *result, NSInteger status, NSString *failure) {
                      NSError *error = NMAccountError(result, status, failure);
                      if (!error) {
                          if (![identity isEqual:([NMAPIClient token] ?: @"")]) {
                              if (![NMAppStore.shared adoptCredentialAfterAccountUpdateFrom:identity])
                                  [NMAppStore.shared acceptPatch:previous];
                          }
                          [NMAppStore.shared acceptPatch:result];
                      }
                      completion(error);
                  }];
}
- (void)saveSettings:(NSDictionary *)settings completion:(NMRepositoryCompletion)completion {
    [NMAPIClient requestPath:@"/api/v1/me/settings" method:@"PATCH" body:settings completion:^(NSDictionary *result,NSInteger status,NSString *failure){
        NSError *error=NMAccountError(result,status,failure);
        if(!error){NSMutableDictionary *merged=[NMDictionary(NMAppStore.shared.snapshot[@"settings"]) mutableCopy];NSDictionary *saved=NMDictionary(result[@"settings"]);for(NSString *key in settings)if(saved[key])merged[key]=saved[key];[NMAppStore.shared acceptPatch:@{@"settings":merged}];}
        completion(error);
    }];
}
- (void)choosePortrait:(NSInteger)preset completion:(NMRepositoryCompletion)completion {
    [self request:@"/api/v1/me/avatar/preset" method:@"POST" body:@{@"preset" : @(preset)} completion:completion];
}
- (void)removePortrait:(NMRepositoryCompletion)completion {
    [self request:@"/api/v1/me/avatar" method:@"DELETE" body:@{} completion:completion];
}
@end
