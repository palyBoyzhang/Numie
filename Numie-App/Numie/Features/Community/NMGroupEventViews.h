#import "NMCommunityViewModel.h"
#import "NMNativeViewController.h"
NSArray<NMEvent *> *NMEventsForGroup(NMSnapshot *snapshot, NSInteger group);
@interface NMGroupEventRow : UIView
- (instancetype)initWithEvent:(NMEvent *)event saved:(BOOL)saved busy:(BOOL)busy open:(void (^)(void))open save:(void (^)(void))save;
@end
@interface NMGroupEventsViewController : NMNativeViewController
- (instancetype)initWithGroup:(NSInteger)identifier;
@end
