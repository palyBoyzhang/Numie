#import "NMFriendsViewModel.h"
@interface NMFriendsViewModel ()
@property(nonatomic, strong) id<NMSocialRepositoryProtocol> repository;
@property(nonatomic, copy, readwrite) NSArray<NMPerson *> *people, *connections;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic, readwrite) BOOL loading, working;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) BOOL discovering,pendingRefresh;
@property(nonatomic,strong) NSMutableDictionary<NSNumber *,NSString *> *operations;
@property(nonatomic, copy) NSString *lastQuery;
@property(nonatomic, strong) NSURLSessionDataTask *discoverTask, *connectionsTask;
@end
@implementation NMFriendsViewModel
- (instancetype)initWithRepository:(id<NMSocialRepositoryProtocol>)repository {
    if ((self = [super init])) {
        _repository = repository;
        _scope = @"nearby";
        _age = @"any";
        _groupID = @"";
        _people = @[];
        _operations=NSMutableDictionary.new;
        _connections = @[];
    }
    return self;
}
- (void)dealloc {
    [_discoverTask cancel];
    [_connectionsTask cancel];
}
- (void)changed {
    if (self.onChange)
        self.onChange();
}
- (NSArray *)relationship:(NSString *)relation {
    return [self.connections
        filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NMPerson *p, NSDictionary *b) {
            return [p.relationship isEqual:relation];
        }]];
}
- (NSArray *)accepted {
    return [self relationship:@"friends"];
}
- (NSArray *)received {
    return [self relationship:@"received"];
}
- (NSArray *)sent {
    return [self relationship:@"sent"];
}
- (void)refreshDiscover:(BOOL)discover {
    if(self.working){self.pendingRefresh=YES;self.discovering=discover;return;}
    self.pendingRefresh=NO;
    self.discovering = discover;
    NSString *query = [NSString stringWithFormat:@"%@|%@|%@", self.scope, self.age, self.groupID];
    if (discover && ![query isEqual:self.lastQuery])
        self.people = @[];
    self.lastQuery = query;
    NSUInteger generation = ++self.generation;
    [self.discoverTask cancel];
    [self.connectionsTask cancel];
    self.loading = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) weakSelf = self;
    dispatch_group_t group = dispatch_group_create();
    __block NSArray *people = nil, *connections = nil;
    __block NSError *failure = nil;
    if (discover) {
        dispatch_group_enter(group);
        NSMutableDictionary *query = [@{@"scope" : self.scope, @"age" : self.age} mutableCopy];
        if ([self.scope isEqual:@"groups"] && self.groupID.length)
            query[@"groupId"] = self.groupID;
        self.discoverTask = [self.repository discover:query
                                           completion:^(NSArray *items, NSError *error) {
                                               people = items;
                                               if (error)
                                                   failure = error;
                                               dispatch_group_leave(group);
                                           }];
    }
    dispatch_group_enter(group);
    self.connectionsTask = [self.repository connections:^(NSArray *items, NSError *error) {
        connections = items;
        if (error)
            failure = error;
        dispatch_group_leave(group);
    }];
    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        NMFriendsViewModel *model = weakSelf;
        if (!model || generation != model.generation)
            return;
        model.loading = NO;
        model.error = failure;
        if (!failure) {
            if (people)
                model.people = people;
            model.connections = connections ?: @[];
        }
        [model changed];
    });
}
- (BOOL)isWorkingForPerson:(NSInteger)identifier {return self.operations[@(identifier)]!=nil;}
- (NSString *)operationForPerson:(NSInteger)identifier {return self.operations[@(identifier)]?:@"";}
- (void)block:(NMPerson *)person completion:(NMRepositoryCompletion)completion {
 if([self isWorkingForPerson:person.identifier])return;
 self.operations[@(person.identifier)]=@"block";self.working=YES;++self.generation;[self.discoverTask cancel];[self.connectionsTask cancel];self.loading=NO;[self changed];
 __weak typeof(self) w=self;
 [self.repository block:person.identifier completion:^(NSError *error){
  [w.operations removeObjectForKey:@(person.identifier)];w.working=w.operations.count>0;
  if(!error){NSPredicate *keep=[NSPredicate predicateWithBlock:^BOOL(NMPerson *p,NSDictionary *bindings){return p.identifier!=person.identifier;}];w.people=[w.people filteredArrayUsingPredicate:keep];w.connections=[w.connections filteredArrayUsingPredicate:keep];}
  [w changed];completion(error);if(!w.working&&w.pendingRefresh)[w refreshDiscover:w.discovering];
 }];
}
- (void)changeFriend:(NMPerson *)person method:(NSString *)method completion:(NMRepositoryCompletion)completion {
 if([self isWorkingForPerson:person.identifier])return;
 self.operations[@(person.identifier)]=method;self.working=YES;++self.generation;[self.discoverTask cancel];[self.connectionsTask cancel];self.loading=NO;[self changed];__weak typeof(self) w=self;
 [self.repository changeFriend:person.identifier method:method completion:^(NSError *error){
  [w.operations removeObjectForKey:@(person.identifier)];w.working=w.operations.count>0;w.error=error;
  if(!error){NSString *relationship=[method isEqual:@"PUT"]?@"friends":[method isEqual:@"POST"]?@"sent":@"none";
   for(NMPerson *p in [w.people arrayByAddingObjectsFromArray:w.connections])if(p.identifier==person.identifier)p.relationship=relationship;
   person.relationship=relationship;
   NSMutableArray *connections=w.connections.mutableCopy;
   if([relationship isEqual:@"none"])[connections removeObjectsAtIndexes:[connections indexesOfObjectsPassingTest:^BOOL(NMPerson *p,NSUInteger idx,BOOL *stop){return p.identifier==person.identifier;}]];
   else if(![connections filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NMPerson *p,NSDictionary *bindings){return p.identifier==person.identifier;}]].count)[connections addObject:person];
   w.connections=connections;
  }[w changed];completion(error);if(!w.working&&w.pendingRefresh)[w refreshDiscover:w.discovering];
 }];
}
@end
@interface NMPersonViewModel ()
@property(nonatomic) NSInteger identifier;
@property(nonatomic, strong) id<NMSocialRepositoryProtocol> repository;
@property(nonatomic, strong, readwrite) NMPerson *person;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic, readwrite) BOOL loading, working;
@property(nonatomic) NSUInteger generation;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@end
@implementation NMPersonViewModel
- (instancetype)initWithID:(NSInteger)identifier repository:(id<NMSocialRepositoryProtocol>)repository {
    if ((self = [super init])) {
        _identifier = identifier;
        _repository = repository;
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
- (void)refresh {
    if (self.working)
        return;
    NSUInteger generation = ++self.generation;
    [self.task cancel];
    self.loading = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) weakSelf = self;
    self.task = [self.repository profile:self.identifier
                              completion:^(NMPerson *person, NSError *error) {
                                  if (generation != weakSelf.generation)
                                      return;
                                  weakSelf.loading = NO;
                                  weakSelf.error = error;
                                  weakSelf.person = error ? nil : person;
                                  [weakSelf changed];
                              }];
}
- (void)changeFriend:(NSString *)method completion:(NMRepositoryCompletion)completion {
    if (self.working)
        return;
    self.working = YES;
    ++self.generation;
    [self.task cancel];
    [self changed];
    __weak typeof(self) weakSelf = self;
    [self.repository changeFriend:self.identifier
                           method:method
                       completion:^(NSError *error) {
                           weakSelf.working = NO;
                           if (!error)
                               [weakSelf refresh];
                           else
                               [weakSelf changed];
                           completion(error);
                       }];
}
- (void)block:(NMRepositoryCompletion)completion {
    if (self.working)
        return;
    self.working = YES;
    ++self.generation;
    [self.task cancel];
    [self changed];
    __weak typeof(self) weakSelf = self;
    [self.repository block:self.identifier
                completion:^(NSError *error) {
                    weakSelf.working = NO;
                    [weakSelf changed];
                    completion(error);
                }];
}
@end
