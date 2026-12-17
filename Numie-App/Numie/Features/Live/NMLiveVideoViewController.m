#import "NMLocalization.h"
#import "NMLiveVideoViewController.h"
#import "NMLiveOptionsPresenter.h"
#import "NMCommunicationRepository.h"
#import "NMActionSheet.h"
#import "NMSocialRepository.h"
#import "NMAPIClient.h"
#import "NMRouter.h"
#import "NMImageView.h"
#import "NMContentScrollView.h"
#import <AVFoundation/AVFoundation.h>
static void *NMLivePlayerContext=&NMLivePlayerContext;
@interface NMLivePlayerView : UIView
@end
@implementation NMLivePlayerView
+ (Class)layerClass {return AVPlayerLayer.class;}
@end
@interface NMLiveCommentRow : UIStackView
@property(nonatomic,copy) NSDictionary *message;
@property(nonatomic,copy) void (^openOptions)(NSDictionary *message);
@end
@implementation NMLiveCommentRow
- (BOOL)accessibilityActivate {if(!self.openOptions)return NO;self.openOptions(self.message);return YES;}
@end
@interface NMLiveVideoViewController () <UITextFieldDelegate>
@property(nonatomic) NSInteger roomID,hostID,commentGeneration;
@property(nonatomic,strong) NMCommunicationRepository *repository;
@property(nonatomic,strong) NSURLSessionDataTask *task,*commentTask;
@property(nonatomic,strong) AVQueuePlayer *player;
@property(nonatomic,strong) AVPlayerLooper *looper;
@property(nonatomic,strong) NMLivePlayerView *surface;
@property(nonatomic,strong) NMPageStateView *state;
@property(nonatomic,strong) NMImageView *avatar;
@property(nonatomic,strong) UILabel *hostName,*roomTitle;
@property(nonatomic,strong) NMButton *profile,*send;
@property(nonatomic,strong) UITextField *input;
@property(nonatomic,strong) UIScrollView *comments;
@property(nonatomic,strong) UIStackView *bubbles;
@property(nonatomic,strong) NSLayoutConstraint *commentHeight;
@property(nonatomic,strong) NSDictionary *room;
@property(nonatomic) BOOL observing,sending,hasAppeared,blockingComment;
@property(nonatomic,copy) NSString *pendingText,*clientID;
@end
@implementation NMLiveVideoViewController
- (instancetype)initWithRoom:(NSInteger)identifier {if((self=[super init])){_roomID=identifier;_repository=NMCommunicationRepository.new;}return self;}
- (UIStatusBarStyle)preferredStatusBarStyle {return UIStatusBarStyleLightContent;}
- (void)viewDidLoad {
 [super viewDidLoad];self.view.backgroundColor=UIColor.blackColor;self.view.accessibilityIdentifier=@"numie.native.liveRoom";__weak typeof(self) w=self;
 self.surface=NMLivePlayerView.new;self.surface.backgroundColor=UIColor.blackColor;self.surface.accessibilityIdentifier=@"numie.live.videoPlayer";self.surface.isAccessibilityElement=YES;self.surface.accessibilityLabel=NML(@"Live video");[self.view addSubview:self.surface];NMPin(self.surface,self.view,UIEdgeInsetsZero);((AVPlayerLayer *)self.surface.layer).videoGravity=AVLayerVideoGravityResizeAspectFill;
 UITapGestureRecognizer *dismissKeyboard=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(hideKeyboard)];dismissKeyboard.cancelsTouchesInView=NO;[self.surface addGestureRecognizer:dismissKeyboard];
 self.state=NMPageStateView.new;self.state.accessibilityIdentifier=@"numie.live.videoLoading";[self.view addSubview:self.state];NMPin(self.state,self.view,UIEdgeInsetsZero);
 NMButton *back=[NMButton button:@"" symbol:@"chevron.left" action:^{[w hideKeyboard];[w.navigationController popViewControllerAnimated:YES];}];back.accessibilityLabel=NML(@"Back");back.tintColor=UIColor.whiteColor;back.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.25];[self.view addSubview:back];back.translatesAutoresizingMaskIntoConstraints=NO;
 self.profile=[NMButton button:@"" symbol:nil action:^{if(w.hostID)[NMRouter openRoute:@"person" parameters:@{@"id":@(w.hostID)} from:w modal:NO];}];self.profile.accessibilityLabel=NML(@"View host");self.profile.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.35];[self.view addSubview:self.profile];self.profile.translatesAutoresizingMaskIntoConstraints=NO;
 self.avatar=NMImageView.new;self.avatar.layer.cornerRadius=17;self.avatar.layer.borderColor=[UIColor.whiteColor colorWithAlphaComponent:.7].CGColor;self.avatar.layer.borderWidth=1;[self.profile addSubview:self.avatar];self.avatar.translatesAutoresizingMaskIntoConstraints=NO;self.avatar.userInteractionEnabled=NO;
 self.hostName=NMLabel(@"",14,UIFontWeightSemibold);self.hostName.textColor=UIColor.whiteColor;self.hostName.numberOfLines=1;self.roomTitle=NMLabel(@"",10,UIFontWeightRegular);self.roomTitle.textColor=[UIColor.whiteColor colorWithAlphaComponent:.8];self.roomTitle.numberOfLines=1;UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,2);copy.userInteractionEnabled=NO;[copy addArrangedSubview:self.hostName];[copy addArrangedSubview:self.roomTitle];[self.profile addSubview:copy];copy.translatesAutoresizingMaskIntoConstraints=NO;
 UILabel *live=NMLabel(@"LIVE",10,UIFontWeightBold);live.numberOfLines=1;live.textAlignment=NSTextAlignmentCenter;[live setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];live.accessibilityIdentifier=@"numie.live.badge";live.textColor=UIColor.whiteColor;live.backgroundColor=NMColor(0xe33968);live.layer.cornerRadius=6;live.clipsToBounds=YES;[self.view addSubview:live];live.translatesAutoresizingMaskIntoConstraints=NO;
 NMButton *more=[NMButton button:@"" symbol:@"ellipsis" action:^{if(!w.room)return;[w.input resignFirstResponder];[NMLiveOptionsPresenter presentFrom:w room:w.roomID host:w.hostID title:NMString(w.room[@"title"]) blocked:^{[w.navigationController popViewControllerAnimated:YES];}];}];more.accessibilityLabel=NML(@"Room options");more.accessibilityIdentifier=@"numie.live.detailMore";more.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.35];more.tintColor=UIColor.whiteColor;[self.view addSubview:more];more.translatesAutoresizingMaskIntoConstraints=NO;
 UILabel *guideline=NMLabel(NML(@"Be kind. No harassment or abuse. Serious or repeated violations may lead to suspension."),11,UIFontWeightRegular);guideline.textColor=[UIColor.whiteColor colorWithAlphaComponent:.9];guideline.numberOfLines=0;guideline.accessibilityIdentifier=@"numie.live.guideline";guideline.layer.shadowColor=UIColor.blackColor.CGColor;guideline.layer.shadowOpacity=.8;guideline.layer.shadowRadius=3;guideline.layer.shadowOffset=CGSizeZero;[self.view addSubview:guideline];guideline.translatesAutoresizingMaskIntoConstraints=NO;
 UIView *composer=UIView.new;composer.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.45];composer.layer.cornerRadius=24;[self.view addSubview:composer];composer.translatesAutoresizingMaskIntoConstraints=NO;
 self.input=UITextField.new;self.input.delegate=self;self.input.textColor=UIColor.whiteColor;self.input.font=[UIFont systemFontOfSize:14];self.input.attributedPlaceholder=[[NSAttributedString alloc]initWithString:NML(@"Say something…") attributes:@{NSForegroundColorAttributeName:[UIColor.whiteColor colorWithAlphaComponent:.65]}];self.input.accessibilityLabel=NML(@"Room message");self.input.returnKeyType=UIReturnKeySend;[self.input addTarget:self action:@selector(inputChanged) forControlEvents:UIControlEventEditingChanged];[composer addSubview:self.input];self.input.translatesAutoresizingMaskIntoConstraints=NO;
 self.send=[NMButton button:@"" symbol:@"paperplane.fill" action:^{[w sendComment];}];self.send.gradient=YES;self.send.tintColor=UIColor.whiteColor;self.send.accessibilityLabel=NML(@"Send room message");[composer addSubview:self.send];self.send.translatesAutoresizingMaskIntoConstraints=NO;
 self.comments=NMContentScrollView.new;self.comments.backgroundColor=UIColor.clearColor;self.comments.showsVerticalScrollIndicator=NO;self.comments.accessibilityIdentifier=@"numie.live.comments";[self.view addSubview:self.comments];self.comments.translatesAutoresizingMaskIntoConstraints=NO;self.bubbles=NMStack(UILayoutConstraintAxisVertical,8);self.bubbles.alignment=UIStackViewAlignmentLeading;[self.comments addSubview:self.bubbles];self.bubbles.translatesAutoresizingMaskIntoConstraints=NO;
 NSLayoutConstraint *profileWidth=[self.profile.widthAnchor constraintEqualToConstant:190];profileWidth.priority=UILayoutPriorityDefaultHigh;profileWidth.active=YES;
 self.commentHeight=[self.comments.heightAnchor constraintEqualToConstant:190];self.commentHeight.priority=UILayoutPriorityDefaultHigh;
 [NSLayoutConstraint activateConstraints:@[[back.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],[back.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],[back.widthAnchor constraintEqualToConstant:44],[self.profile.leadingAnchor constraintEqualToAnchor:back.trailingAnchor constant:8],[self.profile.centerYAnchor constraintEqualToAnchor:back.centerYAnchor],[self.profile.heightAnchor constraintEqualToConstant:46],[self.profile.trailingAnchor constraintLessThanOrEqualToAnchor:live.leadingAnchor constant:-12],[live.trailingAnchor constraintEqualToAnchor:more.leadingAnchor constant:-6],[more.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-8],[more.centerYAnchor constraintEqualToAnchor:back.centerYAnchor],[more.widthAnchor constraintEqualToConstant:44],[more.heightAnchor constraintEqualToConstant:44],[guideline.leadingAnchor constraintEqualToAnchor:composer.leadingAnchor],[guideline.trailingAnchor constraintEqualToAnchor:composer.trailingAnchor],[guideline.bottomAnchor constraintEqualToAnchor:composer.topAnchor constant:-10],[live.centerYAnchor constraintEqualToAnchor:back.centerYAnchor],[live.heightAnchor constraintEqualToConstant:23],[live.widthAnchor constraintEqualToConstant:48],[self.avatar.leadingAnchor constraintEqualToAnchor:self.profile.leadingAnchor constant:6],[self.avatar.centerYAnchor constraintEqualToAnchor:self.profile.centerYAnchor],[self.avatar.widthAnchor constraintEqualToConstant:34],[self.avatar.heightAnchor constraintEqualToConstant:34],[copy.leadingAnchor constraintEqualToAnchor:self.avatar.trailingAnchor constant:7],[copy.trailingAnchor constraintEqualToAnchor:self.profile.trailingAnchor constant:-10],[copy.centerYAnchor constraintEqualToAnchor:self.profile.centerYAnchor],[composer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],[composer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],[composer.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor constant:-12],[composer.heightAnchor constraintEqualToConstant:48],[self.send.trailingAnchor constraintEqualToAnchor:composer.trailingAnchor constant:-2],[self.send.centerYAnchor constraintEqualToAnchor:composer.centerYAnchor],[self.send.widthAnchor constraintEqualToConstant:44],[self.send.heightAnchor constraintEqualToConstant:44],[self.input.leadingAnchor constraintEqualToAnchor:composer.leadingAnchor constant:16],[self.input.trailingAnchor constraintEqualToAnchor:self.send.leadingAnchor constant:-8],[self.input.centerYAnchor constraintEqualToAnchor:composer.centerYAnchor],[self.input.heightAnchor constraintEqualToConstant:44],[self.comments.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],[self.comments.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-55],[self.comments.bottomAnchor constraintEqualToAnchor:guideline.topAnchor constant:-10],self.commentHeight,[self.comments.topAnchor constraintGreaterThanOrEqualToAnchor:self.profile.bottomAnchor constant:18],[self.bubbles.topAnchor constraintEqualToAnchor:self.comments.contentLayoutGuide.topAnchor],[self.bubbles.bottomAnchor constraintEqualToAnchor:self.comments.contentLayoutGuide.bottomAnchor],[self.bubbles.leadingAnchor constraintEqualToAnchor:self.comments.contentLayoutGuide.leadingAnchor],[self.bubbles.trailingAnchor constraintEqualToAnchor:self.comments.contentLayoutGuide.trailingAnchor],[self.bubbles.widthAnchor constraintEqualToAnchor:self.comments.frameLayoutGuide.widthAnchor]]];[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(backgrounded) name:UIApplicationDidEnterBackgroundNotification object:nil];[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(activated) name:UIApplicationDidBecomeActiveNotification object:nil];[self inputChanged];[self loadRoom];
}
- (void)dealloc {[_task cancel];[_commentTask cancel];[self clearPlayer];[NSNotificationCenter.defaultCenter removeObserver:self];}
- (void)viewWillDisappear:(BOOL)animated {[super viewWillDisappear:animated];[self.player pause];[self hideKeyboard];}
- (void)viewDidAppear:(BOOL)animated {[super viewDidAppear:animated];[self.player play];if(self.hasAppeared&&self.room)[self loadComments];self.hasAppeared=YES;}
- (void)backgrounded {[self.player pause];}
- (void)activated {if(self.isViewLoaded&&self.view.window)[self.player play];}
- (void)hideKeyboard {[self.view endEditing:YES];}
- (void)clearPlayer {if(self.observing){[self.player removeObserver:self forKeyPath:@"status" context:NMLivePlayerContext];[self.player removeObserver:self forKeyPath:@"timeControlStatus" context:NMLivePlayerContext];self.observing=NO;}[self.player pause];[self.looper disableLooping];self.looper=nil;((AVPlayerLayer *)self.surface.layer).player=nil;self.player=nil;}
- (void)loadRoom { [self.task cancel];[self clearPlayer];self.state.hidden=NO;[self.state showLoading];__weak typeof(self) w=self;self.task=[self.repository liveRoom:self.roomID completion:^(NSDictionary *response,NSError *error){if(!w)return;if(error){[w.state showMessage:error.localizedDescription retry:^{[w loadRoom];}];return;}[w configure:response[@"room"]];}];}
- (void)configure:(NSDictionary *)room {
 NSString *path=NMString(room[@"videoURL"]);NSURL *base=[NSURL URLWithString:NMAPIClient.baseURLString],*url=[NSURL URLWithString:path relativeToURL:base];BOOL valid=[path hasPrefix:@"/media/live/"]&&[path hasSuffix:@".mp4"]&&![path containsString:@".."]&&[url.host isEqual:base.host]&&[room[@"playbackAvailable"]boolValue];
 valid=valid&&[url.scheme isEqual:@"https"];
 if(!valid){__weak typeof(self) w=self;[self.state showMessage:NML(@"This room is unavailable. Please try again later.") retry:^{[w loadRoom];}];return;}
 self.room=room;self.hostID=NMInteger(room[@"hostId"]);self.hostName.text=NMString(room[@"name"]);self.roomTitle.text=NMString(room[@"title"]);NSString *avatarPath=NMProfilePath(room[@"avatar"],NMInteger(room[@"avatarPreset"]));[self.avatar loadPath:avatarPath];if(!avatarPath.length){self.avatar.image=[UIImage systemImageNamed:@"person.fill"];self.avatar.tintColor=UIColor.whiteColor;self.avatar.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.3];self.avatar.contentMode=UIViewContentModeScaleAspectFit;}
 self.player=AVQueuePlayer.new;self.player.allowsExternalPlayback=NO;self.looper=[AVPlayerLooper playerLooperWithPlayer:self.player templateItem:[AVPlayerItem playerItemWithURL:url]];((AVPlayerLayer *)self.surface.layer).player=self.player;self.observing=YES;[self.player addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionInitial|NSKeyValueObservingOptionNew context:NMLivePlayerContext];[self.player addObserver:self forKeyPath:@"timeControlStatus" options:NSKeyValueObservingOptionNew context:NMLivePlayerContext];[self.player play];[self loadComments];
}
- (void)observeValueForKeyPath:(NSString *)key ofObject:(id)object change:(NSDictionary *)change context:(void *)context {if(context!=NMLivePlayerContext){[super observeValueForKeyPath:key ofObject:object change:change context:context];return;}__weak typeof(self) w=self;dispatch_async(dispatch_get_main_queue(),^{if(!w.view.window||!w.player)return;if(w.player.status==AVPlayerStatusFailed){w.state.hidden=NO;[w.state showMessage:NML(@"Unable to play this room. Please try again.") retry:^{[w loadRoom];}];w.surface.accessibilityValue=NML(@"Unavailable");}else {w.state.hidden=w.player.status==AVPlayerStatusReadyToPlay&&w.player.timeControlStatus!=AVPlayerTimeControlStatusWaitingToPlayAtSpecifiedRate;w.surface.accessibilityValue=w.player.timeControlStatus==AVPlayerTimeControlStatusPlaying?NML(@"Playing"):NML(@"Loading");}});}
- (NMPageStateView *)commentState {
 for(UIView *v in self.bubbles.arrangedSubviews.copy)[v removeFromSuperview];
 NMPageStateView *state=NMPageStateView.new;state.foregroundColor=UIColor.whiteColor;state.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.4];state.layer.cornerRadius=18;state.accessibilityIdentifier=@"numie.live.commentState";[self.bubbles addArrangedSubview:state];[state.widthAnchor constraintEqualToAnchor:self.bubbles.widthAnchor].active=YES;return state;
}
- (void)loadComments {
 NSInteger generation=++self.commentGeneration;[self.commentTask cancel];if(!self.bubbles.arrangedSubviews.count||[self.bubbles.arrangedSubviews.firstObject isKindOfClass:NMPageStateView.class]){[[self commentState]showLoading];[self fitComments];}
 __weak typeof(self) w=self;self.commentTask=[self.repository roomComments:self.roomID completion:^(NSDictionary *response,NSError *error){if(generation!=w.commentGeneration)return;if(!error)[w renderComments:NMArray(response[@"comments"])];else {NMPageStateView *state=[w commentState];[state showMessage:NML(@"Messages couldn’t load. Please try again.") retry:^{[w loadComments];}];[w fitComments];}}];
}

