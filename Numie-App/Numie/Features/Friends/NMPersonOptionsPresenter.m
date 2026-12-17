#import "NMLocalization.h"
#import "NMPersonOptionsPresenter.h"
#import "NMActionSheet.h"
#import "NMRouter.h"
@implementation NMPersonOptionsPresenter
+ (void)confirmFrom:(UIViewController *)source person:(NMPerson *)person block:(BOOL)block action:(void (^)(void))action {
 NSString *message=block?NML(@"You won’t see each other or be able to exchange messages."):NML(@"You can send a new friend request later.");
 NMActionSheetAction *confirm=[NMActionSheetAction action:block?NML(@"Confirm block"):NML(@"Remove friend") detail:message symbol:block?@"hand.raised":@"person.badge.minus" handler:action];
 [NMActionSheet presentFrom:source title:block?NML(@"Block user?"):NML(@"Remove friend?") subtitle:person.name actions:@[confirm] identifier:@"numie.person.confirm"];
}
+ (void)presentFrom:(UIViewController *)source person:(NMPerson *)person busy:(BOOL)busy block:(void (^)(void))block remove:(void (^)(void))remove {
 if(!person)return;
 __weak UIViewController *w=source;
 NMActionSheetAction *report=[NMActionSheetAction action:NML(@"Report user") detail:NML(@"Tell us about inappropriate content or behavior.") symbol:@"flag" handler:^{[NMRouter openRoute:@"composeContent" parameters:@{@"mode":@"report",@"target":@"user",@"id":@(person.identifier)} from:w modal:NO];}];report.enabled=!busy;
 NMActionSheetAction *blockAction=[NMActionSheetAction action:NML(@"Block") detail:NML(@"Hide this person and stop messages between you.") symbol:@"hand.raised" handler:^{[self confirmFrom:w person:person block:YES action:block];}];blockAction.enabled=!busy;
 NSMutableArray *actions=[NSMutableArray arrayWithObjects:report,blockAction,nil];
 if([person.relationship isEqual:@"friends"]){NMActionSheetAction *unfriend=[NMActionSheetAction action:NML(@"Remove friend") detail:NML(@"Remove this person from your friends.") symbol:@"person.badge.minus" handler:^{[self confirmFrom:w person:person block:NO action:remove];}];unfriend.enabled=!busy;[actions addObject:unfriend];}
 [NMActionSheet presentFrom:source title:NML(@"Profile options") subtitle:person.name actions:actions identifier:@"numie.person.options"];
}
@end
