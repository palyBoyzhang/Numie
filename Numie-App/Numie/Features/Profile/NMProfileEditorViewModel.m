#import "NMDateSheet.h"
#import "NMProfileEditorViewModel.h"
#import "NMAppStore.h"
#import "NMAuthViewModel.h"
@interface NMProfileEditorViewModel ()
@property(nonatomic, copy, readwrite) NSString *field;
@property(nonatomic, strong, readwrite) NSMutableDictionary *account;
@property(nonatomic, strong) NSDictionary *baselineAccount;
@property(nonatomic, strong) id baselineValue;
@property(nonatomic, strong) id<NMAccountRepositoryProtocol> repository;
@property(nonatomic, readwrite) BOOL working, hasPassword;
@property(nonatomic, strong, readwrite) NSError *error;
@end
@implementation NMProfileEditorViewModel
- (instancetype)initWithField:(NSString *)field repository:(id<NMAccountRepositoryProtocol>)repository {
    if ((self = [super init])) {
        _field = field.copy;
        _repository = repository;
        NSDictionary *snapshot = NMAppStore.shared.snapshot, *profile = NMDictionary(snapshot[@"profile"]);
        _hasPassword = [snapshot[@"hasPassword"] boolValue];
        _account = [@{
            @"name" : NMString(profile[@"name"]),
            @"email" : NMString(snapshot[@"email"]),
            @"birthdate" : NMString(profile[@"birthdate"]),
            @"gender" : NMString(profile[@"gender"]),
            @"currentPassword" : @""
        } mutableCopy];
        _baselineAccount = _account.copy;
        _value = [@[ @"interests", @"looking", @"lifeStages" ] containsObject:field] ? [NMArray(profile[field]) copy]
                                                                                     : NMString(profile[field]);
        _baselineValue = [_value copy];
    }
    return self;
}
- (void)inputDidChange {
    self.error = nil;
    if (self.onChange)
        self.onChange();
}
- (BOOL)emailChanged {
    return ![[NMString(self.account[@"email"])
                 stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]
                 .lowercaseString isEqual:NMString(self.baselineAccount[@"email"]).lowercaseString];
}
- (BOOL)valid {
    if ([self.field isEqual:@"account"]) {
        NSString *name = NMString(self.account[@"name"]);
        return [name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length > 0 &&
               name.length <= 80 && NMAdultBirthdateValid(NMString(self.account[@"birthdate"])) &&
               (!self.emailChanged || (self.hasPassword && NMValidEmail(self.account[@"email"]) &&
                                       NMString(self.account[@"currentPassword"]).length > 0));
    }
    if ([self.value isKindOfClass:NSArray.class])
        return [self.value count] <= ([self.field isEqual:@"interests"] ? 20 : [self.field isEqual:@"looking"] ? 5 : 6);
    NSString *text = NMString(self.value);
    return text.length <= ([self.field isEqual:@"bio"] ? 2000 : 120) &&
           (![self.field isEqual:@"city"] ||
            [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length > 0);
}
- (BOOL)dirty {
    if (![self.field isEqual:@"account"])
        return ![self.value isEqual:self.baselineValue];
    for (NSString *key in @[ @"name", @"email", @"birthdate", @"gender" ])
        if (![self.account[key] isEqual:self.baselineAccount[key]])
            return YES;
    return NO;
}
- (void)save:(NMRepositoryCompletion)completion {
    if (!self.valid || self.working)
        return;
    self.working = YES;
    self.error = nil;
    if (self.onChange)
        self.onChange();
    __weak typeof(self) weakSelf = self;
    NMRepositoryCompletion done = ^(NSError *error) {
        weakSelf.working = NO;
        weakSelf.error = error;
        if (!error) {
            weakSelf.account[@"currentPassword"] = @"";
            weakSelf.baselineAccount = weakSelf.account.copy;
            weakSelf.baselineValue = [weakSelf.value copy];
        }
        if (weakSelf.onChange)
            weakSelf.onChange();
        completion(error);
    };
    if ([self.field isEqual:@"account"])
        [self.repository saveAccount:self.account.copy completion:done];
    else
        [self.repository saveField:self.field value:self.value completion:done];
}
@end
@interface NMProfileSettingsViewModel ()
@property(nonatomic, strong) id<NMAccountRepositoryProtocol> accountRepository;
@property(nonatomic,strong) NSMutableDictionary *pendingPreferences;
@end
@implementation NMProfileSettingsViewModel
- (instancetype)init {
    if ((self = [super initWithRepository:NMAppRepository.shared])) {
        _accountRepository = NMAccountRepository.new;
        _pendingPreferences=NSMutableDictionary.new;
    }
    return self;
}
- (BOOL)savingPreference {return self.pendingPreferences.count>0;}
- (BOOL)isSavingPreference:(NSString *)key {return self.pendingPreferences[key]!=nil;}
- (NSDictionary *)settings {NSMutableDictionary *settings=[NMDictionary(NMAppStore.shared.snapshot[@"settings"]) mutableCopy];[settings addEntriesFromDictionary:self.pendingPreferences];return settings;}
- (void)setPreference:(NSString *)key value:(BOOL)value completion:(NMRepositoryCompletion)completion {
 if([self isSavingPreference:key])return;self.pendingPreferences[key]=@(value);if(self.onChange)self.onChange();__weak typeof(self) w=self;
 [self.accountRepository saveSettings:@{key:@(value)} completion:^(NSError *error){[w.pendingPreferences removeObjectForKey:key];if(w.onChange)w.onChange();completion(error);}];
}
@end
