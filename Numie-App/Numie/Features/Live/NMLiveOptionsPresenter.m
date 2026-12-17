#import "NMLocalization.h"
#import "NMLiveOptionsPresenter.h"
#import "NMActionSheet.h"
#import "NMSocialRepository.h"
#import "NMRouter.h"
#import "NMDesign.h"
NSNotificationName const NMLiveHostBlockedNotification = @"NMLiveHostBlockedNotification";
@implementation NMLiveOptionsPresenter
+ (void)presentFrom:(UIViewController *)source room:(NSInteger)room host:(NSInteger)host title:(NSString *)title blocked:(void (^)(void))blocked {
 BOOL own = NMAppRepository.shared.current.userID == host;
 __weak UIViewController *weakSource=source;
 NMActionSheetAction *report=[NMActionSheetAction action:NML(@"Report room") detail:NML(@"Tell us about inappropriate content in this room.") symbol:@"flag" handler:^{
  [NMRouter openRoute:@"composeContent" parameters:@{@"mode":@"report",@"target":@"live",@"id":@(room)} from:weakSource modal:NO];
 }]; report.enabled=!own;
 NMActionSheetAction *block=[NMActionSheetAction action:NML(@"Block host") detail:own?NML(@"You can’t block your own account."):NML(@"Hide this host’s rooms and stop interactions with them.") symbol:@"hand.raised" handler:^{
  [NMSocialRepository.new block:host completion:^(NSError *error){
   if(error){[NMToast show:error.localizedDescription inViewController:weakSource];return;}
   [NSNotificationCenter.defaultCenter postNotificationName:NMLiveHostBlockedNotification object:nil userInfo:@{@"hostID":@(host)}];
   if(blocked)blocked();
   [NMToast show:NML(@"Host blocked") inViewController:weakSource];
  }];
 }];block.enabled=!own;
 [NMActionSheet presentFrom:source title:NML(@"Room options") subtitle:title actions:@[report,block] identifier:@"numie.live.options"];
}
@end
