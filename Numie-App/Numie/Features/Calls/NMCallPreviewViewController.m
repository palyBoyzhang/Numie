#import "NMCallPreviewViewController.h"
#import "NMAppStore.h"
#import "NMCallCamera.h"
#import "NMMediaPermissions.h"
#import "NMImageView.h"
#import "NMSocialRepository.h"
@interface NMCallPreviewSurface : UIView
@end
@implementation NMCallPreviewSurface
+ (Class)layerClass {return AVCaptureVideoPreviewLayer.class;}
@end
@interface NMCallPreviewViewController ()
@property(nonatomic) NSInteger personID;
@property(nonatomic,strong) CAGradientLayer *background;
@property(nonatomic,strong) NMImageView *avatar,*ownAvatar;
@property(nonatomic,strong) NMCallPreviewSurface *surface;
@property(nonatomic,strong) NMCallCamera *camera;
@property(nonatomic,strong) UIView *avatarHolder,*localWindow,*controls,*dots;
@property(nonatomic,strong) UIStackView *center,*ending;
@property(nonatomic,strong) UILabel *nameLabel,*statusLabel,*hint;
@property(nonatomic,strong) NMButton *micButton,*cameraButton,*speakerButton;
@property(nonatomic,strong) NSURLSessionDataTask *personTask;
@property(nonatomic,strong) NSLayoutConstraint *centerY;
@property(nonatomic,strong) NSArray<CAShapeLayer *> *rings;
@property(nonatomic) BOOL visible,exited,started,requesting,awaitingSettings,cameraGranted,micGranted,cameraOn,muted,speaker,noAnswer;
@property(nonatomic) NSUInteger generation, permissionGeneration;
@property(nonatomic) CFTimeInterval deadline;
@end
@implementation NMCallPreviewViewController
- (instancetype)initWithPerson:(NSInteger)identifier {if((self=[super init]))_personID=identifier;return self;}
- (void)viewDidLoad {
    [super viewDidLoad];self.view.accessibilityIdentifier=@"numie.native.callPreview";
    self.background=CAGradientLayer.layer;self.background.colors=@[(id)NMColor(0xfff0e8).CGColor,(id)NMColor(0xffdcea).CGColor];[self.view.layer insertSublayer:self.background atIndex:0];
    __weak typeof(self) w=self;
    NMButton *close=[NMButton button:@"" symbol:@"xmark" action:^{[w goBack];}];close.accessibilityLabel=@"Close call";close.tintColor=NMColor(0x514744);close.backgroundColor=[UIColor.whiteColor colorWithAlphaComponent:.85];[close.widthAnchor constraintEqualToConstant:44].active=YES;
    UILabel *friends=NMLabel(@"",11,UIFontWeightRegular);friends.textColor=NMColor(0x9b817b);friends.attributedText=NMSymbolText(@"lock",@"Friends only",11,NMColor(0x9b817b));
    UILabel *preview=NMLabel(@"Preview",10,UIFontWeightRegular);preview.textColor=NMColor(0x9b817b);preview.textAlignment=NSTextAlignmentCenter;preview.backgroundColor=[UIColor.whiteColor colorWithAlphaComponent:.55];preview.layer.cornerRadius=12;preview.clipsToBounds=YES;
    for(UIView *v in @[close,friends,preview]){[self.view addSubview:v];v.translatesAutoresizingMaskIntoConstraints=NO;}
    [NSLayoutConstraint activateConstraints:@[[close.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],[close.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:18],[friends.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],[friends.centerYAnchor constraintEqualToAnchor:close.centerYAnchor],[preview.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],[preview.centerYAnchor constraintEqualToAnchor:close.centerYAnchor],[preview.widthAnchor constraintEqualToConstant:58],[preview.heightAnchor constraintEqualToConstant:25]]];
    self.center=NMStack(UILayoutConstraintAxisVertical,12);self.center.alignment=UIStackViewAlignmentCenter;[self.view addSubview:self.center];self.center.translatesAutoresizingMaskIntoConstraints=NO;
    self.centerY=[self.center.centerYAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.centerYAnchor constant:-100];
    [NSLayoutConstraint activateConstraints:@[self.centerY,[self.center.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24],[self.center.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24]]];
    self.avatarHolder=UIView.new;[self.avatarHolder.widthAnchor constraintEqualToConstant:138].active=YES;[self.avatarHolder.heightAnchor constraintEqualToConstant:138].active=YES;[self.center addArrangedSubview:self.avatarHolder];
    NSMutableArray *rings=NSMutableArray.new;for(NSUInteger i=0;i<3;i++){CAShapeLayer *ring=CAShapeLayer.layer;ring.fillColor=UIColor.clearColor.CGColor;ring.strokeColor=[NMAccent() colorWithAlphaComponent:.1+(2-i)*.06].CGColor;ring.lineWidth=1;[self.avatarHolder.layer addSublayer:ring];[rings addObject:ring];}self.rings=rings;
    self.avatar=NMImageView.new;self.avatar.layer.cornerRadius=48;self.avatar.layer.borderWidth=4;self.avatar.layer.borderColor=UIColor.whiteColor.CGColor;[self.avatarHolder addSubview:self.avatar];self.avatar.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[self.avatar.centerXAnchor constraintEqualToAnchor:self.avatarHolder.centerXAnchor],[self.avatar.centerYAnchor constraintEqualToAnchor:self.avatarHolder.centerYAnchor],[self.avatar.widthAnchor constraintEqualToConstant:96],[self.avatar.heightAnchor constraintEqualToConstant:96]]];
    self.nameLabel=NMLabel(@"Your friend",26,UIFontWeightBold);self.nameLabel.textAlignment=NSTextAlignmentCenter;[self.center addArrangedSubview:self.nameLabel];
    UIStackView *status=NMStack(UILayoutConstraintAxisHorizontal,3);status.alignment=UIStackViewAlignmentCenter;
    self.statusLabel=NMLabel(@"Preparing",14,UIFontWeightMedium);self.statusLabel.textColor=NMAccent();self.statusLabel.accessibilityIdentifier=@"numie.call.status";[status addArrangedSubview:self.statusLabel];
    self.dots=UIView.new;[self.dots.widthAnchor constraintEqualToConstant:19].active=YES;[self.dots.heightAnchor constraintEqualToConstant:14].active=YES;[status addArrangedSubview:self.dots];for(NSUInteger i=0;i<3;i++){UIView *dot=[[UIView alloc]initWithFrame:CGRectMake(i*6,8,3,3)];dot.backgroundColor=NMAccent();dot.layer.cornerRadius=1.5;[self.dots addSubview:dot];}[self.center addArrangedSubview:status];
    self.hint=NMLabel(@"Checking camera and microphone access",11,UIFontWeightRegular);self.hint.textColor=NMColor(0xa18c86);self.hint.textAlignment=NSTextAlignmentCenter;[self.center addArrangedSubview:self.hint];
    self.localWindow=UIView.new;self.localWindow.layer.cornerRadius=18;self.localWindow.layer.borderColor=UIColor.whiteColor.CGColor;self.localWindow.layer.borderWidth=3;self.localWindow.clipsToBounds=YES;self.localWindow.accessibilityIdentifier=@"numie.call.localPreview";self.localWindow.accessibilityValue=@"Your profile photo";[self.view addSubview:self.localWindow];self.localWindow.translatesAutoresizingMaskIntoConstraints=NO;
    self.localWindow.backgroundColor=NMColor(0xffe7de);UIImageView *fallback=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"person.crop.square.fill"]];fallback.contentMode=UIViewContentModeScaleAspectFit;fallback.tintColor=NMColor(0xcda9a3);[self.localWindow addSubview:fallback];NMPin(fallback,self.localWindow,UIEdgeInsetsMake(15,8,15,8));
    self.ownAvatar=NMImageView.new;NSDictionary *profile=NMDictionary(NMAppStore.shared.snapshot[@"profile"]);NSString *ownPath=NMProfilePath(NMString(profile[@"avatar"]),NMInteger(profile[@"avatarPreset"]));[self.ownAvatar loadPath:ownPath];self.ownAvatar.hidden=!ownPath.length;[self.localWindow addSubview:self.ownAvatar];NMPin(self.ownAvatar,self.localWindow,UIEdgeInsetsZero);
    self.surface=NMCallPreviewSurface.new;self.surface.hidden=YES;[self.localWindow addSubview:self.surface];NMPin(self.surface,self.localWindow,UIEdgeInsetsZero);AVCaptureVideoPreviewLayer *layer=(id)self.surface.layer;layer.videoGravity=AVLayerVideoGravityResizeAspectFill;self.camera=[[NMCallCamera alloc]initWithPreviewLayer:layer];
    UILabel *you=NMLabel(@"You",10,UIFontWeightMedium);you.textColor=UIColor.whiteColor;you.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.3];[self.localWindow addSubview:you];you.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[you.leadingAnchor constraintEqualToAnchor:self.localWindow.leadingAnchor constant:8],[you.bottomAnchor constraintEqualToAnchor:self.localWindow.bottomAnchor constant:-8]]];
    self.controls=UIView.new;self.controls.backgroundColor=[UIColor.whiteColor colorWithAlphaComponent:.7];self.controls.layer.cornerRadius=28;[self.view addSubview:self.controls];self.controls.translatesAutoresizingMaskIntoConstraints=NO;
    UIStackView *buttons=NMStack(UILayoutConstraintAxisHorizontal,0);buttons.distribution=UIStackViewDistributionEqualSpacing;[self.controls addSubview:buttons];NMPin(buttons,self.controls,UIEdgeInsetsMake(12,14,12,14));
    self.micButton=[self control:@"mic" label:@"Mute microphone" color:UIColor.whiteColor action:^{[w toggleMicrophone];}];
    self.cameraButton=[self control:@"video" label:@"Turn camera off" color:UIColor.whiteColor action:^{[w toggleCamera];}];
    self.speakerButton=[self control:@"speaker.wave.2" label:@"Speaker on" color:NMColor(0x242124) action:^{w.speaker=!w.speaker;[w updateControls];}];
    NMButton *hang=[self control:@"phone.down.fill" label:@"Hang up" color:NMColor(0xf02b73) action:^{[w goBack];}];for(UIView *v in @[self.micButton,self.cameraButton,self.speakerButton,hang])[buttons addArrangedSubview:v];
    self.ending=NMStack(UILayoutConstraintAxisHorizontal,12);self.ending.distribution=UIStackViewDistributionFillEqually;self.ending.hidden=YES;[self.view addSubview:self.ending];self.ending.translatesAutoresizingMaskIntoConstraints=NO;
    NMButton *again=[NMButton button:@"Call again" symbol:nil action:^{[w beginAttempt];}];again.gradient=YES;[again setTitleColor:NMColor(0x242424) forState:UIControlStateNormal];[self.ending addArrangedSubview:again];NMButton *back=[NMButton button:@"Back" symbol:nil action:^{[w goBack];}];back.backgroundColor=NMColor(0x181818);[back setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];[self.ending addArrangedSubview:back];
    UILabel *foot=NMLabel(@"Call preview · No live audio or video",10,UIFontWeightRegular);foot.textColor=NMColor(0x9c8580);foot.textAlignment=NSTextAlignmentCenter;[self.view addSubview:foot];foot.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[[foot.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-3],[foot.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],[self.controls.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],[self.controls.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],[self.controls.bottomAnchor constraintEqualToAnchor:foot.topAnchor constant:-12],[self.ending.leadingAnchor constraintEqualToAnchor:self.controls.leadingAnchor],[self.ending.trailingAnchor constraintEqualToAnchor:self.controls.trailingAnchor],[self.ending.bottomAnchor constraintEqualToAnchor:self.controls.bottomAnchor],[self.localWindow.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-22],[self.localWindow.bottomAnchor constraintEqualToAnchor:self.controls.topAnchor constant:-24],[self.localWindow.widthAnchor constraintEqualToConstant:84],[self.localWindow.heightAnchor constraintEqualToConstant:112]]];
    for(NSDictionary *entry in NMArray(NMAppStore.shared.snapshot[@"conversations"]))if(NMInteger(entry[@"id"])==self.personID){self.nameLabel.text=NMString(entry[@"name"]);[self.avatar loadPath:NMProfilePath(NMString(entry[@"avatar"]),NMInteger(entry[@"avatarPreset"]))];break;}
    self.personTask=[NMSocialRepository.new profile:self.personID completion:^(NMPerson *person,NSError *error){if(w.exited)return;if(person){w.nameLabel.text=person.name;[w.avatar loadPath:person.imagePath];}}];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(inactive) name:UIApplicationWillResignActiveNotification object:nil];[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(active) name:UIApplicationDidBecomeActiveNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(motionChanged) name:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil];
}
- (NMButton *)control:(NSString *)symbol label:(NSString *)label color:(UIColor *)color action:(void (^)(void))action {
    NMButton *b=[NMButton button:@"" symbol:symbol action:action];b.backgroundColor=color;b.tintColor=[color isEqual:UIColor.whiteColor]?NMColor(0x312930):UIColor.whiteColor;b.accessibilityLabel=label;[b.widthAnchor constraintEqualToConstant:44].active=YES;[b.heightAnchor constraintEqualToConstant:44].active=YES;return b;
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];[CATransaction begin];[CATransaction setDisableActions:YES];self.background.frame=self.view.bounds;for(NSUInteger i=0;i<self.rings.count;i++){CGFloat inset=9+i*8;CAShapeLayer *ring=self.rings[i];ring.frame=self.avatarHolder.bounds;ring.path=[UIBezierPath bezierPathWithOvalInRect:CGRectInset(self.avatarHolder.bounds,inset,inset)].CGPath;}[CATransaction commit];
}
- (void)viewDidAppear:(BOOL)animated {[super viewDidAppear:animated];self.visible=YES;if(!self.started){self.started=YES;[self beginAttempt];}else if(self.requesting&&self.permissionGeneration!=self.generation){self.requesting=NO;[self beginAttempt];}else [self active];}
- (void)viewWillDisappear:(BOOL)animated {[super viewWillDisappear:animated];self.visible=NO;if(self.isBeingDismissed||self.isMovingFromParentViewController||self.navigationController.isBeingDismissed)++self.generation;[self.camera stop];[self stopMotion];}
- (void)dealloc {[self.personTask cancel];[NSNotificationCenter.defaultCenter removeObserver:self];}
- (void)beginAttempt {
    if(self.exited||self.requesting)return;self.requesting=YES;self.noAnswer=NO;self.cameraOn=YES;self.speaker=YES;self.muted=NO;self.surface.hidden=YES;[self.camera stop];NSUInteger token=++self.generation;self.permissionGeneration=token;
    self.statusLabel.text=@"Preparing";self.hint.text=@"Checking camera and microphone access";[self renderPhase];__weak typeof(self) w=self;
    [NMMediaPermissions request:@"camera" presenter:self completion:^(NSDictionary *cameraResult){
        if(!w||w.exited||token!=w.generation)return;
        w.cameraGranted=[cameraResult[@"granted"]boolValue];
        if([cameraResult[@"settingsOpened"]boolValue]){[w waitForSettings];return;}
        [NMMediaPermissions request:@"microphone" presenter:w completion:^(NSDictionary *micResult){
            if(!w||w.exited||token!=w.generation)return;
            w.micGranted=[micResult[@"granted"]boolValue];
            if([micResult[@"settingsOpened"]boolValue]){[w waitForSettings];return;}
            w.requesting=NO;w.deadline=CACurrentMediaTime()+5;w.statusLabel.text=@"Calling";w.hint.text=@"Waiting for your friend to join";[w updateControls];[w startMotion];[w startCamera];[w scheduleNoAnswer];
        }];
    }];
}
- (void)scheduleNoAnswer {
    NSUInteger token=++self.generation;__weak typeof(self) w=self;NSTimeInterval remaining=MAX(0,self.deadline-CACurrentMediaTime());
    // One-shot local presentation deadline. No network request or refresh is scheduled.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(remaining*NSEC_PER_SEC)),dispatch_get_main_queue(),^{if(w.visible&&!w.exited&&!w.noAnswer&&token==w.generation)[w showNoAnswer];});
}
- (void)showNoAnswer {self.noAnswer=YES;++self.generation;self.surface.hidden=YES;[self.camera stop];[self stopMotion];self.statusLabel.text=@"No answer";self.hint.text=@"Try again when your friend is available";[self renderPhase];[UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled()?0:.3 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{[self.view layoutIfNeeded];} completion:nil];}
- (void)renderPhase {self.controls.hidden=self.noAnswer;self.localWindow.hidden=self.noAnswer;self.ending.hidden=!self.noAnswer;self.dots.hidden=self.noAnswer;self.centerY.constant=self.noAnswer?-35:-100;[self.view setNeedsLayout];}
- (void)updateControls {
    [self.micButton setImage:[UIImage systemImageNamed:self.muted||!self.micGranted?@"mic.slash":@"mic"] forState:UIControlStateNormal];self.micButton.accessibilityLabel=self.muted||!self.micGranted?@"Unmute microphone":@"Mute microphone";
    [self.cameraButton setImage:[UIImage systemImageNamed:self.cameraOn&&self.cameraGranted?@"video":@"video.slash"] forState:UIControlStateNormal];self.cameraButton.accessibilityLabel=self.cameraOn&&self.cameraGranted?@"Turn camera off":@"Turn camera on";
    self.speakerButton.backgroundColor=self.speaker?NMColor(0x242124):UIColor.whiteColor;self.speakerButton.tintColor=self.speaker?UIColor.whiteColor:NMColor(0x312930);self.speakerButton.accessibilityLabel=self.speaker?@"Speaker on":@"Speaker off";
}
- (void)startCamera {
    if(!self.visible||self.exited||self.noAnswer||!self.cameraOn||!self.cameraGranted||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;__weak typeof(self) w=self;
    [self.camera start:^(BOOL running){if(!w.visible||w.exited||w.noAnswer||!w.cameraOn)return;w.surface.hidden=!running;w.localWindow.accessibilityValue=running?@"Local camera":@"Your profile photo";}];
}
- (void)waitForSettings {
    self.requesting=NO;self.awaitingSettings=YES;[self.camera stop];self.surface.hidden=YES;self.statusLabel.text=@"Permissions required";self.hint.text=@"Manage camera and microphone access in Settings";[self updateControls];
}
- (void)requestControl:(NSString *)kind {
    if(self.requesting||self.exited||self.noAnswer)return;
    self.requesting=YES;NSUInteger token=++self.generation;self.permissionGeneration=token;__weak typeof(self) w=self;
    [NMMediaPermissions request:kind presenter:self completion:^(NSDictionary *result){
        if(!w||w.exited||token!=w.generation)return;
        BOOL granted=[result[@"granted"]boolValue];
        if([kind isEqual:@"camera"]){w.cameraGranted=granted;w.cameraOn=granted;}else{w.micGranted=granted;w.muted=!granted;}
        if([result[@"settingsOpened"]boolValue]){[w waitForSettings];return;}
        w.requesting=NO;[w updateControls];[w startCamera];[w scheduleNoAnswer];
    }];
}
- (void)toggleCamera {
    if(self.requesting||self.exited||self.noAnswer)return;
    if(![NMMediaPermissions isCaptureAuthorized:@"camera"]){self.cameraGranted=NO;[self.camera stop];self.surface.hidden=YES;[self requestControl:@"camera"];return;}
    BOOL wasOn=self.cameraGranted&&self.cameraOn;self.cameraGranted=YES;self.cameraOn=!wasOn;if(self.cameraOn)[self startCamera];else{self.surface.hidden=YES;self.localWindow.accessibilityValue=@"Your profile photo";[self.camera stop];}[self updateControls];
}
- (void)toggleMicrophone {
    if(self.requesting||self.exited||self.noAnswer)return;
    if(![NMMediaPermissions isCaptureAuthorized:@"microphone"]){self.micGranted=NO;[self requestControl:@"microphone"];return;}
    BOOL wasUnmuted=self.micGranted&&!self.muted;self.micGranted=YES;self.muted=wasUnmuted;[self updateControls];
}
- (void)stopMotion {for(CAShapeLayer *ring in self.rings)[ring removeAllAnimations];for(UIView *dot in self.dots.subviews)[dot.layer removeAllAnimations];}
- (void)startMotion {
    [self stopMotion];if(UIAccessibilityIsReduceMotionEnabled()||self.noAnswer||self.exited||!self.visible)return;
    for(NSUInteger i=0;i<self.rings.count;i++){CAAnimationGroup *group=CAAnimationGroup.animation;CABasicAnimation *scale=[CABasicAnimation animationWithKeyPath:@"transform.scale"];scale.fromValue=@.92;scale.toValue=@1.12;CABasicAnimation *opacity=[CABasicAnimation animationWithKeyPath:@"opacity"];opacity.fromValue=@1;opacity.toValue=@.15;group.animations=@[scale,opacity];group.duration=1.8;group.repeatCount=HUGE_VALF;group.beginTime=CACurrentMediaTime()+i*.25;[self.rings[i]addAnimation:group forKey:@"callingPulse"];}
    for(NSUInteger i=0;i<self.dots.subviews.count;i++){CABasicAnimation *a=[CABasicAnimation animationWithKeyPath:@"opacity"];a.fromValue=@.2;a.toValue=@1;a.autoreverses=YES;a.duration=.45;a.repeatCount=HUGE_VALF;a.beginTime=CACurrentMediaTime()+i*.18;[self.dots.subviews[i].layer addAnimation:a forKey:@"callingDots"];}
}
- (void)motionChanged {if(!self.requesting&&!self.noAnswer)[self startMotion];}
- (void)inactive {[self.camera stop];self.surface.hidden=YES;[self stopMotion];}
- (void)active {
    if(!self.visible||self.exited||self.requesting||self.noAnswer)return;
    if(self.awaitingSettings||self.cameraGranted!=[NMMediaPermissions isCaptureAuthorized:@"camera"]||self.micGranted!=[NMMediaPermissions isCaptureAuthorized:@"microphone"]){self.awaitingSettings=NO;[self beginAttempt];return;}
    if(CACurrentMediaTime()>=self.deadline){[self showNoAnswer];return;}[self startCamera];[self startMotion];[self scheduleNoAnswer];
}
- (void)goBack {
    if(self.exited)return;self.exited=YES;self.visible=NO;++self.generation;[self.personTask cancel];[self stopMotion];[self.camera stop];
    // Navigation does not wait for permissions, capture setup or capture teardown.
    if(self.navigationController)[self.navigationController popViewControllerAnimated:YES];else [self dismissViewControllerAnimated:YES completion:nil];
}
@end
