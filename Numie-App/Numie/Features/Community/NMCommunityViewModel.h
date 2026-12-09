#import "NMCommunityRepository.h"
#import "NMSnapshotViewModel.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMCommunityViewModel : NMSnapshotViewModel
@property(nonatomic, readonly) NSInteger identifier;
@property(nonatomic, readonly) NMEvent *_Nullable event;
@property(nonatomic, readonly) NMGroup *_Nullable group;
@property(nonatomic, readonly) BOOL working;
@property(nonatomic, strong, readonly, nullable) NSError *actionError;
- (instancetype)initWithID:(NSInteger)identifier groupName:(NSString *)name;
- (void)setJoined:(BOOL)joined completion:(NMCommunityResponse)completion;
- (void)registerGuests:(NSInteger)guests completion:(NMCommunityResponse)completion;
- (void)cancelRegistration:(NMCommunityResponse)completion;
- (void)cancelEvent:(NMCommunityResponse)completion;
@end
@interface NMCommunityEditorViewModel : NSObject
@property(nonatomic, readonly) BOOL isGroup, editing, working, dirty, valid;
@property(nonatomic, readonly) NSInteger identifier;
@property(nonatomic, strong, readonly) NSMutableDictionary<NSString *, id> *values;
@property(nonatomic, strong, readonly, nullable) NSError *error;
@property(nonatomic, copy, nullable) void (^onChange)(void);
- (instancetype)initWithGroup:(BOOL)group identifier:(NSInteger)identifier groupName:(NSString *)name;
- (void)change:(NSString *)key value:(id)value;
- (NSArray<NMGroup *> *)ownedGroups;
- (void)selectDefaultGroupIfNeeded;
- (void)prepareCreationMode:(NSString *)mode source:(nullable NMEvent *)event keepGroup:(BOOL)keep;
- (void)submit:(NMCommunityResponse)completion;
- (void)saveDraft:(NMRepositoryCompletion)completion;
@end
NS_ASSUME_NONNULL_END
