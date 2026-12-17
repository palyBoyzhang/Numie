#import "NMAppRepository.h"
#import "NMPerson.h"
NS_ASSUME_NONNULL_BEGIN
@protocol NMSocialRepositoryProtocol <NSObject>
- (NSURLSessionDataTask *_Nullable)discover:(NSDictionary *)filters
                                 completion:(void (^)(NSArray<NMPerson *> *, NSError *_Nullable))completion;
- (NSURLSessionDataTask *_Nullable)connections:(void (^)(NSArray<NMPerson *> *, NSError *_Nullable))completion;
- (NSURLSessionDataTask *_Nullable)profile:(NSInteger)identifier
                                completion:(void (^)(NMPerson *_Nullable, NSError *_Nullable))completion;
- (void)changeFriend:(NSInteger)identifier method:(NSString *)method completion:(NMRepositoryCompletion)completion;
- (void)block:(NSInteger)identifier completion:(NMRepositoryCompletion)completion;
@end
@interface NMSocialRepository : NSObject <NMSocialRepositoryProtocol>
- (NSURLSessionDataTask *_Nullable)blockedPeople:(BOOL)hostsOnly before:(NSString *)cursor completion:(void (^)(NSDictionary *,NSError *_Nullable))completion;
- (void)unblock:(NSInteger)identifier completion:(NMRepositoryCompletion)completion;
@end
NS_ASSUME_NONNULL_END
