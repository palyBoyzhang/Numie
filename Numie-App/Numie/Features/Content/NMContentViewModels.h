#import "NMContentRepository.h"
@interface NMEventContentViewModel : NSObject
@property(nonatomic, copy) void (^onChange)(void);
@property(nonatomic, readonly) NSArray<NSDictionary *> *items;
@property(nonatomic, readonly) BOOL loading, working, hasMore, photos, canAddPhotos;
@property(nonatomic, readonly) NSInteger eventID;
@property(nonatomic, strong, readonly) NSError *error;
- (instancetype)initWithEvent:(NSInteger)event photos:(BOOL)photos;
- (void)refresh;
- (void)more;
- (void)retry;
- (void)cancel;
- (void)remove:(NSInteger)identifier;
- (void)postPhoto:(NSString *)url caption:(NSString *)caption completion:(void (^)(BOOL))completion;
@end
@interface NMContentComposerViewModel : NSObject
@property(nonatomic, copy) void (^onChange)(void);
@property(nonatomic, copy) NSString *text, *reason;
@property(nonatomic, readonly) NSString *mode, *target;
@property(nonatomic, readonly) NSInteger identifier;
@property(nonatomic, readonly) BOOL working, completed, valid;
@property(nonatomic, strong, readonly) NSError *error;
- (instancetype)initWithMode:(NSString *)mode target:(NSString *)target identifier:(NSInteger)identifier;
- (void)submit:(void (^)(BOOL))completion;
@end
NSString *NMContentPhotoPath(NSDictionary *photo);
