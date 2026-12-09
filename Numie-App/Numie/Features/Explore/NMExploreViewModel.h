#import "NMExploreRepository.h"
#import "NMSnapshotViewModel.h"
NS_ASSUME_NONNULL_BEGIN
NSArray<NSString *> *NMExploreCategories(void);
@interface NMExploreViewModel : NMSnapshotViewModel
@property(nonatomic, copy) NSString *query, *city, *category, *period, *source, *searchType;
@property(nonatomic, readonly) NSArray<NMEvent *> *events;
@property(nonatomic, readonly) NSArray<NMGroup *> *groups;
@property(nonatomic, readonly) NSArray<NSString *> *cities;
@property(nonatomic, readonly) BOOL switchingFilter;
- (void)refreshFilters;
- (BOOL)isSaving:(NSInteger)identifier;
- (void)toggleSaved:(NMEvent *)event completion:(NMRepositoryCompletion)completion;
@end
NS_ASSUME_NONNULL_END
