#import "NMGroupAccessRepository.h"
@interface NMGroupWelcomeViewModel : NSObject
@property(nonatomic, copy) void (^onChange)(void);
@property(nonatomic, readonly) NSInteger groupID;
@property(nonatomic, readonly) BOOL editing, loading, loaded, working, dirty, valid, markingRead;
@property(nonatomic, readonly) NSString *text, *groupName;
@property(nonatomic, readonly) NSDictionary *delivery;
@property(nonatomic, readonly) NSError *error, *readError;
- (instancetype)initWithGroup:(NSInteger)group notification:(NSInteger)notice editing:(BOOL)editing;
- (void)load;
- (void)changeText:(NSString *)text;
- (void)save:(void (^)(BOOL))completion;
- (void)markRead;
@end
