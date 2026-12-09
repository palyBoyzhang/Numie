#import "NMSnapshotViewModel.h"
#import "NMAppStore.h"
@interface NMSnapshotViewModel ()
@property(nonatomic, strong) id<NMAppRepositoryProtocol> repository;
@property(nonatomic, readwrite) BOOL loading;
@property(nonatomic, strong, readwrite) NSError *error;
@end
@implementation NMSnapshotViewModel
- (instancetype)initWithRepository:(id<NMAppRepositoryProtocol>)repository {
    if ((self = [super init])) {
        _repository = repository;
        [NSNotificationCenter.defaultCenter addObserver:self
                                               selector:@selector(stateChanged)
                                                   name:NMAppStateDidChange
                                                 object:nil];
    }
    return self;
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (NMSnapshot *)snapshot {
    return self.repository.current;
}
- (void)stateChanged {
    if (self.onChange)
        self.onChange();
}
- (void)refresh {
    if (self.loading)
        return;
    self.loading = YES;
    self.error = nil;
    [self stateChanged];
    __weak typeof(self) weakSelf = self;
    [self.repository refresh:^(NSError *error) {
        weakSelf.loading = NO;
        weakSelf.error = error;
        [weakSelf stateChanged];
    }];
}
@end
@interface NMHomeViewModel ()
@property(nonatomic, readwrite) BOOL switchingFilter;
@property(nonatomic, strong) NMSnapshot *derivedSnapshot;
@property(nonatomic, copy) NSArray<NMEvent *> *derivedUpcoming, *derivedShown;
@property(nonatomic, copy) NSArray<NMGroup *> *derivedGroups;
@end
@implementation NMHomeViewModel
- (instancetype)initWithRepository:(id<NMAppRepositoryProtocol>)repository {
    if ((self = [super initWithRepository:repository]))
        _filter = @"Your groups";
    return self;
}
- (void)stateChanged {
    self.derivedSnapshot = nil;
    [super stateChanged];
}
- (void)setFilter:(NSString *)filter {
    if ([_filter isEqual:filter])
        return;
    _filter = filter.copy;
    self.switchingFilter = YES;
    [self stateChanged];
    __weak typeof(self) weakSelf = self;
    [self refresh];
    // Shared in-flight repository refresh handles rapid changes; latest filter wins.
    [self.repository refresh:^(NSError *error) {
        weakSelf.switchingFilter = NO;
        [weakSelf stateChanged];
    }];
}
- (void)deriveIfNeeded {
    NMSnapshot *snapshot = self.snapshot;
    if (self.derivedSnapshot == snapshot)
        return;
    self.derivedSnapshot = snapshot;
    self.derivedGroups = [self buildGroups];
    self.derivedUpcoming = [self buildUpcoming];
    self.derivedShown = [self buildShown];
}
- (NSArray<NMGroup *> *)joinedGroups {
    [self deriveIfNeeded];
    return self.derivedGroups;
}
- (NSArray<NMEvent *> *)upcoming {
    [self deriveIfNeeded];
    return self.derivedUpcoming;
}
- (NSArray<NMEvent *> *)shownEvents {
    [self deriveIfNeeded];
    return self.derivedShown;
}
- (NSArray<NMGroup *> *)buildGroups {
    NMSnapshot *s = self.snapshot;
    return [s.groups
        filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NMGroup *g, NSDictionary *bindings) {
            return [s.joined containsObject:g.name];
        }]];
}
- (NSArray<NMEvent *> *)buildUpcoming {
    NMSnapshot *s = self.snapshot;
    NSDate *now = NSDate.date;
    NSArray *events = [s.events
        filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NMEvent *e, NSDictionary *bindings) {
            return ![e.status isEqual:@"cancelled"] && [e.startAt compare:now] == NSOrderedDescending && e.startAt &&
                   (e.hosted || [s.joined containsObject:e.groupName] || s.going[@(e.identifier).stringValue]);
        }]];
    return [events sortedArrayUsingComparator:^NSComparisonResult(NMEvent *a, NMEvent *b) {
        return [a.startAt compare:b.startAt];
    }];
}
- (NSArray<NMEvent *> *)buildShown {
    NMSnapshot *s = self.snapshot;
    NSString *filter = self.filter;
    NSDate *now = NSDate.date;
    return [s.events
        filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NMEvent *e, NSDictionary *bindings) {
            BOOL going = s.going[@(e.identifier).stringValue] != nil,
                 past = e.endAt && [e.endAt compare:now] == NSOrderedAscending;
            if ([filter isEqual:@"Past"])
                return past && (e.hosted || going);
            if ([e.status isEqual:@"cancelled"] || past)
                return NO;
            if ([filter isEqual:@"Hosting"])
                return e.hosted;
            if ([filter isEqual:@"Going"])
                return going;
            if ([filter isEqual:@"Saved"])
                return [s.saved containsObject:@(e.identifier)];
            if ([filter isEqual:@"Drafts"])
                return NO;
            return [s.joined containsObject:e.groupName];
        }]];
}
@end
