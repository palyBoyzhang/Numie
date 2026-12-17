#import "NMLocalization.h"
#import "NMCommunityRepository.h"
#import "NMAPIClient.h"
#import "NMAccountRepository.h"
#import "NMAppStore.h"
@interface NMCommunityRepository ()
- (void)mutate:(NSString *)path
           method:(NSString *)method
             body:(NSDictionary *)body
    authoritative:(NSArray<NSString *> *)keys
       completion:(NMCommunityResponse)completion;
- (NSURLSessionDataTask *_Nullable)read:(NSString *)path completion:(NMCommunityResponse)completion;

@property(nonatomic, strong) NSMutableArray<void (^)(void)> *queue;
@end
@implementation NMCommunityRepository
- (NSURLSessionDataTask *)members:(NSInteger)identifier page:(NSInteger)page completion:(NMCommunityResponse)completion {
 return [self read:[NSString stringWithFormat:@"/api/v1/groups/%ld/members?page=%ld",(long)identifier,(long)page] completion:completion];
}
+ (instancetype)shared {
    static NMCommunityRepository *r;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        r = self.new;
        r.queue = NSMutableArray.new;
    });
    return r;
}
- (NSURLSessionDataTask *)read:(NSString *)path completion:(NMCommunityResponse)completion {
    return [NMAPIClient requestPath:path
                             method:@"GET"
                               body:nil
                         completion:^(NSDictionary *json, NSInteger status, NSString *failure) {
                             completion(json, NMAccountError(json, status, failure));
                         }];
}
- (NSURLSessionDataTask *)resource:(NMCommunityResourceKind)kind
                        identifier:(NSInteger)identifier
                        completion:(NMCommunityResponse)completion {
    NSString *path = kind == NMCommunityMembers
                         ? [NSString stringWithFormat:@"/api/v1/groups/%ld/members", (long)identifier]
                         : [NSString stringWithFormat:@"/api/v1/events/%ld/%@", (long)identifier,
                                                      kind == NMCommunityCalendar    ? @"calendar"
                                                      : kind == NMCommunityTicket    ? @"registration"
                                                      : kind == NMCommunityAttendees ? @"attendees"
                                                                                     : @"content"];
    return [self read:path completion:completion];
}
- (NSURLSessionDataTask *)calendarPlans:(NMCommunityResponse)completion {
    return [self read:@"/api/v1/me/calendar" completion:completion];
}
- (void)saveEntity:(BOOL)group
        identifier:(NSInteger)identifier
            values:(NSDictionary *)values
        completion:(NMCommunityResponse)completion {
    NSString *path = [@"/api/v1/" stringByAppendingString:group ? @"groups" : @"events"];
    if (identifier)
        path = [path stringByAppendingFormat:@"/%ld", (long)identifier];
    [self mutate:path
               method:identifier ? @"PATCH" : @"POST"
                 body:values
        authoritative:group ? @[ @"groups", @"joined" ] : @[ @"events" ]
           completion:completion];
}
- (void)saveDraft:(NSDictionary *)draft completion:(NMCommunityResponse)completion {
    [self mutate:@"/api/v1/me/draft"
               method:@"PUT"
                 body:@{@"draft" : draft ?: NSNull.null}
        authoritative:@[ @"draft" ]
           completion:completion];
}
- (void)registration:(NSInteger)identifier
              guests:(NSInteger)guests
              cancel:(BOOL)cancel
          completion:(NMCommunityResponse)completion {
    [self mutate:[NSString stringWithFormat:@"/api/v1/events/%ld/registration", (long)identifier]
               method:cancel ? @"DELETE" : @"PUT"
                 body:cancel ? @{} : @{@"guests" : @(guests)}
        authoritative:@[ @"events", @"going", @"waitlisted", @"notificationUnread" ]
           completion:completion];
}
- (void)membership:(NSInteger)identifier joined:(BOOL)joined completion:(NMCommunityResponse)completion {
    [self mutate:[NSString stringWithFormat:@"/api/v1/groups/%ld/membership", (long)identifier]
               method:joined ? @"PUT" : @"DELETE"
                 body:@{}
        authoritative:@[ @"groups", @"joined" ]
           completion:completion];
}
- (void)cancelEvent:(NSInteger)identifier completion:(NMCommunityResponse)completion {
    [self mutate:[NSString stringWithFormat:@"/api/v1/events/%ld", (long)identifier]
               method:@"PATCH"
                 body:@{@"status" : @"cancelled"}
        authoritative:@[ @"events", @"notificationUnread" ]
           completion:completion];
}
- (void)mutate:(NSString *)path
           method:(NSString *)method
             body:(NSDictionary *)body
    authoritative:(NSArray *)keys
       completion:(NMCommunityResponse)completion {
    if (!self.queue)
        self.queue = NSMutableArray.new;
    NSString *identity = [NMAPIClient token] ?: @"";
    __weak typeof(self) weakSelf = self;
    void (^operation)(void) = ^{
        NMCommunityRepository *repository = weakSelf;
        if (!repository)
            return;
        if (![identity isEqual:([NMAPIClient token] ?: @"")]) {
            completion(nil,
                       [NSError
                           errorWithDomain:@"Numie.Community"
                                      code:409
                                  userInfo:@{NSLocalizedDescriptionKey : NML(@"Your account changed. Please try again.")}]);
            [repository finish];
            return;
        }
        NSUInteger version = NMAppStore.shared.version;
        [NMAPIClient requestPath:path
                          method:method
                            body:body
                      completion:^(NSDictionary *json, NSInteger status, NSString *failure) {
                          NSError *error = NMAccountError(json, status, failure);
                          if (!error) {
                              [NMAppStore.shared acceptServerSnapshot:json requestedAtVersion:version];
                              NSMutableDictionary *patch = NSMutableDictionary.new;
                              for (NSString *key in keys)
                                  if (json[key])
                                      patch[key] = json[key];
                              [NMAppStore.shared acceptPatch:patch];
                          }
                          completion(json, error);
                          [repository finish];
                      }];
    };
    [self.queue addObject:[operation copy]];
    if (self.queue.count == 1)
        operation();
}
- (void)finish {
    if (self.queue.count)
        [self.queue removeObjectAtIndex:0];
    if (self.queue.count)
        self.queue.firstObject();
}
@end
