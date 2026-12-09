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
    [self buildFormWithTitle:[mode isEqual:@"comment"]    ? @"Write a comment"
                             : [mode isEqual:@"feedback"] ? @"Send feedback"
                                                          : @"Report"
                       close:NO];
    self.scroll.delaysContentTouches = NO;
    __weak typeof(self) w = self;
    if ([mode isEqual:@"report"]) {
        self.reasonButton = [NMButton
            button:@"Spam"
            symbol:@"flag"
            action:^{
                NSArray *keys =
                            @[ @"spam", @"harassment", @"sexual_content", @"violence", @"fraud", @"privacy", @"other" ],
                        *labels =
                            @[ @"Spam", @"Harassment", @"Sexual content", @"Violence", @"Fraud", @"Privacy", @"Other" ];
                [w.view endEditing:YES];
                NSMutableArray *actions=NSMutableArray.new;
                for(NSUInteger i=0;i<labels.count;i++)[actions addObject:[NMActionSheetAction action:labels[i] detail:@"" symbol:@"flag" handler:^{w.model.reason=keys[i];[w.reasonButton setTitle:labels[i] forState:UIControlStateNormal];}]];
                [NMActionSheet presentFrom:w title:@"Report reason" subtitle:@"Choose the reason that best describes the issue." actions:actions identifier:@"numie.report.reasons"];
            }];
        self.reasonButton.accessibilityLabel = @"Report reason";
        [self.form addArrangedSubview:self.reasonButton];
    }
    [self.form addArrangedSubview:NMLabel([mode isEqual:@"comment"] ? @"Share your thoughts with the community."
                                          : [mode isEqual:@"feedback"]
                                              ? @"Tell us how we can improve Numie."
                                              : @"Tell us what happened. Your report will be reviewed by our team.",
                                          15, UIFontWeightRegular)];
    self.input = UITextView.new;
    NMInstallKeyboardAccessory(self.input);
    self.model.text=self.initialText?:@"";self.input.text=self.model.text;
    self.input.delegate = self;
    self.input.font = [UIFont systemFontOfSize:16];
    self.input.backgroundColor = NMColor(0xf5f4f3);
    self.input.layer.cornerRadius = 18;
    self.input.textContainerInset = UIEdgeInsetsMake(15, 12, 15, 12);
    self.input.accessibilityLabel = [mode isEqual:@"comment"] ? @"Comment" : @"Details";
    [self.input.heightAnchor constraintEqualToConstant:190].active = YES;
    [self.form addArrangedSubview:self.input];
    self.counter = NMLabel(@"0 / 2000", 11, UIFontWeightRegular);
    [self.form addArrangedSubview:self.counter];
    self.errorLabel = NMLabel(@"", 13, UIFontWeightRegular);
    self.errorLabel.textColor = NMAccent();
    self.errorLabel.accessibilityIdentifier = @"numie.content.error";
    [self.form addArrangedSubview:self.errorLabel];
    self.submitButton =
        [NMButton button:[mode isEqual:@"comment"] ? @"Post comment" : @"Submit"
                  symbol:nil
                  action:^{
                      [w.view endEditing:YES];
                      [w.model submit:^(BOOL ok) {
                          if (ok) {
                              if ([w.model.mode isEqual:@"comment"])
                                  [w finishEditing];
                              else {
                                  UIAlertController *a = [UIAlertController
                                      alertControllerWithTitle:@"Submitted"
                                                       message:@"Thank you. Our team will review your submission."
                                                preferredStyle:UIAlertControllerStyleAlert];
                                  [a addAction:[UIAlertAction actionWithTitle:@"Done"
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
- (BOOL)hasUnsavedChanges {
    return !self.model.completed && (self.model.working || (self.model.text.length > 0 && ![self.model.text isEqual:(self.initialText?:@"")]));
}
- (void)requestBack {
    if (self.model.working) {
        [NMToast show:@"Please wait for your submission to finish." inViewController:self];
        return;
    }
    [super requestBack];
}
- (BOOL)textView:(UITextView *)view shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    return NMTextReplacementAllowed(view.text ?: @"", range, text, 2000, view.markedTextRange != nil);
}
- (void)textViewDidChange:(UITextView *)textView {
    self.model.text = textView.text;
    [self updateControls];
}
- (void)updateControls {
    self.submitButton.enabled = self.model.valid && (!self.initialText.length || ![[self.model.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] isEqual:[self.initialText stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]]);
    self.input.editable = !self.model.working;
    self.reasonButton.enabled = !self.model.working;
    self.counter.text = [NSString stringWithFormat:@"%lu / 2000", (unsigned long)self.model.text.length];
    self.errorLabel.text = self.model.error.localizedDescription ?: @"";
    self.errorLabel.hidden = !self.model.error;
}
@end
