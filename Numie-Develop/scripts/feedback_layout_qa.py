"""Isolated offline UI regression for tester feedback; modifies only /tmp QA copy."""
import runpy,json
from pathlib import Path
runpy.run_path('Numie-Develop/scripts/localization_layout_qa.py')
app=Path('/tmp/NumieLocalizationQA/Numie')
p=app/'qa-fixture.json';fixture=json.loads(p.read_text());fixture.update(people=[],total=0,hasMore=False,preferences={"enabled":True,"photosComments":True,"newEventAnnouncements":True});p.write_text(json.dumps(fixture))
p=app/'SceneDelegate.m';s=p.read_text();s=s.replace('#import "NMDesign.h"','#import "NMDesign.h"\n#import "NMExploreViewModel.h"\n#import "NMContentViewControllers.h"\n#import "NMContentViewModels.h"')
s=s.replace('#import "NMContentViewModels.h"','#import "NMContentViewModels.h"\n#import "NMGroupPostComposer.h"\n#import "NMImageView.h"\n#import "NMGroupSettingsViewController.h"\n#import "NMSettingsDetailViewController.h"\n#import "NMProfileEditorViewModel.h"\n#import "NMFriendsViewModel.h"\n#import "NMAccountRepository.h"')
a=s.index('for(NSString *language in @[@"es",@"zh-Hans",@"en"])for(NSNumber *width');b=s.index('[cases addObject:',a);s=s[:a]+'for(NSString *language in @[@"es",@"zh-Hans",@"en"])for(NSNumber *width in @[@320,@393])for(NSString *route in @[@"search",@"composeContent",@"groupAccess",@"blockedUsers",@"blockedLive",@"filters",@"emailPreferences",@"groupPrivacy",@"groupNotifications",@"groupPhoto"])'+s[b:]
s=s.replace('@{ @"mode":@"report",@"document":@"privacy" }','@{ @"mode":@"comment",@"target":@"event",@"id":@1,@"replyName":@"Alex Morgan" }')
s=s.replace('self.page=[page isKindOfClass:','''if([route isEqual:@"emailPreferences"])page=[[NMSettingsDetailViewController alloc]initWithMode:@"emailUpdates"];
 if([route isEqual:@"groupPrivacy"])page=[[NMGroupSettingsViewController alloc]initWithGroup:1 mode:@"privacy"];
 if([route isEqual:@"groupNotifications"])page=[[NMGroupSettingsViewController alloc]initWithGroup:1 mode:@"notifications"];
 if([route isEqual:@"groupPhoto"])page=[[NMGroupPostComposer alloc]initWithGroup:1 kind:@"photo" photo:@"numie/cover-01.webp" published:^{}];
 self.page=[page isKindOfClass:''')
s=s.replace('self.page=[page isKindOfClass:', '''if([route isEqual:@"search"]){page=[NSClassFromString(@"NMExploreSearchController") new];NMExploreViewModel *model=[[NMExploreViewModel alloc]initWithRepository:NMAppRepository.shared];model.searchType=@"Events";[page setValue:model forKey:@"model"];[page setValue:@"Events" forKey:@"kind"];}
 self.page=[page isKindOfClass:''')
