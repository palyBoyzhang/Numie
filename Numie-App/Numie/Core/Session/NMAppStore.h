#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
FOUNDATION_EXPORT NSNotificationName const NMAppStateDidChange;
@interface NMAppStore : NSObject
+ (instancetype)shared;
@property(nonatomic, readonly) NSDictionary *snapshot;
@property(nonatomic, readonly) NSUInteger version;
- (void)acceptPatch:(NSDictionary *)patch;
- (void)acceptServerSnapshot:(NSDictionary *)snapshot requestedAtVersion:(NSUInteger)version;
- (void)reset;
- (BOOL)adoptCredentialAfterAccountUpdateFrom:(NSString *)oldIdentity;
@end
NS_ASSUME_NONNULL_END
