#import "NMAppStore.h"
#import "NMAPIClient.h"
NSNotificationName const NMAppStateDidChange = @"Numie.StateChanged";
@interface NMAppStore ()
@property(nonatomic, copy) NSString *identity;
@property(nonatomic, strong) NSMutableDictionary *values;
@property(nonatomic, readwrite) NSUInteger version;
@property(nonatomic, strong) NSMutableDictionary<NSString *, NSNumber *> *fieldVersions;
@end
@implementation NMAppStore
+ (instancetype)shared {
    static NMAppStore *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        s = self.new;
    });
    return s;
}
- (void)synchronizeSession {
    NSString *identity = [NMAPIClient token] ?: @"";
    if (!self.values || ![identity isEqual:self.identity]) {
        self.identity = identity;
        self.values = NSMutableDictionary.new;
        self.fieldVersions = NSMutableDictionary.new;
        self.version++;
    }
}
- (NSDictionary *)snapshot {
    [self synchronizeSession];
    return self.values.copy;
}
- (void)acceptPatch:(NSDictionary *)patch {
    NSAssert(NSThread.isMainThread, @"State updates must run on the main thread");
    [self synchronizeSession];
    if (patch[@"userId"] && self.values[@"userId"] && ![patch[@"userId"] isEqual:self.values[@"userId"]]) {
        [self.values removeAllObjects];
        [self.fieldVersions removeAllObjects];
    }
    NSMutableDictionary *changed = NSMutableDictionary.new;
    for (NSString *key in patch)
        if (![self.values[key] isEqual:patch[key]])
            changed[key] = patch[key];
    if (!changed.count)
        return;
    [self.values addEntriesFromDictionary:changed];
    self.version++;
    for (NSString *key in changed)
        self.fieldVersions[key] = @(self.version);
    [NSNotificationCenter.defaultCenter postNotificationName:NMAppStateDidChange object:self userInfo:changed];
}
- (void)acceptServerSnapshot:(NSDictionary *)snapshot requestedAtVersion:(NSUInteger)version {
    [self synchronizeSession];
    NSMutableDictionary *patch = NSMutableDictionary.new;
    for (NSString *key in snapshot)
        if (self.fieldVersions[key].unsignedIntegerValue <= version)
            patch[key] = snapshot[key];
    [self acceptPatch:patch];
}
- (void)reset {
    self.identity = nil;
    self.values = nil;
    self.version++;
    [NSNotificationCenter.defaultCenter postNotificationName:NMAppStateDidChange object:self userInfo:@{}];
}
- (BOOL)adoptCredentialAfterAccountUpdateFrom:(NSString *)oldIdentity {
    NSString *current = [NMAPIClient token];
    if (!oldIdentity.length || !current.length || ![self.identity isEqual:oldIdentity])
        return NO;
    self.identity = current;
    return YES;
}
@end
