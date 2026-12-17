#import "NMLocalization.h"
#import "NMLegalViewController.h"
#import "NMRouter.h"
@interface NMLegalViewController ()
@property(nonatomic, copy) NSString *document;
@property(nonatomic, strong) UITextView *text;
@end
@implementation NMLegalViewController
- (instancetype)initWithDocument:(NSString *)document {
    if ((self = [super init]))
        _document = [document isEqual:@"privacy"] ? @"privacy" : @"terms";
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = [@"numie.native.legal." stringByAppendingString:self.document];
    [self configureTitle:[self.document isEqual:@"privacy"] ? NML(@"Privacy Policy") : NML(@"Terms of Service") close:NO];
    self.text = UITextView.new;
    self.text.editable = NO;
    self.text.selectable = YES;
    self.text.backgroundColor = UIColor.whiteColor;
    self.text.accessibilityIdentifier = @"numie.legal.document";
    self.text.textContainerInset = UIEdgeInsetsMake(20, 20, 30, 20);
    self.text.adjustsFontForContentSizeCategory = YES;
    self.text.linkTextAttributes =
        @{NSForegroundColorAttributeName : NMAccent(), NSUnderlineStyleAttributeName : @(NSUnderlineStyleSingle)};
    self.text.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.text];
    [NSLayoutConstraint activateConstraints:@[
        [self.text.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],
        [self.text.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.text.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.text.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]
    ]];
    [self render];
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(render)
                                               name:UIContentSizeCategoryDidChangeNotification
                                             object:nil];
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)render {
    NSString *name = [self.document isEqual:@"privacy"] ? @"privacy-policy" : @"terms-of-service";
    NSString *localizedName = [NMAppLanguage() isEqual:@"en"] ? name : [name stringByAppendingFormat:@".%@", NMAppLanguage()];
    NSURL *url = [NSBundle.mainBundle URLForResource:localizedName withExtension:@"txt" subdirectory:@"NativeResources/Legal"];
    if (!url) url = [NSBundle.mainBundle URLForResource:name withExtension:@"txt" subdirectory:@"NativeResources/Legal"];
    NSString *source = url ? [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:nil] : nil;
    if (!source) {
        self.text.text = NML(@"This document is unavailable. Please try again later.");
        return;
    }
    NSMutableAttributedString *out = NSMutableAttributedString.new;
    for (NSString *raw in [source componentsSeparatedByString:@"\n"]) {
        if (!raw.length)
            continue;
        BOOL title = [raw hasPrefix:@"# "], heading = [raw hasPrefix:@"## "], bullet = [raw hasPrefix:@"- "];
        NSString *line = title     ? [raw substringFromIndex:2]
                         : heading ? [raw substringFromIndex:3]
                         : bullet  ? [@"• " stringByAppendingString:[raw substringFromIndex:2]]
                                   : raw;
        line = [line stringByReplacingOccurrencesOfString:@"[numieSupport@gmail.com](mailto:numieSupport@gmail.com)"
                                               withString:@"numieSupport@gmail.com"];
        UIFont *font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody]
            scaledFontForFont:[UIFont systemFontOfSize:title     ? 25
                                                       : heading ? 18
                                                                 : 15
                                                weight:title || heading ? UIFontWeightBold : UIFontWeightRegular]];
        NSMutableParagraphStyle *style = NSMutableParagraphStyle.new;
        style.lineSpacing = 5;
        style.paragraphSpacing = title ? 18 : heading ? 12 : bullet ? 7 : 16;
        style.paragraphSpacingBefore = heading ? 10 : 0;
        if (bullet)
            style.headIndent = 14;
        NSMutableAttributedString *paragraph =
            [[NSMutableAttributedString alloc] initWithString:[line stringByAppendingString:@"\n"]
                                                   attributes:@{
                                                       NSFontAttributeName : font,
                                                       NSForegroundColorAttributeName : NMColor(0x292525),
                                                       NSParagraphStyleAttributeName : style
                                                   }];
        NSRegularExpression *bold = [NSRegularExpression regularExpressionWithPattern:@"\\*\\*(.*?)\\*\\*"
                                                                              options:0
                                                                                error:nil];
        NSArray *matches = [bold matchesInString:paragraph.string options:0 range:NSMakeRange(0, paragraph.length)];
        for (NSTextCheckingResult *match in matches.reverseObjectEnumerator) {
            NSString *value = [paragraph.string substringWithRange:[match rangeAtIndex:1]];
            [paragraph replaceCharactersInRange:match.range withString:value];
            [paragraph addAttribute:NSFontAttributeName
                              value:[[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody]
                                        scaledFontForFont:[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold]]
                              range:NSMakeRange(match.range.location, value.length)];
        }
        NSRange email = [paragraph.string rangeOfString:@"numieSupport@gmail.com"];
        if (email.location != NSNotFound)
            [paragraph addAttribute:NSLinkAttributeName
                              value:[NSURL URLWithString:@"mailto:numieSupport@gmail.com"]
                              range:email];
        [out appendAttributedString:paragraph];
    }
    self.text.attributedText = out;
}
@end
UIStackView *NMLegalLinks(UIViewController *source) {
    UIStackView *links = NMStack(UILayoutConstraintAxisHorizontal, 8);
    links.distribution = UIStackViewDistributionFillEqually;
    __weak UIViewController *weakSource = source;
    for (NSArray *pair in @[ @[ @"terms", NML(@"User Agreement") ], @[ @"privacy", NML(@"Privacy Policy") ] ]) {
        NMButton *button = [NMButton button:pair[1]
                                     symbol:nil
                                     action:^{
                                         [weakSource.view endEditing:YES];
                                         [NMRouter openRoute:@"legal"
                                                  parameters:@{@"document" : pair[0]}
                                                        from:weakSource
                                                       modal:NO];
                                     }];
        button.backgroundColor = UIColor.clearColor;
        button.titleLabel.font = [UIFont systemFontOfSize:11];
        [links addArrangedSubview:button];
    }
    return links;
}
