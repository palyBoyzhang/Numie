//
//  SceneDelegate.m
//  Numie
//
//  Created by Numie on 11/10/26.
//

#import "SceneDelegate.h"
#import "NMAPIClient.h"
#import "NMPurchases.h"
#import "NMAppCoordinator.h"
@interface SceneDelegate ()
@property(nonatomic,strong) NMAppCoordinator *appCoordinator;

@end

@implementation SceneDelegate

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
    if (![scene isKindOfClass:UIWindowScene.class]) return;
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.tintColor = [UIColor colorNamed:@"AccentColor"];
    self.window.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    BOOL signedIn = [NMAPIClient hasSession];
    self.appCoordinator=[[NMAppCoordinator alloc] initWithWindow:self.window];
    [self.appCoordinator startWithMain:signedIn];
    [self.window makeKeyAndVisible];
    [NMPurchases.shared resumePending];
}

- (void)sceneDidBecomeActive:(UIScene *)scene {
    [NMPurchases.shared resumePending];
}

@end
