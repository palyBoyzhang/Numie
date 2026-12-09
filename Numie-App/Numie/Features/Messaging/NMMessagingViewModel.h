#import "NMCommunicationRepository.h"
#import "NMPerson.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMInboxViewModel : NSObject
@property(nonatomic, copy, nullable) void (^onChange)(void);
@property(nonatomic, readonly) NSArray<NMConversation *> *items;
@property(nonatomic, readonly) BOOL loading, working;
@property(nonatomic, readonly, nullable) NSError *error;
- (instancetype)initWithRepository:(id<NMCommunicationRepositoryProtocol>)repository;
- (void)setArchived:(BOOL)archived person:(NSInteger)person completion:(void (^)(BOOL))completion;
- (void)refresh;
- (void)cancel;
@end
@interface NMChatViewModel : NSObject
@property(nonatomic, copy, nullable) void (^onChange)(void);
@property(nonatomic, readonly) NSArray<NMChatMessage *> *items;
@property(nonatomic, readonly, nullable) NMPerson *person;
@property(nonatomic, readonly) NSInteger identifier;
@property(nonatomic, readonly) BOOL loading, sending, hasMore, loadingOlder, archived, archiving;
@property(nonatomic, readonly, nullable) NSError *error;
- (instancetype)initWithID:(NSInteger)identifier repository:(id<NMCommunicationRepositoryProtocol>)repository;
- (void)refresh;
- (void)setArchived:(BOOL)archived completion:(void (^)(BOOL))completion;
- (void)older;
- (void)cancel;
- (void)send:(NSString *)text completion:(void (^)(BOOL))completion;
@end
NS_ASSUME_NONNULL_END
