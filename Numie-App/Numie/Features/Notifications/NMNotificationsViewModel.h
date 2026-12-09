#import "NMAppRepository.h"
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface NMNoticeSection : NSObject
@property(nonatomic, copy) NSString *title;
@property(nonatomic, copy) NSArray<NMNotice *> *items;
@end
@interface NMNotificationsViewModel : NSObject
@property(nonatomic, readonly) NSArray<NMNoticeSection *> *sections;
@property(nonatomic, readonly) BOOL loading, working;
@property(nonatomic, readonly, nullable) NSError *error;
@property(nonatomic, copy, nullable) void (^onChange)(void);
- (void)refresh;
- (void)markRead:(NMNotice *)notice;
- (void)markAllRead;
- (void)cancel;
+ (NSString *)relativeTime:(NSString *)iso;
@end
NS_ASSUME_NONNULL_END
