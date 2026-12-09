#import "NMModels.h"
NS_ASSUME_NONNULL_BEGIN
@interface NMPerson : NMProfile
@property(nonatomic) NSInteger identifier, rsvpCount;
@property(nonatomic) BOOL allowFriendRequests, groupsPublic, interestsPublic;
@property(nonatomic, copy) NSString *relationship;
@property(nonatomic, copy) NSArray<NMGroup *> *groups;
@property(nonatomic, copy) NSArray<NMEvent *> *rsvps;
@property(nonatomic, readonly) NSString *imagePath;
@end
NS_ASSUME_NONNULL_END
