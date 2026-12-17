#import "NMLocalization.h"
#import "NMPurchases.h"
#import "NMAPIClient.h"
#import "NMAppStore.h"
#import <StoreKit/StoreKit.h>
@interface NMPurchases () <SKPaymentTransactionObserver,SKProductsRequestDelegate>
@property(nonatomic,strong) NSMutableDictionary<NSString *,SKProduct *> *catalog;
@property(nonatomic,strong) NSMapTable<SKProductsRequest *,id> *requests;
@property(nonatomic,strong) NSMutableSet<NSString *> *delivering;
@property(nonatomic,copy) void (^purchaseCompletion)(NSDictionary *,NSString *);
@property(nonatomic,copy) NSString *activeProduct;
@property(nonatomic,copy) void (^purchaseProgress)(NMPurchaseStage);
@property(nonatomic) BOOL observing;
@end
@implementation NMPurchases
+ (instancetype)shared {static NMPurchases *instance;static dispatch_once_t once;dispatch_once(&once,^{instance=NMPurchases.new;instance.catalog=NSMutableDictionary.new;instance.requests=[NSMapTable strongToStrongObjectsMapTable];instance.delivering=NSMutableSet.new;});return instance;}
- (void)resumePending {
 if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self resumePending];});return;}
 if(!self.observing){self.observing=YES;[SKPaymentQueue.defaultQueue addTransactionObserver:self];}
 if([NMAPIClient hasSession]&&NMAppStore.shared.snapshot[@"profileCompletionRequired"]&&![NMAppStore.shared.snapshot[@"profileCompletionRequired"]boolValue])for(SKPaymentTransaction *transaction in SKPaymentQueue.defaultQueue.transactions)if(transaction.transactionState==SKPaymentTransactionStatePurchased||transaction.transactionState==SKPaymentTransactionStateRestored)[self deliver:transaction];
}
- (void)products:(void (^)(NSDictionary *,NSString *))completion catalog:(void (^)(NSDictionary *))catalog {
 if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self products:completion catalog:catalog];});return;}
 [NMAPIClient requestPath:@"/api/v1/wallet" method:@"GET" body:nil completion:^(NSDictionary *context,NSInteger status,NSString *error){
  if(error||status!=200){completion(nil,error?:context[@"error"]?:NML(@"Unable to load products."));return;}
  if(catalog)catalog(context);
  NSMutableSet *identifiers=NSMutableSet.new;for(NSDictionary *entry in context[@"products"])[identifiers addObject:entry[@"id"]];
  SKProductsRequest *request=[[SKProductsRequest alloc] initWithProductIdentifiers:identifiers];request.delegate=self;
  void (^done)(NSArray *,NSString *)=^(NSArray *products,NSString *failure){
   NSMutableArray *items=NSMutableArray.new;
   for(SKProduct *product in products)self.catalog[product.productIdentifier]=product;
   for(NSDictionary *entry in context[@"products"]){
    NSMutableDictionary *item=[entry mutableCopy];SKProduct *product=self.catalog[entry[@"id"]];
    item[@"available"]=@(product!=nil);
    if(product){NSNumberFormatter *formatter=NSNumberFormatter.new;formatter.numberStyle=NSNumberFormatterCurrencyStyle;formatter.locale=product.priceLocale;item[@"price"]=[formatter stringFromNumber:product.price]?:@"";}
    else item[@"price"]=[NSString stringWithFormat:@"$%.2f",[entry[@"priceUSD"] doubleValue]];
    [items addObject:item];
   }
   [items sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"coins"] compare:b[@"coins"]];}];
   completion(@{@"products":items,@"balance":context[@"balance"]?:@0,@"history":context[@"history"]?:@[]},failure);

  };
  [self.requests setObject:[done copy] forKey:request];[request start];
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,30*NSEC_PER_SEC),dispatch_get_main_queue(),^{if([self.requests objectForKey:request]){[request cancel];[self completeRequest:request products:nil error:NML(@"The App Store did not respond. Please try again.")];}});
 }];
}
- (void)completeRequest:(SKProductsRequest *)request products:(NSArray *)products error:(NSString *)error {if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self completeRequest:request products:products error:error];});return;}void (^done)(NSArray *,NSString *)=[self.requests objectForKey:request];[self.requests removeObjectForKey:request];if(done)done(products,error);}
- (void)productsRequest:(SKProductsRequest *)request didReceiveResponse:(SKProductsResponse *)response {[self completeRequest:request products:response.products error:nil];}
- (void)request:(SKRequest *)request didFailWithError:(NSError *)error {[self completeRequest:(id)request products:nil error:NML(@"Unable to load App Store products. Please try again.")];}
- (void)purchase:(NSString *)productID progress:(void (^)(NMPurchaseStage))progress completion:(void (^)(NSDictionary *,NSString *))completion {
 if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self purchase:productID progress:progress completion:completion];});return;}
 [self resumePending];
 if(![SKPaymentQueue canMakePayments]){completion(nil,NML(@"Purchases are not available on this device."));return;}
 if(self.purchaseCompletion){completion(nil,NML(@"A purchase is already in progress."));return;}
 for(SKPaymentTransaction *transaction in SKPaymentQueue.defaultQueue.transactions)if([transaction.payment.productIdentifier isEqual:productID]){completion(nil,NML(@"A previous purchase is still being processed. Please try again shortly."));return;}
 SKProduct *product=self.catalog[productID];if(!product){completion(nil,NML(@"Please reload the available products."));return;}
 self.purchaseCompletion=completion;self.activeProduct=productID;self.purchaseProgress=progress;
 if(self.purchaseProgress)self.purchaseProgress(NMPurchaseStagePreparing);
 [NMAPIClient requestPath:@"/api/v1/wallet" method:@"GET" body:nil completion:^(NSDictionary *context,NSInteger status,NSString *error){
  BOOL allowed=NO;for(NSDictionary *entry in context[@"products"])if([entry[@"id"] isEqual:productID])allowed=YES;
  NSUUID *account=[[NSUUID alloc] initWithUUIDString:context[@"appAccountToken"]?:@""];
  if(error||status!=200||!account||!allowed){[self finishUI:nil error:error?:context[@"error"]?:NML(@"Unable to start purchase.")];return;}
  SKMutablePayment *payment=[SKMutablePayment paymentWithProduct:product];payment.applicationUsername=account.UUIDString.lowercaseString;payment.quantity=1;if(self.purchaseProgress)self.purchaseProgress(NMPurchaseStageAwaitingPayment);[SKPaymentQueue.defaultQueue addPayment:payment];
 }];
}
- (void)finishUI:(NSDictionary *)result error:(NSString *)error {if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self finishUI:result error:error];});return;}void (^done)(NSDictionary *,NSString *)=self.purchaseCompletion;self.purchaseCompletion=nil;self.purchaseProgress=nil;self.activeProduct=nil;if(done)done(result,error);}
- (void)deliver:(SKPaymentTransaction *)transaction {
 if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self deliver:transaction];});return;}
 NSString *identifier=transaction.transactionIdentifier;
 NSString *identity=[NMAPIClient token]?:@"";
 if(![NMAPIClient hasSession]||!NMAppStore.shared.snapshot[@"profileCompletionRequired"]||[NMAppStore.shared.snapshot[@"profileCompletionRequired"]boolValue]||!identifier.length){
  if([self.activeProduct isEqual:transaction.payment.productIdentifier])[self finishUI:nil error:NML(@"Coin delivery is pending. Sign in and reopen Numie coins to retry.")];
  return;
 }
 if([self.delivering containsObject:identifier])return;
 [self.delivering addObject:identifier];
 if([self.activeProduct isEqual:transaction.payment.productIdentifier]&&self.purchaseProgress)self.purchaseProgress(NMPurchaseStageDelivering);
 [NMAPIClient requestPath:@"/api/v1/iap/complete" method:@"POST" body:@{@"transactionId":identifier,@"productId":transaction.payment.productIdentifier?:@"",@"appAccountToken":transaction.payment.applicationUsername?:@""} completion:^(NSDictionary *result,NSInteger status,NSString *error){
  [self.delivering removeObject:identifier];
  BOOL sameAccount=[identity isEqual:([NMAPIClient token]?:@"")];
  BOOL active=[self.activeProduct isEqual:transaction.payment.productIdentifier];
  if(!error&&status>=200&&status<300){
   [SKPaymentQueue.defaultQueue finishTransaction:transaction];
   if(sameAccount)[NMAppStore.shared acceptPatch:@{@"balance":result[@"balance"]?:@0}];
   if(active)[self finishUI:result error:nil];
  }else{
   // Keep purchased transactions in Apple's queue until the server confirms durable delivery.
   if(active)[self finishUI:nil error:error?:result[@"error"]?:NML(@"Payment received. Coin delivery is pending. Reopen Numie coins to retry.")];
  }
 }];
}
- (void)paymentQueue:(SKPaymentQueue *)queue updatedTransactions:(NSArray<SKPaymentTransaction *> *)transactions {
 if(!NSThread.isMainThread){NSArray *copy=transactions.copy;dispatch_async(dispatch_get_main_queue(),^{[self paymentQueue:queue updatedTransactions:copy];});return;}
 for(SKPaymentTransaction *transaction in transactions)switch(transaction.transactionState){
  case SKPaymentTransactionStatePurchased:case SKPaymentTransactionStateRestored:[self deliver:transaction];break;
  case SKPaymentTransactionStateFailed:{BOOL cancelled=transaction.error.code==SKErrorPaymentCancelled;[queue finishTransaction:transaction];if([self.activeProduct isEqual:transaction.payment.productIdentifier])[self finishUI:nil error:cancelled?NML(@"Purchase cancelled."):NML(@"Purchase failed. Please try again.")];break;}
  case SKPaymentTransactionStateDeferred:if([self.activeProduct isEqual:transaction.payment.productIdentifier])[self finishUI:nil error:NML(@"Purchase is awaiting approval. Coins will appear after the payment is approved.")];break;
  case SKPaymentTransactionStatePurchasing:break;
 }
}
@end
