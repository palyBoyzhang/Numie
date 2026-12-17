#import "NMBlockedPeopleViewController.h"
#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMSocialRepository.h"
#import "NMImageView.h"
#import "NMLiveOptionsPresenter.h"
@interface NMBlockedPeopleViewController () <UITableViewDataSource,UITableViewDelegate>
@property(nonatomic) BOOL hostsOnly,loading,hasMore,loadingMore;
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) NMLoadFooterView *loadFooter;
@property(nonatomic,strong) NMSocialRepository *repository;
@property(nonatomic,strong) NSURLSessionDataTask *task;
@property(nonatomic,strong) NSArray<NSDictionary *> *people;
@property(nonatomic,strong) NSMutableSet<NSNumber *> *workingIDs;
@property(nonatomic,strong) NSError *error;
@property(nonatomic,copy) NSString *cursor;
@end
@implementation NMBlockedPeopleViewController
- (instancetype)initWithLiveHosts:(BOOL)hostsOnly {
 if((self=[super init])){_hostsOnly=hostsOnly;_people=@[];_workingIDs=NSMutableSet.new;_cursor=@"";_repository=NMSocialRepository.new;}return self;
}
- (void)viewDidLoad {
 [super viewDidLoad];[self buildFormWithTitle:self.hostsOnly?NML(@"Blocked Live hosts"):NML(@"Blocked users") close:NO];self.scroll.hidden=YES;
 self.view.accessibilityIdentifier=self.hostsOnly?@"numie.native.blockedLive":@"numie.native.blockedUsers";
 self.table=[[NMContentTableView alloc]initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];self.table.dataSource=self;self.table.delegate=self;self.table.rowHeight=96;self.table.backgroundColor=UIColor.whiteColor;
 [self.view addSubview:self.table];self.table.translatesAutoresizingMaskIntoConstraints=NO;
 [NSLayoutConstraint activateConstraints:@[[self.table.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],[self.table.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],[self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]]];
 self.table.refreshControl=NMRefreshControl.new;[self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
 self.loadFooter=NMLoadFooterView.new;__weak typeof(self) w=self;self.loadFooter.action=^{[w loadMore];};
 UILabel *hint=NMLabel(NML(@"Unblocking a person restores their visibility across Numie, including Live."),13,UIFontWeightRegular);hint.textColor=NMColor(0x96857d);
 UIView *header=UIView.new;[header addSubview:hint];hint.translatesAutoresizingMaskIntoConstraints=NO;
 [NSLayoutConstraint activateConstraints:@[[hint.topAnchor constraintEqualToAnchor:header.topAnchor constant:12],[hint.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-12],[hint.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:22],[hint.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-22]]];self.table.tableHeaderView=header;
}
- (void)viewWillAppear:(BOOL)animated {[super viewWillAppear:animated];[self refresh];}
- (void)viewDidLayoutSubviews {
 [super viewDidLayoutSubviews];CGFloat width=self.table.bounds.size.width;if(width<=0)return;
 UIView *header=self.table.tableHeaderView;CGFloat height=[header systemLayoutSizeFittingSize:CGSizeMake(width,0) withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel].height;
 if(fabs(header.frame.size.width-width)>.5||fabs(header.frame.size.height-height)>.5){header.frame=CGRectMake(0,0,width,height);self.table.tableHeaderView=header;}
 self.loadFooter.frame=CGRectMake(0,0,width,72);
}
- (void)dealloc {[_task cancel];}
- (BOOL)hasUnsavedChanges {return self.workingIDs.count>0;}
- (void)refresh {[self load:NO];}
- (void)loadMore {if(self.hasMore)[self load:YES];}
- (void)load:(BOOL)more {
 if(self.loading||self.workingIDs.count){[self.table.refreshControl endRefreshing];return;}
 self.loading=YES;self.loadingMore=more;self.error=nil;[self render];__weak typeof(self) w=self;
 self.task=[self.repository blockedPeople:self.hostsOnly before:more?self.cursor:@"" completion:^(NSDictionary *json,NSError *error){
  if(!w)return;w.loading=NO;w.error=error;
  if(!error){NSArray *rows=NMArray(json[@"people"]);w.people=more?[w.people arrayByAddingObjectsFromArray:rows]:rows;w.hasMore=[json[@"hasMore"]boolValue];w.cursor=NMString(json[@"nextCursor"]);}
  [w render];
 }];
}
- (void)render {
 [self.table reloadData];if(!self.loading)[self.table.refreshControl endRefreshing];
 if(!self.people.count){NMPageStateView *state=NMPageStateView.new;__weak typeof(self) w=self;
  if(self.loading)[state showLoading];else[state showMessage:self.error?self.error.localizedDescription:(self.hostsOnly?NML(@"No blocked Live hosts."):NML(@"No blocked users.")) retry:self.error?^{[w refresh];}:nil];self.table.backgroundView=state;self.table.tableFooterView=nil;
 }else{self.table.backgroundView=nil;[self.loadFooter setState:self.loading?NMLoadFooterStateLoading:self.error?NMLoadFooterStateRetry:self.hasMore?NMLoadFooterStateMore:NMLoadFooterStateEnd];__weak typeof(self) w=self;self.loadFooter.action=^{if(w.error&&!w.loadingMore)[w refresh];else[w loadMore];};self.table.tableFooterView=self.loadFooter;}
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {return self.people.count;}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)index {
 UITableViewCell *cell=[table dequeueReusableCellWithIdentifier:@"blockedPerson"]?:[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"blockedPerson"];
 NSDictionary *person=self.people[index.row];NSNumber *identifier=@(NMInteger(person[@"id"]));cell.textLabel.text=NMString(person[@"name"]);cell.textLabel.numberOfLines=2;cell.textLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];cell.detailTextLabel.text=NMString(person[@"city"]);cell.selectionStyle=UITableViewCellSelectionStyleNone;
 __weak typeof(self) w=self;NMButton *button=[NMButton button:NML(@"Unblock") symbol:nil action:^{
  if([w.workingIDs containsObject:identifier]||w.loading)return;[w.workingIDs addObject:identifier];[w render];
  [w.repository unblock:identifier.integerValue completion:^(NSError *error){
   if(!w)return;[w.workingIDs removeObject:identifier];
   if(error)[NMToast show:error.localizedDescription inViewController:w];else{NSMutableArray *rows=w.people.mutableCopy;NSIndexSet *matches=[rows indexesOfObjectsPassingTest:^BOOL(NSDictionary *row,NSUInteger idx,BOOL *stop){return NMInteger(row[@"id"])==identifier.integerValue;}];[rows removeObjectsAtIndexes:matches];w.people=rows;[NMToast show:NML(@"User unblocked") inViewController:w];NSNotificationCenter *center=NSNotificationCenter.defaultCenter;[center postNotificationName:NMLiveHostBlockedNotification object:nil userInfo:@{@"hostID":identifier,@"unblocked":@YES}];}
   [w render];
  }];
 }];button.frame=CGRectMake(0,0,96,44);button.enabled=!self.loading&&![self.workingIDs containsObject:identifier];button.accessibilityLabel=[NML(@"Unblock ") stringByAppendingString:NMString(person[@"name"])];cell.accessoryView=button;return cell;
}
@end
