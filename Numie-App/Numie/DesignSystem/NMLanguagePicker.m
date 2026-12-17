#import "NMLanguagePicker.h"
#import "NMActionSheet.h"
#import "NMLocalization.h"
void NMPresentLanguagePicker(UIViewController *source) {
    [source.view endEditing:YES];
    NSMutableArray *actions = NSMutableArray.new;
    for (NSArray<NSString *> *option in @[@[@"es", @"Español"], @[@"en", @"English"], @[@"zh-Hans", @"简体中文"]]) {
        [actions addObject:[NMActionSheetAction action:option[1]
            detail:[NMAppLanguage() isEqual:option[0]] ? NML(@"Selected") : @""
            symbol:@"globe" handler:^{ NMSetAppLanguage(option[0]); }]];
    }
    [NMActionSheet presentFrom:source title:NML(@"App language") subtitle:NML(@"Choose the language for app screens. Community content stays in its original language.") actions:actions identifier:@"numie.settings.language"];
}
