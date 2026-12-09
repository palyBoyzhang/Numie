#import "NMPerson.h"
#import "NMImageView.h"
@implementation NMPerson
- (instancetype)initWithJSON:(NSDictionary *)json {
    if ((self = [super initWithJSON:json])) {
        _identifier = NMInteger(json[@"id"]);
        _relationship = NMString(json[@"relationship"]);
        _allowFriendRequests = ![json[@"allowFriendRequests"] isEqual:@NO];
        _groupsPublic = [json[@"groupsPublic"] boolValue];
        _interestsPublic = ![json[@"interestsPublic"] isEqual:@NO];
        _rsvpCount = NMInteger(json[@"rsvpCount"]);
        NSMutableArray *groups = NSMutableArray.new, *events = NSMutableArray.new;
        for (NSDictionary *g in NMArray(json[@"groups"]))
            [groups addObject:[[NMGroup alloc] initWithJSON:g]];
        for (NSDictionary *e in NMArray(json[@"rsvps"]))
            [events addObject:[[NMEvent alloc] initWithJSON:e]];
        _groups = groups;
        _rsvps = events;
    }
    return self;
}
- (NSString *)imagePath {
    return NMProfilePath(self.avatar, self.avatarPreset);
}
@end
