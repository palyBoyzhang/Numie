#import "NMGroupManagementViewModel.h"
@interface NMGroupManagementViewModel ()
@property(nonatomic, readwrite) NSInteger groupID, page, total, members, banned;
@property(nonatomic, strong, readwrite) NSDictionary *group;
@property(nonatomic, strong, readwrite) NSArray *people;
@property(nonatomic, readwrite) BOOL loading, working, hasMore;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic, strong) NMGroupManagementRepository *repository;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic) NSUInteger generation;
@property(nonatomic, readwrite) NSInteger requestedPage;
@end
@implementation NMGroupManagementViewModel
- (instancetype)initWithGroup:(NSInteger)identifier {
    if ((self = [super init])) {
        _groupID = identifier;
        _tab = @"members";
        _query = @"";
        _people = @[];
        _group = @{};
        _page = 1;
        _repository = NMGroupManagementRepository.new;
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
    NSUInteger generation = ++self.generation;
    __weak typeof(self) w = self;
    self.task = [self.repository members:self.groupID
                                     tab:self.tab
                                    page:page
                                   query:self.query
                              completion:^(NSDictionary *r, NSError *e) {
                                  if (generation != w.generation)
                                      return;
                                  w.loading = NO;
                                  w.error = e;
                                  if (!e) {
                                      w.group = NMDictionary(r[@"group"]);
                                      w.people = NMArray(r[@"people"]);
                                      w.page = NMInteger(r[@"page"]);
                                      w.total = NMInteger(r[@"total"]);
                                      w.members = NMInteger(r[@"members"]);
                                      w.banned = NMInteger(r[@"banned"]);
                                      w.hasMore = [r[@"hasMore"] boolValue];
                                  }
                                  [w changed];
                              }];
}
- (void)action:(NSString *)action
        member:(NSInteger)person
        reason:(NSString *)reason
    completion:(void (^)(BOOL))completion {
    if (self.working)
        return;
    [self cancel];
    self.working = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository action:action
                     member:person
                      group:self.groupID
                     reason:reason
                 completion:^(NSDictionary *r, NSError *e) {
                     w.working = NO;
                     w.error = e;
                     if (!e && ![action isEqual:@"transfer"])
                         [w refresh];
                     else
                         [w changed];
                     completion(!e);
                 }];
}
@end
