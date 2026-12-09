#import "NMCommunityRepository.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMCalendarViewModel : NSObject
@property(nonatomic, copy, nullable) void (^onChange)(void);
@property(nonatomic, readonly) NSInteger eventID;
@property(nonatomic, readonly) BOOL loading, hasMore;
@property(nonatomic, readonly) NSInteger unscheduled;
@property(nonatomic, readonly) NSArray<NSDictionary *> *plans;
@property(nonatomic, readonly, nullable) NSDictionary *event;
@property(nonatomic, readonly) NSString *ics;
@property(nonatomic, readonly, nullable) NSError *error;
- (instancetype)initWithEvent:(NSInteger)identifier;
- (void)refresh;
- (void)cancel;
@end
NS_ASSUME_NONNULL_END
