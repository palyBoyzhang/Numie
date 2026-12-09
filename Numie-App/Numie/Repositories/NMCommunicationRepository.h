#import "NMAccountRepository.h"
#import "NMCommunicationModels.h"
NS_ASSUME_NONNULL_BEGIN
typedef void (^NMCommunicationResponse)(NSDictionary *_Nullable, NSError *_Nullable);
@protocol NMCommunicationRepositoryProtocol <NSObject>
- (void)setArchived:(BOOL)archived person:(NSInteger)person completion:(NMCommunicationResponse)completion;
- (NSURLSessionDataTask *_Nullable)inbox:(NMCommunicationResponse)completion;
- (NSURLSessionDataTask *_Nullable)messages:(NSInteger)person
                                     before:(nullable NSString *)before
                                 completion:(NMCommunicationResponse)completion;
- (void)send:(NSString *)text
            to:(NSInteger)person
      clientID:(NSString *)clientID
    completion:(NMCommunicationResponse)completion;
- (NSURLSessionDataTask *_Nullable)liveFeed:(NSString *)scope
                                   category:(NSString *)category
                                 completion:(NMCommunicationResponse)completion;
- (void)wallet:(NMCommunicationResponse)completion;
- (void)logout:(NMRepositoryCompletion)completion;
@end
@interface NMCommunicationRepository : NSObject <NMCommunicationRepositoryProtocol>
- (NSURLSessionDataTask *_Nullable)roomComments:(NSInteger)identifier completion:(NMCommunicationResponse)completion;
- (void)sendRoomComment:(NSString *)text room:(NSInteger)identifier clientID:(NSString *)client completion:(NMCommunicationResponse)completion;
- (NSURLSessionDataTask *_Nullable)liveRoom:(NSInteger)identifier completion:(NMCommunicationResponse)completion;
@end
NS_ASSUME_NONNULL_END
