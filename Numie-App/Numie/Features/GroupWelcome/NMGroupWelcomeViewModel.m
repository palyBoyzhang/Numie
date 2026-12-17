#import "NMLocalization.h"
#import "NMGroupWelcomeViewModel.h"
@interface NMGroupWelcomeViewModel ()
@property(nonatomic, readwrite) NSInteger groupID, notificationID;
@property(nonatomic, readwrite) BOOL editing, loading, loaded, working, markingRead;
@property(nonatomic, copy, readwrite) NSString *text, *groupName, *baseline;
@property(nonatomic, strong, readwrite) NSDictionary *delivery;
@property(nonatomic, strong, readwrite) NSError *error, *readError;
@property(nonatomic, strong) NMGroupAccessRepository *repository;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic) NSUInteger generation;
@end
@implementation NMGroupWelcomeViewModel
- (instancetype)initWithGroup:(NSInteger)group notification:(NSInteger)notice editing:(BOOL)editing {
    if ((self=[super init])) { _groupID=group; _notificationID=notice; _editing=editing;
        _text=@""; _baseline=@""; _groupName=@""; _delivery=@{}; _repository=NMGroupAccessRepository.new; }
    return self;
}
- (void)dealloc { [_task cancel]; }
- (void)changed { if (self.onChange) self.onChange(); }
- (BOOL)dirty { return ![self.text isEqual:self.baseline]; }
- (BOOL)valid { return self.loaded && !self.loading && !self.working && self.text.length<=2000; }
- (void)load {
    if (self.working || self.dirty) return;
    [self.task cancel]; NSUInteger generation=++self.generation;
    self.loading=YES; self.error=nil; [self changed];
    __weak typeof(self) w=self;
    NMCommunityResponse done=^(NSDictionary *r,NSError *e) {
        if (!w || generation!=w.generation) return;
        w.loading=NO;
        if (!e && w.editing && ![r[@"group"][@"welcome"] isKindOfClass:NSString.class])
            e=[NSError errorWithDomain:@"Numie.API" code:403 userInfo:@{NSLocalizedDescriptionKey:NML(@"Only the group owner can edit the welcome message.")}];
        w.error=e;
        if (!e) { w.loaded=YES;
            if (w.editing) { w.text=NMString(r[@"group"][@"welcome"]); w.baseline=w.text; w.groupName=NMString(r[@"group"][@"name"]); }
            else { w.delivery=r; w.text=NMString(r[@"body"]); w.groupName=NMString(r[@"groupName"]); }
        }
        [w changed];
        if (!e && !w.editing) [w markRead];
    };
    self.task=self.editing ? [self.repository load:self.groupID tab:@"requests" page:1 query:@"" completion:done]
        : [self.repository welcome:self.groupID notification:self.notificationID completion:done];
}
- (void)changeText:(NSString *)text { self.text=text ?: @""; self.error=nil; [self changed]; }
- (void)save:(void (^)(BOOL))completion {
    if (!self.valid || !self.dirty) return;
    self.working=YES; self.error=nil; [self changed];
    NSString *saved=[self.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    __weak typeof(self) w=self;
    [self.repository updateRules:self.groupID values:@{@"welcome":saved} completion:^(NSDictionary *r,NSError *e) {
        w.working=NO; w.error=e;
        if (!e) { w.text=saved; w.baseline=saved; }
        [w changed]; completion(!e);
    }];
}
- (void)markRead {
    if (self.markingRead || !self.delivery.count || NMString(self.delivery[@"readAt"]).length) return;
    self.markingRead=YES; self.readError=nil; [self changed];
    __weak typeof(self) w=self;
    [self.repository markWelcomeRead:NMInteger(self.delivery[@"id"]) completion:^(NSError *e) {
        w.markingRead=NO; w.readError=e;
        if (!e) { NSMutableDictionary *d=w.delivery.mutableCopy; d[@"readAt"]=@"read"; w.delivery=d; }
        [w changed];
    }];
}
@end
