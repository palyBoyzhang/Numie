#import "NMCommunityViewModel.h"
#import "NMAppStore.h"
@interface NMCommunityViewModel ()
@property(nonatomic, readwrite) NSInteger identifier;
@property(nonatomic, copy) NSString *groupName;
@property(nonatomic, readwrite) BOOL working;
@property(nonatomic, strong, readwrite) NSError *actionError;
@end
@implementation NMCommunityViewModel
- (instancetype)initWithID:(NSInteger)identifier groupName:(NSString *)name {
    if ((self = [super initWithRepository:NMAppRepository.shared])) {
        _identifier = identifier;
        _groupName = name.copy;
    }
    return self;
}
- (NMEvent *)event {
    for (NMEvent *e in self.snapshot.events)
        if (e.identifier == self.identifier)
            return e;
    return nil;
}
- (NMGroup *)group {
    for (NMGroup *g in self.snapshot.groups)
        if ((self.identifier && g.identifier == self.identifier) ||
            (!self.identifier && [g.name isEqual:self.groupName])) {
            self.identifier = g.identifier;
            return g;
        }
    return nil;
}
- (void)run:(void (^)(NMCommunityResponse))operation completion:(NMCommunityResponse)completion {
    if (self.working)
        return;
    self.working = YES;
    self.actionError = nil;
    if (self.onChange)
        self.onChange();
    __weak typeof(self) weakSelf = self;
    operation(^(NSDictionary *result, NSError *error) {
        weakSelf.working = NO;
        weakSelf.actionError = error;
        if (weakSelf.onChange)
            weakSelf.onChange();
        completion(result, error);
    });
}
- (void)setJoined:(BOOL)joined completion:(NMCommunityResponse)completion {
    [self
               run:^(NMCommunityResponse done) {
                   [NMCommunityRepository.shared membership:self.identifier joined:joined completion:done];
               }
        completion:completion];
}
- (void)registerGuests:(NSInteger)guests completion:(NMCommunityResponse)completion {
    [self
               run:^(NMCommunityResponse done) {
                   [NMCommunityRepository.shared registration:self.identifier guests:guests cancel:NO completion:done];
               }
        completion:completion];
}
- (void)cancelRegistration:(NMCommunityResponse)completion {
    [self
               run:^(NMCommunityResponse done) {
                   [NMCommunityRepository.shared registration:self.identifier guests:0 cancel:YES completion:done];
               }
        completion:completion];
}
- (void)cancelEvent:(NMCommunityResponse)completion {
    [self
               run:^(NMCommunityResponse done) {
                   [NMCommunityRepository.shared cancelEvent:self.identifier completion:done];
               }
        completion:completion];
}

