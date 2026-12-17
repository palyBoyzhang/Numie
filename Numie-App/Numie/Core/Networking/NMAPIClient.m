#import "NMLocalization.h"
#import "NMAPIClient.h"
#import <Security/Security.h>
#import "NMAppCoordinator.h"

#import <CommonCrypto/CommonDigest.h>
@interface NMExportDownloadDelegate : NSObject <NSURLSessionTaskDelegate>
@end
@implementation NMExportDownloadDelegate
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completionHandler { completionHandler(nil); }
@end
@implementation NMAPIClient
+ (void)purgeTemporaryExportFiles {
    NSFileManager *manager=NSFileManager.defaultManager;
    for(NSString *name in [manager contentsOfDirectoryAtPath:NSTemporaryDirectory() error:nil]){
        if([name hasPrefix:@"Numie-export-"] && [[NSUUID alloc]initWithUUIDString:[name substringFromIndex:13]])
            [manager removeItemAtPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name] error:nil];
    }
}
+ (NSString *)baseURLString {
    NSString *base=[NSBundle.mainBundle objectForInfoDictionaryKey:@"NumieAPIBaseURL"];
    return base?:@"";
}
+ (NSMutableDictionary *)keychainQuery {
    return [@{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
              (__bridge id)kSecAttrService:@"com.numieapps.cn.api.session",
              (__bridge id)kSecAttrAccount:@"current"} mutableCopy];
}
+ (NSString *)token {
    NSMutableDictionary *query = [self keychainQuery];
    query[(__bridge id)kSecReturnData] = @YES;
    CFTypeRef result = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)query, &result) != errSecSuccess) return nil;
    return [[NSString alloc] initWithData:CFBridgingRelease(result) encoding:NSUTF8StringEncoding];
}
+ (BOOL)hasSession { return [self token].length > 0; }
+ (void)clearSession { SecItemDelete((__bridge CFDictionaryRef)[self keychainQuery]); }
+ (BOOL)storeToken:(NSString *)token {
    [self clearSession];
    NSMutableDictionary *query = [self keychainQuery];
    query[(__bridge id)kSecValueData] = [token dataUsingEncoding:NSUTF8StringEncoding];
    query[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;
    OSStatus status = SecItemAdd((__bridge CFDictionaryRef)query, NULL);
    return status == errSecSuccess;
}
+ (NSURLSession *)session {
    static NSURLSession *session;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        config.HTTPCookieStorage = nil;
        config.HTTPShouldSetCookies = NO;
        config.timeoutIntervalForRequest = 15;
        session = [NSURLSession sessionWithConfiguration:config];
    });
    return session;
}
+ (NSURLSessionDataTask *)requestPath:(NSString *)path method:(NSString *)method body:(NSDictionary *)body completion:(void (^)(NSDictionary *, NSInteger, NSString *))completion {
    NSString *base = [self baseURLString];
    NSURL *baseURL = [NSURL URLWithString:base ?: @""];
    NSURL *url = [NSURL URLWithString:[(base ?: @"") stringByAppendingString:path]];
    BOOL valid = [path hasPrefix:@"/api/v1/"] && ![path containsString:@".."] && [@[@"GET",@"POST",@"PATCH",@"PUT",@"DELETE"] containsObject:method] && baseURL.host.length && [url.host isEqual:baseURL.host];
    if (!valid) { completion(nil,0,NML(@"The API server is not configured.")); return nil; }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.HTTPMethod = method;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:@"ios" forHTTPHeaderField:@"X-Numie-Client"];
    NSString *token = [self token];
    if (token.length) [request setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
    if (body) request.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    NSURLSessionDataTask *task=[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [(NSHTTPURLResponse *)response statusCode];
        id json = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        NSMutableDictionary *result = [json isKindOfClass:NSDictionary.class] ? [json mutableCopy] : nil;
        NSString *failure = error ? NML(@"Unable to reach the server. Please try again.") : nil;
        if (!error && !result) failure = NML(@"The server returned an invalid response.");
        BOOL sessionChanged = ![(token ?: @"") isEqual:([self token] ?: @"")];
        if (sessionChanged && ![path hasPrefix:@"/api/v1/auth/"]) { dispatch_async(dispatch_get_main_queue(), ^{completion(nil,409,NML(@"Your account changed. Please try again."));}); return; }
        BOOL expired=(status == 401 && ![path hasPrefix:@"/api/v1/auth/"]) || ([path isEqual:@"/api/v1/bootstrap"] && result && ![result[@"authenticated"] boolValue]);
        if(expired){[self clearSession];if(token.length)dispatch_async(dispatch_get_main_queue(),^{[NSNotificationCenter.defaultCenter postNotificationName:NMSessionExpired object:nil];});}
        NSString *newToken = result[@"sessionToken"];
        if ([newToken isKindOfClass:NSString.class] && newToken.length) {
            if (![self storeToken:newToken]) failure = NML(@"Unable to save your secure session.");
            [result removeObjectForKey:@"sessionToken"]; // Credentials are retained only by the native Keychain transport.
        }
        if ([path isEqual:@"/api/v1/auth/logout"] && status >= 200 && status < 300 && [(token?:@"")isEqual:([self token]?:@"")]) [self clearSession];
        NSString *responseIdentity=[self token]?:@"";
        dispatch_async(dispatch_get_main_queue(), ^{
            if(![responseIdentity isEqual:([self token]?:@"")]){completion(nil,409,NML(@"Your account changed. Please try again."));return;}
            if(status==403 && [result[@"code"]isEqual:@"PROFILE_COMPLETION_REQUIRED"])
                [NSNotificationCenter.defaultCenter postNotificationName:NMProfileCompletionRequired object:nil];
            completion(result,status,failure);
        });
    }];
    [task resume];
    return task;
}
// The media transport rejects redirects so credentials never follow an image to another origin.
+ (NSURLSessionDataTask *)mediaPath:(NSString *)path completion:(void (^)(NSData *))completion {
    NSRegularExpression *pattern=[NSRegularExpression regularExpressionWithPattern:@"^/media/((avatars|covers|photos)/[a-fA-F0-9-]{36}\\.webp|live/[a-f0-9-]{36}\\.jpg)$" options:0 error:nil];
    NSURL *base=[NSURL URLWithString:self.baseURLString];
    if(!base.host.length||[pattern numberOfMatchesInString:path options:0 range:NSMakeRange(0,path.length)]!=1){completion(nil);return nil;}
    static NSURLSession *session;static dispatch_once_t once;
    dispatch_once(&once,^{NSURLSessionConfiguration *configuration=NSURLSessionConfiguration.ephemeralSessionConfiguration;configuration.URLCache=nil;configuration.HTTPCookieStorage=nil;configuration.HTTPShouldSetCookies=NO;configuration.timeoutIntervalForRequest=15;session=[NSURLSession sessionWithConfiguration:configuration delegate:NMExportDownloadDelegate.new delegateQueue:nil];});
    NSString *identity=self.token?:@"";NSURL *url=[NSURL URLWithString:path relativeToURL:base];NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:15];
    if(identity.length)[request setValue:[@"Bearer " stringByAppendingString:identity] forHTTPHeaderField:@"Authorization"];
    NSURLSessionDataTask *task=[session dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
        BOOL valid=!error&&[(NSHTTPURLResponse *)response statusCode]==200&&([response.MIMEType isEqual:@"image/webp"]||([path hasPrefix:@"/media/live/"]&&[response.MIMEType isEqual:@"image/jpeg"]))&&data.length<=8*1024*1024;
        dispatch_async(dispatch_get_main_queue(),^{completion(valid&&[identity isEqual:(self.token?:@"")]?data:nil);});
    }];[task resume];return task;
}
+ (NSURLSessionDownloadTask *)downloadExport:(NSString *)identifier access:(NSString *)access completion:(void (^)(NSURL *, NSString *))completion {
    NSURL *base=[NSURL URLWithString:self.baseURLString];
    if (![[NSUUID alloc] initWithUUIDString:identifier] || access.length!=64 || !base.host.length) {completion(nil,NML(@"Verify your identity again.")); return nil;}
    NSString *identity=self.token?:@"";
    NSURL *url=[NSURL URLWithString:[NSString stringWithFormat:@"%@/api/v1/me/exports/%@/file",self.baseURLString,identifier]];
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:url];
    [request setValue:[@"Bearer " stringByAppendingString:identity] forHTTPHeaderField:@"Authorization"];
    [request setValue:access forHTTPHeaderField:@"X-Numie-Export-Access"];
    NSURLSessionConfiguration *config=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.HTTPCookieStorage=nil;config.HTTPShouldSetCookies=NO;config.timeoutIntervalForResource=120;
    NSURLSession *session=[NSURLSession sessionWithConfiguration:config delegate:NMExportDownloadDelegate.new delegateQueue:nil];
    NSURLSessionDownloadTask *task=[session downloadTaskWithRequest:request completionHandler:^(NSURL *temporary,NSURLResponse *response,NSError *error){
        NSHTTPURLResponse *http=(id)response;NSURL *file=nil;NSString *failure=nil;
        if(error) failure=NML(@"Unable to download your data. Please try again.");
        else if(![identity isEqual:(self.token?:@"")])failure=NML(@"Your account changed. Please try again.");
        else if(http.statusCode==401){[self clearSession];failure=NML(@"Please log in again.");dispatch_async(dispatch_get_main_queue(),^{[NSNotificationCenter.defaultCenter postNotificationName:NMSessionExpired object:nil];});}
        else if(http.statusCode!=200)failure=http.statusCode==403?NML(@"Verify your identity again to download this export."):NML(@"This export is unavailable. Refresh its status.");
        else if(![response.MIMEType isEqual:@"application/zip"])failure=NML(@"The server returned an invalid file.");
        if(!failure){
            NSData *bytes=[NSData dataWithContentsOfURL:temporary options:NSDataReadingMappedIfSafe error:nil];
            unsigned char digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(bytes.bytes,(CC_LONG)bytes.length,digest);NSMutableString *hex=NSMutableString.new;
            for(int i=0;i<CC_SHA256_DIGEST_LENGTH;i++)[hex appendFormat:@"%02x",digest[i]];
            NSString *expected=[http valueForHTTPHeaderField:@"X-Numie-Sha256"];
            if(!bytes.length||bytes.length>320*1024*1024||![hex isEqual:expected])failure=NML(@"The file could not be verified. Please try again.");
            else {
                NSURL *directory=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[@"Numie-export-" stringByAppendingString:NSUUID.UUID.UUIDString]] isDirectory:YES];
                NSFileManager *fm=NSFileManager.defaultManager;NSError *e=nil;
                [fm createDirectoryAtURL:directory withIntermediateDirectories:YES attributes:@{NSFileProtectionKey:NSFileProtectionComplete} error:&e];
                file=[directory URLByAppendingPathComponent:@"Numie-personal-data.zip"];
                if(!e)[fm moveItemAtURL:temporary toURL:file error:&e];
                if(!e)[fm setAttributes:@{NSFileProtectionKey:NSFileProtectionComplete} ofItemAtPath:file.path error:&e];
                if(e){[fm removeItemAtURL:directory error:nil];file=nil;failure=NML(@"Unable to save the export file.");}
            }
        }
        [session finishTasksAndInvalidate];
        dispatch_async(dispatch_get_main_queue(),^{
            if(![identity isEqual:(self.token?:@"")]){if(file)[NSFileManager.defaultManager removeItemAtURL:file.URLByDeletingLastPathComponent error:nil];completion(nil,NML(@"Your account changed. Please try again."));return;}
            completion(file,failure);
        });
    }];[task resume];return task;
}
@end
