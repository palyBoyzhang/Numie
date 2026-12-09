#import "NMModels.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMConversation : NSObject
@property(nonatomic) NSInteger identifier, unreadCount, avatarPreset;
@property(nonatomic, copy) NSString *name, *avatar, *text, *createdAt;
@property(nonatomic) BOOL unread, archived;
- (instancetype)initWithJSON:(NSDictionary *)json;
@end
@interface NMChatMessage : NSObject
@property(nonatomic, copy) NSString *identifier, *text, *createdAt, *readAt;
@property(nonatomic) BOOL incoming;
- (instancetype)initWithJSON:(NSDictionary *)json;
@end
@interface NMLiveRoom : NSObject
@property(nonatomic) NSInteger identifier, hostID, cover, avatarPreset;
@property(nonatomic, copy) NSString *title, *name, *category, *city, *avatar, *status, *coverPath, *coverURL;
- (instancetype)initWithJSON:(NSDictionary *)json;
@end
NS_ASSUME_NONNULL_END