@end
@interface NMCommunityEditorViewModel ()
@property(nonatomic, readwrite) BOOL isGroup, editing, working;
@property(nonatomic, readwrite) NSInteger identifier;
@property(nonatomic, strong, readwrite) NSMutableDictionary *values;
@property(nonatomic, copy) NSDictionary *baseline;
@property(nonatomic, copy) NSString *creationRequestID;
@property(nonatomic, strong, readwrite) NSError *error;
@end
@implementation NMCommunityEditorViewModel
- (instancetype)initWithGroup:(BOOL)group identifier:(NSInteger)identifier groupName:(NSString *)name {
    if ((self = [super init])) {
        _isGroup = group;
        _identifier = identifier;
        NMSnapshot *s = NMAppRepository.shared.current;
        NMGroup *g = nil;
        NMEvent *e = nil;
        if (group) {
            for (NMGroup *item in s.groups)
                if ((identifier && item.identifier == identifier) ||
                    (!identifier && name.length && [item.name isEqual:name]))
                    g = item;
            _identifier = g.identifier;
        } else
            for (NMEvent *item in s.events)
                if (item.identifier == identifier)
                    e = item;
        _editing = identifier > 0 || (group && name.length > 0);
        if (group)
            _values = [@{
                @"name" : g.name ?: @"",
                @"city" : g.city ?: s.profile.city,
                @"description" : g.groupDescription ?: @"",
                @"cover" : @(g ? g.cover : 2),
                @"coverURL" : g.coverURL ?: @"",
                @"topics" : g.topics ?: @[],
                @"rules" : g.rules ?: @""
            } mutableCopy];
        else {
            NSDictionary *draft = identifier ? @{} : s.draft;
            NSString *zone = e.timeZone.length                     ? e.timeZone
                             : NMString(draft[@"timeZone"]).length ? draft[@"timeZone"]
                                                                   : NSTimeZone.localTimeZone.name;
            NSDateFormatter *f = NSDateFormatter.new;
            f.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
            f.calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
            f.timeZone = [NSTimeZone timeZoneWithName:zone];
            f.dateFormat = @"yyyy-MM-dd'T'HH:mm";
            NMGroup *selected = nil;
            for (NMGroup *item in [self ownedGroups])
                if ([item.name isEqual:e.groupName ?: (NMString(draft[@"group"]).length ? draft[@"group"] : name)])
                    selected = item;
            if (!selected)
                selected = [self ownedGroups].firstObject;
            _values=[@{@"groupId":@(e?e.groupID:selected.identifier),@"group":e.groupName?:selected.name?:@"",@"title":e.title?:NMString(draft[@"title"]),@"description":e.eventDescription?:NMString(draft[@"description"]),@"location":e.location?:NMString(draft[@"location"]),@"category":e.category?: (NMString(draft[@"category"]).length?draft[@"category"]:@"Social Activities"),@"capacity":e?@(e.capacity):@(NMInteger(draft[@"capacity"])?:30),@"cover":e?@(e.cover):@(NMInteger(draft[@"cover"])?:3),@"coverURL":e.coverURL?:NMString(draft[@"coverURL"]),@"timeZone":zone,@"localStart":e.startAt?[f stringFromDate:e.startAt]:NMString(draft[@"date"]).length?[NSString stringWithFormat:@"%@T%@",draft[@"date"],NMString(draft[@"startTime"]).length?draft[@"startTime"]:@"18:00"]:@"",@"localEnd":e.endAt?[f stringFromDate:e.endAt]:NMString(draft[@"date"]).length?[NSString stringWithFormat:@"%@T%@",NMString(draft[@"endDate"]).length?draft[@"endDate"]:draft[@"date"],NMString(draft[@"endTime"]).length?draft[@"endTime"]:@"20:00"]:@""} mutableCopy];
        }
        _creationRequestID = !group && !identifier && NMString(s.draft[@"publishRequestId"]).length ? s.draft[@"publishRequestId"] : NSUUID.UUID.UUIDString;
        _baseline = _values.copy;
    }
    return self;
}
- (NSArray<NMGroup *> *)ownedGroups {
    NMSnapshot *s = NMAppRepository.shared.current;
    return [s.groups filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NMGroup *g, NSDictionary *b) {
                         return g.ownerID == s.userID;
                     }]];
}
- (void)selectDefaultGroupIfNeeded {
    if (self.isGroup || self.editing)
        return;
    if (!NMInteger(self.values[@"groupId"])) return;
    for (NMGroup *group in [self ownedGroups])
        if (group.identifier == NMInteger(self.values[@"groupId"]))
            return;
    NMGroup *group = [self ownedGroups].firstObject;
    if (!group)
        return;
    BOOL dirty = self.dirty;
    self.values[@"groupId"] = @(group.identifier);
    self.values[@"group"] = group.name;
    if (!dirty)
        self.baseline = self.values.copy;
    if (self.onChange)
        self.onChange();
}
- (void)prepareCreationMode:(NSString *)mode source:(NMEvent *)event keepGroup:(BOOL)keep {
    if (self.editing || self.isGroup || [mode isEqual:@"draft"]) return;
    for (NSString *key in @[@"title",@"description",@"location",@"localStart",@"localEnd",@"coverURL"])
        self.values[key] = @"";
    self.values[@"cover"] = @3;
    self.values[@"capacity"] = @30;
    self.values[@"category"] = @"Social Activities";
    self.values[@"timeZone"] = NSTimeZone.localTimeZone.name;
    if (!keep) { self.values[@"groupId"]=@0; self.values[@"group"]=@""; }
    if (event) {
        self.values[@"title"]=event.title; self.values[@"description"]=event.eventDescription;
        self.values[@"location"]=event.location; self.values[@"category"]=event.category;
        self.values[@"capacity"]=@(event.capacity); self.values[@"cover"]=@(event.cover);
        self.values[@"coverURL"]=event.coverURL; self.values[@"timeZone"]=event.timeZone;
        self.values[@"groupId"]=@(event.groupID); self.values[@"group"]=event.groupName;
    }
    self.creationRequestID=NSUUID.UUID.UUIDString;
    self.baseline=self.values.copy;
}
- (void)change:(NSString *)key value:(id)value {
    if (![self.values[key] isEqual:value ?: @""])
        self.creationRequestID = NSUUID.UUID.UUIDString;
    self.values[key] = value ?: @"";
    self.error = nil;
    if (self.onChange)
        self.onChange();
}
- (BOOL)dirty {
    return ![self.values isEqual:self.baseline];
}
- (BOOL)valid {
    if (self.editing && !self.identifier)
        return NO;
    NSArray *required = self.isGroup
                            ? @[ @"name", @"city", @"description" ]
                            : @[ @"title", @"description", @"location", @"localStart", @"localEnd", @"timeZone" ];
    for (NSString *key in required)
        if (![NMString(self.values[key])
                 stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]
                 .length)
            return NO;
    if (self.isGroup)
        return NMString(self.values[@"name"]).length <= 120 && NMString(self.values[@"city"]).length <= 120 &&
               NMString(self.values[@"description"]).length <= 3000 && NMString(self.values[@"rules"]).length <= 3000 &&
               NMArray(self.values[@"topics"]).count <= 10;
    BOOL owns = NO;
    for (NMGroup *g in [self ownedGroups])
        if (g.identifier == NMInteger(self.values[@"groupId"]))
            owns = YES;
    return owns && NMString(self.values[@"title"]).length <= 120 &&
           NMString(self.values[@"description"]).length <= 10000 && NMString(self.values[@"location"]).length <= 250 &&
           NMInteger(self.values[@"capacity"]) > 0 && NMInteger(self.values[@"capacity"]) <= 10000 &&
           [self.values[@"localEnd"] compare:self.values[@"localStart"]] == NSOrderedDescending;
}
- (void)submit:(NMCommunityResponse)completion {
    if (self.working || !self.valid)
        return;
    self.working = YES;
    self.error = nil;
    if (self.onChange)
        self.onChange();
    NSMutableDictionary *body = self.values.mutableCopy;
    [body removeObjectForKey:@"group"];
    if (!self.editing) {
        body[@"requestId"] = self.creationRequestID;
        body[@"acceptedFeeCoins"] = @20;
    }
    __weak typeof(self) weakSelf = self;
    [NMCommunityRepository.shared saveEntity:self.isGroup
                                  identifier:self.editing ? self.identifier : 0
                                      values:body
                                  completion:^(NSDictionary *result, NSError *error) {
                                      weakSelf.working = NO;
                                      weakSelf.error = error;
                                      if (!error)
                                          weakSelf.baseline = weakSelf.values.copy;
                                      if (weakSelf.onChange)
                                          weakSelf.onChange();
                                      completion(result, error);
                                  }];
}
- (void)saveDraft:(NMRepositoryCompletion)completion {
    if (self.working || self.isGroup)
        return;
    self.working = YES;
    self.error = nil;
    if (self.onChange)
        self.onChange();
    NSMutableDictionary *draft = self.values.mutableCopy;
    draft[@"publishRequestId"] = self.creationRequestID;
    NSString *start = NMString(draft[@"localStart"]), *end = NMString(draft[@"localEnd"]);
    draft[@"date"] = start.length >= 10 ? [start substringToIndex:10] : @"";
    draft[@"startTime"] = start.length >= 16 ? [start substringFromIndex:11] : @"18:00";
    draft[@"endDate"] = end.length >= 10 ? [end substringToIndex:10] : @"";
    draft[@"endTime"] = end.length >= 16 ? [end substringFromIndex:11] : @"20:00";
    __weak typeof(self) weakSelf = self;
    [NMCommunityRepository.shared saveDraft:draft
                                 completion:^(NSDictionary *result, NSError *error) {
                                     weakSelf.working = NO;
                                     weakSelf.error = error;
                                     if (!error)
                                         weakSelf.baseline = weakSelf.values.copy;
                                     if (weakSelf.onChange)
                                         weakSelf.onChange();
                                     completion(error);
                                 }];
}
@end
