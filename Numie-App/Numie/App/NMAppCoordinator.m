#import "NMLocalization.h"
#import "NMDesign.h"
#import "NMAppCoordinator.h"
#import "NMAppStore.h"
#import "NMAppRepository.h"
#import "NMAPIClient.h"
#import "NMAuthViewControllers.h"
#import "NMFormViewController.h"
#import "NMNavigationController.h"
#import "NMPurchases.h"
#import "NMRouter.h"
#import "NMTabBarController.h"
NSNotificationName const NMRootFlowRequested=@"Numie.RootFlowRequested";
NSNotificationName const NMSessionExpired=@"Numie.SessionExpired";
NSNotificationName const NMProfileCompletionRequired=@"Numie.ProfileCompletionRequired";
void NMLogOutFromViewController(UIViewController *source) {
    [NMAPIClient requestPath:@"/api/v1/auth/logout" method:@"POST" body:@{} completion:^(NSDictionary *r,NSInteger status,NSString *error){}];
    [NMAPIClient clearSession];[NMAppStore.shared reset];
    [NSNotificationCenter.defaultCenter postNotificationName:NMRootFlowRequested object:source.view.window userInfo:@{@"main":@NO}];
}
@interface NMAccessGateController : NMFormViewController
@property(nonatomic) BOOL underage;
@property(nonatomic,strong) NMPageStateView *state;
@property(nonatomic,copy) void (^retry)(void);
- (void)showError:(NSString *)message;
@end
@implementation NMAccessGateController
- (void)viewDidLoad {
    [super viewDidLoad];[self buildFormWithTitle:self.underage?NML(@"Account access"):@"Numie" close:NO];
    self.view.accessibilityIdentifier=self.underage?@"numie.native.ageRestricted":@"numie.native.sessionCheck";
    for(UIView *v in self.toolbar.subviews)if([v.accessibilityLabel isEqual:NML(@"Back")])v.hidden=YES;
    __weak typeof(self) w=self;
    self.state=NMPageStateView.new;[self.form addArrangedSubview:self.state];
    if(self.underage){
        [self.form addArrangedSubview:NMLabel(NML(@"Numie is for adults"),27,UIFontWeightBold)];
        [self.state showMessage:NML(@"You must be at least 18 to use Numie. If your birthday is incorrect, contact support to have it reviewed.") retry:nil];
        [self.form addArrangedSubview:[NMButton button:NML(@"Contact support") symbol:@"envelope" action:^{[UIApplication.sharedApplication openURL:[NSURL URLWithString:@"mailto:numieSupport@gmail.com"] options:@{} completionHandler:nil];}]];
        [self.form addArrangedSubview:[NMButton button:NML(@"Privacy Policy") symbol:nil action:^{[NMRouter openRoute:@"legal" parameters:@{@"document":@"privacy"} from:w modal:NO];}]];
        [self.form addArrangedSubview:[NMButton button:NML(@"Delete account") symbol:nil action:^{[NMRouter openRoute:@"accountSecurity" parameters:@{@"mode":@"delete"} from:w modal:NO];}]];
        [self.form addArrangedSubview:[NMButton button:NML(@"Check again") symbol:@"arrow.clockwise" action:^{if(w.retry)w.retry();}]];
    }else [self.state showLoading];
    [self.footer addArrangedSubview:[NMButton button:NML(@"Log out") symbol:nil action:^{NMLogOutFromViewController(w);}]];
}
- (void)showError:(NSString *)message {
    __weak typeof(self) w=self;[self.state showMessage:message retry:^{if(w.retry)w.retry();}];
}
@end
@interface NMAppCoordinator ()
@property(nonatomic,weak) UIWindow *window;
@property(nonatomic) BOOL showingMain,checkingSession;
@property(nonatomic) NSUInteger generation;
@end
@implementation NMAppCoordinator
- (instancetype)initWithWindow:(UIWindow *)window {
    if((self=[super init])){_window=window;
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(rootRequested:) name:NMRootFlowRequested object:window];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(sessionExpired) name:NMSessionExpired object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(profileRequired) name:NMProfileCompletionRequired object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(stateChanged:) name:NMAppStateDidChange object:NMAppStore.shared];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(languageChanged) name:NMLanguageDidChangeNotification object:nil];
    }return self;
}
- (void)dealloc {[NSNotificationCenter.defaultCenter removeObserver:self];}
- (void)languageChanged {
    UIWindow *window = self.window;
    [window endEditing:YES];
    NSUInteger selected = [window.rootViewController isKindOfClass:NMTabBarController.class] ? ((NMTabBarController *)window.rootViewController).selectedIndex : 0;
    [self setMain:[NMAPIClient hasSession] animated:YES];
    if ([window.rootViewController isKindOfClass:NMTabBarController.class]) {
        NMTabBarController *tabs = (id)window.rootViewController;
        [tabs loadViewIfNeeded]; tabs.selectedIndex = selected;
        UINavigationController *navigation = tabs.viewControllers[tabs.selectedIndex];
        [navigation pushViewController:[NMRouter controllerForRoute:@"settings" parameters:@{}] animated:NO];
    }
}
- (void)startWithMain:(BOOL)main {if(main&&[NMAPIClient hasSession])[self checkSession];else[self setMain:main animated:NO];}
- (void)rootRequested:(NSNotification *)note {
    BOOL main=[note.userInfo[@"main"]boolValue];
    if(main&&self.checkingSession)return;
    if(!main){self.checkingSession=NO;++self.generation;}
    [self setMain:main animated:YES];
}
- (void)sessionExpired {self.checkingSession=NO;++self.generation;[NMAppStore.shared reset];[self setMain:NO animated:YES];}
- (void)profileRequired {if(!self.checkingSession)[self checkSession];}
- (void)stateChanged:(NSNotification *)note {
    if(!self.showingMain || self.checkingSession || ![NMAPIClient hasSession])return;
    if(!note.userInfo[@"profileCompletionRequired"] && !note.userInfo[@"eligibility"])return;
    if([NMAppStore.shared.snapshot[@"profileCompletionRequired"]boolValue])[self setMain:YES animated:YES];
}

