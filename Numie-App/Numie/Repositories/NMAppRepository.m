#import "NMLocalization.h"
#import "NMAppRepository.h"
#import "NMAPIClient.h"
#import "NMAppStore.h"
static NSError *NMResponseError(NSDictionary *result, NSInteger status, NSString *failure) {
    if (!failure.length && status >= 200 && status < 300)
        return nil;
    NSString *text = failure.length ? failure : NMString(result[@"error"]);
    return [NSError
        errorWithDomain:@"Numie.API"
                   code:status
               userInfo:@{NSLocalizedDescriptionKey : text.length ? text : NML(@"Something went wrong. Please try again.")}];
}
@interface NMAppRepository ()
@property(nonatomic, copy) NSString *flightIdentity;
@property(nonatomic, strong) NSMutableArray<NMRepositoryCompletion> *callbacks;
@property(nonatomic, strong) NMSnapshot *typedSnapshot;
@property(nonatomic) NSUInteger typedVersion;
@end
@implementation NMAppRepository
+ (instancetype)shared {
    static NMAppRepository *r;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        r = self.new;
    });
    return r;
}
- (NMSnapshot *)current {
    NSDictionary *json = NMAppStore.shared.snapshot;
    if (!self.typedSnapshot || self.typedVersion != NMAppStore.shared.version) {
        self.typedSnapshot = [[NMSnapshot alloc] initWithJSON:json];
        self.typedVersion = NMAppStore.shared.version;
    }
    return self.typedSnapshot;
}
- (void)refresh:(NMRepositoryCompletion)completion {
    NSString *identity = [NMAPIClient token] ?: @"";
    if (self.callbacks && [self.flightIdentity isEqual:identity]) {
        [self.callbacks addObject:[completion copy]];
        return;
    }
    NSMutableArray *callbacks = [NSMutableArray arrayWithObject:[completion copy]];
    self.callbacks = callbacks;
    self.flightIdentity = identity;
    (void)NMAppStore.shared.snapshot;
    NSUInteger version = NMAppStore.shared.version;
    [NMAPIClient
        requestPath:@"/api/v1/bootstrap"
             method:@"GET"
               body:nil
         completion:^(NSDictionary *result, NSInteger status, NSString *failure) {
             NSError *error = NMResponseError(result, status, failure);
             if (!error && ![identity isEqual:([NMAPIClient token] ?: @"")])
                 error = [NSError
                     errorWithDomain:@"Numie.API"
                                code:409
                            userInfo:@{NSLocalizedDescriptionKey : NML(@"Your account changed. Please try again.")}];
             if (!error)
                 [NMAppStore.shared acceptServerSnapshot:result requestedAtVersion:version];
             if (self.callbacks == callbacks)
                 self.callbacks = nil;
             for (NMRepositoryCompletion callback in callbacks)
                 callback(error);
         }];
}
@end
@implementation NMNotificationRepository
- (NSURLSessionDataTask *)fetch:(void (^)(NSArray<NMNotice *> *, NSError *))completion {
    return [NMAPIClient requestPath:@"/api/v1/notifications"
                             method:@"GET"
                               body:nil
                         completion:^(NSDictionary *result, NSInteger status, NSString *failure) {
                             NSError *error = NMResponseError(result, status, failure);
                             NSMutableArray *items = NSMutableArray.new;
                             if (!error) {
                                 for (NSDictionary *json in NMArray(result[@"notifications"]))
                                     [items addObject:[[NMNotice alloc] initWithJSON:json]];
                                 [NMAppStore.shared acceptPatch:@{@"notificationUnread" : result[@"unread"] ?: @0}];
                             }
                             completion(items, error);
                         }];
}
- (void)markRead:(NMNotice *)notice completion:(NMRepositoryCompletion)completion {
    [NMAPIClient requestPath:[NSString stringWithFormat:@"/api/v1/notifications/%ld/read", (long)notice.identifier]
                      method:@"PATCH"
                        body:@{}
                  completion:^(NSDictionary *result, NSInteger status, NSString *failure) {
                      completion(NMResponseError(result, status, failure));
                  }];
}
- (void)markAllRead:(NMRepositoryCompletion)completion {
    [NMAPIClient requestPath:@"/api/v1/notifications/read-all"
                      method:@"PATCH"
                        body:@{}
                  completion:^(NSDictionary *result, NSInteger status, NSString *failure) {
                      NSError *error = NMResponseError(result, status, failure);
                      if (!error)
                          [NMAppStore.shared acceptPatch:@{@"notificationUnread" : @0}];
                      completion(error);
                  }];
}
@end
