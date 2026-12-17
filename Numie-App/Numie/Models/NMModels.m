#import "NMModels.h"
NSInteger NMInteger(id v) { return [v respondsToSelector:@selector(integerValue)] ? [v integerValue] : 0; }
NSString *NMString(id v) { return [v isKindOfClass:NSString.class] ? v : @""; }
NSArray *NMArray(id v) { return [v isKindOfClass:NSArray.class] ? v : @[]; }
NSDictionary *NMDictionary(id v) { return [v isKindOfClass:NSDictionary.class] ? v : @{}; }
NSDate *NMISODate(id v) {
    if (!NMString(v).length)
        return nil;
    static NSISO8601DateFormatter *fraction, *plain;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        fraction = NSISO8601DateFormatter.new;
        fraction.formatOptions = NSISO8601DateFormatWithInternetDateTime | NSISO8601DateFormatWithFractionalSeconds;
        plain = NSISO8601DateFormatter.new;
    });
    return [fraction dateFromString:v] ?: [plain dateFromString:v];
}
@implementation NMProfile
- (instancetype)initWithJSON:(NSDictionary *)j {
    if ((self = [super init])) {
        _name = NMString(j[@"name"]);
        _city = NMString(j[@"city"]);
        _bio = NMString(j[@"bio"]);
        _avatar = NMString(j[@"avatar"]);
        _birthdate = NMString(j[@"birthdate"]);
        _gender = NMString(j[@"gender"]);
        _lifeStages = NMArray(j[@"lifeStages"]);
        _avatarPreset = NMInteger(j[@"avatarPreset"]);
        _interests = NMArray(j[@"interests"]);
        _looking = NMArray(j[@"looking"]);
    }
    return self;
}
@end
@implementation NMEvent
- (instancetype)initWithJSON:(NSDictionary *)j {
    if ((self = [super init])) {
        _attendeePreviews = NMArray(j[@"attendeePreviews"]);
        _privateGroup = [j[@"privateGroup"] boolValue];
        _contentLocked = [j[@"contentLocked"] boolValue];
        _discussionLocked = [j[@"discussionLocked"] boolValue];
        _canManageAttendance = [j[@"canManageAttendance"] boolValue] || [j[@"hosted"] boolValue];
        _identifier = NMInteger(j[@"id"]);
        _cover = NMInteger(j[@"cover"]);
        _count = NMInteger(j[@"count"]);
        _favoriteCount = NMInteger(j[@"favoriteCount"]);
        _hostID = NMInteger(j[@"hostId"]);
        _hosted = (NMInteger(j[@"hosted"]) != 0);
        _groupID = NMInteger(j[@"groupId"]);
        _capacity = NMInteger(j[@"capacity"]);
        _waitlistCount = NMInteger(j[@"waitlistCount"]);
        _eventDescription = NMString(j[@"description"]);
        _category = NMString(j[@"category"]);
        _timeZone = NMString(j[@"timeZone"]);
        _title = NMString(j[@"title"]);
        _groupName = NMString(j[@"group"]);
        _dateText = NMString(j[@"date"]);
        _timeText = NMString(j[@"time"]);
        _location = NMString(j[@"location"]);
        _coverURL = NMString(j[@"coverURL"]);
        _status = NMString(j[@"status"]);
        _startAt = NMISODate(j[@"startAt"]);
        _endAt = NMISODate(j[@"endAt"]);
    }
    return self;
}
@end
@implementation NMGroup
- (instancetype)initWithJSON:(NSDictionary *)j {
    if ((self = [super init])) {
        NSMutableDictionary *features=[@{@"messageBoard":@YES,@"photoAlbums":@YES,@"mailingList":@YES,@"memberIntroductions":@YES} mutableCopy];[features addEntriesFromDictionary:NMDictionary(j[@"features"])];_features=features.copy;
        _privateGroup = [j[@"private"] boolValue];
        _requirePhoto = [j[@"requirePhoto"] boolValue];
        _contentLocked = [j[@"contentLocked"] boolValue];
        _canReview = [j[@"canReview"] boolValue];
        _approval = [j[@"approval"] boolValue];
        _pending = [j[@"pending"] boolValue];
        _invitation = [j[@"invitation"] boolValue];
        _identifier = NMInteger(j[@"id"]);
        _cover = NMInteger(j[@"cover"]);
        _members = NMInteger(j[@"members"]);
        _city = NMString(j[@"city"]);
        _groupDescription = NMString(j[@"description"]);
        _rules = NMString(j[@"rules"]);
        _topics = NMArray(j[@"topics"]);
        _ownerID = NMInteger(j[@"ownerId"] ?: j[@"owner_id"]);
        _name = NMString(j[@"name"]);
        _coverURL = NMString(j[@"coverURL"]);
    }
    return self;
}
@end
@implementation NMNotice
- (instancetype)initWithJSON:(NSDictionary *)j {
    if ((self = [super init])) {
        _identifier = NMInteger(j[@"id"]);
        _title = NMString(j[@"title"]);
        _body = NMString(j[@"body"]);
        _route = NMString(j[@"route"]);
        _parameters = NMDictionary(j[@"params"]);
        _createdAt = NMString(j[@"createdAt"]);
        _read = NMString(j[@"readAt"]).length > 0;
    }
    return self;
}
@end
@implementation NMSnapshot
- (instancetype)initWithJSON:(NSDictionary *)j {
    if ((self = [super init])) {
        _authenticated = (NMInteger(j[@"authenticated"]) != 0);
        _userID = j[@"userId"] == NSNull.null ? 0 : NMInteger(j[@"userId"]);
        _unread = NMInteger(j[@"notificationUnread"]);
        _profile = [[NMProfile alloc] initWithJSON:NMDictionary(j[@"profile"])];
        NSMutableArray *e = NSMutableArray.new, *g = NSMutableArray.new;
        for (NSDictionary *v in NMArray(j[@"events"]))
            [e addObject:[[NMEvent alloc] initWithJSON:v]];
        for (NSDictionary *v in NMArray(j[@"groups"]))
            [g addObject:[[NMGroup alloc] initWithJSON:v]];
        _events = e.copy;
        _groups = g.copy;
        _joined = NMArray(j[@"joined"]);
        _saved = NMArray(j[@"saved"]);
        _going = NMDictionary(j[@"going"]);
        _waitlisted = NMDictionary(j[@"waitlisted"]);
        _draft = NMDictionary(j[@"draft"]);
    }
    return self;
}
@end

BOOL NMCanAddEventPhotos(NMEvent *event,NMSnapshot *snapshot) {
    if(!event||event.identifier<1||!snapshot.authenticated||snapshot.userID<1||event.contentLocked||event.discussionLocked||[event.status isEqual:@"cancelled"])return NO;
    BOOL registered=[snapshot.going[@(event.identifier).stringValue] isKindOfClass:NSNumber.class];
    return event.hostID==snapshot.userID||registered;
}
