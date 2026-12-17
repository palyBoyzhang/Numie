#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
NSString *NMString(id _Nullable value);
NSInteger NMInteger(id _Nullable value);
NSArray *NMArray(id _Nullable value);
NSDictionary *NMDictionary(id _Nullable value);
NSDate *_Nullable NMISODate(id _Nullable value);
@interface NMProfile : NSObject
@property(nonatomic, copy) NSString *name, *city, *bio, *avatar, *birthdate, *gender;
@property(nonatomic) NSInteger avatarPreset;
@property(nonatomic, copy) NSArray<NSString *> *interests, *looking, *lifeStages;
- (instancetype)initWithJSON:(NSDictionary *)json;
@end
@interface NMEvent : NSObject
@property(nonatomic,copy) NSArray<NSDictionary *> *attendeePreviews;
@property(nonatomic) NSInteger identifier, cover, count, favoriteCount, hostID;
@property(nonatomic) BOOL hosted, privateGroup, contentLocked, discussionLocked, canManageAttendance;
@property(nonatomic) NSInteger groupID, capacity, waitlistCount;
@property(nonatomic, copy) NSString *eventDescription, *category, *timeZone;
@property(nonatomic, copy) NSString *title, *groupName, *dateText, *timeText, *location, *coverURL, *status;
@property(nonatomic, strong, nullable) NSDate *startAt, *endAt;
- (instancetype)initWithJSON:(NSDictionary *)json;
@end
@interface NMGroup : NSObject
@property(nonatomic,copy) NSDictionary *features;
@property(nonatomic) BOOL approval, pending, invitation, privateGroup, requirePhoto, contentLocked, canReview;
@property(nonatomic) NSInteger identifier, cover, members, ownerID;
@property(nonatomic, copy) NSString *name, *coverURL;
@property(nonatomic, copy) NSString *city, *groupDescription, *rules;
@property(nonatomic, copy) NSArray<NSString *> *topics;
- (instancetype)initWithJSON:(NSDictionary *)json;
@end
@interface NMNotice : NSObject
@property(nonatomic) NSInteger identifier;
@property(nonatomic, copy) NSString *title, *body, *route, *createdAt;
@property(nonatomic, copy) NSDictionary *parameters;
@property(nonatomic) BOOL read;
- (instancetype)initWithJSON:(NSDictionary *)json;
@end
@interface NMSnapshot : NSObject
@property(nonatomic, readonly) BOOL authenticated;
@property(nonatomic, readonly) NSInteger userID, unread;
@property(nonatomic, strong, readonly) NMProfile *profile;
@property(nonatomic, copy, readonly) NSArray<NMEvent *> *events;
@property(nonatomic, copy, readonly) NSArray<NMGroup *> *groups;
@property(nonatomic, copy, readonly) NSArray *joined, *saved;
@property(nonatomic, copy, readonly) NSDictionary *going, *waitlisted, *draft;
- (instancetype)initWithJSON:(NSDictionary *)json;
@end
BOOL NMCanAddEventPhotos(NMEvent *_Nullable event, NMSnapshot *_Nullable snapshot);
NS_ASSUME_NONNULL_END
