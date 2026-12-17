#import "NMLocalization.h"
#import "NMKeyboardAccessory.h"
#import "NMGroupWelcomeViewController.h"
#import "NMGroupWelcomeViewModel.h"
#import "NMContentSheet.h"
#import "NMRouter.h"
#import "NMCommunityViewControllers.h"
@interface NMGroupWelcomeEditorViewController () <UITextViewDelegate>
@property(nonatomic,strong) NMGroupWelcomeViewModel *model;
@property(nonatomic,strong) UITextView *input;
@property(nonatomic,strong) UILabel *placeholder, *counter, *failure;
@property(nonatomic,strong) NMPageStateView *state;
@property(nonatomic,strong) UIStackView *fields;
@property(nonatomic,strong) NMButton *saveButton, *previewButton;
@property(nonatomic) BOOL initializedText;
@end
@implementation NMGroupWelcomeEditorViewController
- (instancetype)initWithGroup:(NSInteger)group { if ((self=[super init])) _model=[[NMGroupWelcomeViewModel alloc]initWithGroup:group notification:0 editing:YES]; return self; }
- (void)viewDidLoad {
    [super viewDidLoad]; [self buildFormWithTitle:NML(@"Welcome message") close:NO];
    self.view.accessibilityIdentifier=@"numie.native.groupWelcomeEditor";
    self.state=NMPageStateView.new; [self.form addArrangedSubview:self.state];
    self.fields=NMStack(UILayoutConstraintAxisVertical,12); [self.form addArrangedSubview:self.fields];
    [self.fields addArrangedSubview:NMLabel(NML(@"A warm start"),25,UIFontWeightBold)];
    UILabel *help=NMLabel(NML(@"Introduce your community, share a few guidelines, and help new members feel at home."),14,UIFontWeightRegular);
    help.textColor=NMColor(0x96857e); [self.fields addArrangedSubview:help];
    [self.fields addArrangedSubview:NMLabel(NML(@"Welcome message to new members"),14,UIFontWeightSemibold)];
    self.input=UITextView.new; self.input.delegate=self;
    self.input.accessibilityLabel=NML(@"Welcome message to new members");
    self.input.font=[UIFont systemFontOfSize:16]; self.input.textColor=NMColor(0x242425);
    self.input.backgroundColor=NMColor(0xfff8f5); self.input.layer.cornerRadius=16;
    self.input.layer.borderWidth=1; self.input.layer.borderColor=NMColor(0xf0e5df).CGColor;
    self.input.textContainerInset=UIEdgeInsetsMake(14,12,14,12);
    NMInstallKeyboardAccessory(self.input);
    [self.input.heightAnchor constraintEqualToConstant:240].active=YES;
    [self.fields addArrangedSubview:self.input];
    self.placeholder=NMLabel(NML(@"Give a warm welcome! A personal note helps new members feel valued and connected."),16,UIFontWeightRegular);
    self.placeholder.textColor=NMColor(0x96857e); self.placeholder.userInteractionEnabled=NO;
    self.placeholder.isAccessibilityElement=NO; [self.input addSubview:self.placeholder];
    self.placeholder.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.placeholder.topAnchor constraintEqualToAnchor:self.input.topAnchor constant:14],
        [self.placeholder.leadingAnchor constraintEqualToAnchor:self.input.leadingAnchor constant:17],
        [self.placeholder.widthAnchor constraintEqualToAnchor:self.input.widthAnchor constant:-34]]];
    self.counter=NMLabel(@"",12,UIFontWeightRegular); self.counter.textAlignment=NSTextAlignmentRight;
    self.counter.textColor=NMColor(0x96857e); [self.fields addArrangedSubview:self.counter];
    [self.fields addArrangedSubview:NMLabel(NML(@"Sent after someone joins, is approved, or accepts an invitation. Changes apply to future members. Leave it blank to turn off welcome messages."),13,UIFontWeightRegular)];
    __weak typeof(self) w=self;
    self.previewButton=[NMButton button:NML(@"Preview message") symbol:@"eye" action:^{ [w preview]; }];
    [self.fields addArrangedSubview:self.previewButton];
    self.failure=NMLabel(@"",13,UIFontWeightRegular); self.failure.textColor=NMAccent();
    self.failure.accessibilityIdentifier=@"numie.groupWelcome.error"; [self.footer addArrangedSubview:self.failure];
    self.saveButton=[NMButton button:NML(@"Save message") symbol:nil action:^{
        [w.model save:^(BOOL success) { if (success) { [NMToast show:NML(@"Welcome message saved") inViewController:w]; [w.navigationController popViewControllerAnimated:YES]; } }];
    }];
    self.saveButton.gradient=YES; [self.footer addArrangedSubview:self.saveButton];
    self.dirtyCheck=^BOOL { return w.model.dirty; };
    self.model.onChange=^{ [w updateControls]; };
    [self updateControls]; [self.model load];
}
- (void)updateControls {
    self.submitting=self.model.working;
    self.fields.hidden=!self.model.loaded;
    self.state.hidden=self.model.loaded;
    if (!self.model.loaded) {
        if (self.model.error) { __weak typeof(self) w=self; [self.state showMessage:self.model.error.localizedDescription retry:^{ [w.model load]; }]; }
        else [self.state showLoading];
    }
    if (self.model.loaded && !self.initializedText) { self.input.text=self.model.text; self.initializedText=YES; }
    self.input.editable=self.model.loaded && !self.model.working;
    self.counter.textColor=self.model.text.length>2000?NMAccent():NMColor(0x96857e);
    self.counter.text=[NSString stringWithFormat:@"%lu / 2,000",(unsigned long)self.model.text.length];
    self.placeholder.hidden=self.model.text.length>0;
    self.failure.text=self.model.error.localizedDescription ?: @""; self.failure.hidden=!self.model.error || !self.model.loaded;
    self.saveButton.enabled=self.model.valid && self.model.dirty;
    [self.saveButton setTitle:self.model.working?NML(@"Saving…"):NML(@"Save message") forState:UIControlStateNormal];
    self.previewButton.enabled=self.model.loaded && !self.model.working && self.model.text.length>0;
}
- (void)textViewDidChange:(UITextView *)view { [self.model changeText:view.text]; }
- (BOOL)textView:(UITextView *)view shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    return NMTextReplacementAllowed(view.text ?: @"", range, text, 2000, view.markedTextRange != nil);
}
- (void)preview {
    [self.view endEditing:YES];
    NSString *message=self.model.text, *name=self.model.groupName;
    NMContentSheet *sheet=[[NMContentSheet alloc]initWithTitle:NML(@"Message preview") build:^(NMContentSheet *sheet) {
        [sheet.form addArrangedSubview:NMLabel([NML(@"Welcome to ") stringByAppendingString:name],25,UIFontWeightBold)];
        [sheet.form addArrangedSubview:NMLabel(NML(@"A note from your organizer"),13,UIFontWeightRegular)];
        [sheet.form addArrangedSubview:NMLabel(message,16,UIFontWeightRegular)];
    }];
    NMPresentSheet(self,sheet);
}
@end

