#import "NMCalendarViewModel.h"
@interface NMCalendarViewModel ()
@property(nonatomic, readwrite) NSInteger eventID, unscheduled;
@property(nonatomic, readwrite) BOOL loading, hasMore;
@property(nonatomic, strong, readwrite) NSArray<NSDictionary *> *plans;
@property(nonatomic, strong, readwrite) NSDictionary *event;
@property(nonatomic, copy, readwrite) NSString *ics;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic) NSUInteger generation;
@end
@implementation NMCalendarViewModel
- (instancetype)initWithEvent:(NSInteger)identifier {
    if ((self = [super init])) {
        _eventID = identifier;
        _plans = @[];
        _ics = @"";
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
- (void)refresh {
    [self cancel];
    self.loading = YES;
    self.error = nil;
    if (self.onChange)
        self.onChange();
    NSUInteger g = ++self.generation;
    __weak typeof(self) w = self;
    NMCommunityResponse done = ^(NSDictionary *r, NSError *e) {
        if (g != w.generation)
            return;
        w.loading = NO;
        w.error = e;
        if (!e) {
            w.event = NMDictionary(r[@"event"]);
            w.ics = NMString(r[@"ics"]);
            w.plans = NMArray(r[@"events"]);
            w.unscheduled = NMInteger(r[@"unscheduled"]);
            w.hasMore = [r[@"hasMore"] boolValue];
        }
        if (w.onChange)
            w.onChange();
    };
    self.task = self.eventID > 0 ? [NMCommunityRepository.shared resource:NMCommunityCalendar
                                                               identifier:self.eventID
                                                               completion:done]
                                 : [NMCommunityRepository.shared calendarPlans:done];
}
@end
