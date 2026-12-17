#import "NMSocialRepository.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMFriendsViewModel : NSObject
@property(nonatomic, copy) NSString *scope, *age, *groupID;
@property(nonatomic, copy, readonly) NSArray<NMPerson *> *people, *connections;
@property(nonatomic, readonly) NSArray<NMPerson *> *accepted, *received, *sent;
@property(nonatomic, readonly) BOOL loading, working;
@property(nonatomic, strong, readonly, nullable) NSError *error;
@property(nonatomic, copy, nullable) void (^onChange)(void);
- (instancetype)initWithRepository:(id<NMSocialRepositoryProtocol>)repository;
- (void)refreshDiscover:(BOOL)discover;
- (BOOL)isWorkingForPerson:(NSInteger)identifier;
- (NSString *)operationForPerson:(NSInteger)identifier;
- (void)block:(NMPerson *)person completion:(NMRepositoryCompletion)completion;
- (void)changeFriend:(NMPerson *)person method:(NSString *)method completion:(NMRepositoryCompletion)completion;
@end
@interface NMPersonViewModel : NSObject
@property(nonatomic, strong, readonly, nullable) NMPerson *person;
@property(nonatomic, strong, readonly, nullable) NSError *error;
@property(nonatomic, readonly) BOOL loading, working;
@property(nonatomic, copy, nullable) void (^onChange)(void);
- (instancetype)initWithID:(NSInteger)identifier repository:(id<NMSocialRepositoryProtocol>)repository;
- (void)refresh;
- (void)changeFriend:(NSString *)method completion:(NMRepositoryCompletion)completion;
- (void)block:(NMRepositoryCompletion)completion;
@end
NS_ASSUME_NONNULL_END
