#import "NMAppRepository.h"
NS_ASSUME_NONNULL_BEGIN
typedef void (^NMCommunityResponse)(NSDictionary *_Nullable result, NSError *_Nullable error);
typedef NS_ENUM(NSUInteger, NMCommunityResourceKind) {
    NMCommunityCalendar,
    NMCommunityEventContent,
    NMCommunityTicket,
    NMCommunityAttendees,
    NMCommunityMembers
};
@protocol NMCommunityRepositoryProtocol <NSObject>
- (NSURLSessionDataTask *_Nullable)resource:(NMCommunityResourceKind)kind
                                 identifier:(NSInteger)identifier
                                 completion:(NMCommunityResponse)completion;
- (void)saveEntity:(BOOL)group
        identifier:(NSInteger)identifier
            values:(NSDictionary *)values
        completion:(NMCommunityResponse)completion;
- (void)saveDraft:(NSDictionary *_Nullable)draft completion:(NMCommunityResponse)completion;
- (void)registration:(NSInteger)identifier
              guests:(NSInteger)guests
              cancel:(BOOL)cancel
          completion:(NMCommunityResponse)completion;
- (void)membership:(NSInteger)identifier joined:(BOOL)joined completion:(NMCommunityResponse)completion;
- (void)cancelEvent:(NSInteger)identifier completion:(NMCommunityResponse)completion;
@end
@interface NMCommunityRepository : NSObject <NMCommunityRepositoryProtocol>
+ (instancetype)shared;
- (NSURLSessionDataTask *_Nullable)members:(NSInteger)identifier page:(NSInteger)page completion:(NMCommunityResponse)completion;
- (NSURLSessionDataTask *_Nullable)calendarPlans:(NMCommunityResponse)completion;
@end
NS_ASSUME_NONNULL_END
