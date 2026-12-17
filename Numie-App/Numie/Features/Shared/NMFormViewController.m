#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMFormViewController.h"
@interface NMFormViewController ()
@property(nonatomic, strong, readwrite) UIScrollView *scroll;
@property(nonatomic, strong, readwrite) UIStackView *form, *footer;
@end
@implementation NMFormViewController
- (void)buildFormWithTitle:(NSString *)title close:(BOOL)close {
    [self configureTitle:title close:close];
    self.scroll = NMContentScrollView.new;
    self.scroll.delaysContentTouches = NO;
    self.scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.footer = NMStack(UILayoutConstraintAxisVertical, 10);
    [self.view addSubview:self.scroll];
    [self.view addSubview:self.footer];
    NSLayoutConstraint *emptyFooter = [self.footer.heightAnchor constraintEqualToConstant:0];
    emptyFooter.priority = UILayoutPriorityFittingSizeLevel;
    emptyFooter.active = YES;
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.footer.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.footer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [self.footer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [self.footer.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor constant:-16],
        [self.scroll.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],
        [self.scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scroll.bottomAnchor constraintEqualToAnchor:self.footer.topAnchor constant:-12]
    ]];
    self.form = NMStack(UILayoutConstraintAxisVertical, 18);
    [self.scroll addSubview:self.form];
    self.form.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.form.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor constant:20],
        [self.form.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor constant:20],
        [self.form.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor constant:-20],
        [self.form.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [self.form.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor constant:-40]
    ]];
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(focusChanged:)
                                               name:UITextFieldTextDidBeginEditingNotification
                                             object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(focusChanged:)
                                               name:UITextViewTextDidBeginEditingNotification
                                             object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(textEdited:) name:UITextViewTextDidChangeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(keyboardChanged:)
                                               name:UIKeyboardWillChangeFrameNotification
                                             object:nil];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    self.presentationController.delegate = self;
    self.view.accessibilityViewIsModal = self.presentingViewController != nil;
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)focusChanged:(NSNotification *)notification {
    if ([(UIView *)notification.object isDescendantOfView:self.view])
        dispatch_async(dispatch_get_main_queue(), ^{
            [self revealFocusedInput];
        });
}
- (void)textEdited:(NSNotification *)notification {
    if ([(UIView *)notification.object isDescendantOfView:self.scroll]) [self revealFocusedInput];
}
- (UIView *)focusedView:(UIView *)view {
    if (view.isFirstResponder)
        return view;
    for (UIView *child in view.subviews) {
        UIView *found = [self focusedView:child];
        if (found)
            return found;
    }
    return nil;
}
- (void)revealFocusedInput {
    UIView *input = [self focusedView:self.scroll];
    if (!input)
        return;
    CGRect rect = [input convertRect:input.bounds toView:self.scroll];
    if ([input isKindOfClass:UITextView.class]) {
        UITextView *text=(UITextView *)input;
        UITextPosition *position=text.selectedTextRange.end;
        if (position) {
            [text scrollRangeToVisible:text.selectedRange];
            rect=[text convertRect:[text caretRectForPosition:position] toView:self.scroll];
            rect.size.width=MAX(20,rect.size.width);
        }
    }
    rect.size.height = MIN(rect.size.height, MAX(30, self.scroll.bounds.size.height - 24));
    rect = CGRectInset(rect, -8, -10);
    [self.scroll scrollRectToVisible:rect animated:NO];
}
- (void)keyboardChanged:(NSNotification *)notification {
    if (!self.view.window) return;
    NSTimeInterval duration = [notification.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    UIViewAnimationOptions options=([notification.userInfo[UIKeyboardAnimationCurveUserInfoKey] unsignedIntegerValue]<<16)
        | UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction;
    [UIView animateWithDuration:duration delay:0 options:options animations:^{
        [self.view layoutIfNeeded];
        [self revealFocusedInput];
    } completion:nil];
}

- (BOOL)hasUnsavedChanges {
    return self.submitting || (self.dirtyCheck && self.dirtyCheck());
}
- (void)goBack {
    [self requestBack];
}
- (void)requestBack {
    if (self.submitting) {
        [NMToast show:NML(@"Please wait for your changes to finish.") inViewController:self];
        return;
    }
    if (self.navigationController.transitionCoordinator || self.presentedViewController)
        return;
    if (self.hasUnsavedChanges) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:NML(@"Discard changes?")
                                                                       message:NML(@"Your unsaved changes will be lost.")
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:NML(@"Keep editing") style:UIAlertActionStyleCancel handler:nil]];
        __weak typeof(self) weakSelf = self;
        [alert addAction:[UIAlertAction actionWithTitle:NML(@"Discard")
                                                  style:UIAlertActionStyleDestructive
                                                handler:^(UIAlertAction *a) {
                                                    weakSelf.dirtyCheck = nil;
                                                    dispatch_async(dispatch_get_main_queue(), ^{
                                                        [weakSelf finishEditing];
                                                    });
                                                }]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    [self finishEditing];
}
- (void)finishEditing {
    [self.view endEditing:YES];
    [super goBack];
}
- (BOOL)presentationControllerShouldDismiss:(UIPresentationController *)presentationController {
    return !self.hasUnsavedChanges;
}
- (void)presentationControllerDidAttemptToDismiss:(UIPresentationController *)presentationController {
    [self requestBack];
}
@end
