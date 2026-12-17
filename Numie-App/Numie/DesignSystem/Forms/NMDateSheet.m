#import "NMLocalization.h"
#import "NMDateSheet.h"
#import "NMDesign.h"
static NSDateFormatter *NMDateFormatter(NSString *format) {
    NSDateFormatter *f = NSDateFormatter.new;
    f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    f.calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    f.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
    f.dateFormat = format;
    return f;
}
NSDate *NMAdultBirthdateCutoff(NSDate *today) {
    NSCalendar *calendar=[[NSCalendar alloc]initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    calendar.timeZone=[NSTimeZone timeZoneForSecondsFromGMT:0];
    return [calendar dateByAddingUnit:NSCalendarUnitYear value:-18 toDate:[calendar startOfDayForDate:today] options:0];
}
BOOL NMAdultBirthdateValid(NSString *value) {
    if (![value isKindOfClass:NSString.class] || value.length!=10 || [value compare:@"1900-01-01"]==NSOrderedAscending) return NO;
    NSDateFormatter *f=NMDateFormatter(@"yyyy-MM-dd");f.lenient=NO;
    NSDate *date=[f dateFromString:value];
    return date && [[f stringFromDate:date]isEqual:value] && [date compare:NMAdultBirthdateCutoff(NSDate.date)]!=NSOrderedDescending;
}
NSString *NMDisplayBirthdate(NSString *value) {
    NSDate *date = [NMDateFormatter(@"yyyy-MM-dd") dateFromString:value];
    if (!date) return NML(@"Choose your birth date");
    NSDateFormatter *display = NSDateFormatter.new;
    display.locale = NMAppLocale();
    display.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
    [display setLocalizedDateFormatFromTemplate:@"yyyyMMMMd"];
    return [display stringFromDate:date];
}
@interface NMDateSheet ()
@property(nonatomic, copy) NSString *value;
@property(nonatomic, copy) void (^completion)(NSString *date);
@property(nonatomic, strong) UIDatePicker *picker;
@end
@implementation NMDateSheet
+ (void)presentFrom:(UIViewController *)source value:(NSString *)value completion:(void (^)(NSString *))completion {
    [source.view endEditing:YES];
    NMDateSheet *sheet = self.new;
    sheet.value = value;
    sheet.completion = completion;
    sheet.modalPresentationStyle = UIModalPresentationPageSheet;
    sheet.sheetPresentationController.detents = @[ [UISheetPresentationControllerDetent
        customDetentWithIdentifier:@"birthday"
                          resolver:^CGFloat(id<UISheetPresentationControllerDetentResolutionContext> context) {
                              return MIN(360, context.maximumDetentValue);
                          }] ];
    sheet.sheetPresentationController.prefersGrabberVisible = YES;
    sheet.sheetPresentationController.preferredCornerRadius = 28;
    [source presentViewController:sheet animated:YES completion:nil];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.view.accessibilityIdentifier = @"numie.native.birthdate";
    __weak typeof(self) weakSelf = self;
    NMButton *cancel = [NMButton button:NML(@"Cancel")
                                 symbol:nil
                                 action:^{
                                     [weakSelf dismissViewControllerAnimated:YES completion:nil];
                                 }];
    cancel.backgroundColor = UIColor.clearColor;
    NMButton *done = [NMButton button:NML(@"Done")
                               symbol:nil
                               action:^{
                                   NSString *value =
                                       [NMDateFormatter(@"yyyy-MM-dd") stringFromDate:weakSelf.picker.date];
                                   void (^complete)(NSString *) = weakSelf.completion;
                                   [weakSelf dismissViewControllerAnimated:YES
                                                                completion:^{
                                                                    if (complete)
                                                                        complete(value);
                                                                }];
                               }];
    done.gradient = YES;
    UILabel *title = NMLabel(NML(@"Birth date"), 16, UIFontWeightSemibold);
    UIStackView *bar = NMStack(UILayoutConstraintAxisHorizontal, 8);
    bar.alignment = UIStackViewAlignmentCenter;
    [bar addArrangedSubview:cancel];
    [bar addArrangedSubview:UIView.new];
    [bar addArrangedSubview:title];
    [bar addArrangedSubview:UIView.new];
    [bar addArrangedSubview:done];
    [self.view addSubview:bar];
    bar.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [bar.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:15],
        [bar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:15],
        [bar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-15]
    ]];
    self.picker = UIDatePicker.new;
    self.picker.datePickerMode = UIDatePickerModeDate;
    self.picker.preferredDatePickerStyle = UIDatePickerStyleWheels;
    self.picker.locale = NMAppLocale();
    self.picker.calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    self.picker.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
    NSCalendar *calendar = self.picker.calendar;
    calendar.timeZone = self.picker.timeZone;
    NSDate *today = [calendar startOfDayForDate:NSDate.date];
    self.picker.maximumDate = NMAdultBirthdateCutoff(today);
    self.picker.minimumDate = [NMDateFormatter(@"yyyy-MM-dd") dateFromString:@"1900-01-01"];
    self.picker.date = [NMDateFormatter(@"yyyy-MM-dd") dateFromString:self.value]
                           ?: [NMDateFormatter(@"yyyy-MM-dd") dateFromString:@"1995-06-30"];
    [self.view addSubview:self.picker];
    self.picker.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.picker.topAnchor constraintEqualToAnchor:bar.bottomAnchor constant:10],
        [self.picker.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.picker.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor constant:-16],
        [self.picker.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor
                                                           constant:-12]
    ]];
}
@end
