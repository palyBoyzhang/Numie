#import "NMAdmissionRepository.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMAdmissionViewModel : NSObject
@property(nonatomic,copy,nullable) void (^onChange)(void);
@property(nonatomic,readonly) NSInteger eventID,page,total;
@property(nonatomic,copy) NSString *tab,*query;
@property(nonatomic,readonly) NSArray<NSDictionary *> *people;
@property(nonatomic,readonly) NSDictionary *summary,*event;
@property(nonatomic,readonly) BOOL loading,working,hasMore;
@property(nonatomic,readonly,nullable) NSError *error;
- (instancetype)initWithEvent:(NSInteger)identifier;
- (void)refresh;
- (void)loadPage:(NSInteger)page;
- (void)cancel;
- (void)check:(NSString *)code undo:(BOOL)undo completion:(void (^)(BOOL,NSDictionary *_Nullable))completion;
- (void)promote:(NSInteger)person completion:(void (^)(BOOL))completion;
@property(nonatomic, readonly) NSInteger requestedPage;
@end
NS_ASSUME_NONNULL_END
