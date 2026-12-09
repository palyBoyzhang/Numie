#import "NMModels.h"
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
typedef void (^NMRepositoryCompletion)(NSError *_Nullable error);
@protocol NMAppRepositoryProtocol <NSObject>
@property(nonatomic, readonly) NMSnapshot *current;
- (void)refresh:(NMRepositoryCompletion)completion;
@end
@interface NMAppRepository : NSObject <NMAppRepositoryProtocol>
+ (instancetype)shared;
@end
@interface NMNotificationRepository : NSObject
- (NSURLSessionDataTask *_Nullable)fetch:(void (^)(NSArray<NMNotice *> *items, NSError *_Nullable error))completion;
- (void)markRead:(NMNotice *)notice completion:(NMRepositoryCompletion)completion;
- (void)markAllRead:(NMRepositoryCompletion)completion;
@end
NS_ASSUME_NONNULL_END
