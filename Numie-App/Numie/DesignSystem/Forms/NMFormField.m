#import "NMLocalization.h"
#import "NMKeyboardAccessory.h"
#import "NMFormField.h"
#import "NMDesign.h"
@interface NMFormField ()
@property(nonatomic, strong, readwrite) UITextField *input;
@property(nonatomic, strong) UIButton *visibility;
@end
@implementation NMFormField
- (instancetype)initWithLabel:(NSString *)label placeholder:(NSString *)placeholder password:(BOOL)password {
    if ((self = [super initWithFrame:CGRectZero])) {
        self.axis = UILayoutConstraintAxisVertical;
        self.spacing = 10;
        _maximumLength = password ? 128 : 254;
        [self addArrangedSubview:NMLabel(label, 13, UIFontWeightSemibold)];
        _input = UITextField.new;
        _input.delegate = self;
        NMInstallKeyboardAccessory(_input);
        _input.font = [UIFont systemFontOfSize:16];
        _input.backgroundColor = NMColor(0xf5f4f4);
        _input.layer.cornerRadius = 16;
        _input.placeholder = placeholder;
        _input.accessibilityLabel = label;
        _input.clearButtonMode = password ? UITextFieldViewModeNever : UITextFieldViewModeWhileEditing;
        UIView *inset = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 16, 1)];
        _input.leftView = inset;
        _input.leftViewMode = UITextFieldViewModeAlways;
        [_input.heightAnchor constraintEqualToConstant:56].active = YES;
        [_input addTarget:self action:@selector(changed) forControlEvents:UIControlEventEditingChanged];
        if (password) {
            _input.secureTextEntry = YES;
            _input.textContentType = UITextContentTypePassword;
            _input.autocapitalizationType = UITextAutocapitalizationTypeNone;
            _input.autocorrectionType = UITextAutocorrectionTypeNo;
            _visibility = [UIButton buttonWithType:UIButtonTypeSystem];
            _visibility.frame = CGRectMake(0, 0, 48, 56);
            _visibility.tintColor = NMAccent();
            _visibility.accessibilityLabel = NML(@"Show password");
            [_visibility setImage:[UIImage systemImageNamed:@"eye"] forState:UIControlStateNormal];
            [_visibility addTarget:self action:@selector(togglePassword) forControlEvents:UIControlEventTouchUpInside];
            _input.rightView = _visibility;
            _input.rightViewMode = UITextFieldViewModeAlways;
        }
        [self addArrangedSubview:_input];
    }
    return self;
}
- (void)changed {
    if (self.onChange)
        self.onChange(self.input.text ?: @"");
}
- (void)togglePassword {
    UITextField *field = self.input;
    NSString *text = field.text ?: @"";
    BOOL active = field.isFirstResponder;
    UITextRange *selection = field.selectedTextRange;
    NSInteger start =
        selection ? [field offsetFromPosition:field.beginningOfDocument toPosition:selection.start] : text.length;
    NSInteger end =
        selection ? [field offsetFromPosition:field.beginningOfDocument toPosition:selection.end] : text.length;
    field.secureTextEntry = !field.secureTextEntry;
    field.text = text;
    if (active) {
        [field becomeFirstResponder];
        UITextPosition *a = [field positionFromPosition:field.beginningOfDocument offset:MIN(start, text.length)],
                       *b = [field positionFromPosition:field.beginningOfDocument offset:MIN(end, text.length)];
        if (a && b)
            field.selectedTextRange = [field textRangeFromPosition:a toPosition:b];
    }
    self.visibility.accessibilityLabel = field.secureTextEntry ? NML(@"Show password") : NML(@"Hide password");
    [self.visibility setImage:[UIImage systemImageNamed:field.secureTextEntry ? @"eye" : @"eye.slash"]
                     forState:UIControlStateNormal];
}
- (BOOL)textField:(UITextField *)field
    shouldChangeCharactersInRange:(NSRange)range
                replacementString:(NSString *)string {
    return NMTextReplacementAllowed(field.text ?: @"", range, string, self.maximumLength, field.markedTextRange != nil);
}
- (BOOL)textFieldShouldReturn:(UITextField *)field {
    if (self.nextInput)
        [self.nextInput becomeFirstResponder];
    else if (self.onReturn)
        self.onReturn();
    else
        [field resignFirstResponder];
    return YES;
}
@end
