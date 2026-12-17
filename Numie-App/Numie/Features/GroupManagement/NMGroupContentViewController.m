#import "NMLocalization.h"
#import "NMGroupContentViewController.h"
#import "NMGroupPostComposer.h"
#import "NMAppStore.h"
#import "NMGroupFeaturesRepository.h"
#import "NMContentScrollView.h"
#import "NMContentSheet.h"
#import "NMActionSheet.h"
#import "NMImageView.h"
#import "NMAvatarPicker.h"
#import "NMSocialRepository.h"
#import "NMRouter.h"
@interface NMGroupContentViewController () <UITableViewDataSource,UITableViewDelegate>
@property(nonatomic) NSInteger groupID,page,requestedPage;
@property(nonatomic,copy) NSString *kind;
@property(nonatomic,strong) NMGroupFeaturesRepository *repository;
@property(nonatomic,strong) NSURLSessionDataTask *task;
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) NSMutableArray *items;
@property(nonatomic,strong) NMButton *addButton;
@property(nonatomic,strong) NMLoadFooterView *loadFooter;
@property(nonatomic,strong) NSError *error;
@property(nonatomic,strong) NMAvatarPicker *picker;
@property(nonatomic) BOOL loading,hasMore,working;
@end
@implementation NMGroupContentViewController
- (instancetype)initWithGroup:(NSInteger)group kind:(NSString *)kind {if((self=[super init])){_groupID=group;_kind=[@[@"board",@"photo",@"announcement",@"introduction"]containsObject:kind]?kind.copy:@"board";_repository=NMGroupFeaturesRepository.new;_items=NSMutableArray.new;}return self;}
- (void)dealloc {[_task cancel];}
- (void)viewDidLoad {
    [super viewDidLoad];NSString *title=@{@"board":NML(@"Message board"),@"photo":NML(@"Photo albums"),@"announcement":NML(@"Mailing list"),@"introduction":NML(@"Member introductions")}[self.kind];[self configureTitle:NML(title) close:NO];self.view.accessibilityIdentifier=[@"numie.native.groupContent." stringByAppendingString:self.kind];
    __weak typeof(self) w=self;self.addButton=[NMButton button:@"" symbol:@"plus" action:^{[w compose];}];self.addButton.accessibilityLabel=NML(@"Add group content");self.addButton.hidden=YES;[self.toolbarActions addArrangedSubview:self.addButton];
    self.table=[[NMContentTableView alloc]initWithFrame:CGRectZero style:UITableViewStylePlain];self.table.dataSource=self;self.table.delegate=self;self.table.rowHeight=UITableViewAutomaticDimension;self.table.estimatedRowHeight=140;self.table.separatorStyle=UITableViewCellSeparatorStyleNone;self.table.backgroundColor=UIColor.whiteColor;[self.view addSubview:self.table];self.table.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[self.table.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],[self.table.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],[self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]]];
    self.table.refreshControl=NMRefreshControl.new;[self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    self.loadFooter=NMLoadFooterView.new;self.loadFooter.frame=CGRectMake(0,0,self.view.bounds.size.width,64);self.loadFooter.action=^{[w load:w.error?w.requestedPage:w.page+1];};[self refresh];
}
- (void)refresh {[self load:1];}
- (void)load:(NSInteger)page {
    if(self.loading||self.working)return;self.loading=YES;self.error=nil;self.requestedPage=page;[self render];__weak typeof(self) w=self;
    self.task=[self.repository loadGroup:self.groupID component:@"entries" query:[NSString stringWithFormat:@"?kind=%@&page=%ld",self.kind,(long)page] completion:^(NSDictionary *r,NSError *e){w.loading=NO;w.error=e;if(!e){if(page==1)[w.items removeAllObjects];[w.items addObjectsFromArray:NMArray(r[@"items"])];w.page=page;w.hasMore=[r[@"hasMore"]boolValue];w.addButton.hidden=![r[@"group"][@"canPost"]boolValue];}else if(e.code==403)w.addButton.hidden=YES;[w render];}];
}
- (void)render {
    self.addButton.enabled=!self.working&&!self.loading;[self.table reloadData];if(!self.loading)[self.table.refreshControl endRefreshing];
    if(!self.items.count){NMPageStateView *state=NMPageStateView.new;__weak typeof(self) w=self;if(self.loading)[state showLoading];else[state showMessage:self.error?self.error.localizedDescription:NML(@"A little hello can start something good.\nNew posts will appear here.") retry:self.error?^{[w refresh];}:nil];self.table.backgroundView=state;self.table.tableFooterView=nil;}
    else{self.table.backgroundView=nil;self.table.tableFooterView=self.loadFooter;[self.loadFooter setState:self.loading?NMLoadFooterStateLoading:self.error?NMLoadFooterStateRetry:self.hasMore?NMLoadFooterStateMore:NMLoadFooterStateEnd];}
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {return self.items.count;}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell=[table dequeueReusableCellWithIdentifier:@"entry"]?:[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"entry"];for(UIView *v in cell.contentView.subviews)[v removeFromSuperview];cell.selectionStyle=UITableViewCellSelectionStyleNone;NSDictionary *entry=self.items[path.row];
    UIView *card=UIView.new;card.backgroundColor=NMColor(0xfffaf7);card.layer.cornerRadius=18;card.layer.borderWidth=1;card.layer.borderColor=NMColor(0xf1e5dd).CGColor;[cell.contentView addSubview:card];NMPin(card,cell.contentView,UIEdgeInsetsMake(8,20,8,20));
    UIStackView *stack=NMStack(UILayoutConstraintAxisVertical,12);[card addSubview:stack];NMPin(stack,card,UIEdgeInsetsMake(12,12,14,12));UIStackView *head=NMStack(UILayoutConstraintAxisHorizontal,10);head.alignment=UIStackViewAlignmentCenter;NMImageView *avatar=NMImageView.new;avatar.layer.cornerRadius=18;[avatar.widthAnchor constraintEqualToConstant:36].active=YES;[avatar.heightAnchor constraintEqualToConstant:36].active=YES;[avatar loadPath:NMProfilePath(NMString(entry[@"avatar"]),NMInteger(entry[@"avatarPreset"]))];[head addArrangedSubview:avatar];[head addArrangedSubview:NMLabel(NMString(entry[@"name"]),14,UIFontWeightSemibold)];[head addArrangedSubview:UIView.new];__weak typeof(self) w=self;NMButton *more=[NMButton button:@"" symbol:@"ellipsis" action:^{[w options:entry];}];more.backgroundColor=UIColor.clearColor;more.accessibilityLabel=NML(@"Post options");[more.widthAnchor constraintEqualToConstant:44].active=YES;[head addArrangedSubview:more];[stack addArrangedSubview:head];
    if(NMString(entry[@"url"]).length){NMImageView *image=NMImageView.new;image.layer.cornerRadius=12;[image.heightAnchor constraintEqualToConstant:220].active=YES;[image loadPath:entry[@"url"]];[stack addArrangedSubview:image];}
    if(NMString(entry[@"body"]).length)[stack addArrangedSubview:NMLabel(entry[@"body"],15,UIFontWeightRegular)];
    NSDateFormatter *date=NSDateFormatter.new;date.locale = NMAppLocale();date.locale=NMAppLocale();date.dateFormat=[NSDateFormatter dateFormatFromTemplate:@"yyyyMMMdjm" options:0 locale:NMAppLocale()];NSDate *instant=NMISODate(entry[@"createdAt"]);UILabel *stamp=NMLabel(instant?[date stringFromDate:instant]:@"",11,UIFontWeightRegular);stamp.textColor=NMColor(0xa28b85);[stack addArrangedSubview:stamp];return cell;
}
- (void)options:(NSDictionary *)entry {
    if(self.working)return;__weak typeof(self) w=self;NSMutableArray *actions=NSMutableArray.new;
    if([entry[@"canDelete"]boolValue])[actions addObject:[NMActionSheetAction action:NML(@"Remove post") detail:NML(@"Remove this post from the group.") symbol:@"trash" handler:^{[w.repository saveGroup:w.groupID component:[NSString stringWithFormat:@"entries/%ld",(long)NMInteger(entry[@"id"])] method:@"PATCH" values:@{@"status":@"hidden"} completion:^(NSDictionary *r,NSError *e){if(e)[NMToast show:e.localizedDescription inViewController:w];else[w refresh];}];}]];
    if(NMInteger(entry[@"userId"])!=NMInteger(NMAppStore.shared.snapshot[@"userId"])){
        [actions addObject:[NMActionSheetAction action:NML(@"Report post") detail:NML(@"Tell us about a problem with this content.") symbol:@"flag" handler:^{[NMRouter openRoute:@"composeContent" parameters:@{@"mode":@"report",@"target":@"group",@"id":@(w.groupID),@"initialText":[NSString stringWithFormat:NML(@"Group post #%ld by %@: %@"),(long)NMInteger(entry[@"id"]),NMString(entry[@"name"]),NMString(entry[@"body"])]} from:w modal:NO];}]];
        [actions addObject:[NMActionSheetAction action:NML(@"Block user") detail:NML(@"Hide content from this person.") symbol:@"hand.raised" handler:^{[NMSocialRepository.new block:NMInteger(entry[@"userId"]) completion:^(NSError *e){if(e)[NMToast show:e.localizedDescription inViewController:w];else[w refresh];}];}]];
    }
    [NMActionSheet presentFrom:self title:NML(@"Post options") subtitle:NMString(entry[@"name"]) actions:actions identifier:@"numie.groupContent.options"];
}
- (void)compose {
    if(self.working||self.addButton.hidden)return;__weak typeof(self) w=self;
    if([self.kind isEqual:@"photo"]){self.picker=NMAvatarPicker.new;self.working=YES;self.addButton.enabled=NO;[self.picker startEventPhotoIn:self completion:^(NSDictionary *r,NSString *e){w.working=NO;w.addButton.enabled=YES;if(e)[NMToast show:e inViewController:w];else if(NMString(r[@"photoURL"]).length)[w composerWithPhoto:r[@"photoURL"]];}];}else [self composerWithPhoto:@""];
}
- (void)composerWithPhoto:(NSString *)url {
 __weak typeof(self) w=self;
 NMGroupPostComposer *composer=[[NMGroupPostComposer alloc]initWithGroup:self.groupID kind:self.kind photo:url published:^{[w refresh];}];NMPresentSheet(self,composer);
}
@end
