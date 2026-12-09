#import "NMExploreViewModel.h"
#import "NMAppStore.h"
// Popular locations include a region; older group records may store only the city.
static BOOL NMExploreCityMatches(NSString *value, NSString *query) {
    if (!query.length || [value localizedCaseInsensitiveContainsString:query]) return YES;
    if ([value containsString:@","] || ![query containsString:@","]) return NO;
    NSString *city = [[query componentsSeparatedByString:@","].firstObject stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return [[value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] caseInsensitiveCompare:city] == NSOrderedSame;
}
NSArray<NSString *> *NMExploreCategories(void) {
    return @[
        @"All Events", @"Social Activities", @"Hobbies", @"Reading", @"Outdoors", @"Career", @"Animals", @"Writing",
        @"Family", @"Politics"
    ];
}
@interface NMExploreViewModel ()
@property(nonatomic, strong) NSMutableSet<NSNumber *> *saving;
@property(nonatomic,strong) id<NMAppRepositoryProtocol> filterRepository;
@property(nonatomic,readwrite) BOOL switchingFilter;
@property(nonatomic) NSUInteger filterGeneration;
@property(nonatomic, strong) NMExploreRepository *exploreRepository;
@end
@implementation NMExploreViewModel
- (instancetype)initWithRepository:(id<NMAppRepositoryProtocol>)repository {
    if ((self = [super initWithRepository:repository])) {
        _filterRepository=repository;
        _query = @"";
        _city = self.snapshot.profile.city;
        _category = @"All Events";
        _period = @"Upcoming";
        _source = @"All groups";
        _searchType = @"Events";
        _saving = NSMutableSet.new;
        _exploreRepository = NMExploreRepository.new;
    }
    return self;
}
- (void)setCategory:(NSString *)category {
 if([_category isEqual:category])return;_category=category.copy;[self refreshFilters];
}
- (void)setPeriod:(NSString *)period {
 if([_period isEqual:period])return;_period=period.copy;[self refreshFilters];
}
- (void)setSearchType:(NSString *)type {
 if([_searchType isEqual:type])return;_searchType=type.copy;[self refreshFilters];
}
- (void)refreshFilters {
 self.switchingFilter=YES;NSUInteger generation=++self.filterGeneration;
 if(self.onChange)self.onChange();
 [self refresh];__weak typeof(self) w=self;
 [self.filterRepository refresh:^(NSError *error){if(generation!=w.filterGeneration)return;w.switchingFilter=NO;if(w.onChange)w.onChange();}];
}
- (NSArray *)cities {
    NSMutableOrderedSet *cities = NSMutableOrderedSet.new;
    for (NSDictionary *g in NMArray(NMAppStore.shared.snapshot[@"groups"]))
        if (NMString(g[@"city"]).length)
            [cities addObject:g[@"city"]];
    if (self.snapshot.profile.city.length)
        [cities addObject:self.snapshot.profile.city];
    return cities.array;
}
- (NSArray *)groups {
    NSMutableArray *groups = NSMutableArray.new;
    NSString *query = [self.query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    for (NSDictionary *g in NMArray(NMAppStore.shared.snapshot[@"groups"])) {
        NSString *haystack = [NSString
            stringWithFormat:@"%@ %@ %@", NMString(g[@"name"]), NMString(g[@"description"]), NMString(g[@"city"])];
        if (query.length &&
            [haystack rangeOfString:query options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location ==
                NSNotFound)
            continue;
        if (self.city.length && !NMExploreCityMatches(NMString(g[@"city"]),self.city))
            continue;
        if ([self.source isEqual:@"Your groups"] && ![self.snapshot.joined containsObject:g[@"name"]])
            continue;
        [groups addObject:[[NMGroup alloc] initWithJSON:g]];
    }
    return groups;
}
- (BOOL)categoryMatches:(NSDictionary *)event {
    if ([self.category isEqual:@"All Events"])
        return YES;
    NSMutableArray *topics = [NSMutableArray arrayWithObject:NMString(event[@"category"])];
    [topics addObjectsFromArray:NMArray(event[@"topics"])];
    [topics addObjectsFromArray:NMArray(NMDictionary(event[@"options"])[@"topics"])];
    NSDictionary *map = @{
        @"Fiction and Non-Fiction Reading" : @"Reading",
        @"Art" : @"Hobbies",
        @"Creativity" : @"Hobbies",
        @"Cooking" : @"Hobbies",
        @"Photography" : @"Hobbies",
        @"Live Music" : @"Hobbies",
        @"Technology" : @"Hobbies",
        @"New In Town" : @"Social Activities",
        @"Coffee and Tea Socials" : @"Social Activities",
        @"Socialize" : @"Social Activities",
        @"Make Friends" : @"Social Activities",
        @"Hiking" : @"Outdoors",
        @"Travel" : @"Outdoors",
        @"Weekend Getaways" : @"Outdoors",
        @"Professionally Network" : @"Career"
    };
    for (NSString *topic in topics)
        if ([topic isKindOfClass:NSString.class] && ([topic caseInsensitiveCompare:self.category] == NSOrderedSame || [map[topic] isEqual:self.category]))
            return YES;
    return NO;
}
- (NSArray *)events {
    NSMutableArray *events = NSMutableArray.new;
    NMSnapshot *s = self.snapshot;
    NSDictionary *raw = NMAppStore.shared.snapshot;
    NSString *query = [self.query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSDate *now = NSDate.date;
    for (NSDictionary *json in NMArray(raw[@"events"])) {
        NMEvent *event = [[NMEvent alloc] initWithJSON:json];
        if ([event.status isEqual:@"cancelled"] || [json[@"draft"] boolValue] || [json[@"ended"] boolValue] ||
            [json[@"cancelled"] boolValue] || (event.endAt && [event.endAt compare:now] == NSOrderedAscending))
            continue;
        if (![self categoryMatches:json])
            continue;
        NSString *text = [NSString stringWithFormat:@"%@ %@ %@ %@", event.title, event.groupName,
                                                    [NMString(json[@"description"])
                                                        stringByAppendingFormat:@" %@", NMString(json[@"category"])],
                                                    [NMArray(json[@"topics"]) componentsJoinedByString:@" "]];
        if (query.length &&
            [text rangeOfString:query options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location ==
                NSNotFound)
            continue;
        if (self.city.length) {
            NSString *city = @"";
            for (NSDictionary *g in NMArray(raw[@"groups"]))
                if ([NMString(g[@"name"]) isEqual:event.groupName]) {
                    city = NMString(g[@"city"]);
                    break;
                }
            if (!NMExploreCityMatches(city,self.city) &&
                ![event.location localizedCaseInsensitiveContainsString:self.city])
                continue;
        }
        if ([self.source isEqual:@"Your groups"] && ![s.joined containsObject:event.groupName])
            continue;
        if (![self.period isEqual:@"Upcoming"]) {
            if (!event.startAt)
                continue;
            NSCalendar *calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
            calendar.timeZone = [NSTimeZone timeZoneWithName:NMString(json[@"timeZone"])] ?: NSTimeZone.localTimeZone;
            NSDate *start = [calendar startOfDayForDate:now],
                   *tomorrow = [calendar dateByAddingUnit:NSCalendarUnitDay value:1 toDate:start options:0],
                   *dayAfter = [calendar dateByAddingUnit:NSCalendarUnitDay value:2 toDate:start options:0];
            BOOL today = [event.startAt compare:start] != NSOrderedAscending &&
                         [event.startAt compare:tomorrow] == NSOrderedAscending;
            BOOL next = [event.startAt compare:tomorrow] != NSOrderedAscending &&
                        [event.startAt compare:dayAfter] == NSOrderedAscending;
            if ([self.period isEqual:@"Today"] && !today)
                continue;
            if ([self.period isEqual:@"Tomorrow"] && !next)
                continue;
            if ([self.period isEqual:@"Weekend"]) {
                NSDate *weekend = nil;
                NSTimeInterval duration = 0;
                BOOL found = [calendar nextWeekendStartDate:&weekend
                                                   interval:&duration
                                                    options:NSCalendarMatchNextTime
                                                  afterDate:[now dateByAddingTimeInterval:-1]];
                if ([calendar isDateInWeekend:now])
                    found = [calendar rangeOfWeekendStartDate:&weekend interval:&duration containingDate:now];
                if (!found || [event.startAt compare:weekend] == NSOrderedAscending ||
                    [event.startAt compare:[weekend dateByAddingTimeInterval:duration]] != NSOrderedAscending)
                    continue;
            }
        }
        [events addObject:event];
    }
    [events sortUsingComparator:^NSComparisonResult(NMEvent *a, NMEvent *b) {
        if (!a.startAt)
            return b.startAt ? NSOrderedDescending : NSOrderedSame;
        if (!b.startAt)
            return NSOrderedAscending;
        return [a.startAt compare:b.startAt];
    }];
    return events;
}
- (BOOL)isSaving:(NSInteger)identifier {
    return self.saving.count > 0;
}
- (void)toggleSaved:(NMEvent *)event completion:(NMRepositoryCompletion)completion {
    NSNumber *identifier = @(event.identifier);
    if (self.saving.count)
        return;
    [self.saving addObject:identifier];
    if (self.onChange)
        self.onChange();
    BOOL saved = [self.snapshot.saved containsObject:identifier];
    __weak typeof(self) weakSelf = self;
    [self.exploreRepository setSaved:!saved
                               event:event.identifier
                          completion:^(NSError *error) {
                              [weakSelf.saving removeObject:identifier];
                              if (weakSelf.onChange)
                                  weakSelf.onChange();
                              completion(error);
                          }];
}
@end
