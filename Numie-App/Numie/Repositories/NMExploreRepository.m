#import "NMExploreRepository.h"
#import "NMAPIClient.h"
#import "NMAccountRepository.h"
#import "NMAppStore.h"
@implementation NMExploreRepository
- (void)setSaved:(BOOL)saved event:(NSInteger)identifier completion:(NMRepositoryCompletion)completion {
    NSUInteger version = NMAppStore.shared.version;
    [NMAPIClient requestPath:[NSString stringWithFormat:@"/api/v1/events/%ld/favorite", (long)identifier]
                      method:saved ? @"PUT" : @"DELETE"
                        body:@{}
                  completion:^(NSDictionary *json, NSInteger status, NSString *failure) {
                      NSError *error = NMAccountError(json, status, failure);
                      if (!error) {
                          [NMAppStore.shared acceptServerSnapshot:json requestedAtVersion:version];
                          [NMAppStore.shared acceptPatch:@{@"saved" : json[@"saved"] ?: @[]}];
                      }
                      completion(error);
                  }];
}
@end
