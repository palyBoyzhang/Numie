#import "NMAppRepository.h"
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface NMSnapshotViewModel : NSObject
@property(nonatomic, readonly) NMSnapshot *snapshot;
@property(nonatomic, readonly) BOOL loading;
@property(nonatomic, readonly, nullable) NSError *error;
@property(nonatomic, copy, nullable) void (^onChange)(void);
- (instancetype)initWithRepository:(id<NMAppRepositoryProtocol>)repository;
- (void)refresh;
@end
@interface NMHomeViewModel : NMSnapshotViewModel
@property(nonatomic, copy) NSString *filter;
@property(nonatomic, readonly) BOOL switchingFilter;
@property(nonatomic, readonly) NSArray<NMEvent *> *upcoming, *shownEvents;
@property(nonatomic, readonly) NSArray<NMGroup *> *joinedGroups;
@end
NS_ASSUME_NONNULL_END
