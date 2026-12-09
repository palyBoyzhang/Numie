#import <Foundation/Foundation.h>
@protocol NMNavigationGuard <NSObject>
@property(nonatomic, readonly) BOOL hasUnsavedChanges;
- (void)requestBack;
@end
