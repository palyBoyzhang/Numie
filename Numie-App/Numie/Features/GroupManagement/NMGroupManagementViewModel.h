#import "NMGroupManagementRepository.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMGroupManagementViewModel : NSObject
@property(nonatomic,copy,nullable) void (^onChange)(void);
@property(nonatomic,readonly) NSInteger groupID,page,total,members,banned;
@property(nonatomic,copy) NSString *tab,*query;
@property(nonatomic,readonly) NSDictionary *group;
@property(nonatomic,readonly) NSArray *people;
@property(nonatomic,readonly) BOOL loading,working,hasMore;
@property(nonatomic,readonly,nullable) NSError *error;
- (instancetype)initWithGroup:(NSInteger)identifier;
- (void)refresh;
- (void)loadPage:(NSInteger)page;
- (void)cancel;
- (void)action:(NSString *)action member:(NSInteger)person reason:(NSString *)reason completion:(void (^)(BOOL))completion;
@property(nonatomic, readonly) NSInteger requestedPage;
@end
NS_ASSUME_NONNULL_END