@interface NMGroupWelcomeViewController ()
@property(nonatomic,strong) NMGroupWelcomeViewModel *model;
@property(nonatomic) NSInteger renderedID;
@property(nonatomic,strong) NMButton *openButton, *readButton;
@property(nonatomic,strong) UILabel *readFailure;
@end
@implementation NMGroupWelcomeViewController
- (instancetype)initWithGroup:(NSInteger)group notification:(NSInteger)notice { if ((self=[super init])) _model=[[NMGroupWelcomeViewModel alloc]initWithGroup:group notification:notice editing:NO]; return self; }
- (void)viewDidLoad {
    [super viewDidLoad]; [self buildFormWithTitle:NML(@"Welcome") close:NO];
    self.view.accessibilityIdentifier=@"numie.native.groupWelcome";
    __weak typeof(self) w=self;
    self.model.onChange=^{ [w performContentUpdate:^{ [w render]; }]; };
    self.openButton=[NMButton button:NML(@"Explore this group") symbol:@"arrow.right" action:^{
        NSArray *controllers=w.navigationController.viewControllers;
        UIViewController *previous=controllers.count>=2?controllers[controllers.count-2]:nil;
        if ([previous isKindOfClass:NMGroupViewController.class] && [(NMGroupViewController *)previous showsGroup:w.model.groupID]) {
            [w.navigationController popViewControllerAnimated:YES]; return;
        }
        [NMRouter openRoute:@"group" parameters:@{@"id":@(w.model.groupID)} from:w modal:NO];
    }];
    self.openButton.gradient=YES; [self.footer addArrangedSubview:self.openButton];
    self.readFailure=NMLabel(@"",12,UIFontWeightRegular); self.readFailure.textColor=NMAccent();
    [self.footer addArrangedSubview:self.readFailure];
    self.readButton=[NMButton button:NML(@"Mark as read") symbol:nil action:^{ [w.model markRead]; }];
    [self.footer addArrangedSubview:self.readButton];
    [self render]; [self.model load];
}
- (void)render {
    self.openButton.hidden=!self.model.loaded;
    self.readFailure.hidden=!self.model.readError;
    self.readFailure.text=self.model.readError.localizedDescription ?: @"";
    // Marking read is silent on success; keep the reading area still during the request.
    self.readButton.hidden=!self.model.readError;
    self.readButton.enabled=!self.model.markingRead;
    [self.readButton setTitle:self.model.markingRead?NML(@"Marking as read…"):NML(@"Mark as read") forState:UIControlStateNormal];
    if (self.model.loaded && self.renderedID==NMInteger(self.model.delivery[@"id"])) return;
    for (UIView *v in self.form.arrangedSubviews) [v removeFromSuperview];
    if (!self.model.loaded) {
        NMPageStateView *state=NMPageStateView.new;
        __weak typeof(self) w=self;
        if (self.model.error) [state showMessage:self.model.error.localizedDescription retry:^{ [w.model load]; }];
        else [state showLoading];
        [self.form addArrangedSubview:state]; return;
    }
    self.renderedID=NMInteger(self.model.delivery[@"id"]);
    UILabel *spark=NMLabel(@"✧",48,UIFontWeightRegular); spark.textColor=NMAccent(); [self.form addArrangedSubview:spark];
    [self.form addArrangedSubview:NMLabel(NMString(self.model.delivery[@"title"]),27,UIFontWeightBold)];
    UILabel *subtitle=NMLabel(NML(@"A note from your organizer"),14,UIFontWeightRegular); subtitle.textColor=NMColor(0x96857e);
    [self.form addArrangedSubview:subtitle];
    UIView *card=UIView.new; card.backgroundColor=NMColor(0xfff8f5); card.layer.cornerRadius=20;
    UILabel *body=NMLabel(self.model.text,16,UIFontWeightRegular);
    NSMutableParagraphStyle *paragraph=NSMutableParagraphStyle.new; paragraph.lineSpacing=5;
    body.attributedText=[[NSAttributedString alloc]initWithString:self.model.text attributes:@{NSParagraphStyleAttributeName:paragraph}];
    [card addSubview:body]; NMPin(body,card,UIEdgeInsetsMake(20,18,20,18)); [self.form addArrangedSubview:card];
}
@end