needle='  if([page isKindOfClass:NMTabBarController.class]){'
tests='''  if([route isEqual:@"emailPreferences"]){
   for(NSString *key in @[@"emailUpdates",@"emailMessages",@"emailComments",@"emailPhotos",@"emailProductNews"]){
    NSMutableArray *queue=[NSMutableArray arrayWithObject:page.view];BOOL found=NO;while(queue.count){UIView *v=queue.lastObject;[queue removeLastObject];if([v isKindOfClass:UISwitch.class]&&[v.accessibilityIdentifier isEqual:key]){found=YES;break;}[queue addObjectsFromArray:v.subviews];}NSCAssert(found,@"All email preference categories must appear");
   }
  }
  if([route isEqual:@"groupPhoto"]){NMImageView *preview=[page valueForKey:@"preview"];NSCAssert(preview.image!=nil,@"Selected photo is visible before posting");NSCAssert([[page valueForKey:@"choose"]isEnabled],@"Reselect remains available");}
  if([route isEqual:@"groupPrivacy"]){
   NSMutableDictionary *draft=[page valueForKey:@"draft"];draft[@"private"]=@YES;[page performSelector:NSSelectorFromString(@"changed")];
   [page setValue:[[NSDictionary alloc]initWithDictionary:draft copyItems:YES] forKey:@"baseline"];NSCAssert(![(id<NMNavigationGuard>)page hasUnsavedChanges],@"Saved privacy state must not remain dirty");
  }
  if([route isEqual:@"groupNotifications"]){
   NSMutableDictionary *draft=[page valueForKey:@"draft"];draft[@"enabled"]=@NO;[page performSelector:NSSelectorFromString(@"render")];
   NSMutableArray *queue=[NSMutableArray arrayWithObject:page.view];while(queue.count){UIView *v=queue.lastObject;[queue removeLastObject];if([v isKindOfClass:UISwitch.class]&&![v.accessibilityIdentifier isEqual:@"enabled"])NSCAssert(!((UISwitch *)v).enabled,@"Group master mute disables dependent controls");[queue addObjectsFromArray:v.subviews];}
  }
  if([route isEqual:@"search"]){
   UIStackView *segments=[page valueForKey:@"segments"];NSArray *buttons=segments.arrangedSubviews;
   for(NSUInteger selected=0;selected<2;selected++){
    [page setValue:selected?@"Groups":@"Events" forKey:@"kind"];[page performSelector:NSSelectorFromString(@"updateSegments")];
    for(NSUInteger i=0;i<2;i++)NSCAssert([[buttons[i]valueForKey:@"gradient"]boolValue]==(i==selected),@"Search selection must use stable keys in every language");
   }
  }
  if([route isEqual:@"composeContent"]){
   UITextView *input=[page valueForKey:@"input"];NMContentComposerViewModel *model=[page valueForKey:@"model"];UIButton *submit=[page valueForKey:@"submitButton"];
   NSCAssert(input.text.length==0&&!submit.enabled,@"Reply recipient cannot make empty reply valid");
   input.text=@"See you there!";[(id<UITextViewDelegate>)page textViewDidChange:input];NSCAssert([model.text isEqual:@"@Alex Morgan See you there!"]&&submit.enabled,@"Fixed reply recipient included on submission");
   input.text=@"";[(id<UITextViewDelegate>)page textViewDidChange:input];NSCAssert([model.text isEqual:@"@Alex Morgan "]&&!submit.enabled,@"Deleting all editable content preserves recipient and disables posting");
   [page.view endEditing:YES];
  }
  if([route isEqual:@"groupAccess"]){
   UIView *head=[page valueForKey:@"head"];UITableView *table=[page valueForKey:@"table"];UIStackView *controls=[page valueForKey:@"policyControls"];
   NSCAssert(head.frame.origin.x>=19,@"Header keeps horizontal margin");
   NSCAssert(controls.bounds.size.width<=table.bounds.size.width-39,@"Rules have internal padding");
   NSCAssert(![[[page valueForKey:@"summary"]text]containsString:@"people" ]||[NMAppLanguage()isEqual:@"en"],@"No mixed-language count");
  }
'''
s=s.replace(needle,tests+needle);p.write_text(s)
# Delayed repository fakes prove per-item work stays independent, including out-of-order responses.
p=app/'SceneDelegate.m';s=p.read_text()
fakes=r'''
@interface NMQAFriendRepository : NMSocialRepository
@property(nonatomic,strong) NSMutableDictionary *callbacks;
@end
@implementation NMQAFriendRepository
- (instancetype)init {if((self=[super init]))_callbacks=NSMutableDictionary.new;return self;}
- (void)changeFriend:(NSInteger)i method:(NSString *)m completion:(NMRepositoryCompletion)c {self.callbacks[@(i)]=[c copy];}
- (void)finish:(NSInteger)i {NMRepositoryCompletion c=self.callbacks[@(i)];[self.callbacks removeObjectForKey:@(i)];c(nil);}
@end
@interface NMQAPreferenceRepository : NMAccountRepository
@property(nonatomic,strong) NSMutableDictionary *callbacks;
@end
@implementation NMQAPreferenceRepository
- (instancetype)init {if((self=[super init]))_callbacks=NSMutableDictionary.new;return self;}
- (void)saveSettings:(NSDictionary *)values completion:(NMRepositoryCompletion)c {self.callbacks[values.allKeys.firstObject]=[c copy];}
- (void)finish:(NSString *)key error:(NSError *)error {NMRepositoryCompletion c=self.callbacks[key];[self.callbacks removeObjectForKey:key];c(error);}
@end
'''
s=s.replace('@interface SceneDelegate ()',fakes+'\n@interface SceneDelegate ()')
s=s.replace('- (void)testSwitch {',r'''- (void)testPendingOperations {
 NMQAFriendRepository *repository=NMQAFriendRepository.new;NMFriendsViewModel *friends=[[NMFriendsViewModel alloc]initWithRepository:repository];
 NMPerson *a=[[NMPerson alloc]initWithJSON:@{@"id":@1001,@"name":@"A",@"relationship":@"received"}],*b=[[NMPerson alloc]initWithJSON:@{@"id":@1002,@"name":@"B",@"relationship":@"received"}];
 [friends setValue:@[a,b] forKey:@"connections"];
 [friends changeFriend:a method:@"PUT" completion:^(NSError *e){}];NSCAssert([friends isWorkingForPerson:1001]&&![friends isWorkingForPerson:1002],@"Only clicked friend request is busy");
 [friends changeFriend:b method:@"DELETE" completion:^(NSError *e){}];NSCAssert([[friends operationForPerson:1001]isEqual:@"PUT"]&&[[friends operationForPerson:1002]isEqual:@"DELETE"],@"Accept and decline have independent state");
 [repository finish:1002];NSCAssert([friends isWorkingForPerson:1001]&&![friends isWorkingForPerson:1002],@"One response cannot clear another pending request");
 [repository finish:1001];NSCAssert(!friends.working&&friends.accepted.count==1&&friends.received.count==0,@"Out-of-order results preserve both decisions");
 NMQAPreferenceRepository *account=NMQAPreferenceRepository.new;NMProfileSettingsViewModel *profile=NMProfileSettingsViewModel.new;[profile setValue:account forKey:@"accountRepository"];
 [profile setPreference:@"allowFriendRequests" value:NO completion:^(NSError *e){}];NSCAssert([profile isSavingPreference:@"allowFriendRequests"]&&![profile isSavingPreference:@"showGroupsOnProfile"],@"Profile controls do not share busy state");
 [profile setPreference:@"showGroupsOnProfile" value:YES completion:^(NSError *e){}];NSCAssert(![profile.settings[@"allowFriendRequests"]boolValue]&&[profile.settings[@"showGroupsOnProfile"]boolValue],@"Pending switch values remain visible");
 [account finish:@"allowFriendRequests" error:[NSError errorWithDomain:@"QA" code:1 userInfo:nil]];NSCAssert([profile isSavingPreference:@"showGroupsOnProfile"]&&![profile isSavingPreference:@"allowFriendRequests"],@"Preference failure only clears its own state");
 [account finish:@"showGroupsOnProfile" error:nil];NSCAssert(!profile.savingPreference,@"All pending states finish");
}
- (void)testSwitch {
 [self testPendingOperations];''')
p.write_text(s)
