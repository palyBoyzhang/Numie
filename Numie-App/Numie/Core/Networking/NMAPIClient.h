#import <Foundation/Foundation.h>

@interface NMAPIClient : NSObject
+ (BOOL)hasSession;
+ (NSURLSessionDataTask *)mediaPath:(NSString *)path completion:(void (^)(NSData *data))completion;
+ (void)purgeTemporaryExportFiles;
// Native-only session identity used to isolate in-memory page state. Credentials stay inside native code.
+ (NSString *)token;
+ (NSString *)baseURLString;
+ (void)clearSession;
+ (NSURLSessionDataTask *)requestPath:(NSString *)path method:(NSString *)method body:(NSDictionary *)body completion:(void (^)(NSDictionary *result, NSInteger status, NSString *error))completion;
+ (NSURLSessionDownloadTask *)downloadExport:(NSString *)identifier access:(NSString *)access completion:(void (^)(NSURL *file, NSString *error))completion;
@end
