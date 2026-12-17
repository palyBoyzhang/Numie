#import "NMLocalization.h"
#import "NMDesign.h"
#import <QuartzCore/QuartzCore.h>

static BOOL NMLoadingReduceMotion(void) {
    return UIAccessibilityIsReduceMotionEnabled();
}

// The same meeting spark in every placement. Core Animation never drives data refresh.
@interface NMLoadingMark ()
@property(nonatomic, strong) UIImageView *spark;
@property(nonatomic, strong) UIView *leftDot, *rightDot;
@end
@implementation NMLoadingMark
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        _spark = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"sparkle"]];
        _spark.tintColor = NMAccent();
        _spark.contentMode = UIViewContentModeScaleAspectFit;
        _leftDot = UIView.new; _rightDot = UIView.new;
        _leftDot.backgroundColor = NMColor(0xff926f);
        _rightDot.backgroundColor = NMColor(0xe6387e);
        for (UIView *v in @[_leftDot, _spark, _rightDot]) [self addSubview:v];
        self.accessibilityElementsHidden = YES;
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateMotion)
            name:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateMotion)
            name:UIApplicationDidBecomeActiveNotification object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(stopMotion)
            name:UIApplicationDidEnterBackgroundNotification object:nil];
    }
    return self;
}
- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; }
- (CGSize)intrinsicContentSize { return CGSizeMake(56, 32); }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat cx = CGRectGetMidX(self.bounds), cy = CGRectGetMidY(self.bounds);
    self.spark.frame = CGRectMake(cx-9, cy-9, 18, 18);
    self.leftDot.frame = CGRectMake(cx-24, cy-3, 6, 6);
    self.rightDot.frame = CGRectMake(cx+18, cy-3, 6, 6);
    self.leftDot.layer.cornerRadius = self.rightDot.layer.cornerRadius = 3;
}
- (void)didMoveToWindow { [super didMoveToWindow]; [self updateMotion]; }
- (void)setHidden:(BOOL)hidden { [super setHidden:hidden]; [self updateMotion]; }
- (void)setAnimating:(BOOL)animating { _animating=animating; [self updateMotion]; }
- (void)stopMotion {
    for (UIView *v in @[self.leftDot,self.spark,self.rightDot]) [v.layer removeAllAnimations];
}
- (void)updateMotion {
    [self stopMotion];
    if (!self.animating || !self.window || self.hidden || NMLoadingReduceMotion() ||
        UIApplication.sharedApplication.applicationState == UIApplicationStateBackground) return;
    for (NSUInteger i=0; i<2; i++) {
        UIView *dot = i ? self.rightDot : self.leftDot;
        CAKeyframeAnimation *meet = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
        meet.values = @[@0, @(i ? -7 : 7), @0];
        meet.keyTimes = @[@0, @0.5, @1]; meet.duration=1.15; meet.repeatCount=HUGE_VALF;
        meet.timingFunctions = @[[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut],
                                [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut]];
        [dot.layer addAnimation:meet forKey:@"numie.meeting"];
    }
    CABasicAnimation *pulse=[CABasicAnimation animationWithKeyPath:@"transform.scale"];
    pulse.fromValue=@0.82; pulse.toValue=@1.12; pulse.duration=.575;
    pulse.autoreverses=YES; pulse.repeatCount=HUGE_VALF;
    pulse.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [self.spark.layer addAnimation:pulse forKey:@"numie.spark"];
}
@end

