#import "NMNativeViewController.h"
@interface NMQRCodeScannerViewController : NMNativeViewController
@property(nonatomic,copy) void (^completion)(NSString *code);
@end
