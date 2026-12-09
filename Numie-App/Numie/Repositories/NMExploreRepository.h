#import "NMAppRepository.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMExploreRepository : NSObject
- (void)setSaved:(BOOL)saved event:(NSInteger)identifier completion:(NMRepositoryCompletion)completion;
@end
NS_ASSUME_NONNULL_END
