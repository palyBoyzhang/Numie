#import "NMSharePresenter.h"
#import "NMDesign.h"
#import <objc/runtime.h>
static char NMShareContextKey;
@interface NMShareContext : NSObject <UIAdaptivePresentationControllerDelegate, UIPopoverPresentationControllerDelegate>
@property(nonatomic,weak) UIViewController *source;
@property(nonatomic,strong) NSArray *items;
@property(nonatomic,copy) NSString *identifier;
@property(nonatomic,copy) void (^completion)(void);
@property(nonatomic,strong) NMPageStateView *loading;
@property(nonatomic,strong) CADisplayLink *frameLink;
@property(nonatomic,strong) UIActivityViewController *activity;
@property(nonatomic) NSUInteger frames;
@property(nonatomic) BOOL finished;
@end
@implementation NMShareContext
- (void)start {
    self.loading=NMPageStateView.new; [self.loading showLoading];
    self.loading.accessibilityIdentifier=@"numie.share.loading";
    self.loading.userInteractionEnabled=NO;self.loading.backgroundColor=UIColor.systemBackgroundColor;
    self.loading.layer.cornerRadius=20;self.loading.layer.shadowColor=UIColor.blackColor.CGColor;
    self.loading.layer.shadowOpacity=.1;self.loading.layer.shadowRadius=16;
    [self.source.view addSubview:self.loading];self.loading.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[[self.loading.centerXAnchor constraintEqualToAnchor:self.source.view.centerXAnchor],
        [self.loading.centerYAnchor constraintEqualToAnchor:self.source.view.centerYAnchor],
        [self.loading.widthAnchor constraintEqualToConstant:160]]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(backgrounded) name:UIApplicationWillResignActiveNotification object:nil];
    // Give UIKit one rendered frame for feedback before initializing system extensions.
    // This display link is invalidated after two frames; it never fetches data.
    self.frameLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(frameReady:)];
    [self.frameLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}
- (void)frameReady:(CADisplayLink *)link {
    if (++self.frames<2) return;
    [link invalidate];self.frameLink=nil;
    UIViewController *source=self.source;
    if (!source.view.window || source.presentedViewController || source.isMovingFromParentViewController) { [self finish];return; }
    self.activity=[[UIActivityViewController alloc]initWithActivityItems:self.items applicationActivities:nil];
    self.activity.view.accessibilityIdentifier=self.identifier.length?self.identifier:@"numie.system.share";
    self.activity.presentationController.delegate=self;
    self.activity.popoverPresentationController.delegate=self;
    self.activity.popoverPresentationController.sourceView=source.view;
    self.activity.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(source.view.bounds),CGRectGetMidY(source.view.bounds),1,1);
    __weak typeof(self) w=self;
    self.activity.completionWithItemsHandler=^(UIActivityType type,BOOL done,NSArray *items,NSError *error){ [w finish]; };
    [source presentViewController:self.activity animated:YES completion:^{
        [w.loading removeFromSuperview];w.loading=nil;
        w.activity.view.accessibilityIdentifier=w.identifier.length?w.identifier:@"numie.system.share";
        // Automatic presentation may replace the controller while adapting to a phone/popover.
        w.activity.presentationController.delegate=w;
        w.activity.popoverPresentationController.delegate=w;
    }];
}
- (void)presentationControllerDidDismiss:(UIPresentationController *)controller { [self finish]; }
- (void)popoverPresentationControllerDidDismissPopover:(UIPopoverPresentationController *)controller { [self finish]; }
- (void)backgrounded { if (!self.activity) [self finish]; }
- (void)finish {
    if (self.finished) return;self.finished=YES;
    [self.frameLink invalidate];self.frameLink=nil;
    [self.loading removeFromSuperview];self.loading=nil;
    [NSNotificationCenter.defaultCenter removeObserver:self];
    self.activity.completionWithItemsHandler=nil;self.activity=nil;
    void (^completion)(void)=self.completion;self.completion=nil;
    if (objc_getAssociatedObject(self.source,&NMShareContextKey)==self)objc_setAssociatedObject(self.source,&NMShareContextKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (completion) completion();
}
- (void)dealloc { [_frameLink invalidate];[NSNotificationCenter.defaultCenter removeObserver:self];if(_completion)_completion(); }
@end
@implementation NMSharePresenter
+ (void)presentItems:(NSArray *)items from:(UIViewController *)source identifier:(NSString *)identifier completion:(void (^)(void))completion {
    NMShareContext *previous=source?objc_getAssociatedObject(source,&NMShareContextKey):nil;
    // Some system share presentations omit the activity completion on outside-tap dismissal.
    // Reconcile that completed presentation on the next explicit tap, without a timer.
    if (previous.activity && !previous.activity.presentingViewController && !source.presentedViewController) [previous finish];
    if (!source || !source.view.window || source.presentedViewController || !items.count || objc_getAssociatedObject(source,&NMShareContextKey)) { if(completion)completion();return; }
    NMShareContext *context=NMShareContext.new;context.source=source;context.items=items;context.identifier=identifier;context.completion=completion;
    objc_setAssociatedObject(source,&NMShareContextKey,context,OBJC_ASSOCIATION_RETAIN_NONATOMIC);[context start];
}
@end
