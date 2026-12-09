#import <Foundation/Foundation.h>
typedef NS_ENUM(NSInteger, NMPurchaseStage) {
    NMPurchaseStageIdle,
    NMPurchaseStagePreparing,
    NMPurchaseStageAwaitingPayment,
    NMPurchaseStageDelivering
};
@interface NMPurchases : NSObject
+ (instancetype)shared;
- (void)resumePending;
- (void)products:(void (^)(NSDictionary *,NSString *))completion catalog:(void (^)(NSDictionary *))catalog;
- (void)purchase:(NSString *)productID progress:(void (^)(NMPurchaseStage stage))progress completion:(void (^)(NSDictionary *,NSString *))completion;
@end
