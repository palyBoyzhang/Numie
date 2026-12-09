#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface NMImageView : UIImageView
+ (void)clearCache;
- (void)loadPath:(NSString *)path;
@end
NSString *NMCoverPath(NSInteger index, NSString *_Nullable uploaded);
NSString *NMProfilePath(NSString *_Nullable avatar, NSInteger preset);
NS_ASSUME_NONNULL_END
