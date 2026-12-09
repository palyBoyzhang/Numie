#import <AVFoundation/AVFoundation.h>
/// Owns capture work on a private serial queue. Never waits for capture from the UI thread.
@interface NMCallCamera : NSObject
- (instancetype)initWithPreviewLayer:(AVCaptureVideoPreviewLayer *)layer;
- (void)start:(void (^)(BOOL running))completion;
- (void)stop;
@end