- (void)renderComments:(NSArray *)messages {
 for(UIView *v in self.bubbles.arrangedSubviews.copy)[v removeFromSuperview];
 if(!messages.count){UILabel *label=NMLabel(NML(@"Say hello to the room."),13,UIFontWeightMedium);label.textColor=[UIColor.whiteColor colorWithAlphaComponent:.8];[self.bubbles addArrangedSubview:label];}
 for(NSDictionary *message in messages){NMLiveCommentRow *row=NMLiveCommentRow.new;row.axis=UILayoutConstraintAxisHorizontal;row.spacing=7;row.message=message;
 NSInteger author=NMInteger(message[@"userId"]);
 if(author>0&&author!=NMAppRepository.shared.current.userID){
  __weak typeof(self) w=self;row.openOptions=^(NSDictionary *value){[w showCommentOptions:value];};
  [row addGestureRecognizer:[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(commentTapped:)]];
  row.accessibilityTraits=UIAccessibilityTraitButton;row.accessibilityHint=NML(@"Show report and block options");
 }
row.alignment=UIStackViewAlignmentCenter;row.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.4];row.layer.cornerRadius=18;row.layoutMargins=UIEdgeInsetsMake(6,7,6,12);row.layoutMarginsRelativeArrangement=YES;NMImageView *avatar=NMImageView.new;avatar.layer.cornerRadius=14;[avatar.widthAnchor constraintEqualToConstant:28].active=YES;[avatar.heightAnchor constraintEqualToConstant:28].active=YES;NSString *avatarPath=NMProfilePath(message[@"avatar"],NMInteger(message[@"avatarPreset"]));[avatar loadPath:avatarPath];if(!avatarPath.length){avatar.image=[UIImage systemImageNamed:@"person.fill"];avatar.tintColor=UIColor.whiteColor;avatar.backgroundColor=[UIColor.blackColor colorWithAlphaComponent:.3];avatar.contentMode=UIViewContentModeScaleAspectFit;}[row addArrangedSubview:avatar];UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,2);UILabel *name=NMLabel(NMString(message[@"name"]),11,UIFontWeightSemibold);name.textColor=UIColor.whiteColor;UILabel *text=NMLabel(NMString(message[@"text"]),13,UIFontWeightRegular);text.textColor=UIColor.whiteColor;[copy addArrangedSubview:name];[copy addArrangedSubview:text];[row addArrangedSubview:copy];[self.bubbles addArrangedSubview:row];[row.widthAnchor constraintLessThanOrEqualToAnchor:self.bubbles.widthAnchor].active=YES;row.isAccessibilityElement=YES;row.accessibilityLabel=[NSString stringWithFormat:@"%@: %@",NMString(message[@"name"]),NMString(message[@"text"])];row.accessibilityIdentifier=[NSString stringWithFormat:@"numie.live.comment.%@",message[@"id"]];}
 [self fitComments];[self.comments layoutIfNeeded];CGFloat y=MAX(0,self.comments.contentSize.height-self.comments.bounds.size.height);[self.comments setContentOffset:CGPointMake(0,y) animated:!UIAccessibilityIsReduceMotionEnabled()];
}
- (void)commentTapped:(UITapGestureRecognizer *)tap {
 if(tap.state!=UIGestureRecognizerStateEnded)return;
 NMLiveCommentRow *row=(NMLiveCommentRow *)tap.view;
 if(row.openOptions)row.openOptions(row.message);
}
- (void)showCommentOptions:(NSDictionary *)message {
 NSInteger author=NMInteger(message[@"userId"]);
 if(self.blockingComment||author<1||author==NMAppRepository.shared.current.userID)return;
 [self hideKeyboard];__weak typeof(self) w=self;
 NMActionSheetAction *report=[NMActionSheetAction action:NML(@"Report comment") detail:NML(@"Report this message and its author.") symbol:@"flag" handler:^{
  NSString *context=[NSString stringWithFormat:NML(@"Live room: %@ (#%ld)\nComment #%@: %@\nAuthor: %@ (#%ld)"),NMString(w.room[@"title"]),(long)w.roomID,message[@"id"],NMString(message[@"text"]),NMString(message[@"name"]),(long)author];
  [NMRouter openRoute:@"composeContent" parameters:@{@"mode":@"report",@"target":@"user",@"id":@(author),@"initialText":context} from:w modal:NO];
 }];
 NMActionSheetAction *block=[NMActionSheetAction action:NML(@"Block user") detail:NML(@"Hide their messages and stop interactions with them.") symbol:@"hand.raised" handler:^{
  if(w.blockingComment)return;w.blockingComment=YES;
  [NMSocialRepository.new block:author completion:^(NSError *error){
   w.blockingComment=NO;if(!w)return;
   if(error){[NMToast show:error.localizedDescription inViewController:w];return;}
   [NSNotificationCenter.defaultCenter postNotificationName:NMLiveHostBlockedNotification object:nil userInfo:@{@"hostID":@(author)}];
   if(author==w.hostID)[w.navigationController popViewControllerAnimated:YES];
   else [w loadComments];
   [NMToast show:NML(@"User blocked") inViewController:w];
  }];
 }];
 [NMActionSheet presentFrom:self title:NML(@"Comment options") subtitle:[NSString stringWithFormat:@"%@: %@",NMString(message[@"name"]),NMString(message[@"text"])] actions:@[report,block] identifier:@"numie.live.commentOptions"];
}
- (void)fitComments {
 CGFloat width=self.comments.bounds.size.width>0?self.comments.bounds.size.width:MAX(1,self.view.bounds.size.width-71);
 CGSize size=[self.bubbles systemLayoutSizeFittingSize:CGSizeMake(width,UILayoutFittingCompressedSize.height) withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel];self.commentHeight.constant=MIN(190,MAX(44,ceil(size.height)));[self.view layoutIfNeeded];
}
- (BOOL)textField:(UITextField *)field shouldChangeCharactersInRange:(NSRange)range replacementString:(NSString *)text {return [field.text stringByReplacingCharactersInRange:range withString:text].length<=200||field.markedTextRange!=nil;}
- (BOOL)textFieldShouldReturn:(UITextField *)field {[self sendComment];return NO;}
- (void)inputChanged {self.send.enabled=!self.sending&&[self.input.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length>0;}
- (void)sendComment {
 if(self.sending)return;NSString *text=[self.input.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(!text.length)return;
 if(![text isEqual:self.pendingText]){self.pendingText=text;self.clientID=NSUUID.UUID.UUIDString;}self.commentGeneration++;[self.commentTask cancel];self.sending=YES;[self inputChanged];__weak typeof(self) w=self;[self.repository sendRoomComment:text room:self.roomID clientID:self.clientID completion:^(NSDictionary *response,NSError *error){if(!w)return;w.sending=NO;w.commentGeneration++;[w.commentTask cancel];if(error){[NMToast show:error.localizedDescription inViewController:w];[w loadComments];}else {if([[w.input.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]isEqual:text])w.input.text=@"";w.pendingText=nil;w.clientID=nil;[w renderComments:NMArray(response[@"comments"])];}[w inputChanged];}];
}
@end
