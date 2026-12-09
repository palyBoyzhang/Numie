#import "NMFormViewController.h"
@class NMEvent;
NS_ASSUME_NONNULL_BEGIN
@interface NMEventViewController : NMFormViewController
- (instancetype)initWithID:(NSInteger)identifier;
@end
@interface NMGroupViewController : NMFormViewController
- (BOOL)showsGroup:(NSInteger)identifier;
- (instancetype)initWithID:(NSInteger)identifier name:(NSString *)name;
@end
@interface NMEventStartViewController : NMFormViewController
- (instancetype)initWithGroupName:(NSString *)name;
@end
@interface NMCommunityEditorViewController : NMFormViewController
- (instancetype)initWithGroup:(BOOL)group identifier:(NSInteger)identifier name:(NSString *)name;
- (void)prepareCreationMode:(NSString *)mode source:(nullable NMEvent *)event;
@end
@interface NMEventRegistrationViewController : NMFormViewController
- (instancetype)initWithID:(NSInteger)identifier;
@end
@interface NMRegisteredViewController : NMFormViewController
- (instancetype)initWithID:(NSInteger)identifier;
@end
@interface NMTicketViewController : NMFormViewController
- (instancetype)initWithID:(NSInteger)identifier;
@end
@interface NMCommunityPeopleViewController : NMFormViewController
- (instancetype)initWithID:(NSInteger)identifier group:(BOOL)group;
@end

NS_ASSUME_NONNULL_END
