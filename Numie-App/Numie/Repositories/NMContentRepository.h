#import "NMAccountRepository.h"
typedef void (^NMContentResponse)(NSDictionary *, NSError *);
@interface NMContentRepository : NSObject
- (NSURLSessionDataTask *)content:(NSInteger)event
                           before:(NSString *)before
                           photos:(BOOL)photos
                       completion:(NMContentResponse)completion;
- (void)setLiked:(BOOL)liked comment:(NSInteger)identifier completion:(NMContentResponse)completion;
- (void)comment:(NSInteger)event
           text:(NSString *)text
       clientID:(NSString *)clientID
     completion:(NMContentResponse)completion;
- (void)photo:(NSInteger)event
           url:(NSString *)url
       caption:(NSString *)caption
      clientID:(NSString *)clientID
    completion:(NMContentResponse)completion;
- (void)remove:(NSInteger)identifier photo:(BOOL)photo completion:(NMContentResponse)completion;
- (void)report:(NSString *)type
    identifier:(NSInteger)identifier
        reason:(NSString *)reason
          text:(NSString *)text
      clientID:(NSString *)clientID
    completion:(NMContentResponse)completion;
- (void)feedback:(NSString *)text clientID:(NSString *)clientID completion:(NMContentResponse)completion;
@end
