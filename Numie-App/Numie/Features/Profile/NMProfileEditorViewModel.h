#import "NMAccountRepository.h"
#import "NMSnapshotViewModel.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMProfileEditorViewModel : NSObject
@property(nonatomic, copy, readonly) NSString *field;
@property(nonatomic, strong) id value;
@property(nonatomic, strong, readonly) NSMutableDictionary *account;
@property(nonatomic, readonly) BOOL hasPassword, emailChanged, valid, dirty, working;
@property(nonatomic, strong, readonly, nullable) NSError *error;
@property(nonatomic, copy, nullable) void (^onChange)(void);
- (instancetype)initWithField:(NSString *)field repository:(id<NMAccountRepositoryProtocol>)repository;
- (void)inputDidChange;
- (void)save:(NMRepositoryCompletion)completion;
@end
@interface NMProfileSettingsViewModel : NMSnapshotViewModel
@property(nonatomic, readonly) BOOL savingPreference;
@property(nonatomic, readonly) NSDictionary *settings;
- (BOOL)isSavingPreference:(NSString *)key;
- (void)setPreference:(NSString *)key value:(BOOL)value completion:(NMRepositoryCompletion)completion;
@end
NS_ASSUME_NONNULL_END
