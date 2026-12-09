#import "NMImageView.h"
#import "NMAPIClient.h"
#import <ImageIO/ImageIO.h>
NSString *NMCoverPath(NSInteger index, NSString *uploaded) {
    return [uploaded hasPrefix:@"/media/covers/"]
               ? uploaded
               : [NSString stringWithFormat:@"numie/cover-%02ld.webp", (long)MAX(1, MIN(15, index))];
}
NSString *NMProfilePath(NSString *avatar, NSInteger preset) {
    return preset >= 1 && preset <= 18 ? [NSString stringWithFormat:@"numie/portrait-%02ld.webp", (long)preset]
                                       : ([avatar hasPrefix:@"/media/avatars/"] ? avatar : @"");
}
@interface NMImageView ()
@property(nonatomic, strong) NSURLSessionDataTask *imageTask;
@property(nonatomic, copy) NSString *loadID;
@property(nonatomic, copy) NSString *currentPath, *currentIdentity;
@property(nonatomic, copy) NSString *pendingPath;
@end
@implementation NMImageView
+ (void)clearCache {[[self cache]removeAllObjects];[NSURLCache.sharedURLCache removeAllCachedResponses];}
- (CGSize)intrinsicContentSize {
    // Components own layout; image pixel dimensions must never stretch their rows.
    return CGSizeMake(UIViewNoIntrinsicMetric, UIViewNoIntrinsicMetric);
}
+ (NSCache *)cache {
    static NSCache *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cache = NSCache.new;
        cache.totalCostLimit = 32 * 1024 * 1024;
    });
    return cache;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.contentMode = UIViewContentModeScaleAspectFill;
        self.clipsToBounds = YES;
        self.backgroundColor = [UIColor colorWithWhite:.95 alpha:1];
    }
    return self;
}
- (void)dealloc {
    [self.imageTask cancel];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.pendingPath.length && self.bounds.size.width > 0 && self.bounds.size.height > 0) {
        NSString *path = self.pendingPath;
        self.pendingPath = nil;
        [self loadPath:path];
    }
}
- (void)loadPath:(NSString *)path {
    BOOL remote = [path hasPrefix:@"/media/"];
    NSString *identity = remote ? ([NMAPIClient token] ?: @"") : @"";
    if ([path isEqual:self.currentPath] && [identity isEqual:self.currentIdentity] && (self.image || self.imageTask))
        return;
    [self.imageTask cancel];
    self.imageTask = nil;
    self.currentPath = path;
    self.currentIdentity = identity;
    self.loadID = NSUUID.UUID.UUIDString;
    NSString *loadID = self.loadID;
    self.image = nil;
    self.pendingPath = nil;
    if (!path.length)
        return;
    if (self.bounds.size.width <= 0 || self.bounds.size.height <= 0) {
        self.pendingPath = path;
        [self setNeedsLayout];
        return;
    }
    CGFloat pixels =
        MAX(200, MIN(1200, MAX(self.bounds.size.width, self.bounds.size.height) * UIScreen.mainScreen.scale));
    NSString *cacheKey = [NSString stringWithFormat:@"%@:%d:%@", [NMAPIClient baseURLString], (int)pixels, path];
    UIImage *cached = remote ? nil : [NMImageView.cache objectForKey:cacheKey];
    if (cached) {
        self.image = cached;
        return;
    }
    __weak typeof(self) weakSelf = self;
    void (^decode)(NSData *) = ^(NSData *data) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            @autoreleasepool {
                if (!data.length || data.length > 8 * 1024 * 1024)
                    return;
                CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
                CGImageRef cg = source ? CGImageSourceCreateThumbnailAtIndex(
                                             source, 0, (__bridge CFDictionaryRef) @{
                                                 (id)kCGImageSourceCreateThumbnailFromImageAlways : @YES,
                                                 (id)kCGImageSourceCreateThumbnailWithTransform : @YES,
                                                 (id)kCGImageSourceThumbnailMaxPixelSize : @(pixels),
                                                 (id)kCGImageSourceShouldCacheImmediately : @YES
                                             })
                                       : NULL;
                UIImage *image = cg ? [UIImage imageWithCGImage:cg] : [UIImage imageWithData:data];
                if (cg)
                    CGImageRelease(cg);
                if (source)
                    CFRelease(source);
                if (image && !remote)
                    [NMImageView.cache setObject:image
                                          forKey:cacheKey
                                            cost:(NSUInteger)(image.size.width * image.size.height * 4)];
                dispatch_async(dispatch_get_main_queue(), ^{
                    if ([weakSelf.loadID isEqual:loadID] &&
                        (!remote || [identity isEqual:([NMAPIClient token] ?: @"")])) {
                        weakSelf.image = image;
                        weakSelf.imageTask = nil;
                    }
                });
            }
        });
    };
    if ([path hasPrefix:@"/media/avatars/"] || [path hasPrefix:@"/media/covers/"] ||
        [path hasPrefix:@"/media/photos/"] || [path hasPrefix:@"/media/live/"]) {
        NSURL *base = [NSURL URLWithString:NMAPIClient.baseURLString];
        NSURL *url = [NSURL URLWithString:path relativeToURL:base];
        if (![url.host isEqual:base.host] || [path containsString:@".."] || [path containsString:@"?"])
            return;
        self.imageTask = [NMAPIClient mediaPath:path
                                     completion:^(NSData *data) {
                                         if ([weakSelf.loadID isEqual:loadID])
                                             weakSelf.imageTask = nil;
                                         if (data)
                                             decode(data);
                                     }];
    } else if (![path containsString:@".."] && ![path hasPrefix:@"/"]) {
        NSString *local = [NSBundle.mainBundle.resourcePath
            stringByAppendingPathComponent:[@"NativeResources/Media/" stringByAppendingString:path]];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            decode([NSData dataWithContentsOfFile:local]);
        });
    }
}
@end
