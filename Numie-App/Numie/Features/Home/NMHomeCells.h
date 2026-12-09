#import "NMModels.h"
#import "NMNativeViewController.h"
@interface NMHomeEventCollectionCell : UICollectionViewCell
- (void)configure:(NMEvent *)event share:(void (^)(void))share more:(void (^)(void))more;
@end
@interface NMHomeGroupCollectionCell : UICollectionViewCell
- (void)configure:(NMGroup *)group;
@end
@interface NMHomeEventTableCell : UITableViewCell
- (void)configure:(NMEvent *)event share:(void (^)(void))share more:(void (^)(void))more;
@end
