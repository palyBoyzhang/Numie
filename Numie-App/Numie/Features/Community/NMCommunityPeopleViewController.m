#import "NMCommunityRepository.h"
#import "NMCommunityUI.h"
#import "NMCommunityViewControllers.h"
#import "NMImageView.h"
#import "NMPerson.h"
#import "NMRouter.h"
@interface NMCommunityPeopleViewController ()
@property(nonatomic) NSInteger identifier;
@property(nonatomic) BOOL group;
@property(nonatomic, strong) NSArray *people;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic, strong) NSError *error;
@property(nonatomic) BOOL loading;
@property(nonatomic) NSUInteger generation;
@end
@implementation NMCommunityPeopleViewController
- (instancetype)initWithID:(NSInteger)identifier group:(BOOL)group {
    if ((self = [super init])) {
        _identifier = identifier;
        _group = group;
        _people = @[];
    }
    return self;
}
- (void)dealloc {
    [_task cancel];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = self.group ? @"numie.native.members" : @"numie.native.attendees";
    [self buildFormWithTitle:self.group ? @"Members" : @"Attendees" close:NO];
    self.scroll.delaysContentTouches = NO;
    self.scroll.alwaysBounceVertical = YES;
    self.scroll.refreshControl = NMRefreshControl.new;
    [self.scroll.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refresh];
}
- (void)refresh {
    NSUInteger generation = ++self.generation;
    [self.task cancel];
    self.loading = YES;
    self.error = nil;
    [self render];
    __weak typeof(self) weakSelf = self;
    self.task = [NMCommunityRepository.shared resource:self.group ? NMCommunityMembers : NMCommunityAttendees
                                            identifier:self.identifier
                                            completion:^(NSDictionary *r, NSError *e) {
                                                if (generation != weakSelf.generation)
                                                    return;
                                                weakSelf.loading = NO;
                                                weakSelf.error = e;
                                                if (!e)
                                                    weakSelf.people = NMArray(r[@"people"]);
                                                [weakSelf render];
                                            }];
}
- (void)render {
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        [weakSelf renderContent];
    }];
}
- (void)renderContent {
    for (UIView *v in self.form.arrangedSubviews)
        [v removeFromSuperview];
    __weak typeof(self) weakSelf = self;
    if (self.error || (!self.people.count)) {
        NMPageStateView *state = NMPageStateView.new;
        if (self.loading && !self.error)
            [state showLoading];
        else
            [state showMessage:self.error?self.error.localizedDescription:self.loading?@"Loading…":self.group?@"No members to show.":@"No attendees to show." retry:self.error?^{[weakSelf refresh];}:nil];
        [self.form addArrangedSubview:state];
    }
    for (NSDictionary *json in self.people) {
        NMPerson *p = [[NMPerson alloc] initWithJSON:json];
        NMButton *button = [NMButton
            button:@""
            symbol:nil
            action:^{
                [NMRouter openRoute:p.identifier == NMAppRepository.shared.current.userID ? @"profile" : @"person"
                         parameters:@{
                             @"id" : @(p.identifier)
                         }
                               from:weakSelf
                              modal:NO];
            }];
        button.accessibilityLabel = [@"View " stringByAppendingString:p.name];
        button.backgroundColor = UIColor.clearColor;
        UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 12);
        row.alignment = UIStackViewAlignmentCenter;
        row.userInteractionEnabled = NO;
        NMImageView *image = NMImageView.new;
        image.layer.cornerRadius = 24;
        [image.widthAnchor constraintEqualToConstant:48].active = YES;
        [image.heightAnchor constraintEqualToConstant:48].active = YES;
        [image loadPath:p.imagePath];
        [row addArrangedSubview:image];
        UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 3);
        [copy addArrangedSubview:NMLabel(p.name, 15, UIFontWeightSemibold)];
        NSString *detail = self.group ? [NMString(json[@"role"]) isEqual:@"owner"] ? @"Organizer" : @"Member"
                           : NMInteger(json[@"guests"])
                               ? [NSString stringWithFormat:@"+%ld guests", (long)NMInteger(json[@"guests"])]
                               : @"Attending";
        [copy addArrangedSubview:NMLabel(detail, 12, UIFontWeightRegular)];
        [row addArrangedSubview:copy];
        [row addArrangedSubview:NMLabel(@"›", 19, UIFontWeightRegular)];
        [button addSubview:row];
        NMPin(row, button, UIEdgeInsetsMake(7, 0, 7, 0));
        [self.form addArrangedSubview:button];
        [self.form addArrangedSubview:NMCommunityDivider()];
    }
    if (!self.loading)
        [self.scroll.refreshControl endRefreshing];
}
@end