- (void)checkSession {
    if(self.checkingSession)return;
    if(![NMAPIClient hasSession]){[self setMain:NO animated:YES];return;}
    self.checkingSession=YES;self.showingMain=YES;NSUInteger generation=++self.generation;
    NSString *identity=[NMAPIClient token];
    NMAccessGateController *gate=NMAccessGateController.new;
    __weak typeof(self) w=self;gate.retry=^{[w checkSession];};
    self.window.rootViewController=[[NMNavigationController alloc]initWithRootViewController:gate];
    [NMAppRepository.shared refresh:^(NSError *error){
        if(!w||generation!=w.generation||![identity isEqual:[NMAPIClient token]])return;
        w.checkingSession=NO;
        if(error){[gate showError:error.localizedDescription];return;}
        [w setMain:YES animated:YES];
    }];
}
- (void)setMain:(BOOL)main animated:(BOOL)animated {
    UIWindow *window=self.window;if(!window)return;
    main = main && [NMAPIClient hasSession];
    NSDictionary *snapshot=NMAppStore.shared.snapshot;
    if(main&&[NMAPIClient hasSession]&&!snapshot[@"profileCompletionRequired"]){[self checkSession];return;}
    self.showingMain=main;
    BOOL restricted=main&&[NMAPIClient hasSession]&&[snapshot[@"profileCompletionRequired"]boolValue];
    UIViewController *root;
    if(restricted){
        UIViewController *page;
        if([snapshot[@"eligibility"][@"ageStatus"]isEqual:@"underage"]){NMAccessGateController *gate=NMAccessGateController.new;gate.underage=YES;__weak typeof(self) w=self;gate.retry=^{[w checkSession];};page=gate;}
        else page=[NMRegistrationViewController profileCompletionController];
        root=[[NMNavigationController alloc]initWithRootViewController:page];
    }else root=main?NMTabBarController.new:[[NMNavigationController alloc]initWithRootViewController:[NMRouter controllerForRoute:@"welcome" parameters:@{}]];
    if(animated)[UIView transitionWithView:window duration:UIAccessibilityIsReduceMotionEnabled()?0:.2 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{window.rootViewController=root;} completion:nil];
    else window.rootViewController=root;
    if(main&&!restricted)[NMPurchases.shared resumePending];
}
@end
