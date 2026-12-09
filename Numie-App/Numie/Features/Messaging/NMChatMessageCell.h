#import <UIKit/UIKit.h>
#import "NMCommunicationModels.h"
#import "NMPerson.h"
@interface NMChatMessageCell : UITableViewCell
- (void)configure:(NMChatMessage *)message person:(NMPerson *)person day:(NSString *)day groupStart:(BOOL)start groupEnd:(BOOL)end;
@end
