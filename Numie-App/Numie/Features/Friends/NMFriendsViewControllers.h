#import "NMNativeViewController.h"
@interface NMFriendsViewController : NMNativeViewController
@end
@interface NMConnectionsViewController : NMNativeViewController
- (instancetype)initWithTab:(NSString *)tab;
@end
@interface NMPersonViewController : NMNativeViewController
- (instancetype)initWithID:(NSInteger)identifier;
@end
