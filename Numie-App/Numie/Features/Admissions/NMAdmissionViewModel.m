#import "NMAdmissionViewModel.h"
@interface NMAdmissionViewModel ()
@property(nonatomic, readwrite) NSInteger eventID, page, total;
@property(nonatomic, strong, readwrite) NSArray *people;
@property(nonatomic, strong, readwrite) NSDictionary *summary, *event;
@property(nonatomic, readwrite) BOOL loading, working, hasMore;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic, strong) NMAdmissionRepository *repository;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic) NSUInteger generation;
@property(nonatomic, readwrite) NSInteger requestedPage;
@end
@implementation NMAdmissionViewModel
- (instancetype)initWithEvent:(NSInteger)identifier {
    if ((self = [super init])) {
        _eventID = identifier;
        _tab = @"attendees";
        _query = @"";
        _people = @[];
        _summary = @{};
        _event = @{};
        _page = 1;
        _repository = NMAdmissionRepository.new;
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
- (void)refresh {
    [self loadPage:1];
}
- (void)loadPage:(NSInteger)page {
    if (self.working)
        return;
    [self cancel];
    self.requestedPage = MAX(1, page);
    self.loading = YES;
    self.error = nil;
    [self changed];
    NSUInteger g = ++self.generation;
    __weak typeof(self) w = self;
    self.task = [self.repository roster:self.eventID
                                    tab:self.tab
                                   page:page
                                  query:self.query
                             completion:^(NSDictionary *r, NSError *e) {
                                 if (g != w.generation)
                                     return;
                                 w.loading = NO;
                                 w.error = e;
                                 if (!e) {
                                     w.people = NMArray(r[@"people"]);
                                     w.summary = NMDictionary(r[@"summary"]);
                                     w.event = NMDictionary(r[@"event"]);
                                     w.page = NMInteger(r[@"page"]);
                                     w.total = NMInteger(r[@"total"]);
                                     w.hasMore = [r[@"hasMore"] boolValue];
                                 }
                                 [w changed];
                             }];
}
- (void)check:(NSString *)code undo:(BOOL)undo completion:(void (^)(BOOL, NSDictionary *))completion {
    if (self.working)
        return;
    [self cancel];
    self.working = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository check:self.eventID
                      code:code
                      undo:undo
                completion:^(NSDictionary *r, NSError *e) {
                    w.working = NO;
                    w.error = e;
                    if (!e)
                        [w refresh];
                    else
                        [w changed];
                    completion(!e, NMDictionary(r[@"result"]));
                }];
}
- (void)promote:(NSInteger)person completion:(void (^)(BOOL))completion {
    if (self.working)
        return;
    [self cancel];
    self.working = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository promote:person
                       event:self.eventID
                  completion:^(NSDictionary *r, NSError *e) {
                      w.working = NO;
                      w.error = e;
                      if (!e)
                          [w refresh];
                      else
                          [w changed];
                      completion(!e);
                  }];
}
@end
