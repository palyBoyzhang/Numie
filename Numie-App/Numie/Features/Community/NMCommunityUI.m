#import "NMSharePresenter.h"
#import "NMCommunityUI.h"
#import "NMContentSheet.h"
#import "NMImageView.h"
#import "NMRouter.h"
#import "NMTabBarController.h"
UIView *NMCommunityCover(NSInteger cover, NSString *url, CGFloat height) {
    NMImageView *image = NMImageView.new;
    image.layer.cornerRadius = 18;
    [image.heightAnchor constraintEqualToConstant:height].active = YES;
    [image loadPath:NMCoverPath(cover, url)];
    return image;
}
UIView *NMCommunityDivider(void) {
    UIView *line = UIView.new;
    line.backgroundColor = NMColor(0xf1e9e4);
    [line.heightAnchor constraintEqualToConstant:1].active = YES;
    return line;
}
UIView *NMCommunityInfo(NSString *symbol, NSString *title, NSString *subtitle) {
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 12);
    row.alignment = UIStackViewAlignmentTop;
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    icon.tintColor = NMAccent();
    icon.contentMode = UIViewContentModeScaleAspectFit;
    [icon.widthAnchor constraintEqualToConstant:24].active = YES;
    [icon.heightAnchor constraintEqualToConstant:28].active = YES;
    [row addArrangedSubview:icon];
    UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 5);
    [copy addArrangedSubview:NMLabel(title, 15, UIFontWeightSemibold)];
    if (subtitle.length) {
        UILabel *detail = NMLabel(subtitle, 13, UIFontWeightRegular);
        detail.textColor = NMColor(0x94817a);
        [copy addArrangedSubview:detail];
    }
    [row addArrangedSubview:copy];
    return row;
}
NMButton *NMCommunityRow(NSString *title, NSString *subtitle, NSInteger cover, NSString *url, void (^action)(void)) {
    NMButton *button = [NMButton button:@"" symbol:nil action:action];
    button.accessibilityLabel = title;
    button.backgroundColor = NMColor(0xfffaf7);
    button.layer.cornerRadius = 16;
    UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 11);
    row.userInteractionEnabled = NO;
    row.alignment = UIStackViewAlignmentCenter;
    UIView *image = NMCommunityCover(cover, url, 52);
    [image.widthAnchor constraintEqualToConstant:52].active = YES;
    image.layer.cornerRadius = 12;
    [row addArrangedSubview:image];
    UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 4);
    [copy addArrangedSubview:NMLabel(title, 14, UIFontWeightSemibold)];
    if (subtitle.length) {
        UILabel *hint = NMLabel(subtitle, 12, UIFontWeightRegular);
        hint.textColor = NMColor(0x93817b);
        [copy addArrangedSubview:hint];
    }
    [row addArrangedSubview:copy];
    [row addArrangedSubview:NMLabel(@"›", 18, UIFontWeightRegular)];
    [button addSubview:row];
    NMPin(row, button, UIEdgeInsetsMake(10, 10, 10, 10));
    return button;
}
void NMCommunityShare(UIViewController *source, NSString *text) {
    [NMSharePresenter presentItems:@[text] from:source identifier:nil completion:nil];
}
void NMCommunityHome(UIViewController *source) {
    UIViewController *parent = source;
    while (parent && ![parent isKindOfClass:NMTabBarController.class])
        parent = parent.parentViewController;
    if ([parent isKindOfClass:NMTabBarController.class]) {
        NMTabBarController *tabs = (id)parent;
        [source.navigationController popToRootViewControllerAnimated:NO];
        [tabs setSelectedIndex:0];
        [tabs.viewControllers[0] popToRootViewControllerAnimated:NO];
    } else {
        [source.navigationController popToRootViewControllerAnimated:YES];
    }
}
void NMCommunityDate(UIViewController *source, NSString *value, NSString *zone, void (^completion)(NSString *)) {
    NMContentSheet *sheet = [[NMContentSheet alloc]
        initWithTitle:@"Date & time"
                build:^(NMContentSheet *page) {
                    UIDatePicker *picker = UIDatePicker.new;
                    picker.datePickerMode = UIDatePickerModeDateAndTime;
                    picker.preferredDatePickerStyle = UIDatePickerStyleWheels;
                    picker.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US"];
                    picker.calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
                    picker.timeZone = [NSTimeZone timeZoneWithName:zone] ?: NSTimeZone.localTimeZone;
                    NSDateFormatter *f = NSDateFormatter.new;
                    f.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
                    f.calendar = picker.calendar;
                    f.timeZone = picker.timeZone;
                    f.dateFormat = @"yyyy-MM-dd'T'HH:mm";
                    picker.date = [f dateFromString:value] ?: [NSDate dateWithTimeIntervalSinceNow:86400];
                    [page.form addArrangedSubview:picker];
                    __weak NMContentSheet *weakPage = page;
                    NMButton *done = [NMButton button:@"Done"
                                               symbol:@"checkmark"
                                               action:^{
                                                   NSString *chosen = [f stringFromDate:picker.date];
                                                   [weakPage closeThen:^{
                                                       completion(chosen);
                                                   }];
                                               }];
                    done.gradient = YES;
                    [page.footer addArrangedSubview:done];
                }];
    NMPresentSheet(source, sheet);
}

void NMCommunityFullBleed(NMFormViewController *page) {
    page.form.spacing = 0;
    for (NSLayoutConstraint *c in page.scroll.constraints)
        if (c.firstItem == page.form &&
            (c.firstAttribute == NSLayoutAttributeLeading || c.firstAttribute == NSLayoutAttributeTrailing ||
             c.firstAttribute == NSLayoutAttributeWidth || c.firstAttribute == NSLayoutAttributeTop))
            c.constant = 0;
}
