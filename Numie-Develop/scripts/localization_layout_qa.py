from pathlib import Path
import shutil,json,re
src=Path('Numie-App');dest=Path('/tmp/NumieLocalizationQA');
if dest.exists():shutil.rmtree(dest)
shutil.copytree(src,dest,ignore=shutil.ignore_patterns('build','vendor','.circleci','fastlane','*.xcuserstate','xcuserdata'))
app=dest/'Numie'
fixture={'authenticated':True,'userId':999,'profileCompletionRequired':False,'profile':{'name':'Maya Brooks','email':'layout@example.invalid','city':'New York, NY','bio':'Original English biography stays unchanged.','interests':['Reading','Photography'],'gender':'Female','birthdate':'1995-06-30','avatarPreset':1},'settings':{'notifications':True,'emailUpdates':True},'groups':[],'events':[],'joined':[],'going':{},'saved':[],'waitlisted':{},'balance':1800,'notifications':[],'notificationUnread':128,'unread':128,'conversations':[],'group':{'id':1,'name':'Reading Circle','city':'New York, NY','ownerId':999,'members':8,'private':False},'preferences':{},'permissions':{'canManage':True},'entries':[],'members':[],'account':{'email':'layout@example.invalid','emailVerified':True,'hasPassword':True},'history':[]}
fixture['products']=[dict(id=f'com.numieapps.cn.coins{n}',coins=n,price=f'${v}',priceUSD=float(v),available=True) for n,v in [(20,'0.99'),(60,'1.99'),(120,'4.99'),(300,'9.99'),(650,'19.99'),(1800,'49.99'),(4000,'99.99')]]
(app/'qa-fixture.json').write_text(json.dumps(fixture))
def method(p,signature,body):
 s=p.read_text();a=s.index(signature);start=s.index('{',a);i=start+1;depth=1
 # Skip complete string literals/comments before balancing C blocks.
 token=re.compile(r'@?"(?:\\.|[^"\\])*"|//[^\n]*|/\*[\s\S]*?\*/|[{}]')
 for m in token.finditer(s,start+1):
  if m[0]=='{':depth+=1
  elif m[0]=='}':
   depth-=1
   if not depth:i=m.end();break
 p.write_text(s[:start+1]+'\n'+body+'\n'+s[i-1:])
api=app/'Core/Networking/NMAPIClient.m'
method(api,'+ (NSString *)token', 'return @"isolated-layout-session";')
method(api,'+ (NSURLSessionDataTask *)requestPath:', '''NSDictionary *snapshot=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfURL:[NSBundle.mainBundle URLForResource:@"qa-fixture" withExtension:@"json"]] options:0 error:nil];
 dispatch_async(dispatch_get_main_queue(),^{completion(snapshot,200,nil);}); return nil;''')
method(app/'Core/Commerce/NMPurchases.m','- (void)resumePending','return;')
method(app/'Core/Commerce/NMPurchases.m','- (void)products:', '''NSDictionary *snapshot=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfURL:[NSBundle.mainBundle URLForResource:@"qa-fixture" withExtension:@"json"]] options:0 error:nil];
 if(catalog)catalog(snapshot);completion(snapshot,nil);''')
