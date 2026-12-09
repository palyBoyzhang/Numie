#import "NMCommunicationModels.h"
@implementation NMConversation
- (instancetype)initWithJSON:(NSDictionary *)j {
    if ((self = [super init])) {
        _identifier = NMInteger(j[@"id"]);
        _unreadCount = NMInteger(j[@"unreadCount"]);
        _unread = [j[@"unread"] boolValue];
        _archived = [j[@"archived"] boolValue];
        _name = NMString(j[@"name"]);
        _avatar = NMString(j[@"avatar"]);
        _avatarPreset = NMInteger(j[@"avatarPreset"]);
        _text = NMString(j[@"text"]);
        _createdAt = NMString(j[@"createdAt"]);
    }
    return self;
}
@end
@implementation NMChatMessage
- (instancetype)initWithJSON:(NSDictionary *)j {
    if ((self = [super init])) {
        _identifier = [j[@"id"] description];
        _text = NMString(j[@"text"]);
        _createdAt = NMString(j[@"createdAt"]);
        _readAt = NMString(j[@"readAt"]);
        _incoming = [j[@"incoming"] boolValue];
    }
    return self;
}
@end
@implementation NMLiveRoom
- (instancetype)initWithJSON:(NSDictionary *)j {
    if ((self = [super init])) {
        _identifier = NMInteger(j[@"id"]);
        _hostID = NMInteger(j[@"hostId"]);
        _cover = NMInteger(j[@"cover"]);
        _avatarPreset = NMInteger(j[@"avatarPreset"]);
        _title = NMString(j[@"title"]);
        _name = NMString(j[@"name"]);
        _category = NMString(j[@"category"]);
        _status = NMString(j[@"status"]);
        _coverPath = NMString(j[@"coverPath"]);
        _coverURL = NMString(j[@"coverURL"]);
        _city = NMString(j[@"city"]);
        _avatar = NMString(j[@"avatar"]);
    }
    return self;
}
@end
