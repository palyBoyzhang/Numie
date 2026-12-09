#import "NMContentSheet.h"
@interface NMContentSheet ()
@property(nonatomic, copy) NSString *heading;
@property(nonatomic, copy) void (^build)(NMContentSheet *);
@end
@implementation NMContentSheet
- (instancetype)initWithTitle:(NSString *)title build:(void (^)(NMContentSheet *))build {
    if ((self = [super init])) {
        _heading = title.copy;
        _build = [build copy];
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.contentSheet";
    self.view.accessibilityViewIsModal = YES;
    [self buildFormWithTitle:self.heading close:YES];
    if (self.build)
        self.build(self);
    self.build = nil;
}
- (void)closeThen:(void (^)(void))completion {
    [self dismissViewControllerAnimated:YES completion:completion];
}
@end
void NMPresentSheet(UIViewController *source, NMContentSheet *sheet) {
    if (source.presentedViewController)
        return;
    sheet.modalPresentationStyle = UIModalPresentationPageSheet;
    sheet.sheetPresentationController.detents =
        @[ UISheetPresentationControllerDetent.mediumDetent, UISheetPresentationControllerDetent.largeDetent ];
    sheet.sheetPresentationController.prefersGrabberVisible = YES;
    sheet.sheetPresentationController.preferredCornerRadius = 28;
    [source presentViewController:sheet animated:YES completion:nil];
}
void NMChoose(UIViewController *source, NSString *title, NSArray<NSString *> *labels, NSString *selected,
              void (^choose)(NSUInteger)) {
    NMContentSheet *sheet = [[NMContentSheet alloc]
        initWithTitle:title
                build:^(NMContentSheet *page) {
                    __weak NMContentSheet *weakPage = page;
                    for (NSUInteger i = 0; i < labels.count; i++) {
                        NMButton *button = [NMButton button:labels[i]
                                                     symbol:[labels[i] isEqual:selected] ? @"checkmark" : nil
                                                     action:^{
                                                         [weakPage closeThen:^{
                                                             choose(i);
                                                         }];
                                                     }];
                        button.gradient = [labels[i] isEqual:selected];
                        [page.form addArrangedSubview:button];
                    }
                }];
    NMPresentSheet(source, sheet);
}
