#import "NMFormViewController.h"
@interface NMInboxViewController : NMNativeViewController
- (instancetype)initWithArchived:(BOOL)archived;
@end
@interface NMChatViewController : NMFormViewController
- (instancetype)initWithID:(NSInteger)identifier;
@end
