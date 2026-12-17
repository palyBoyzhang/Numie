#import "NMLocalization.h"
#import "NMKeyboardAccessory.h"
#import "NMDesign.h"
void NMInstallKeyboardAccessory(UIResponder *input) {
    if (![input isKindOfClass:UITextField.class] && ![input isKindOfClass:UITextView.class]) return;
    UIView *existing=[input isKindOfClass:UITextField.class]?((UITextField *)input).inputAccessoryView:((UITextView *)input).inputAccessoryView;
    if (existing) return;
    UIToolbar *bar=[[UIToolbar alloc]initWithFrame:CGRectMake(0,0,320,44)];
    bar.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    bar.tintColor=NMAccent(); bar.accessibilityIdentifier=@"numie.keyboard.accessory";
    UIBarButtonItem *done=[[UIBarButtonItem alloc]initWithTitle:NML(@"Done") style:UIBarButtonItemStyleDone target:input action:@selector(resignFirstResponder)];
    done.accessibilityLabel=NML(@"Done");
    bar.items=@[[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil],done];
    if ([input isKindOfClass:UITextField.class]) ((UITextField *)input).inputAccessoryView=bar;
    else ((UITextView *)input).inputAccessoryView=bar;
}
BOOL NMTextReplacementAllowed(NSString *value, NSRange range, NSString *replacement, NSUInteger maximum, BOOL composing) {
    if (range.location>value.length || range.length>value.length-range.location) return NO;
    NSUInteger resulting=value.length-range.length+replacement.length;
    return composing || resulting<=maximum || resulting<value.length;
}
