#import "NMLocalization.h"
#import "NMActionSheet.h"
#import "NMKeyboardAccessory.h"
#import "NMContentSheet.h"
#import "NMContentViewControllers.h"
#import "NMContentViewModels.h"
@interface NMContentComposerViewController () <UITextViewDelegate>
@property(nonatomic) BOOL focusedComment;
@property(nonatomic, strong) NMContentComposerViewModel *model;
@property(nonatomic, strong) UITextView *input;
@property(nonatomic, strong) NMButton *submitButton, *reasonButton;
@property(nonatomic, strong) UILabel *errorLabel, *counter;
@end
@implementation NMContentComposerViewController
- (instancetype)initWithMode:(NSString *)m target:(NSString *)t identifier:(NSInteger)i {
    if ((self = [super init]))
        _model = [[NMContentComposerViewModel alloc] initWithMode:m target:t identifier:i];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    NSString *mode = self.model.mode;
    self.view.accessibilityIdentifier = [@"numie.native.compose." stringByAppendingString:mode];
    [self buildFormWithTitle:[mode isEqual:@"comment"]    ? NML(@"Write a comment")
                             : [mode isEqual:@"feedback"] ? NML(@"Send feedback")
                                                          : NML(@"Report")
                       close:NO];
    self.scroll.delaysContentTouches = NO;
    __weak typeof(self) w = self;
    if ([mode isEqual:@"report"]) {
        self.reasonButton = [NMButton
            button:NML(@"Spam")
            symbol:@"flag"
            action:^{
                NSArray *keys =
                            @[ @"spam", @"harassment", @"sexual_content", @"violence", @"fraud", @"privacy", @"other" ],
                        *labels =
                            @[ @"Spam", @"Harassment", @"Sexual content", @"Violence", @"Fraud", @"Privacy", @"Other" ];
                [w.view endEditing:YES];
                NSMutableArray *actions=NSMutableArray.new;
                for(NSUInteger i=0;i<labels.count;i++)[actions addObject:[NMActionSheetAction action:NML(labels[i]) detail:@"" symbol:@"flag" handler:^{w.model.reason=keys[i];[w.reasonButton setTitle:NML(labels[i]) forState:UIControlStateNormal];}]];
                [NMActionSheet presentFrom:w title:NML(@"Report reason") subtitle:NML(@"Choose the reason that best describes the issue.") actions:actions identifier:@"numie.report.reasons"];
            }];
        self.reasonButton.accessibilityLabel = NML(@"Report reason");
        [self.form addArrangedSubview:self.reasonButton];
    }
    [self.form addArrangedSubview:NMLabel([mode isEqual:@"comment"] ? NML(@"Share your thoughts with the community.")
                                          : [mode isEqual:@"feedback"]
                                              ? NML(@"Tell us how we can improve Numie.")
                                              : NML(@"Tell us what happened. Your report will be reviewed by our team."),
                                          15, UIFontWeightRegular)];
    if(self.replyName.length && [mode isEqual:@"comment"]){
        UILabel *recipient=NMLabel([NSString stringWithFormat:NML(@"Replying to @%@"),self.replyName],15,UIFontWeightSemibold);
        recipient.textColor=NMAccent();recipient.accessibilityIdentifier=@"numie.comment.replyRecipient";
        [self.form addArrangedSubview:recipient];
    }
    self.input = UITextView.new;
    NMInstallKeyboardAccessory(self.input);
    self.input.text=self.initialText?:@"";
    self.model.text=[self.replyPrefix stringByAppendingString:self.input.text];
    self.input.delegate = self;
    self.input.font = [UIFont systemFontOfSize:16];
    self.input.backgroundColor = NMColor(0xf5f4f3);
    self.input.layer.cornerRadius = 18;
    self.input.textContainerInset = UIEdgeInsetsMake(15, 12, 15, 12);
    self.input.accessibilityLabel = [mode isEqual:@"comment"] ? NML(@"Comment") : NML(@"Details");
    [self.input.heightAnchor constraintEqualToConstant:190].active = YES;
    [self.form addArrangedSubview:self.input];
    self.counter = NMLabel(@"0 / 2000", 11, UIFontWeightRegular);
    [self.form addArrangedSubview:self.counter];
    self.errorLabel = NMLabel(@"", 13, UIFontWeightRegular);
    self.errorLabel.textColor = NMAccent();
    self.errorLabel.accessibilityIdentifier = @"numie.content.error";
    [self.form addArrangedSubview:self.errorLabel];
    self.submitButton =
        [NMButton button:[mode isEqual:@"comment"] ? NML(@"Post comment") : NML(@"Submit")
                  symbol:nil
                  action:^{
                      [w.view endEditing:YES];
                      [w.model submit:^(BOOL ok) {
                          if (ok) {
                              if ([w.model.mode isEqual:@"comment"])
                                  [w finishEditing];
                              else {
                                  UIAlertController *a = [UIAlertController
                                      alertControllerWithTitle:NML(@"Submitted")
                                                       message:NML(@"Thank you. Our team will review your submission.")
                                                preferredStyle:UIAlertControllerStyleAlert];
                                  [a addAction:[UIAlertAction actionWithTitle:NML(@"Done")
                                                                        style:UIAlertActionStyleDefault
                                                                      handler:^(UIAlertAction *x) {
                                                                          [w finishEditing];
                                                                      }]];
                                  [w presentViewController:a animated:YES completion:nil];
                              }
                          }
                      }];
                  }];
    self.submitButton.gradient = YES;
    [self.footer addArrangedSubview:self.submitButton];
    self.model.onChange = ^{
        [w updateControls];
    };
    [self updateControls];
}
- (void)viewDidAppear:(BOOL)animated {
 [super viewDidAppear:animated];
 if(!self.focusedComment&&[self.model.mode isEqual:@"comment"]){self.focusedComment=YES;[self.input becomeFirstResponder];self.input.selectedRange=NSMakeRange(self.input.text.length,0);}
}
- (NSString *)replyPrefix {return self.replyName.length && [self.model.mode isEqual:@"comment"] ? [NSString stringWithFormat:@"@%@ ",self.replyName] : @"";}
- (BOOL)hasUnsavedChanges {
    return !self.model.completed && (self.model.working || (self.input.text.length > 0 && ![self.input.text isEqual:(self.initialText?:@"")]));
}
- (void)requestBack {
    if (self.model.working) {
        [NMToast show:NML(@"Please wait for your submission to finish.") inViewController:self];
        return;
    }
    [super requestBack];
}
- (BOOL)textView:(UITextView *)view shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    return NMTextReplacementAllowed(view.text ?: @"", range, text, 2000-MIN(2000,self.replyPrefix.length), view.markedTextRange != nil);
}
- (void)textViewDidChange:(UITextView *)textView {
    self.model.text = [self.replyPrefix stringByAppendingString:textView.text];
    [self updateControls];
}
- (void)updateControls {
    self.submitButton.enabled = self.model.valid && (!self.replyName.length || [self.input.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length>0) && ([self.model.mode isEqual:@"report"] || !self.initialText.length || ![[self.model.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] isEqual:[self.initialText stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]]);
    self.input.editable = !self.model.working;
    self.reasonButton.enabled = !self.model.working;
    self.counter.text = [NSString stringWithFormat:@"%lu / 2000", (unsigned long)self.model.text.length];
    self.errorLabel.text = self.model.error.localizedDescription ?: @"";
    self.errorLabel.hidden = !self.model.error;
}
@end
