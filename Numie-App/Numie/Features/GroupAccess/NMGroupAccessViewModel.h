#import "NMGroupAccessRepository.h"
@interface NMGroupAccessViewModel : NSObject
@property(nonatomic, copy) void (^onChange)(void);
@property(nonatomic, copy) void (^onJoined)(NSDictionary *welcome);
@property(nonatomic, copy) NSString *tab, *query;
@property(nonatomic, readonly) NSInteger groupID, page, total;
@property(nonatomic, readonly) BOOL working, loading, hasMore;
@property(nonatomic, readonly) NSDictionary *result;
@property(nonatomic, readonly) NSArray *people;
@property(nonatomic, readonly) NSError *error;
- (instancetype)initWithGroup:(NSInteger)group;
- (void)load:(NSInteger)page;
- (void)cancel;
- (void)updateRules:(NSDictionary *)values;
- (void)setApproval:(BOOL)approval;
- (void)action:(NSString *)operation kind:(NSString *)kind person:(NSInteger)person;
@property(nonatomic, readonly) NSInteger requestedPage;
@end
