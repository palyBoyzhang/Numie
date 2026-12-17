#import "NMLocalization.h"
#import "NMNotificationsViewModel.h"
#import "NMAppStore.h"
@implementation NMNoticeSection
@end
@interface NMNotificationsViewModel ()
@property(nonatomic, strong) NMNotificationRepository *repository;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic, copy) NSArray<NMNotice *> *items;
@property(nonatomic, copy, readwrite) NSArray<NMNoticeSection *> *sections;
@property(nonatomic, readwrite) BOOL loading, working;
@property(nonatomic, strong, readwrite) NSError *error;
@end
@implementation NMNotificationsViewModel
- (instancetype)init {
    if ((self = [super init])) {
        _repository = NMNotificationRepository.new;
        NSMutableArray *items = NSMutableArray.new;
        for (NSDictionary *json in NMArray(NMAppStore.shared.snapshot[@"notificationItems"]))
            [items addObject:[[NMNotice alloc] initWithJSON:json]];
        _items = items;
        _sections = [self groupItems];
    }
    return self;
}
- (void)dealloc {
    [self.task cancel];
}
- (void)changed {
    if (self.onChange)
        self.onChange();
}
- (void)cache {
    NSMutableArray *json = NSMutableArray.new;
    for (NMNotice *n in self.items) {
        NSMutableDictionary *item = [@{
            @"id" : @(n.identifier),
            @"title" : n.title,
            @"body" : n.body,
            @"route" : n.route,
            @"params" : n.parameters,
            @"createdAt" : n.createdAt
        } mutableCopy];
        if (n.read)
            item[@"readAt"] = @"read";
        [json addObject:item];
    }
    [NMAppStore.shared acceptPatch:@{@"notificationItems" : json}];
}
- (void)refresh {
    if (self.loading)
        return;
    self.loading = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) weakSelf = self;
    self.task = [self.repository fetch:^(NSArray<NMNotice *> *items, NSError *error) {
        if (!weakSelf)
            return;
        weakSelf.loading = NO;
        weakSelf.task = nil;
        weakSelf.error = error;
        if (!error) {
            weakSelf.items = items;
            weakSelf.sections = [weakSelf groupItems];
            [weakSelf cache];
        }
        [weakSelf changed];
    }];
}
- (void)cancel {
    [self.task cancel];
    self.task = nil;
    self.loading = NO;
}
- (NSArray<NMNoticeSection *> *)groupItems {
    NSMutableArray *sections = NSMutableArray.new;
    NSCalendar *calendar = NSCalendar.currentCalendar;
    NSDateFormatter *formatter = NSDateFormatter.new;
    formatter.locale = NMAppLocale();
    formatter.dateFormat = @"MMMM d";
    for (NMNotice *notice in self.items) {
        NSDate *date = NMISODate(notice.createdAt) ?: NSDate.date;
        NSString *title = [calendar isDateInToday:date]       ? NML(@"Today")
                          : [calendar isDateInYesterday:date] ? NML(@"Yesterday")
                                                              : [formatter stringFromDate:date];
        NMNoticeSection *section = sections.lastObject;
        if (![section.title isEqual:title]) {
            section = NMNoticeSection.new;
            section.title = title;
            section.items = @[];
            [sections addObject:section];
        }
        section.items = [section.items arrayByAddingObject:notice];
    }
    return sections;
}
- (void)markRead:(NMNotice *)notice {
    if (notice.read)
        return;
    notice.read = YES;
    NSInteger unread = [NMAppStore.shared.snapshot[@"notificationUnread"] integerValue];
    [NMAppStore.shared acceptPatch:@{@"notificationUnread" : @(MAX(0, unread - 1))}];
    [self cache];
    [self changed];
    __weak typeof(self) weakSelf = self;
    [self.repository markRead:notice
                   completion:^(NSError *error) {
                       if (error) {
                           weakSelf.error = error;
                           [weakSelf refresh];
                       }
                   }];
}
- (void)markAllRead {
    if (self.working)
        return;
    self.working = YES;
    [self changed];
    __weak typeof(self) weakSelf = self;
    [self.repository markAllRead:^(NSError *error) {
        weakSelf.working = NO;
        weakSelf.error = error;
        if (!error) {
            for (NMNotice *n in weakSelf.items)
                n.read = YES;
            [weakSelf cache];
        }
        [weakSelf changed];
    }];
}
+ (NSString *)relativeTime:(NSString *)iso {
    NSDate *date = NMISODate(iso);
    if (!date)
        return @"";
    NSInteger minutes = MAX(0, (NSInteger)(-[date timeIntervalSinceNow] / 60));
    if (minutes < 1)
        return NML(@"Just now");
    if (minutes < 60)
        return [NSString stringWithFormat:@"%ld %@ ago", (long)minutes, minutes == 1 ? @"minute" : @"minutes"];
    if (minutes < 1440) {
        NSInteger hours = minutes / 60;
        return [NSString stringWithFormat:@"%ld %@ ago", (long)hours, hours == 1 ? @"hour" : @"hours"];
    }
    NSDateFormatter *f = NSDateFormatter.new;
    f.locale = NMAppLocale();
    f.locale=NMAppLocale();f.dateFormat=[NSDateFormatter dateFormatFromTemplate:@"MMMd" options:0 locale:NMAppLocale()];
    return [f stringFromDate:date];
}
@end
