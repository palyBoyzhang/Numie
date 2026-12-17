#import "NMLocalization.h"
#import "NMQRCodeScannerViewController.h"
#import "NMMediaPermissions.h"
#import <AVFoundation/AVFoundation.h>
@interface NMQRCodeScannerViewController () <AVCaptureMetadataOutputObjectsDelegate>
@property(nonatomic, strong) AVCaptureSession *session;
@property(nonatomic, strong) AVCaptureVideoPreviewLayer *preview;
@property(nonatomic, strong) UIView *cameraView;
@property(nonatomic, strong) UILabel *status;
@property(nonatomic, strong) dispatch_queue_t captureQueue;
@property(atomic) BOOL finished;
@property(nonatomic) BOOL requestedAccess, requestingAccess, cameraAuthorized;
@end
@implementation NMQRCodeScannerViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    [self configureTitle:NML(@"Scan a ticket") close:YES];
    self.view.accessibilityIdentifier = @"numie.native.ticketScanner";
    self.captureQueue = dispatch_queue_create("cn.numieapps.ticket-scanner", DISPATCH_QUEUE_SERIAL);
    self.cameraView = UIView.new;
    self.cameraView.backgroundColor = UIColor.blackColor;
    self.cameraView.layer.cornerRadius = 24;
    self.cameraView.clipsToBounds = YES;
    self.status = NMLabel(NML(@"Point the camera at the ticket QR code."), 15, UIFontWeightRegular);
    __weak typeof(self) w = self;
    NMButton *manual = [NMButton button:NML(@"Enter code instead")
                                 symbol:@"keyboard"
                                 action:^{
                                     [w goBack];
                                 }];
    UIStackView *stack = NMStack(UILayoutConstraintAxisVertical, 18);
    [stack addArrangedSubview:self.cameraView];
    [self.cameraView.heightAnchor constraintEqualToConstant:320].active = YES;
    [stack addArrangedSubview:self.status];
    [stack addArrangedSubview:manual];
    [self.view addSubview:stack];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:20],
        [stack.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20]
    ]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(cameraAccessChanged) name:UIApplicationDidBecomeActiveNotification object:nil];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if(!self.requestedAccess){self.requestedAccess=YES;[self requestCameraAccess];}
}
- (void)requestCameraAccess {
    if(self.finished||self.requestingAccess||!self.view.window)return;
    self.requestingAccess=YES;__weak typeof(self) w=self;
    [NMMediaPermissions request:@"camera" presenter:self completion:^(NSDictionary *result){
        if(!w)return;w.requestingAccess=NO;
        if(w.finished||!w.view.window)return;
        w.cameraAuthorized=[result[@"granted"]boolValue];
        if(!w.cameraAuthorized){w.status.text=NML(@"Camera access is unavailable. You can enter the ticket code manually.");return;}
        w.status.text=NML(@"Point the camera at the ticket QR code.");
        if(w.session){w.preview.session=w.session;AVCaptureSession *session=w.session;dispatch_async(w.captureQueue,^{if(!w.finished&&[NMMediaPermissions isCaptureAuthorized:@"camera"])[session startRunning];});}
        else [w configureCapture];
    }];
}
- (void)cameraAccessChanged {
    if(self.finished||!self.view.window||self.requestingAccess)return;
    BOOL authorized=[NMMediaPermissions isCaptureAuthorized:@"camera"];
    if(authorized&&!self.cameraAuthorized){[self requestCameraAccess];return;}
    if(!authorized&&self.cameraAuthorized){self.cameraAuthorized=NO;AVCaptureSession *session=self.session;self.preview.session=nil;dispatch_async(self.captureQueue,^{[session stopRunning];});self.status.text=NML(@"Camera access is off. Reopen the scanner or enter the ticket code manually.");}
}
- (void)configureCapture {
    __weak typeof(self) w = self;
    dispatch_async(self.captureQueue, ^{
        if(!w||w.finished||![NMMediaPermissions isCaptureAuthorized:@"camera"])return;
        AVCaptureDevice *device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
        NSError *error = nil;
        AVCaptureDeviceInput *input = device ? [AVCaptureDeviceInput deviceInputWithDevice:device error:&error] : nil;
        AVCaptureSession *session = AVCaptureSession.new;
        AVCaptureMetadataOutput *output = AVCaptureMetadataOutput.new;
        if (!input || ![session canAddInput:input] || ![session canAddOutput:output]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                w.status.text = NML(@"The camera is unavailable. Enter the ticket code manually.");
            });
            return;
        }
        [session beginConfiguration];
        [session addInput:input];
        [session addOutput:output];
        [output setMetadataObjectsDelegate:w queue:dispatch_get_main_queue()];
        if (![output.availableMetadataObjectTypes containsObject:AVMetadataObjectTypeQRCode]) {
            [session commitConfiguration];
            dispatch_async(dispatch_get_main_queue(), ^{
                w.status.text = NML(@"QR scanning is unavailable. Enter the ticket code manually.");
            });
            return;
        }
        output.metadataObjectTypes = @[ AVMetadataObjectTypeQRCode ];
        [session commitConfiguration];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (w.finished || !w.view.window)
                return;
            w.session = session;
            [NSNotificationCenter.defaultCenter addObserver:w
                                                   selector:@selector(cameraInterrupted:)
                                                       name:AVCaptureSessionWasInterruptedNotification
                                                     object:session];
            [NSNotificationCenter.defaultCenter addObserver:w
                                                   selector:@selector(cameraInterrupted:)
                                                       name:AVCaptureSessionRuntimeErrorNotification
                                                     object:session];
            [NSNotificationCenter.defaultCenter addObserver:w
                                                   selector:@selector(cameraResumed:)
                                                       name:AVCaptureSessionInterruptionEndedNotification
                                                     object:session];
            w.preview = [AVCaptureVideoPreviewLayer layerWithSession:session];
            w.preview.videoGravity = AVLayerVideoGravityResizeAspectFill;
            [w.cameraView.layer addSublayer:w.preview];
            [w.view setNeedsLayout];
            dispatch_async(w.captureQueue, ^{
                if (!w.finished && [NMMediaPermissions isCaptureAuthorized:@"camera"])
                    [session startRunning];
            });
        });
    });
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.preview.frame = self.cameraView.bounds;
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.isBeingDismissed || self.navigationController.isBeingDismissed || self.isMovingFromParentViewController) {
        self.finished = YES;
        AVCaptureSession *session = self.session;
        dispatch_async(self.captureQueue, ^{
            [session stopRunning];
        });
    }
}
- (void)cameraInterrupted:(NSNotification *)notification {
    __weak typeof(self) w = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!w.finished)
            w.status.text = NML(@"Camera paused or unavailable. You can enter the ticket code manually.");
    });
}
- (void)cameraResumed:(NSNotification *)notification {
    __weak typeof(self) w=self;
    dispatch_async(dispatch_get_main_queue(),^{[w requestCameraAccess];});
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    AVCaptureSession *session = _session;
    dispatch_async(_captureQueue ?: dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
        [session stopRunning];
    });
}
- (void)captureOutput:(AVCaptureOutput *)output
    didOutputMetadataObjects:(NSArray<__kindof AVMetadataObject *> *)objects
              fromConnection:(AVCaptureConnection *)connection {
    if (self.finished)
        return;
    for (AVMetadataObject *object in objects) {
        if (![object isKindOfClass:AVMetadataMachineReadableCodeObject.class])
            continue;
        NSString *code = ((AVMetadataMachineReadableCodeObject *)object).stringValue;
        if (!code.length)
            continue;
        self.finished = YES;
        AVCaptureSession *session = self.session;
        dispatch_async(self.captureQueue, ^{
            [session stopRunning];
        });
        void (^done)(NSString *) = self.completion;
        [self dismissViewControllerAnimated:YES
                                 completion:^{
                                     if (done)
                                         done(code);
                                 }];
        break;
    }
}
@end
