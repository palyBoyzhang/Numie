#import "NMLocalization.h"
#import "NMContentViewModels.h"
#import "NMAppStore.h"
NSString *NMContentPhotoPath(NSDictionary *p) {
    NSString *asset = NMString(p[@"assetPath"]), *url = NMString(p[@"url"]);
    if ([asset hasPrefix:@"numie/cover-"] && ![asset containsString:@".."])
        return asset;
    return [url hasPrefix:@"/media/"] ? url : @"";
}
@interface NMEventContentViewModel ()
@property(nonatomic, readwrite) NSArray *items;
@property(nonatomic, readwrite) BOOL loading, working, hasMore, photos;
@property(nonatomic, readwrite) NSInteger eventID;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic, strong) NMContentRepository *repository;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) BOOL lastLoadMore;
@property(nonatomic, copy) NSString *photoKey, *photoClientID;
@end
@implementation NMEventContentViewModel
- (instancetype)initWithEvent:(NSInteger)e photos:(BOOL)p {
    if ((self = [super init])) {
        _eventID = e;
        _photos = p;
        _items = @[];
        _repository = NMContentRepository.new;
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(eligibilityChanged:) name:NMAppStateDidChange object:nil];
    }
    return self;
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [_task cancel];
}
- (BOOL)canAddPhotos {
    if(self.error.code==401||self.error.code==403||self.error.code==404)return NO;
    NMSnapshot *snapshot=NMAppRepository.shared.current;
    for(NMEvent *event in snapshot.events)if(event.identifier==self.eventID)return NMCanAddEventPhotos(event,snapshot);
    return NO;
}
- (void)eligibilityChanged:(NSNotification *)notification {
    for(NSString *key in @[@"authenticated",@"userId",@"events",@"going"])
        if(notification.userInfo[key]){[self changed];return;}
}
- (void)changed {
    if (self.onChange)
        self.onChange();
}
- (void)cancel {
    ++self.generation;
    [self.task cancel];
    self.loading = NO;
}
- (void)refresh {
    if (self.working)
        return;
    [self cancel];
    [self load:NO];
}
- (void)more {
    if (self.hasMore && !self.loading && !self.working)
        [self load:YES];
}
- (void)retry { if (!self.loading && !self.working) [self load:self.lastLoadMore]; }
- (void)load:(BOOL)more {
    self.lastLoadMore = more;
    if (self.loading)
        return;
    self.loading = YES;
    self.error = nil;
    [self changed];
    NSUInteger g = ++self.generation;
    __weak typeof(self) w = self;
    self.task = [self.repository content:self.eventID
                                  before:more ? [self.items.lastObject[@"id"] description] : nil
                                  photos:self.photos
                              completion:^(NSDictionary *r, NSError *e) {
                                  if (g != w.generation)
                                      return;
                                  w.loading = NO;
                                  w.error = e;
                                  if (!e) {
                                      NSArray *incoming = NMArray(r[w.photos ? @"photos" : @"comments"]);
                                      w.items = more ? [w.items arrayByAddingObjectsFromArray:incoming] : incoming;
                                      w.hasMore = [r[w.photos ? @"hasMorePhotos" : @"hasMoreComments"] boolValue];
                                  }
                                  [w changed];
                              }];
}
- (void)remove:(NSInteger)i {
    if (self.working)
        return;
    self.working = YES;
    self.error = nil;
    [self changed];
    __weak typeof(self) w = self;
    [self.repository remove:i
                      photo:self.photos
                 completion:^(NSDictionary *r, NSError *e) {
                     w.working = NO;
                     w.error = e;
                     if (!e)
                         [w refresh];
                     else
                         [w changed];
                 }];
}
- (void)postPhoto:(NSString *)url caption:(NSString *)caption completion:(void (^)(BOOL))c {
    if(!self.canAddPhotos){self.error=[NSError errorWithDomain:@"Numie.Content" code:403 userInfo:@{NSLocalizedDescriptionKey:NML(@"Photo uploads are not available for this event.")}];[self changed];c(NO);return;}
    if (self.working)
        return;
    self.working = YES;
    [self cancel];
    self.error = nil;
    NSString *key = [url stringByAppendingString:caption];
    if (![self.photoKey isEqual:key]) {
        self.photoKey = key;
        self.photoClientID = NSUUID.UUID.UUIDString;
    }
    [self changed];
    __weak typeof(self) w = self;
    [self.repository photo:self.eventID
                       url:url
                   caption:caption
                  clientID:self.photoClientID
                completion:^(NSDictionary *r, NSError *e) {
                    w.working = NO;
                    w.error = e;
                    if (!e) {
                        w.photoKey = nil;
                        [w refresh];
                    } else
                        [w changed];
                    c(!e);
                }];
}
@end
@interface NMContentComposerViewModel ()
@property(nonatomic, copy, readwrite) NSString *mode, *target;
@property(nonatomic, readwrite) NSInteger identifier;
@property(nonatomic, readwrite) BOOL working, completed;
@property(nonatomic, strong, readwrite) NSError *error;
@property(nonatomic, copy) NSString *requestKey, *clientID;
@end
@implementation NMContentComposerViewModel
- (instancetype)initWithMode:(NSString *)m target:(NSString *)t identifier:(NSInteger)i {
    if ((self = [super init])) {
        _mode = m;
        _target = t;
        _identifier = i;
        _text = @"";
        _reason = @"spam";
    }
    return self;
}
- (BOOL)valid {
    return !self.working && !self.completed && self.text.length <= 2000 &&
           ([self.mode isEqual:@"report"] ||
            [self.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length > 0);
}
- (void)submit:(void (^)(BOOL))c {
    if (!self.valid)
        return;
    self.working = YES;
    self.error = nil;
    NSString *key = [NSString stringWithFormat:@"%@:%@", self.reason, self.text];
    if (![key isEqual:self.requestKey]) {
        self.requestKey = key;
        self.clientID = NSUUID.UUID.UUIDString;
    }
    if (self.onChange)
        self.onChange();
    __weak typeof(self) w = self;
    NMContentResponse done = ^(NSDictionary *r, NSError *e) {
        w.working = NO;
        w.error = e;
        w.completed = !e;
        if (w.onChange)
            w.onChange();
        c(!e);
    };
    NMContentRepository *r = NMContentRepository.new;
    if ([self.mode isEqual:@"comment"])
        [r comment:self.identifier text:self.text clientID:self.clientID completion:done];
    else if ([self.mode isEqual:@"feedback"])
        [r feedback:self.text clientID:self.clientID completion:done];
    else
        [r report:self.target
            identifier:self.identifier
                reason:self.reason
                  text:self.text
              clientID:self.clientID
            completion:done];
}
@end
