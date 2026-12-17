#import "NMLocalization.h"
#import "NMGroupEventViews.h"
#import "NMContentScrollView.h"
#import "NMExploreRepository.h"
#import "NMImageView.h"
#import "NMRouter.h"
NSArray<NMEvent *> *NMEventsForGroup(NMSnapshot *snapshot,NSInteger group) {
    NSMutableArray *events=NSMutableArray.new;for(NMEvent *e in snapshot.events)if(e.groupID==group&&![@[@"cancelled",@"draft"]containsObject:e.status])[events addObject:e];
    [events sortUsingComparator:^NSComparisonResult(NMEvent *a,NMEvent *b){BOOL pastA=a.endAt&&[a.endAt compare:NSDate.date]!=NSOrderedDescending,pastB=b.endAt&&[b.endAt compare:NSDate.date]!=NSOrderedDescending;if(pastA!=pastB)return pastA?NSOrderedDescending:NSOrderedAscending;if(!a.startAt||!b.startAt)return[@(b.identifier)compare:@(a.identifier)];return pastA?[b.startAt compare:a.startAt]:[a.startAt compare:b.startAt];}];return events;
}
@implementation NMGroupEventRow
- (instancetype)initWithEvent:(NMEvent *)event saved:(BOOL)saved busy:(BOOL)busy open:(void (^)(void))open save:(void (^)(void))save {
    if((self=[super initWithFrame:CGRectZero])){
        UIStackView *stack=NMStack(UILayoutConstraintAxisVertical,5);[self addSubview:stack];NMPin(stack,self,UIEdgeInsetsMake(9,0,9,0));
        NMButton *button=[NMButton button:@"" symbol:nil action:open];button.backgroundColor=UIColor.clearColor;button.layer.cornerRadius=0;button.clipsToBounds=NO;button.accessibilityLabel=[NML(@"Open ") stringByAppendingString:event.title];
        UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,12);row.alignment=UIStackViewAlignmentCenter;row.userInteractionEnabled=NO;
        UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,4);UILabel *name=NMLabel(event.title,14,UIFontWeightSemibold);name.textColor=NMAccent();name.numberOfLines=2;[copy addArrangedSubview:name];
        NSString *date=event.dateText;if(event.startAt){NSDateFormatter *f=NSDateFormatter.new;f.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];f.timeZone=[NSTimeZone timeZoneWithName:event.timeZone]?:NSTimeZone.localTimeZone;f.locale=NMAppLocale();f.dateFormat=[NSDateFormatter dateFormatFromTemplate:@"MMMEEEEdjm" options:0 locale:NMAppLocale()];date=[f stringFromDate:event.startAt];}
        UILabel *when=NMLabel(date,11,UIFontWeightRegular);when.textColor=NMColor(0x938680);[copy addArrangedSubview:when];UILabel *by=NMLabel([NML(@"by ") stringByAppendingString:event.groupName],10,UIFontWeightRegular);by.textColor=NMColor(0x938680);by.numberOfLines=1;[copy addArrangedSubview:by];[row addArrangedSubview:copy];
        NMImageView *image=NMImageView.new;image.layer.cornerRadius=12;[image.widthAnchor constraintEqualToConstant:112].active=YES;[image.heightAnchor constraintEqualToConstant:70].active=YES;[image loadPath:NMCoverPath(event.cover,event.coverURL)];[row addArrangedSubview:image];[button addSubview:row];NMPin(row,button,UIEdgeInsetsZero);[stack addArrangedSubview:button];
        UIStackView *bottom=NMStack(UILayoutConstraintAxisHorizontal,7);bottom.alignment=UIStackViewAlignmentCenter;
        NSUInteger count=MIN(3,event.attendeePreviews.count);if(count){UIView *avatars=UIView.new;[avatars.widthAnchor constraintEqualToConstant:22+(count-1)*16].active=YES;[avatars.heightAnchor constraintEqualToConstant:22].active=YES;for(NSUInteger i=0;i<count;i++){NSDictionary *person=event.attendeePreviews[i];NMImageView *a=NMImageView.new;a.frame=CGRectMake(i*16,0,22,22);a.layer.cornerRadius=11;a.layer.borderColor=UIColor.whiteColor.CGColor;a.layer.borderWidth=1.5;[a loadPath:NMProfilePath(NMString(person[@"avatar"]),NMInteger(person[@"avatarPreset"]))];[avatars addSubview:a];}[bottom addArrangedSubview:avatars];}
        UILabel *going=NMLabel([NSString stringWithFormat:NML(@"%ld going"),(long)event.count],11,UIFontWeightMedium);going.textColor=NMColor(0x6e645d);[bottom addArrangedSubview:going];[bottom addArrangedSubview:UIView.new];NMButton *heart=[NMButton button:@"" symbol:saved?@"heart.fill":@"heart" action:save];heart.accessibilityLabel=[NSString stringWithFormat:saved?NML(@"Unsave %@"):NML(@"Save %@"),event.title];heart.enabled=!busy;heart.backgroundColor=saved?NMColor(0xe6397c):NMColor(0xf4f0ed);heart.tintColor=saved?UIColor.whiteColor:NMColor(0x3d3530);[heart.widthAnchor constraintEqualToConstant:44].active=YES;[bottom addArrangedSubview:heart];[stack addArrangedSubview:bottom];
    }return self;
}
@end
@interface NMGroupEventsViewController () <UITableViewDataSource,UITableViewDelegate>
@property(nonatomic,strong) NMCommunityViewModel *model;
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) UISegmentedControl *tabs;
@property(nonatomic,strong) NSArray<NMEvent *> *items;
@property(nonatomic,strong) NSMutableSet<NSNumber *> *saving;
@end
@implementation NMGroupEventsViewController
- (instancetype)initWithGroup:(NSInteger)i {if((self=[super init])){_model=[[NMCommunityViewModel alloc]initWithID:i groupName:@""];_saving=NSMutableSet.new;}return self;}
- (void)viewDidLoad {
    [super viewDidLoad];[self configureTitle:NML(@"Events") close:NO];self.view.accessibilityIdentifier=@"numie.native.groupEvents";
    self.tabs=[[UISegmentedControl alloc]initWithItems:@[NML(@"Upcoming"),NML(@"Past")]];self.tabs.selectedSegmentIndex=0;self.tabs.selectedSegmentTintColor=NMColor(0xffd2df);[self.tabs addTarget:self action:@selector(render) forControlEvents:UIControlEventValueChanged];[self.view addSubview:self.tabs];self.tabs.translatesAutoresizingMaskIntoConstraints=NO;
    self.table=[[NMContentTableView alloc]initWithFrame:CGRectZero style:UITableViewStylePlain];self.table.backgroundColor=UIColor.whiteColor;self.table.separatorStyle=UITableViewCellSeparatorStyleNone;self.table.rowHeight=UITableViewAutomaticDimension;self.table.estimatedRowHeight=130;self.table.dataSource=self;self.table.delegate=self;[self.view addSubview:self.table];self.table.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[[self.tabs.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:12],[self.tabs.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],[self.tabs.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],[self.tabs.heightAnchor constraintEqualToConstant:36],[self.table.topAnchor constraintEqualToAnchor:self.tabs.bottomAnchor constant:12],[self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[self.table.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]]];__weak typeof(self) w=self;self.model.onChange=^{[w render];};[self render];[self.model refresh];
}
- (void)render {__weak typeof(self) w=self;[self performContentUpdate:^{[w renderContent];}];}
- (void)renderContent {
    NSMutableArray *items=NSMutableArray.new;for(NMEvent *e in NMEventsForGroup(self.model.snapshot,self.model.identifier)){BOOL past=e.endAt&&[e.endAt compare:NSDate.date]!=NSOrderedDescending;if(past==(self.tabs.selectedSegmentIndex==1))[items addObject:e];}self.items=items;[self.table reloadData];
    if(!items.count){NMPageStateView *state=NMPageStateView.new;if(self.model.loading)[state showLoading];else{__weak typeof(self) w=self;[state showMessage:self.model.error.localizedDescription?:self.tabs.selectedSegmentIndex==1?NML(@"No past events yet."):NML(@"No upcoming events yet.") retry:self.model.error?^{[w.model refresh];}:nil];}self.table.backgroundView=state;}else self.table.backgroundView=nil;
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {return self.items.count;}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell=[table dequeueReusableCellWithIdentifier:@"event"]?:[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"event"];for(UIView *v in cell.contentView.subviews)[v removeFromSuperview];cell.selectionStyle=UITableViewCellSelectionStyleNone;NMEvent *e=self.items[path.row];__weak typeof(self) w=self;
    NMGroupEventRow *row=[[NMGroupEventRow alloc]initWithEvent:e saved:[self.model.snapshot.saved containsObject:@(e.identifier)] busy:[self.saving containsObject:@(e.identifier)] open:^{[NMRouter openRoute:@"event" parameters:@{@"id":@(e.identifier)} from:w modal:NO];} save:^{if([w.saving containsObject:@(e.identifier)])return;[w.saving addObject:@(e.identifier)];[w render];[NMExploreRepository.new setSaved:![w.model.snapshot.saved containsObject:@(e.identifier)] event:e.identifier completion:^(NSError *error){[w.saving removeObject:@(e.identifier)];[w render];if(error)[NMToast show:error.localizedDescription inViewController:w];}];}];[cell.contentView addSubview:row];NMPin(row,cell.contentView,UIEdgeInsetsMake(0,20,0,20));return cell;
}
@end
