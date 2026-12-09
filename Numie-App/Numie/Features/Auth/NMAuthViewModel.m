#import "NMDateSheet.h"
#import "NMAuthViewModel.h"
BOOL NMValidEmail(NSString *email) {
    NSString *value = [email stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return value.length <= 254 && [[NSPredicate predicateWithFormat:@"SELF MATCHES %@", @"[^\\s@]+@[^\\s@]+\\.[^\\s@]+"]
                                      evaluateWithObject:value];
}
@interface NMAuthViewModel ()
@property(nonatomic, strong) id<NMAccountRepositoryProtocol> repository;
@property(nonatomic, readwrite) BOOL working;
@property(nonatomic, strong, readwrite) NSError *error;
@end
@implementation NMAuthViewModel
- (instancetype)initWithRepository:(id<NMAccountRepositoryProtocol>)repository {
    if ((self = [super init])) {
        _repository = repository;
        _email = @"";
        _password = @"";
        _name = @"";
        _birthdate = @"";
        _gender = @"";
        _city = @"";
        _interests = NSMutableArray.new;
    }
    return self;
}
- (void)inputDidChange {
    self.error = nil;
    if (self.onChange)
        self.onChange();
}
- (BOOL)validLogin {
    return NMValidEmail(self.email) && self.password.length >= 8 && self.password.length <= 128;
}
- (BOOL)validStep:(NSInteger)step {
    switch (step) {
    case 0:
        return [self.name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length > 0 &&
               self.name.length <= 80;
    case 1:
        return NMAdultBirthdateValid(self.birthdate);
    case 2:
        return [@[@"Woman",@"Man",@"Non-binary",@"Prefer not to say"]containsObject:self.gender];
    case 3:
        return [self.city stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length > 0 &&
               self.city.length <= 120;
    case 4:
        return self.interests.count > 0 && self.interests.count <= 20;
    default:
        return self.validLogin;
    }
}
- (void)completeProfile:(NMRepositoryCompletion)completion {
    if (self.working) return;
    for (NSInteger step=0;step<5;step++) if (![self validStep:step]) return;
    self.working=YES;self.error=nil;if(self.onChange)self.onChange();
    __weak typeof(self) w=self;
    [self.repository completeProfile:@{@"name":self.name,@"birthdate":self.birthdate,@"gender":self.gender,@"city":self.city,@"interests":self.interests.copy} completion:^(NSError *e){
        w.working=NO;w.error=e;if(w.onChange)w.onChange();completion(e);
    }];
}
- (void)submitRegistration:(BOOL)registration completion:(NMRepositoryCompletion)completion {
    if (self.working)
        return;
    self.working = YES;
    self.error = nil;
    if (self.onChange)
        self.onChange();
    NSDictionary *profile = registration ? @{
        @"name" : self.name,
        @"city" : self.city,
        @"bio" : @"",
        @"birthdate" : self.birthdate,
        @"gender" : self.gender,
        @"interests" : self.interests.copy
    }
                                         : nil;
    __weak typeof(self) weakSelf = self;
    [self.repository authenticateEmail:self.email
                              password:self.password
                               profile:profile
                            completion:^(NSError *error) {
                                weakSelf.working = NO;
                                weakSelf.error = error;
                                if (weakSelf.onChange)
                                    weakSelf.onChange();
                                completion(error);
                            }];
}
@end
