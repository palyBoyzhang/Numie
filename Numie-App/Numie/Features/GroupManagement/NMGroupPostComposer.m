#import "NMGroupPostComposer.h"
#import "NMGroupFeaturesRepository.h"
#import "NMAvatarPicker.h"
#import "NMImageView.h"
#import "NMKeyboardAccessory.h"
@interface NMGroupPostComposer () <UITextViewDelegate>
@property(nonatomic) NSInteger groupID;
@property(nonatomic,copy) NSString *kind,*photoURL,*requestID;
@property(nonatomic,copy) void (^published)(void);
@property(nonatomic,strong) NSDictionary *lastPayload;
@property(nonatomic,strong) NMImageView *preview;
@property(nonatomic,strong) UITextView *text;
@property(nonatomic,strong) NMButton *choose,*post;
@property(nonatomic,strong) UILabel *failure,*counter;
@property(nonatomic,strong) NMAvatarPicker *picker;
@property(nonatomic) BOOL picking;
@end
@implementation NMGroupPostComposer
- (instancetype)initWithGroup:(NSInteger)group kind:(NSString *)kind photo:(NSString *)photo published:(void (^)(void))published {
 if((self=[super initWithTitle:[kind isEqual:@"introduction"]?NML(@"Introduce yourself"):NML(@"Share with your group") build:^(NMContentSheet *sheet){}])){_groupID=group;_kind=kind.copy;_photoURL=photo.copy;_published=[published copy];}return self;
}
- (void)viewDidLoad {
 [super viewDidLoad];self.view.accessibilityIdentifier=@"numie.native.groupPostComposer";__weak typeof(self) w=self;
 if([self.kind isEqual:@"photo"]){
  self.preview=NMImageView.new;self.preview.layer.cornerRadius=16;self.preview.clipsToBounds=YES;self.preview.contentMode=UIViewContentModeScaleAspectFill;self.preview.accessibilityIdentifier=@"numie.groupPost.photoPreview";[self.preview.heightAnchor constraintEqualToConstant:190].active=YES;[self.form addArrangedSubview:self.preview];[self.preview loadPath:self.photoURL];
  self.choose=[NMButton button:NML(@"Choose another photo") symbol:@"photo" action:^{[w choosePhoto];}];[self.form addArrangedSubview:self.choose];
 }
 self.text=UITextView.new;self.text.delegate=self;self.text.font=[UIFont systemFontOfSize:16];self.text.layer.cornerRadius=16;self.text.backgroundColor=NMColor(0xfff7f2);self.text.textContainerInset=UIEdgeInsetsMake(12,12,12,12);self.text.accessibilityLabel=NML(@"Post text");NMInstallKeyboardAccessory(self.text);[self.text.heightAnchor constraintEqualToConstant:140].active=YES;[self.form addArrangedSubview:self.text];
 self.counter=NMLabel(@"0 / 2000",12,UIFontWeightRegular);[self.form addArrangedSubview:self.counter];
 UILabel *hint=NMLabel([self.kind isEqual:@"announcement"]?NML(@"Group updates appear in the mailing list and notify members who opted in."):NML(@"Be kind. Share a thought, a photo or a little about yourself. Up to 2,000 characters."),13,UIFontWeightRegular);hint.textColor=NMColor(0xa28b85);[self.form addArrangedSubview:hint];
 self.failure=NMLabel(@"",13,UIFontWeightRegular);self.failure.textColor=NMAccent();[self.form addArrangedSubview:self.failure];
 self.post=[NMButton button:NML(@"Post") symbol:nil action:^{[w publish];}];self.post.gradient=YES;[self.footer addArrangedSubview:self.post];[self updateControls];
}
- (BOOL)hasUnsavedChanges {return self.submitting||self.picking||self.text.text.length>0||self.photoURL.length>0;}
- (void)choosePhoto {
 if(self.submitting||self.picking)return;self.picking=YES;[self.view endEditing:YES];[self updateControls];self.picker=NMAvatarPicker.new;__weak typeof(self) w=self;
 [self.picker startEventPhotoIn:self completion:^(NSDictionary *result,NSString *error){w.picking=NO;if(error)w.failure.text=error;else if(NMString(result[@"photoURL"]).length){w.photoURL=result[@"photoURL"];[w.preview loadPath:w.photoURL];w.failure.text=@"";}[w updateControls];}];
}
- (BOOL)textView:(UITextView *)view shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {return NMTextReplacementAllowed(view.text?:@"",range,text,2000,view.markedTextRange!=nil);}
- (void)textViewDidChange:(UITextView *)textView {[self updateControls];}
- (void)updateControls {
 BOOL busy=self.submitting||self.picking;self.choose.enabled=!busy;self.choose.loading=self.picking;self.text.editable=!busy;self.post.loading=self.submitting;
 NSString *body=[self.text.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];self.post.enabled=!busy&&body.length<=2000&&(body.length||self.photoURL.length);self.counter.text=[NSString stringWithFormat:@"%lu / 2000",(unsigned long)self.text.text.length];
}
- (void)publish {
 if(!self.post.enabled||self.submitting||self.picking)return;[self.view endEditing:YES];
 NSDictionary *payload=@{@"kind":self.kind,@"body":[self.text.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet],@"url":self.photoURL?:@""};
 if(![payload isEqual:self.lastPayload]){self.requestID=NSUUID.UUID.UUIDString;self.lastPayload=payload;}
 NSMutableDictionary *values=payload.mutableCopy;values[@"clientId"]=self.requestID;self.submitting=YES;self.failure.text=@"";[self updateControls];__weak typeof(self) w=self;
 [NMGroupFeaturesRepository.new saveGroup:self.groupID component:@"entries" method:@"POST" values:values completion:^(NSDictionary *result,NSError *error){w.submitting=NO;[w updateControls];if(error){w.failure.text=error.localizedDescription;return;}[w closeThen:^{if(w.published)w.published();}];}];
}
@end
