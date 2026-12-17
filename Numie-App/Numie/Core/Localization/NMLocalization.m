#import "NMLocalization.h"
NSNotificationName const NMLanguageDidChangeNotification = @"Numie.LanguageDidChange";
static NSString *const NMLanguagePreference = @"Numie.InterfaceLanguage";
NSString *NMAppLanguage(void) {
    NSString *saved = [NSUserDefaults.standardUserDefaults stringForKey:NMLanguagePreference];
    if (saved.length && [@[@"es", @"en", @"zh-Hans"] containsObject:saved]) return saved;
    return @"es";
}
NSLocale *NMAppLocale(void) {
    NSString *language = NMAppLanguage();
    return [NSLocale localeWithLocaleIdentifier:[language isEqual:@"zh-Hans"] ? @"zh_CN" : [language isEqual:@"es"] ? @"es_ES" : @"en_US"];
}
NSString *NML(NSString *source) {
    if (!source.length || [NMAppLanguage() isEqual:@"en"]) return source;
    static NSDictionary<NSString *, NSBundle *> *bundles;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableDictionary *localized = NSMutableDictionary.new;
        for (NSString *language in @[@"zh-Hans", @"es"]) {
            NSString *path = [NSBundle.mainBundle pathForResource:language ofType:@"lproj"];
            if (path) localized[language] = [NSBundle bundleWithPath:path];
        }
        bundles = localized.copy;
    });
    return [bundles[NMAppLanguage()] localizedStringForKey:source value:source table:@"Localizable"] ?: source;
}
void NMSetAppLanguage(NSString *language) {
    if (!NSThread.isMainThread) {dispatch_async(dispatch_get_main_queue(), ^{ NMSetAppLanguage(language); }); return;}
    if (![@[@"es", @"en", @"zh-Hans"] containsObject:language] || [NMAppLanguage() isEqual:language]) return;
    [NSUserDefaults.standardUserDefaults setObject:language forKey:NMLanguagePreference];
    [NSNotificationCenter.defaultCenter postNotificationName:NMLanguageDidChangeNotification object:nil];
}
