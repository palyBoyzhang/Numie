#import "NMMessagingViewModel.h"
#import "NMAppStore.h"
#import "NMSocialRepository.h"
static NSArray *NMConversations(NSArray *json) {
    NSMutableArray *a = NSMutableArray.new;
    for (NSDictionary *j in json)
        [a addObject:[[NMConversation alloc] initWithJSON:j]];
    return a.copy;
}
@interface NMInboxViewModel ()
@property(nonatomic, strong) id<NMCommunicationRepositoryProtocol> repository;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic, readwrite) NSArray<NMConversation *> *items;
@property(nonatomic, readwrite) BOOL loading, working;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic) NSUInteger generation;
@end
@implementation NMInboxViewModel
- (instancetype)initWithRepository:(id<NMCommunicationRepositoryProtocol>)r {
    if ((self = [super init])) {
        _repository = r;
        _items = NMConversations(NMArray(NMAppStore.shared.snapshot[@"conversations"]));
        [NSNotificationCenter.defaultCenter addObserver:self
                                               selector:@selector(stateChanged:)
                                                   name:NMAppStateDidChange
                                                 object:nil];
    }
    return self;
}
- (void)stateChanged:(NSNotification *)n {
    if (n.userInfo[@"conversations"]) {
        self.items = NMConversations(NMArray(NMAppStore.shared.snapshot[@"conversations"]));
        if (self.onChange)
            self.onChange();
    }
}
- (void)dealloc {
    [_task cancel];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)cancel {
    ++self.generation;
    [self.task cancel];
    self.loading = NO;
}
- (void)setArchived:(BOOL)archived person:(NSInteger)person completion:(void (^)(BOOL))completion {
    if (self.working) {
        completion(NO);
        return;
    }
    [self cancel];
    self.working = YES;
    self.error = nil;
    if (self.onChange)
        self.onChange();
    __weak typeof(self) w = self;
    [self.repository setArchived:archived
                          person:person
                      completion:^(NSDictionary *r, NSError *e) {
                          w.working = NO;
                          w.error = e;
                          if (!e)
                              w.items = NMConversations(NMArray(r[@"conversations"]));
                          if (w.onChange)
                              w.onChange();
                          completion(!e);
                      }];
}
- (void)refresh {
    if (self.loading || self.working)
        return;
    self.loading = YES;
    self.error = nil;
    if (self.onChange)
        self.onChange();
    NSUInteger generation = ++self.generation;
    __weak typeof(self) w = self;
    self.task = [self.repository inbox:^(NSDictionary *r, NSError *e) {
        if (generation != w.generation)
            return;
        w.loading = NO;
        w.error = e;
        if (!e)
            w.items = NMConversations(NMArray(r[@"conversations"]));
        if (w.onChange)
            w.onChange();
    }];
}
@end
@interface NMChatViewModel ()
@property(nonatomic, strong) id<NMCommunicationRepositoryProtocol> repository;
@property(nonatomic, strong) NSURLSessionDataTask *task, *profileTask;
@property(nonatomic, readwrite) NSArray<NMChatMessage *> *items;
@property(nonatomic, strong, readwrite) NMPerson *person;
@property(nonatomic, readwrite) NSInteger identifier;
@property(nonatomic, readwrite) BOOL loading, sending, hasMore, loadingOlder, archived, archiving;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic) NSUInteger generation;
@property(nonatomic, copy) NSString *retryText, *clientID;
@end
@implementation NMChatViewModel
- (instancetype)initWithID:(NSInteger)i repository:(id<NMCommunicationRepositoryProtocol>)r {
    if ((self = [super init])) {
        _identifier = i;
        _repository = r;
        _items = @[];
        for (NSDictionary *c in NMArray(NMAppStore.shared.snapshot[@"conversations"]))
            if (NMInteger(c[@"id"]) == i)
                _archived = [c[@"archived"] boolValue];
    }
    return self;
}
- (void)dealloc {
    [_task cancel];
    [_profileTask cancel];
}
- (void)changed {
    if (self.onChange)
        self.onChange();
}
- (void)cancel {
    ++self.generation;
    [self.task cancel];
    [self.profileTask cancel];
    self.loading = NO;
    self.loadingOlder = NO;
}
- (void)refresh {
    if (self.loading || self.sending || self.loadingOlder || self.archiving)
        return;
    if (!self.person) {
        __weak typeof(self) w = self;
        self.profileTask = [NMSocialRepository.new profile:self.identifier
                                                completion:^(NMPerson *p, NSError *e) {
                                                    if (p) {
                                                        w.person = p;
                                                        [w changed];
                                                    }
                                                }];
    }
    [self load:NO];
}
- (void)older {
    if (!self.hasMore || self.loading || self.loadingOlder || self.sending || self.archiving)
        return;
    [self load:YES];
}
- (void)setArchived:(BOOL)archived completion:(void (^)(BOOL))completion {
    if (self.archiving || self.sending) {
        completion(NO);
        return;
    }
    [self cancel];
    self.archiving = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository setArchived:archived
                          person:self.identifier
                      completion:^(NSDictionary *r, NSError *e) {
                          w.archiving = NO;
                          w.error = e;
                          if (!e)
                              w.archived = archived;
                          [w changed];
                          completion(!e);
                      }];
}
- (void)accept:(NSDictionary *)r older:(BOOL)older {
    for (NSDictionary *c in NMArray(r[@"conversations"]))
        if (NMInteger(c[@"id"]) == self.identifier)
            self.archived = [c[@"archived"] boolValue];
    NSMutableDictionary *byID = NSMutableDictionary.new;
    for (NMChatMessage *m in self.items)
        byID[m.identifier] = m;
    for (NSDictionary *j in NMArray(r[@"messages"])) {
        NMChatMessage *m = [[NMChatMessage alloc] initWithJSON:j];
        byID[m.identifier] = m;
    }
    self.items = [byID.allValues sortedArrayUsingComparator:^NSComparisonResult(NMChatMessage *a, NMChatMessage *b) {
        return [@([a.identifier longLongValue]) compare:@([b.identifier longLongValue])];
    }];
    if (older || self.items.count <= NMArray(r[@"messages"]).count)
        self.hasMore = [r[@"hasMore"] boolValue];
}
- (void)load:(BOOL)older {
    self.loading = !older;
    self.loadingOlder = older;
    self.error = nil;
    [self changed];
    NSUInteger generation = ++self.generation;
    __weak typeof(self) w = self;
    self.task = [self.repository messages:self.identifier
                                   before:older ? self.items.firstObject.identifier : nil
                               completion:^(NSDictionary *r, NSError *e) {
                                   if (generation != w.generation)
                                       return;
                                   w.loading = NO;
                                   w.loadingOlder = NO;
                                   w.error = e;
                                   if (!e)
                                       [w accept:r older:older];
                                   [w changed];
                               }];
}
- (void)send:(NSString *)text completion:(void (^)(BOOL))completion {
    NSString *trim = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (self.sending || self.archiving || !trim.length || text.length > 4000)
        return;
    [self cancel];
    self.sending = YES;
    self.error = nil;
    if (![trim isEqual:self.retryText]) {
        self.retryText = trim;
        self.clientID = NSUUID.UUID.UUIDString;
    }
    [self changed];
    __weak typeof(self) w = self;
    [self.repository send:trim
                       to:self.identifier
                 clientID:self.clientID
               completion:^(NSDictionary *r, NSError *e) {
                   w.sending = NO;
                   w.error = e;
                   if (!e) {
                       [w accept:r older:NO];
                       w.retryText = nil;
                       w.clientID = nil;
                   }
                   [w changed];
                   completion(!e);
               }];
}
@end
