#import "NMLiveViewModel.h"
@interface NMLiveViewModel ()
@property(nonatomic, strong) id<NMCommunicationRepositoryProtocol> repository;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic, readwrite) NSArray<NMLiveRoom *> *rooms;
@property(nonatomic, readwrite) BOOL loading;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic) NSUInteger generation;
@property(nonatomic,strong) NSMutableSet<NSNumber *> *blockedHosts;
@end
@implementation NMLiveViewModel
- (instancetype)initWithRepository:(id<NMCommunicationRepositoryProtocol>)r {
    if ((self = [super init])) {
        _repository = r;
        _scope = @"For you";
        _category = @"All";
        _rooms = @[];
        _blockedHosts = NSMutableSet.new;
    }
    return self;
}
- (void)dealloc {
    [_task cancel];
}
- (void)cancel {
    ++self.generation;
    [self.task cancel];
    self.loading = NO;
}
- (void)filterScope:(NSString *)scope category:(NSString *)category {
    if ([scope isEqual:self.scope] && [category isEqual:self.category])
        return;
    [self cancel];
    self.scope = scope;
    self.category = category;
    self.rooms = @[];
    [self refresh];
}
- (void)removeHost:(NSInteger)host {
 [self.blockedHosts addObject:@(host)];
 self.rooms=[self.rooms filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NMLiveRoom *room,NSDictionary *bindings){return room.hostID!=host;}]];
 if(self.onChange)self.onChange();
}
- (void)refresh {
    if (self.loading)
        return;
    self.loading = YES;
    self.error = nil;
    if (self.onChange)
        self.onChange();
    NSUInteger generation = ++self.generation;
    __weak typeof(self) w = self;
    self.task = [self.repository liveFeed:self.scope
                                 category:self.category
                               completion:^(NSDictionary *r, NSError *e) {
                                   if (generation != w.generation)
                                       return;
                                   w.loading = NO;
                                   w.error = e;
                                   if (!e) {
                                       NSMutableArray *rooms = NSMutableArray.new;
                                       for (NSDictionary *j in NMArray(r[@"rooms"]))
                                           if (![w.blockedHosts containsObject:@(NMInteger(j[@"hostId"]))]) [rooms addObject:[[NMLiveRoom alloc] initWithJSON:j]];
                                       w.rooms = rooms.copy;
                                   }
                                   if (w.onChange)
                                       w.onChange();
                               }];
}
@end
