#import "NMFormViewController.h"
#import "NMModels.h"
UIView *NMCommunityCover(NSInteger cover, NSString *url, CGFloat height);
UIView *NMCommunityDivider(void);
UIView *NMCommunityInfo(NSString *symbol, NSString *title, NSString *subtitle);
NMButton *NMCommunityRow(NSString *title, NSString *subtitle, NSInteger cover, NSString *url, void (^action)(void));
void NMCommunityShare(UIViewController *source, NSString *text);
void NMCommunityHome(UIViewController *source);
void NMCommunityDate(UIViewController *source, NSString *value, NSString *zone, void (^completion)(NSString *value));

void NMCommunityFullBleed(NMFormViewController *page);
