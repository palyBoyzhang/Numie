#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMBlockedGroupsViewController.h"
#import "NMGroupActionsRepository.h"
@interface NMBlockedGroupsViewController () <UITableViewDataSource,UITableViewDelegate>
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) NMGroupActionsRepository *repository;
@property(nonatomic,strong) NSURLSessionDataTask *task;
@property(nonatomic,strong) NSArray *groups;
@property(nonatomic,strong) NSError *error;
@property(nonatomic) BOOL loading,working;
@end
@implementation NMBlockedGroupsViewController
- (void)viewDidLoad {
    [super viewDidLoad];[self buildFormWithTitle:NML(@"Blocked groups") close:NO];self.scroll.hidden=YES;
    self.view.accessibilityIdentifier=@"numie.native.blockedGroups";
    self.repository=NMGroupActionsRepository.new;self.groups=@[];
    self.table=[[NMContentTableView alloc]initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];self.table.dataSource=self;self.table.delegate=self;self.table.rowHeight=76;
    [self.view addSubview:self.table];self.table.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[[self.table.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],[self.table.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],[self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]]];
    self.table.refreshControl=NMRefreshControl.new;[self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    [self refresh];
}
- (void)dealloc { [_task cancel]; }
- (BOOL)hasUnsavedChanges { return self.working; }
- (void)refresh {
    if(self.loading||self.working)return;self.loading=YES;self.error=nil;[self render];
    __weak typeof(self) w=self;
    self.task=[self.repository blockedGroups:^(NSDictionary *r,NSError *e){w.loading=NO;w.error=e;if(!e)w.groups=NMArray(r[@"groups"]);[w render];}];
}
- (void)render {
    [self.table reloadData];if(!self.loading)[self.table.refreshControl endRefreshing];
    if(!self.groups.count){NMPageStateView *state=NMPageStateView.new;__weak typeof(self) w=self;
        if(self.loading)[state showLoading];else[state showMessage:self.error?self.error.localizedDescription:NML(@"No blocked groups.\nGroups you block can be unblocked here.") retry:self.error?^{[w refresh];}:nil];self.table.backgroundView=state;
    }else self.table.backgroundView=nil;
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {return self.groups.count;}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)index {
    UITableViewCell *cell=[table dequeueReusableCellWithIdentifier:@"group"]?:[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"group"];
    NSDictionary *g=self.groups[index.row];cell.textLabel.text=NMString(g[@"name"]);cell.textLabel.numberOfLines=2;cell.detailTextLabel.text=NMString(g[@"city"]);cell.selectionStyle=UITableViewCellSelectionStyleNone;
    __weak typeof(self) w=self;NMButton *button=[NMButton button:NML(@"Unblock") symbol:nil action:^{
        w.working=YES;w.submitting=YES;[w render];[w.repository setBlocked:NO group:NMInteger(g[@"id"]) completion:^(NSDictionary *r,NSError *e){w.working=NO;w.submitting=NO;if(e){[NMToast show:e.localizedDescription inViewController:w];[w render];}else{[NMToast show:NML(@"Group unblocked") inViewController:w];[w refresh];}}];
    }];button.frame=CGRectMake(0,0,90,44);button.enabled=!self.working&&!self.loading;button.accessibilityLabel=[NML(@"Unblock ") stringByAppendingString:NMString(g[@"name"])];cell.accessoryView=button;return cell;
}
@end
