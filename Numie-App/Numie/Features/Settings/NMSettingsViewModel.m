#import "NMLocalization.h"
#import "NMSettingsViewModel.h"
#import "NMAPIClient.h"
#import "NMAppStore.h"
#import "NMPurchases.h"
@interface NMSettingsViewModel ()
@property(nonatomic, readwrite) BOOL working, loadingProducts;
@property(nonatomic, readwrite) NSArray *products;
@property(nonatomic, copy, readwrite) NSString *productMessage;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic,strong) NSMutableDictionary *pendingPreference;
@property(nonatomic) NMPurchaseStage purchaseStage;
@property(nonatomic, copy, readwrite) NSString *purchaseFeedback;
@end
@implementation NMSettingsViewModel
- (instancetype)init {
    if ((self = [super init])) {
        _products = @[];
        _pendingPreference=NSMutableDictionary.new;
        _productMessage = @"";
        _purchaseFeedback = @"";
        [NSNotificationCenter.defaultCenter addObserver:self
                                               selector:@selector(changed)
                                                   name:NMAppStateDidChange
                                                 object:nil];
    }
    return self;
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)changed {
    if (self.onChange)
        self.onChange();
}
- (NSDictionary *)settings {
    NSMutableDictionary *settings = [NMDictionary(NMAppStore.shared.snapshot[@"settings"]) mutableCopy];
    [settings addEntriesFromDictionary:self.pendingPreference ?: @{}];
    return settings;
}
- (NSInteger)balance {
    return NMInteger(NMAppStore.shared.snapshot[@"balance"]);
}
- (void)refresh {
    __weak typeof(self) w = self;
    [NMAppRepository.shared refresh:^(NSError *e) {
        if (e) {
            w.error = e;
            [w changed];
        }
    }];
    [NMCommunicationRepository.new wallet:^(NSDictionary *r, NSError *e) {
        if (e) {
            w.error = e;
            [w changed];
        }
    }];
}
- (BOOL)isSavingPreference:(NSString *)key {return self.pendingPreference[key]!=nil;}
- (void)setPreference:(NSString *)key value:(BOOL)value {
 if([self isSavingPreference:key])return;
 self.pendingPreference[key]=@(value);self.working=YES;self.error=nil;[self changed];__weak typeof(self) w=self;
 [NMAccountRepository.new saveSettings:@{key:@(value)} completion:^(NSError *error){[w.pendingPreference removeObjectForKey:key];w.working=w.pendingPreference.count>0;w.error=error;[w changed];}];
}
- (void)loadProducts {
    if (self.loadingProducts || self.working)
        return;
    self.loadingProducts = YES;
    self.purchaseFeedback = @"";
    self.error = nil;
    self.productMessage = @"";
    [self changed];
    __weak typeof(self) w = self;
    NSUInteger version = NMAppStore.shared.version;
    NSString *identity = [NMAPIClient token] ?: @"";
    [NMPurchases.shared products:^(NSDictionary *r, NSString *failure) {
        w.loadingProducts = NO;
        if (![identity isEqual:([NMAPIClient token] ?: @"")])
            return;
        if (r) {
            w.products = NMArray(r[@"products"]);
            [NMAppStore.shared acceptServerSnapshot:@{@"balance" : r[@"balance"] ?: @0} requestedAtVersion:version];
            w.productMessage = w.products.count ? @"" : NML(@"No coin packages are available in the App Store yet.");
        }
        if(failure)
            w.error = [NSError errorWithDomain:@"Numie.StoreKit"
                                          code:0
                                      userInfo:@{NSLocalizedDescriptionKey : failure}];
        [w changed];
    } catalog:^(NSDictionary *context){
        if(![identity isEqual:([NMAPIClient token]?:@"")])return;
        NSMutableArray *items=NSMutableArray.new;
        for(NSDictionary *entry in NMArray(context[@"products"])){NSMutableDictionary *item=entry.mutableCopy;item[@"price"]=[NSString stringWithFormat:@"$%.2f",[entry[@"priceUSD"]doubleValue]];item[@"available"]=@NO;[items addObject:item];}
        w.products=items;
        [NMAppStore.shared acceptServerSnapshot:@{@"balance":context[@"balance"]?:@0} requestedAtVersion:version];
        [w changed];
    }];
}
- (NSString *)purchaseStatus {
    switch(self.purchaseStage){
        case NMPurchaseStagePreparing:return NML(@"Preparing your purchase…");
        case NMPurchaseStageAwaitingPayment:return NML(@"Waiting for App Store…");
        case NMPurchaseStageDelivering:return NML(@"Adding your coins…");
        case NMPurchaseStageIdle:return @"";
    }
}
- (void)buy:(NSString *)identifier {
    if (self.working || self.loadingProducts)
        return;
    self.working = YES;
    self.purchaseStage = NMPurchaseStagePreparing;
    self.purchaseFeedback = @"";
    self.error = nil;
    [self changed];
    __weak typeof(self) w = self;
    [NMPurchases.shared purchase:identifier
                        progress:^(NMPurchaseStage stage) {
                            w.purchaseStage = stage;
                            [w changed];
                        }
                      completion:^(NSDictionary *r, NSString *failure) {
                          w.working = NO;
                          w.purchaseStage = NMPurchaseStageIdle;
                          w.purchaseFeedback = failure ?: NML(@"Coins added to your balance.");
                          if (failure)
                              w.error = [NSError errorWithDomain:@"Numie.StoreKit"
                                                            code:0
                                                        userInfo:@{NSLocalizedDescriptionKey : failure}];
                          else
                              [NMAppStore.shared acceptPatch:@{@"balance" : r[@"balance"] ?: @0}];
                          [w changed];
                      }];
}
- (void)logout:(NMRepositoryCompletion)completion {
    if (self.working || self.loadingProducts)
        return;
    self.working = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) w = self;
    [NMCommunicationRepository.new logout:^(NSError *e) {
        w.working = NO;
        w.error = e;
        [w changed];
        completion(e);
    }];
}
@end
