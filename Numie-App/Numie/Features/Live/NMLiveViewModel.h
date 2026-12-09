#import "NMCommunicationRepository.h"
@interface NMLiveViewModel : NSObject
@property(nonatomic, copy) void (^onChange)(void);
@property(nonatomic, copy) NSString *scope, *category;
@property(nonatomic, readonly) NSArray<NMLiveRoom *> *rooms;
@property(nonatomic, readonly) BOOL loading;
@property(nonatomic, readonly) NSError *error;
- (instancetype)initWithRepository:(id<NMCommunicationRepositoryProtocol>)repository;
- (void)filterScope:(NSString *)scope category:(NSString *)category;
- (void)removeHost:(NSInteger)host;
- (void)refresh;
- (void)cancel;
@end
