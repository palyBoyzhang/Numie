#import "NMCommunicationRepository.h"
#import <UIKit/UIKit.h>
@interface NMSettingsViewModel : NSObject
@property(nonatomic, copy) void (^onChange)(void);
@property(nonatomic, readonly) NSDictionary *settings;
@property(nonatomic, readonly) NSInteger balance;
@property(nonatomic, readonly) BOOL working, loadingProducts;
@property(nonatomic, readonly) NSArray *products;
@property(nonatomic, readonly) NSString *productMessage;
@property(nonatomic, readonly) NSString *purchaseStatus, *purchaseFeedback;
@property(nonatomic, readonly) NSError *error;
- (void)refresh;
- (BOOL)isSavingPreference:(NSString *)key;
- (void)setPreference:(NSString *)key value:(BOOL)value;
- (void)loadProducts;
- (void)buy:(NSString *)identifier;
- (void)logout:(NMRepositoryCompletion)completion;
@end
