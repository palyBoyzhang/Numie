#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMActionSheet.h"
@implementation NMActionSheetAction
+ (instancetype)action:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol handler:(void (^)(void))handler {
 NMActionSheetAction *a=self.new;a.title=title;a.detail=detail;a.symbol=symbol;a.handler=handler;a.enabled=YES;return a;
}
@end
@interface NMSheetActionRow : UIControl
@property(nonatomic,strong) CAGradientLayer *gradient;
@property(nonatomic,copy) void (^action)(void);
- (instancetype)initWithAction:(NMActionSheetAction *)action;
@end
@implementation NMSheetActionRow
- (instancetype)initWithAction:(NMActionSheetAction *)a {
 if((self=[super init])){
  self.backgroundColor=NMColor(0xfff3ef);self.layer.cornerRadius=19;self.layer.cornerCurve=kCACornerCurveContinuous;self.clipsToBounds=YES;
  if(a.primary){self.gradient=CAGradientLayer.layer;self.gradient.colors=@[(id)NMColor(0xff925f).CGColor,(id)NMColor(0xffc1df).CGColor];[self.layer insertSublayer:self.gradient atIndex:0];}
  UIView *badge=UIView.new;badge.backgroundColor=[UIColor.whiteColor colorWithAlphaComponent:.75];badge.layer.cornerRadius=14;
  UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:a.symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21 weight:UIImageSymbolWeightMedium]]];icon.tintColor=NMAccent();icon.contentMode=UIViewContentModeCenter;[badge addSubview:icon];NMPin(icon,badge,UIEdgeInsetsMake(9,9,9,9));
  UILabel *title=NMLabel(a.title,16,UIFontWeightSemibold),*detail=NMLabel(a.detail,13,UIFontWeightRegular);title.font=[[UIFontMetrics metricsForTextStyle:UIFontTextStyleHeadline]scaledFontForFont:title.font];detail.font=[[UIFontMetrics metricsForTextStyle:UIFontTextStyleSubheadline]scaledFontForFont:detail.font];title.adjustsFontForContentSizeCategory=YES;detail.adjustsFontForContentSizeCategory=YES;title.numberOfLines=0;detail.numberOfLines=0;detail.textColor=NMColor(0x786b69);
  UIStackView *labels=NMStack(UILayoutConstraintAxisVertical,4);[labels addArrangedSubview:title];[labels addArrangedSubview:detail];
  UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,13);row.alignment=UIStackViewAlignmentCenter;[row addArrangedSubview:badge];[row addArrangedSubview:labels];row.userInteractionEnabled=NO;row.accessibilityElementsHidden=YES;[self addSubview:row];NMPin(row,self,UIEdgeInsetsMake(15,15,15,15));badge.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[badge.widthAnchor constraintEqualToConstant:44],[badge.heightAnchor constraintEqualToConstant:44],[self.heightAnchor constraintGreaterThanOrEqualToConstant:76]]];
  self.isAccessibilityElement=YES;self.accessibilityLabel=a.title;self.accessibilityValue=a.detail;self.accessibilityTraits=UIAccessibilityTraitButton|(a.enabled?0:UIAccessibilityTraitNotEnabled);self.enabled=a.enabled;self.alpha=a.enabled?1:.48;[self addTarget:self action:@selector(selected) forControlEvents:UIControlEventTouchUpInside];
 }return self;
}
- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {self.highlighted=YES;return YES;}
- (BOOL)continueTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {self.highlighted=CGRectContainsPoint(self.bounds,[touch locationInView:self]);return YES;}
- (void)endTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {self.highlighted=NO;[super endTrackingWithTouch:touch withEvent:event];}
- (void)cancelTrackingWithEvent:(UIEvent *)event {self.highlighted=NO;[super cancelTrackingWithEvent:event];}
- (void)selected {if(self.action)self.action();}
- (void)layoutSubviews {[super layoutSubviews];self.gradient.frame=self.bounds;}
- (void)setHighlighted:(BOOL)value {[super setHighlighted:value];[UIView animateWithDuration:.1 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{self.transform=value?CGAffineTransformMakeScale(.98,.98):CGAffineTransformIdentity;} completion:nil];}
@end
@interface NMActionSheet () <UIGestureRecognizerDelegate>
@property(nonatomic,copy) NSString *heading,*subtitle,*sheetID;
@property(nonatomic,strong) NSArray<NMActionSheetAction *> *actions;
@property(nonatomic,strong) UIView *panel;
@property(nonatomic,strong) UIControl *backdrop;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) NSLayoutConstraint *height;
@property(nonatomic,strong) UIViewPropertyAnimator *animator;
@property(nonatomic,copy,nullable) void (^pendingAction)(void),(^cancellation)(void);
@property(nonatomic) BOOL positioned,closing,finished;
@property(nonatomic) CGFloat dragOrigin;
@end
@implementation NMActionSheet
+ (void)presentFrom:(UIViewController *)source title:(NSString *)title subtitle:(NSString *)subtitle actions:(NSArray<NMActionSheetAction *> *)actions identifier:(NSString *)identifier {
 [self presentFrom:source title:title subtitle:subtitle actions:actions identifier:identifier cancelled:nil];
}
+ (void)cancelTrackingInView:(UIView *)view {
 if([view isKindOfClass:UIControl.class]&&[(UIControl *)view isTracking])[(UIControl *)view cancelTrackingWithEvent:nil];
 for(UIView *child in view.subviews)[self cancelTrackingInView:child];
}
+ (void)presentFrom:(UIViewController *)source title:(NSString *)title subtitle:(NSString *)subtitle actions:(NSArray<NMActionSheetAction *> *)actions identifier:(NSString *)identifier cancelled:(void (^)(void))cancelled {
 if(!source.view.window||source.presentedViewController)return;
 [source.view endEditing:YES];[self cancelTrackingInView:source.view];
 NMActionSheet *sheet=self.new;sheet.cancellation=cancelled;sheet.heading=title;sheet.subtitle=subtitle;sheet.actions=actions;sheet.sheetID=identifier;sheet.modalPresentationStyle=UIModalPresentationOverFullScreen;[source presentViewController:sheet animated:NO completion:nil];
}
- (void)viewDidLoad {
 [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;self.view.accessibilityViewIsModal=YES;self.view.accessibilityIdentifier=self.sheetID;
 self.backdrop=UIControl.new;self.backdrop.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.28];self.backdrop.alpha=0;self.backdrop.isAccessibilityElement=NO;[self.backdrop addTarget:self action:@selector(cancel) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:self.backdrop];NMPin(self.backdrop,self.view,UIEdgeInsetsZero);
 self.panel=UIView.new;self.panel.backgroundColor=UIColor.whiteColor;self.panel.layer.cornerRadius=30;self.panel.layer.cornerCurve=kCACornerCurveContinuous;self.panel.layer.maskedCorners=kCALayerMinXMinYCorner|kCALayerMaxXMinYCorner;self.panel.clipsToBounds=YES;[self.view addSubview:self.panel];self.panel.translatesAutoresizingMaskIntoConstraints=NO;
 self.scroll=NMContentScrollView.new;self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;self.scroll.delaysContentTouches=NO;self.scroll.canCancelContentTouches=YES;self.scroll.showsVerticalScrollIndicator=NO;self.scroll.alwaysBounceVertical=NO;[self.panel addSubview:self.scroll];self.scroll.translatesAutoresizingMaskIntoConstraints=NO;
 UIStackView *content=NMStack(UILayoutConstraintAxisVertical,12);[self.scroll addSubview:content];content.translatesAutoresizingMaskIntoConstraints=NO;
 self.height=[self.panel.heightAnchor constraintEqualToAnchor:content.heightAnchor constant:28];self.height.priority=UILayoutPriorityDefaultHigh;
 [NSLayoutConstraint activateConstraints:@[[self.panel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.panel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[self.panel.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[self.panel.topAnchor constraintGreaterThanOrEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:12],self.height,[self.scroll.topAnchor constraintEqualToAnchor:self.panel.topAnchor constant:12],[self.scroll.leadingAnchor constraintEqualToAnchor:self.panel.leadingAnchor constant:20],[self.scroll.trailingAnchor constraintEqualToAnchor:self.panel.trailingAnchor constant:-20],[self.scroll.bottomAnchor constraintEqualToAnchor:self.panel.safeAreaLayoutGuide.bottomAnchor constant:-16],[content.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],[content.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor],[content.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],[content.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],[content.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]]];
 UIView *gripHolder=UIView.new,*grip=UIView.new;grip.backgroundColor=NMColor(0xe0d5d2);grip.layer.cornerRadius=2.5;[gripHolder addSubview:grip];grip.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[gripHolder.heightAnchor constraintEqualToConstant:12],[grip.centerXAnchor constraintEqualToAnchor:gripHolder.centerXAnchor],[grip.topAnchor constraintEqualToAnchor:gripHolder.topAnchor],[grip.widthAnchor constraintEqualToConstant:36],[grip.heightAnchor constraintEqualToConstant:5]]];[content addArrangedSubview:gripHolder];
 UILabel *heading=NMLabel(self.heading,23,UIFontWeightBold);heading.font=[[UIFontMetrics metricsForTextStyle:UIFontTextStyleTitle2]scaledFontForFont:heading.font];heading.adjustsFontForContentSizeCategory=YES;heading.numberOfLines=0;heading.accessibilityTraits|=UIAccessibilityTraitHeader;[content addArrangedSubview:heading];UILabel *subtitle=NMLabel(self.subtitle,14,UIFontWeightRegular);subtitle.textColor=NMColor(0x8e7f79);subtitle.numberOfLines=0;subtitle.font=[[UIFontMetrics metricsForTextStyle:UIFontTextStyleSubheadline]scaledFontForFont:subtitle.font];subtitle.adjustsFontForContentSizeCategory=YES;[content addArrangedSubview:subtitle];[content setCustomSpacing:20 afterView:subtitle];
 __weak typeof(self) w=self;
 for(NMActionSheetAction *a in self.actions){NMSheetActionRow *row=[[NMSheetActionRow alloc]initWithAction:a];row.action=^{[w closeWithAction:a.handler velocity:0];};[content addArrangedSubview:row];}
 NMButton *cancel=[NMButton button:NML(@"Cancel") symbol:nil action:^{[w cancel];}];cancel.backgroundColor=NMColor(0xf7f3f2);[cancel.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;[content addArrangedSubview:cancel];
 UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(pan:)];pan.delegate=self;[self.panel addGestureRecognizer:pan];
}
- (void)viewDidLayoutSubviews {
 [super viewDidLayoutSubviews];CGFloat padding=28+self.view.safeAreaInsets.bottom;if(fabs(self.height.constant-padding)>.5){self.height.constant=padding;[self.view layoutIfNeeded];}
}
- (void)viewDidAppear:(BOOL)animated {
 [super viewDidAppear:animated];
 // Resolve the final sheet size before installing its initial transform. Layout
 // after the entrance animation starts must never move it offscreen again.
 [self.view layoutIfNeeded];
 if(!self.positioned){self.positioned=YES;if(UIAccessibilityIsReduceMotionEnabled())self.panel.alpha=0;else self.panel.transform=CGAffineTransformMakeTranslation(0,self.panel.bounds.size.height+20);[self settleClosed:NO velocity:0];}
}
- (void)freeze {
 // A fresh entrance has no presentation state to capture yet. Preserve its
 // model transform; only an interrupted animation needs presentation values.
 if(!self.animator||self.animator.state!=UIViewAnimatingStateActive){self.animator=nil;self.closing=NO;return;}
 CALayer *p=self.panel.layer.presentationLayer,*b=self.backdrop.layer.presentationLayer;CATransform3D transform=p?p.transform:self.panel.layer.transform;float opacity=b?b.opacity:self.backdrop.alpha,panelOpacity=p?p.opacity:self.panel.alpha;[self.animator stopAnimation:YES];self.animator=nil;self.panel.layer.transform=transform;self.panel.alpha=panelOpacity;self.backdrop.alpha=opacity;self.closing=NO;
}
- (void)settleClosed:(BOOL)closed velocity:(CGFloat)velocity {
 if(self.finished)return;
 [self freeze];self.closing=closed;
 CGFloat target=closed?self.panel.bounds.size.height+20:0,remaining=target-self.panel.transform.ty;
 UISpringTimingParameters *spring=[[UISpringTimingParameters alloc]initWithDampingRatio:1 initialVelocity:CGVectorMake(0,fabs(remaining)>1?MAX(-8,MIN(8,velocity/remaining)):0)];
 if(UIAccessibilityIsReduceMotionEnabled()&&!closed)self.panel.transform=CGAffineTransformIdentity;
 self.animator=UIAccessibilityIsReduceMotionEnabled()?[[UIViewPropertyAnimator alloc]initWithDuration:.18 curve:UIViewAnimationCurveEaseOut animations:nil]:[[UIViewPropertyAnimator alloc]initWithDuration:closed?.28:.36 timingParameters:spring];
 __weak typeof(self) w=self;[self.animator addAnimations:^{if(UIAccessibilityIsReduceMotionEnabled())w.panel.alpha=closed?0:1;else w.panel.transform=CGAffineTransformMakeTranslation(0,target);w.backdrop.alpha=closed?0:1;}];
 [self.animator addCompletion:^(UIViewAnimatingPosition position){if(!w||position!=UIViewAnimatingPositionEnd)return;if(closed&&w.closing){w.finished=YES;void (^action)(void)=w.pendingAction?:w.cancellation;w.cancellation=nil;w.pendingAction=nil;[w dismissViewControllerAnimated:NO completion:^{if(action)action();}];}else if(!closed){w.pendingAction=nil;UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,w.panel);}}];[self.animator startAnimation];
}
- (void)closeWithAction:(void (^)(void))action velocity:(CGFloat)velocity {if(self.closing||self.finished)return;self.pendingAction=action;[self settleClosed:YES velocity:velocity];}
- (void)cancel {[self closeWithAction:nil velocity:0];}
- (BOOL)accessibilityPerformEscape {[self cancel];return YES;}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {if([gesture isKindOfClass:UIPanGestureRecognizer.class]){CGPoint v=[(UIPanGestureRecognizer *)gesture velocityInView:self.panel];return v.y>fabs(v.x)&&self.scroll.contentOffset.y<=0;}return YES;}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {return other==self.scroll.panGestureRecognizer;}
- (void)pan:(UIPanGestureRecognizer *)pan {
 if(self.finished)return;
 if(pan.state==UIGestureRecognizerStateBegan){[self freeze];self.dragOrigin=self.panel.transform.ty;}
 CGFloat y=self.dragOrigin+[pan translationInView:self.view].y,velocity=[pan velocityInView:self.view].y;
 if(pan.state==UIGestureRecognizerStateChanged){self.panel.transform=CGAffineTransformMakeTranslation(0,y<0?y*.12:y);self.backdrop.alpha=1-MIN(1,MAX(0,y)/MAX(1,self.panel.bounds.size.height));}
 else if(pan.state==UIGestureRecognizerStateEnded){BOOL close=y+velocity*.18>self.panel.bounds.size.height*.32;[self settleClosed:close velocity:velocity];}
 else if(pan.state==UIGestureRecognizerStateCancelled){[self settleClosed:NO velocity:0];}
}
@end