@interface NMRefreshControl ()
@property(nonatomic,strong) UIView *surface;
@property(nonatomic,strong) NMLoadingMark *mark;
@property(nonatomic,strong) UILabel *captionLabel;
@end
@implementation NMRefreshControl
- (instancetype)init {
    if ((self=[super init])) [self configureContent];
    return self;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self=[super initWithFrame:frame])) [self configureContent];
    return self;
}
- (void)configureContent {
    if (self.surface) return;
    self.tintColor=UIColor.clearColor;
    self.accessibilityLabel=NML(@"Pull to refresh");
    self.accessibilityIdentifier=@"numie.loading.header";
    self.surface=UIView.new; self.surface.backgroundColor=UIColor.whiteColor;
    self.surface.userInteractionEnabled=NO;
    self.surface.layer.zPosition=1;
    self.mark=NMLoadingMark.new;
    self.captionLabel=NMLabel(NML(@"Pull to refresh"),12,UIFontWeightMedium);
    self.captionLabel.textColor=NMColor(0x96857e); self.captionLabel.textAlignment=NSTextAlignmentCenter;
    [self addSubview:self.surface]; [self.surface addSubview:self.mark]; [self.surface addSubview:self.captionLabel];
    [self addTarget:self action:@selector(refreshStarted) forControlEvents:UIControlEventValueChanged];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.surface.frame=self.bounds;
    self.mark.frame=CGRectMake((self.bounds.size.width-56)/2, MAX(0,self.bounds.size.height-58),56,32);
    self.captionLabel.frame=CGRectMake(8,MAX(32,self.bounds.size.height-25),MAX(0,self.bounds.size.width-16),20);
}
- (void)refreshStarted { [self updateState]; }
- (void)beginRefreshing { [super beginRefreshing]; [self updateState]; }
- (void)endRefreshing { [super endRefreshing]; [self updateState]; }
- (void)updateState {
    self.mark.animating=self.refreshing;
    self.captionLabel.text=self.refreshing ? NML(@"Refreshing…") : NML(@"Pull to refresh");
    self.accessibilityValue=self.captionLabel.text;
}
@end

@interface NMLoadFooterView ()
@property(nonatomic,strong) NMLoadingMark *mark;
@property(nonatomic,strong) UIButton *button;
@property(nonatomic) NMLoadFooterState state;
@end
@implementation NMLoadFooterView
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self=[super initWithFrame:frame])) {
        _mark=NMLoadingMark.new;
        _button=[UIButton buttonWithType:UIButtonTypeSystem];
        _button.titleLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
        _button.titleLabel.numberOfLines=2;
        _button.titleLabel.textAlignment=NSTextAlignmentCenter;
        _button.contentEdgeInsets=UIEdgeInsetsMake(4,8,4,8);
        [_button addTarget:self action:@selector(tapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_mark]; [self addSubview:_button];
        self.accessibilityIdentifier=@"numie.loading.footer";
        [self.heightAnchor constraintEqualToConstant:64].active=YES;
        [self setState:NMLoadFooterStateEnd];
    }
    return self;
}
- (CGSize)intrinsicContentSize { return CGSizeMake(UIViewNoIntrinsicMetric,64); }
- (void)layoutSubviews {
    [super layoutSubviews];
    self.mark.frame=CGRectMake((self.bounds.size.width-56)/2,0,56,30);
    self.button.frame=CGRectMake(0,self.state==NMLoadFooterStateLoading?28:0,self.bounds.size.width,
                              self.state==NMLoadFooterStateLoading?36:64);
}
- (void)setState:(NMLoadFooterState)state {
    _state=state;
    self.mark.hidden=state!=NMLoadFooterStateLoading;
    self.mark.animating=state==NMLoadFooterStateLoading;
    NSArray *titles=@[NML(@"Loading more…"),NML(@"Tap to load more"),NML(@"You're all caught up"),NML(@"Couldn't load more. Tap to retry")];
    [self.button setTitle:titles[state] forState:UIControlStateNormal];
    self.button.enabled=state==NMLoadFooterStateMore || state==NMLoadFooterStateRetry;
    [self.button setTitleColor:self.button.enabled?NMAccent():NMColor(0x96857e) forState:UIControlStateNormal];
    [self setNeedsLayout];
}
- (void)tapped { if (self.action) self.action(); }
@end
