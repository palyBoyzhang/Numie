#import "NMAccountSecurityViewModel.h"
#import "NMAppStore.h"
@interface NMAccountSecurityViewModel ()
@property(nonatomic, copy, readwrite) NSString *mode, *email, *challengeID;
@property(nonatomic, strong, readwrite) NSMutableDictionary *values;
@property(nonatomic, readwrite) BOOL working, loading, ready, verified, hasPassword, emailCodeAvailable, completed;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic, strong, readwrite) NSDate *resendAt;
@property(nonatomic, strong) NMAccountSecurityRepository *repository;
@end
@implementation NMAccountSecurityViewModel
- (instancetype)initWithMode:(NSString *)mode {
    if ((self = [super init])) {
        _mode = [@[ @"overview", @"reset", @"verify", @"change", @"delete" ] containsObject:mode] ? mode : @"overview";
        _ready=[_mode isEqual:@"reset"];
        _repository = NMAccountSecurityRepository.new;
        _values = NSMutableDictionary.new;
        _email = NMString(NMAppStore.shared.snapshot[@"email"]);
        _hasPassword = [NMAppStore.shared.snapshot[@"hasPassword"] boolValue];
        _verified = [NMAppStore.shared.snapshot[@"emailVerified"] boolValue];
        _challengeID = @"";
    }
    return self;
}
- (void)changed {
    if (self.onChange)
        self.onChange();
}
- (void)refresh {
    if ([self.mode isEqual:@"reset"] || self.loading || self.working)
        return;
    self.loading = YES;
    __weak typeof(self) w = self;
    [self.repository status:^(NSDictionary *r, NSError *e) {
        w.loading = NO;
        w.error = e;
        if (!e) {
            w.ready=YES;
            w.email = NMString(r[@"email"]);
            w.verified = [r[@"emailVerified"] boolValue];
            w.hasPassword = [r[@"hasPassword"] boolValue];
            w.emailCodeAvailable=[r[@"emailCodeAvailable"]boolValue];
        }
        [w changed];
    }];
}
- (void)change:(NSString *)key value:(NSString *)v {
    self.values[key] = v ?: @"";
    self.error = nil;
    [self changed];
}
- (BOOL)dirty {
    if (self.completed)
        return NO;
    for (NSString *v in self.values.allValues)
        if (v.length)
            return YES;
    return NO;
}
- (BOOL)valid {
    if (!self.ready || self.working || self.loading || self.completed)
        return NO;
    BOOL reset = [self.mode isEqual:@"reset"], change = [self.mode isEqual:@"change"],
         deletion = [self.mode isEqual:@"delete"];
    if (reset || change) {
        NSString *p = self.values[@"newPassword"] ?: @"";
        if (p.length < 8 || p.length > 128 || ![p isEqual:self.values[@"confirmPassword"]])
            return NO;
    }
    if (change)
        return [self.values[@"currentPassword"] length] > 0;
    if (deletion && !self.challengeID.length)
        return self.hasPassword && [self.values[@"currentPassword"] length] > 0;
    NSString *code = self.values[@"code"] ?: @"";
    return self.challengeID.length > 0 && code.length == 6 &&
           [code rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location == NSNotFound;
}
- (void)requestCode {
    if (self.working || self.loading || [self.resendAt timeIntervalSinceNow] > 0)
        return;
    NSString *email = [self.mode isEqual:@"reset"] ? self.values[@"email"] : self.email;
    if (!email.length)
        return;
    self.working = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository requestCode:self.mode
                           email:email
                      completion:^(NSDictionary *r, NSError *e) {
                          w.working = NO;
                          w.error = e;
                          if (!e) {
                              w.challengeID = NMString(r[@"challengeId"]);
                              w.resendAt = [NSDate dateWithTimeIntervalSinceNow:NMInteger(r[@"retryAfter"])];
                          }
                          [w changed];
                      }];
}
- (void)submit:(void (^)(BOOL))completion {
    if (!self.valid)
        return;
    self.working = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) w = self;
    NMAccountSecurityResponse done = ^(NSDictionary *r, NSError *e) {
        w.working = NO;
        w.error = e;
        w.completed = !e;
        if (!e) {
            [w.values removeAllObjects];
        }
        [w changed];
        completion(!e);
    };
    if ([self.mode isEqual:@"change"])
        [self.repository changePassword:@{
            @"currentPassword" : self.values[@"currentPassword"] ?: @"",
            @"newPassword" : self.values[@"newPassword"] ?: @""
        }
                             completion:done];
    else if ([self.mode isEqual:@"delete"]) {
        NSMutableDictionary *v = [@{@"confirmation" : @"DELETE"} mutableCopy];
        if (self.challengeID.length) {
            v[@"challengeId"] = self.challengeID;
            v[@"code"] = self.values[@"code"] ?: @"";
        } else
            v[@"currentPassword"] = self.values[@"currentPassword"] ?: @"";
        [self.repository deleteAccount:v completion:done];
    } else {
        NSMutableDictionary *v =
            [@{@"challengeId" : self.challengeID, @"code" : self.values[@"code"] ?: @""} mutableCopy];
        if ([self.mode isEqual:@"reset"])
            v[@"password"] = self.values[@"newPassword"] ?: @"";
        [self.repository confirmCode:self.mode values:v completion:done];
    }
}
@end
