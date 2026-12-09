#import "NMFormViewController.h"
#import "NMNativeViewController.h"
@interface NMExploreViewController : NMNativeViewController
- (instancetype)initWithQuery:(NSString *)query city:(NSString *)city;
@end
@interface NMExploreFiltersViewController : NMFormViewController
- (instancetype)initWithCount:(NSInteger)count;
@end
