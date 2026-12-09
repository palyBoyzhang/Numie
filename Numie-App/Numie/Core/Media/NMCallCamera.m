#import "NMCallCamera.h"
#import "NMMediaPermissions.h"
@interface NMCallCamera ()
@property(nonatomic,strong) dispatch_queue_t queue;
@property(nonatomic,strong) AVCaptureSession *session;
@property(nonatomic,strong) AVCaptureVideoPreviewLayer *preview;
@property(atomic) NSUInteger generation;
@end
@implementation NMCallCamera
- (instancetype)initWithPreviewLayer:(AVCaptureVideoPreviewLayer *)layer {
    if((self=[super init])){_preview=layer;_queue=dispatch_queue_create("com.numie.camera.preview",DISPATCH_QUEUE_SERIAL);}
    return self;
}
- (void)start:(void (^)(BOOL))completion {
    NSAssert(NSThread.isMainThread,@"Camera intent is owned by the main thread");
    NSUInteger token=++self.generation;
    dispatch_async(self.queue,^{
        NSAssert(!NSThread.isMainThread,@"Capture setup must not block navigation");
        if(token!=self.generation)return;
        BOOL available=[NMMediaPermissions isCaptureAuthorized:@"camera"];
        if(available&&!self.session){
            AVCaptureDevice *device=[AVCaptureDevice defaultDeviceWithDeviceType:AVCaptureDeviceTypeBuiltInWideAngleCamera mediaType:AVMediaTypeVideo position:AVCaptureDevicePositionFront];
            NSError *error=nil;AVCaptureDeviceInput *input=device?[AVCaptureDeviceInput deviceInputWithDevice:device error:&error]:nil;
            AVCaptureSession *session=AVCaptureSession.new;[session beginConfiguration];session.sessionPreset=AVCaptureSessionPresetMedium;
            if(input&&[session canAddInput:input]){[session addInput:input];self.session=session;}else available=NO;
            [session commitConfiguration];
        }
        available=available&&self.session!=nil;
        dispatch_async(dispatch_get_main_queue(),^{
            if(token!=self.generation)return;
            if(!available){completion(NO);return;}
            self.preview.session=self.session;
            AVCaptureConnection *connection=self.preview.connection;
            if(@available(iOS 17.0,*)){if([connection isVideoRotationAngleSupported:90])connection.videoRotationAngle=90;}
            else if(connection.isVideoOrientationSupported)connection.videoOrientation=AVCaptureVideoOrientationPortrait;
            if(connection.isVideoMirroringSupported){connection.automaticallyAdjustsVideoMirroring=NO;connection.videoMirrored=YES;}
            dispatch_async(self.queue,^{
                if(token!=self.generation)return;
                [self.session startRunning];BOOL running=self.session.isRunning;
                dispatch_async(dispatch_get_main_queue(),^{if(token==self.generation)completion(running);});
            });
        });
    });
}
- (void)stop {
    NSAssert(NSThread.isMainThread,@"Camera intent is owned by the main thread");
    NSUInteger token=++self.generation;
    // The block keeps the preview layer alive until capture has stopped, even after the page exits.
    dispatch_async(self.queue,^{
        NSAssert(!NSThread.isMainThread,@"Capture shutdown must not block navigation");
        if(self.session.isRunning)[self.session stopRunning];
        dispatch_async(dispatch_get_main_queue(),^{if(token==self.generation)self.preview.session=nil;});
    });
}
@end
