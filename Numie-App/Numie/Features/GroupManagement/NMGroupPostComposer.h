#import "NMContentSheet.h"
@interface NMGroupPostComposer : NMContentSheet
- (instancetype)initWithGroup:(NSInteger)group kind:(NSString *)kind photo:(NSString *)photo published:(void (^)(void))published;
@end