# All temporary stubs live in /tmp only; production app source remains intact.
scene=r'''
#import "SceneDelegate.h"
#import "NMRouter.h"
#import "NMNavigationController.h"
#import "NMAppStore.h"
#import "NMAppCoordinator.h"
#import "NMTabBarController.h"
#import "NMLocalization.h"
#import "NMDesign.h"
@interface SceneDelegate ()
@property(nonatomic,strong) NSArray *cases;
@property(nonatomic) NSUInteger position;
@property(nonatomic,strong) UIViewController *host,*page;
@property(nonatomic,strong) NSMutableArray *report;
@end
@implementation SceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
 [NSUserDefaults.standardUserDefaults removeObjectForKey:@"Numie.InterfaceLanguage"];
 NSCAssert([NMAppLanguage() isEqual:@"es"],@"Spanish must be the fresh-install default");
 for(NSString *language in @[@"zh-Hans",@"en",@"es"]){NMSetAppLanguage(language);NSCAssert([NMAppLanguage() isEqual:language],@"Language persistence");}
 NSCAssert([NML(@"Settings") isEqual:@"Ajustes"],@"Spanish lookup");
 NSDictionary *fixture=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfURL:[NSBundle.mainBundle URLForResource:@"qa-fixture" withExtension:@"json"]] options:0 error:nil];[NMAppStore.shared acceptPatch:fixture];
 self.window=[[UIWindow alloc]initWithWindowScene:(UIWindowScene *)scene];self.window.overrideUserInterfaceStyle=UIUserInterfaceStyleLight;self.host=UIViewController.new;self.window.rootViewController=self.host;[self.window makeKeyAndVisible];
 NSMutableArray *cases=NSMutableArray.new;
 for(NSString *language in @[@"es",@"zh-Hans",@"en"])for(NSNumber *width in @[@320,@393])for(NSString *route in (NSProcessInfo.processInfo.environment[@"QA_CHROME_ONLY"]?@[@"tabBar"]:@[@"welcome",@"login",@"onboarding",@"settings",@"wallet",@"explore",@"profileEdit",@"composeContent",@"legal",@"languageSheet",@"tabBar"]))[cases addObject:@{ @"language":language,@"width":width,@"route":route }];
 self.cases=cases;self.report=NSMutableArray.new;[self next];
}
- (void)testSwitch {
 NMAppCoordinator *coordinator=[[NMAppCoordinator alloc]initWithWindow:self.window];[coordinator startWithMain:YES];
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.4*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
  id tabs=self.window.rootViewController;NSCAssert([tabs respondsToSelector:@selector(setSelectedIndex:)],@"Main tabs available");[tabs setValue:@4 forKey:@"selectedIndex"];
  NSString *previous=[NMAppLanguage() copy];NSString *next=[previous isEqual:@"es"]?@"zh-Hans":@"es";NMSetAppLanguage(next);
  id changed=self.window.rootViewController;NSCAssert([[changed valueForKey:@"selectedIndex"]integerValue]==4,@"Selected tab preserved");
  UINavigationController *nav=[changed valueForKey:@"viewControllers"][4];NSCAssert([NSStringFromClass(nav.topViewController.class) isEqual:@"NMSettingsViewController"],@"Return to localized Settings");
  NSCAssert([NMAppStore.shared.snapshot[@"profile"][@"name"]isEqual:@"Maya Brooks"],@"Content preserved after root rebuild");
  [@"language switch passed" writeToFile:[NSHomeDirectory() stringByAppendingPathComponent:@"Documents/switch.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
  [@"done" writeToFile:[NSHomeDirectory() stringByAppendingPathComponent:@"Documents/done.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];(void)coordinator;exit(0);
 });
}
- (void)next {
 if(self.position>=self.cases.count){[self.report writeToFile:[NSHomeDirectory() stringByAppendingPathComponent:@"Documents/layout-report.plist"] atomically:YES];[self testSwitch];return;}
 NSDictionary *c=self.cases[self.position++];NMSetAppLanguage(c[@"language"]);
 if(self.page){[self.page willMoveToParentViewController:nil];[self.page.view removeFromSuperview];[self.page removeFromParentViewController];}
 NSString *route=[c[@"route"]isEqual:@"languageSheet"]?@"settings":c[@"route"];
 UIViewController *page=[route isEqual:@"tabBar"]?NMTabBarController.new:[NMRouter controllerForRoute:route parameters:@{ @"mode":@"report",@"document":@"privacy" }];
 self.page=[page isKindOfClass:NMTabBarController.class]?page:[[NMNavigationController alloc]initWithRootViewController:page];[self.host addChildViewController:self.page];[self.host.view addSubview:self.page.view];
 CGFloat width=[c[@"width"]doubleValue];self.page.view.frame=CGRectMake(0,0,width,width==320?694:852);[self.page didMoveToParentViewController:self.host];
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.45*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
  [self.page.view setNeedsLayout];[self.page.view layoutIfNeeded];
  if([page isKindOfClass:NMTabBarController.class]){
   NMTabBarController *tabs=(id)page;
   for(NSUInteger selected=0;selected<5;selected++){
    tabs.selectedIndex=selected;[tabs.view layoutIfNeeded];
    NSArray *buttons=[tabs valueForKey:@"buttons"];
    for(UIButton *button in buttons){UIImageView *icon=(id)[button viewWithTag:101];NSCAssert(icon.image!=nil,@"Every selected and unselected icon must exist in every language");}
   }
   tabs.selectedIndex=0;UIViewController *home=tabs.viewControllers[0].topViewController;
   for(NSNumber *count in @[@0,@1,@9,@10,@99,@100,@128]){
    [NMAppStore.shared acceptPatch:@{@"notificationUnread":count}];[home performSelector:NSSelectorFromString(@"renderContent")];[home.view layoutIfNeeded];
    UIButton *bell=[home valueForKey:@"bellButton"];UILabel *badge=[home valueForKey:@"unreadBadge"];
    NSCAssert(!bell.clipsToBounds,@"Badge must not be clipped by rounded button");NSCAssert(badge.hidden==(count.integerValue==0),@"Unread visibility");
    CGFloat textWidth=ceil([badge.text sizeWithAttributes:@{NSFontAttributeName:badge.font}].width);
    NSCAssert(badge.bounds.size.width>=MAX(16,textWidth+8)-.5,@"Badge has room for digits and padding");
   }
  }

  if([c[@"route"]isEqual:@"languageSheet"])[page performSelector:NSSelectorFromString(@"chooseLanguage")];
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.4*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
   NSString *name=[NSString stringWithFormat:@"%@-%@-%@",c[@"language"],c[@"width"],c[@"route"]];
   UIView *capture=[c[@"route"]isEqual:@"languageSheet"]?self.window:self.page.view;
   UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:capture.bounds.size];UIImage *image=[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){[capture drawViewHierarchyInRect:capture.bounds afterScreenUpdates:YES];}];
   [UIImagePNGRepresentation(image) writeToFile:[[NSHomeDirectory() stringByAppendingPathComponent:@"Documents"]stringByAppendingPathComponent:[name stringByAppendingString:@".png"]] atomically:YES];
   NSCAssert([NMAppStore.shared.snapshot[@"profile"][@"name"]isEqual:@"Maya Brooks"],@"Never translate server profile");
   [self.report addObject:@{ @"case":name,@"language":NMAppLanguage(),@"settings":NML(@"Settings"),@"originalName":NMAppStore.shared.snapshot[@"profile"][@"name"]?:@"" }];
   if(page.presentedViewController)[page dismissViewControllerAnimated:NO completion:^{[self next];}];else[self next];
  });
 });
}
@end
'''
(app/'SceneDelegate.m').write_text(scene)
print(dest)
