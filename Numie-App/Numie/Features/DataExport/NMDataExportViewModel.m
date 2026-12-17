#import "NMLocalization.h"
#import "NMDataExportViewModel.h"
@interface NMDataExportViewModel ()
@property(nonatomic, strong) NMDataExportRepository *repository;
@property(nonatomic, strong) NMAccountSecurityRepository *security;
@property(nonatomic, strong, readwrite) NSArray *jobs;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic, readwrite) BOOL working, hasPassword, emailCodeAvailable, ready;
@property(nonatomic,copy,readwrite) NSString *email;
@property(nonatomic, copy) NSString *challenge, *clientID;
@property(nonatomic, strong) NSMutableDictionary *grants;
@property(nonatomic,strong) NSMutableDictionary *grantDates;
@end
@implementation NMDataExportViewModel
- (instancetype)init {
    if ((self = [super init])) {
        _repository = NMDataExportRepository.new;
        _security = NMAccountSecurityRepository.new;
        _jobs = @[];
        _grants = NSMutableDictionary.new;_grantDates=NSMutableDictionary.new;
        _clientID = NSUUID.UUID.UUIDString;
    }
    return self;
}
- (void)changed {
    if (self.onChange)
        self.onChange();
}
- (void)refresh {
    if (self.working)
        return;
    self.working = YES;
    [self changed];
    __weak typeof(self) w = self;
    [self.security status:^(NSDictionary *status,NSError *error){
        if(error){w.working=NO;w.error=error;[w changed];return;}
        w.ready=YES;w.emailCodeAvailable=[status[@"emailCodeAvailable"]boolValue];w.hasPassword=[status[@"hasPassword"]boolValue];w.email=status[@"email"]?:@"";
        [w.repository list:^(NSDictionary *r, NSError *e) {
        w.working = NO;
        w.error = e;
        if (!e)
            w.jobs = r[@"exports"] ?: @[];
        [w changed];
        }];
    }];
}
- (void)requestCode {
    if (self.working)
        return;
    self.working = YES;
    [self changed];
    __weak typeof(self) w = self;
    [self.security requestCode:@"export"
                         email:@""
                    completion:^(NSDictionary *r, NSError *e) {
                        w.working = NO;
                        w.error = e;
                        if (!e) {
                            w.challenge = r[@"challengeId"];
                        }
                        [w changed];
                    }];
}
- (BOOL)canVerifyWithPassword:(NSString *)password code:(NSString *)code {
 if(!self.ready||self.working)return NO;
 if(code.length&&self.challenge.length)
  return self.emailCodeAvailable&&code.length==6&&[code rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location==NSNotFound;
 return self.hasPassword&&password.length>0;
}
- (void)invalidProof {
 self.error=[NSError errorWithDomain:@"Numie.Export" code:422 userInfo:@{NSLocalizedDescriptionKey:NML(@"Enter your current password or request and enter a six-digit verification code.")}];[self changed];
}
- (NSDictionary *)proof:(NSString *)password code:(NSString *)code {
    return code.length && self.challenge.length ? @{@"challengeId" : self.challenge, @"code" : code}
                                                : @{@"currentPassword" : password ?: @""};
}
- (BOOL)hasGrant:(NSString *)identifier {
 if([self.grantDates[identifier] timeIntervalSinceNow]<-840){[self.grants removeObjectForKey:identifier];[self.grantDates removeObjectForKey:identifier];}
 return self.grants[identifier]!=nil;
}
- (void)createWithPassword:(NSString *)password code:(NSString *)code completion:(void (^)(BOOL))completion {if(self.working)return;if(![self canVerifyWithPassword:password code:code]){[self invalidProof];completion(NO);return;}[self createWithValues:[self proof:password code:code] completion:completion];}
- (void)createWithValues:(NSDictionary *)values completion:(void (^)(BOOL))completion {
    if (self.working)
        return;
    self.working = YES;
    [self changed];
    NSMutableDictionary *v = [values mutableCopy];
    v[@"clientId"] = self.clientID;
    __weak typeof(self) w = self;
    [self.repository create:v
                 completion:^(NSDictionary *r, NSError *e) {
                     w.working = NO;
                     w.error = e;
                     if (!e) {
                         if (r[@"accessToken"]){
                             w.grants[r[@"job"][@"id"]] = r[@"accessToken"];w.grantDates[r[@"job"][@"id"]]=NSDate.date;}
                         w.clientID = NSUUID.UUID.UUIDString;
                         w.challenge = nil;
                     }
                     [w changed];
                     completion(!e);
                     if (!e)
                         [w refresh];
                 }];
}
- (void)authorize:(NSString *)identifier
         password:(NSString *)password
             code:(NSString *)code
       completion:(void (^)(NSString *))completion {
    if(self.working)return;
    if(![self hasGrant:identifier]&&![self canVerifyWithPassword:password code:code]){[self invalidProof];completion(nil);return;}
    [self authorize:identifier values:[self proof:password code:code] completion:completion];
}
- (void)authorize:(NSString *)identifier values:(NSDictionary *)values completion:(void (^)(NSString *))completion {
    if (self.working)
        return;
    if ([self hasGrant:identifier]) {
        NSString *access = self.grants[identifier];
        [self.grants removeObjectForKey:identifier];
        completion(access);
        return;
    }
    self.working = YES;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository grant:identifier
                    values:values
                completion:^(NSDictionary *r, NSError *e) {
                    w.working = NO;
                    w.error = e;
                    if (!e) {
                        w.challenge = nil;
                    }
                    [w changed];
                    completion(e ? nil : r[@"accessToken"]);
                }];
}
- (void)revoke:(NSString *)identifier {
    if (self.working)
        return;
    self.working = YES;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository revoke:identifier
                 completion:^(NSDictionary *r, NSError *e) {
                     w.working = NO;
                     w.error = e;
                     [w.grants removeObjectForKey:identifier];
                     [w changed];
                     if (!e)
                         [w refresh];
                 }];
}
@end
