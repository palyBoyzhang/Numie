#import "NMGroupAccessViewModel.h"
@interface NMGroupAccessViewModel ()
@property(nonatomic, readwrite) NSInteger groupID, page, total;
@property(nonatomic, readwrite) BOOL working, loading, hasMore;
@property(nonatomic, strong, readwrite) NSDictionary *result;
@property(nonatomic, strong, readwrite) NSArray *people;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic, strong) NMGroupAccessRepository *repository;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic) NSUInteger generation;
@property(nonatomic, readwrite) NSInteger requestedPage;
@end
@implementation NMGroupAccessViewModel
- (instancetype)initWithGroup:(NSInteger)group {
    if ((self = [super init])) {
        _groupID = group;
        _tab = @"requests";
        _query = @"";
        _people = @[];
        _result = @{};
        _page = 1;
        _repository = NMGroupAccessRepository.new;
    }
    return self;
}
- (void)dealloc {
    [_task cancel];
}
- (void)changed {
    if (self.onChange)
        self.onChange();
}
- (void)cancel {
    ++self.generation;
    [self.task cancel];
    self.loading = NO;
}
- (void)load:(NSInteger)page {
    if (self.working)
        return;
    [self cancel];
    self.requestedPage = MAX(1, page);
    self.loading = YES;
    self.error = nil;
    [self changed];
    NSUInteger generation = ++self.generation;
    __weak typeof(self) w = self;
    self.task = [self.repository load:self.groupID
                                  tab:self.tab
                                 page:page
                                query:self.query
                           completion:^(NSDictionary *r, NSError *e) {
                               if (w.generation != generation)
                                   return;
                               w.loading = NO;
                               w.error = e;
                               if (!e) {
                                   w.result = r;
                                   w.people = NMArray(r[@"people"]);
                                   w.page = NMInteger(r[@"page"]);
                                   w.total = NMInteger(r[@"total"]);
                                   w.hasMore = [r[@"hasMore"] boolValue];
                               }
                               [w changed];
                           }];
}
- (void)finished:(NSError *)error {
    self.working = NO;
    self.error = error;
    if (error)
        [self changed];
    else
        [self load:1];
}
- (void)updateRules:(NSDictionary *)values {
    if (self.working)
        return;
    [self cancel];
    self.working = YES;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository updateRules:self.groupID
                          values:values
                      completion:^(NSDictionary *r, NSError *e) {
                          [w finished:e];
                      }];
}
- (void)setApproval:(BOOL)approval {
    if (self.working)
        return;
    [self cancel];
    self.working = YES;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository configure:self.groupID
                      approval:approval
                    completion:^(NSDictionary *r, NSError *e) {
                        [w finished:e];
                    }];
}
- (void)action:(NSString *)operation kind:(NSString *)kind person:(NSInteger)person {
    if (self.working)
        return;
    [self cancel];
    self.working = YES;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository action:self.groupID
                     person:person
                       kind:kind
                  operation:operation
                 completion:^(NSDictionary *r, NSError *e) {
                     [w finished:e];
                     if (!e && [operation isEqual:@"accept"] && w.onJoined) w.onJoined(NMDictionary(r[@"welcome"]));
                 }];
}
@end
