#import "NMLocalization.h"
#import "NMCoinsViewController.h"
#import "NMSettingsViewModel.h"
#import "NMImageView.h"
#import "NMPurchases.h"
@interface NMCoinsViewController ()
@property(nonatomic,strong) NMSettingsViewModel *model;
@property(nonatomic,copy) NSString *selection;
@end
@implementation NMCoinsViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier=@"numie.native.coins";
    [self buildFormWithTitle:NML(@"Numie coins") close:NO];
    self.model=NMSettingsViewModel.new;
    __weak typeof(self) w=self;
    self.model.onChange=^{[w performContentUpdate:^{[w render];}];};
    [self render];
    [NMPurchases.shared resumePending];
    [self.model loadProducts];
}
- (BOOL)hasUnsavedChanges {return self.model.working;}
- (void)requestBack {
    if(self.model.working){[NMToast show:NML(@"Please wait for your payment to finish.") inViewController:self];return;}
    [super requestBack];
}
- (void)render {
    for(UIView *v in self.form.arrangedSubviews)[v removeFromSuperview];
    for(UIView *v in self.footer.arrangedSubviews)[v removeFromSuperview];
    self.form.spacing=12;
    __weak typeof(self) w=self;
    UIView *balance=UIView.new;balance.backgroundColor=NMColor(0xfff1e9);balance.layer.cornerRadius=20;
    UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,12);row.alignment=UIStackViewAlignmentCenter;
    NMImageView *coin=NMImageView.new;[coin loadPath:@"numie/coin-star.png"];[coin.widthAnchor constraintEqualToConstant:44].active=YES;[coin.heightAnchor constraintEqualToConstant:44].active=YES;coin.backgroundColor=UIColor.clearColor;
    [row addArrangedSubview:coin];
    UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,3);
    UILabel *value=NMLabel([NSString stringWithFormat:NML(@"%ld coins"),(long)self.model.balance],26,UIFontWeightBold);value.accessibilityIdentifier=@"numie.coins.balance";
    [copy addArrangedSubview:value];[copy addArrangedSubview:NMLabel(NML(@"Your balance"),12,UIFontWeightRegular)];[row addArrangedSubview:copy];
    [balance addSubview:row];NMPin(row,balance,UIEdgeInsetsMake(18,16,18,16));[self.form addArrangedSubview:balance];
    UILabel *uses=NMLabel(NML(@"Create a group or publish an event for 20 coins each. Drafts and edits do not use coins."),13,UIFontWeightRegular);uses.textColor=NMColor(0x9b8580);[self.form addArrangedSubview:uses];
    [self.form addArrangedSubview:NMLabel(NML(@"Choose your coin pack"),19,UIFontWeightBold)];
    NSDictionary *selected=nil;BOOL available=NO;
    if(!self.selection.length&&self.model.products.count)self.selection=self.model.products.firstObject[@"id"];
    for(NSDictionary *p in self.model.products){
        BOOL picked=[p[@"id"]isEqual:self.selection];if(picked)selected=p;available|=[p[@"available"]boolValue];
        NMButton *pack=[NMButton button:@"" symbol:nil action:^{w.selection=p[@"id"];[w render];}];
        pack.accessibilityLabel=[NSString stringWithFormat:NML(@"%@ coins, %@"),p[@"coins"],p[@"price"]];pack.accessibilityIdentifier=[@"numie.coins.pack." stringByAppendingString:[p[@"coins"]description]];
        pack.accessibilityValue=picked?NML(@"Selected"):NML(@"Not selected");pack.enabled=!self.model.working;
        pack.backgroundColor=picked?NMColor(0xffeee8):UIColor.whiteColor;pack.layer.cornerRadius=16;pack.layer.borderWidth=picked?1.5:1;pack.layer.borderColor=(picked?NMAccent():NMColor(0xf1e5df)).CGColor;
        UIStackView *content=NMStack(UILayoutConstraintAxisHorizontal,10);content.alignment=UIStackViewAlignmentCenter;content.userInteractionEnabled=NO;
        UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:picked?@"checkmark.circle.fill":@"circle"]];icon.tintColor=picked?NMAccent():NMColor(0xd8ccc7);[icon.widthAnchor constraintEqualToConstant:20].active=YES;[icon.heightAnchor constraintEqualToConstant:20].active=YES;[content addArrangedSubview:icon];
        [content addArrangedSubview:NMLabel([NSString stringWithFormat:NML(@"%@ coins"),p[@"coins"]],16,UIFontWeightSemibold)];
        UILabel *price=NMLabel(NMString(p[@"price"]),16,UIFontWeightSemibold);price.textColor=NMAccent();[price setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[content addArrangedSubview:price];
        [pack addSubview:content];NMPin(content,pack,UIEdgeInsetsMake(16,14,16,14));[self.form addArrangedSubview:pack];
    }
    if(!self.model.loadingProducts&&!available){
        UILabel *unavailable=NMLabel(self.model.error.localizedDescription?:NML(@"These coin packs are not available in the App Store yet."),13,UIFontWeightRegular);unavailable.textColor=NMColor(0x9b8580);[self.form addArrangedSubview:unavailable];
        [self.form addArrangedSubview:[NMButton button:NML(@"Reload coin packs") symbol:@"arrow.clockwise" action:^{[w.model loadProducts];}]];
    }else if(self.model.error&&!self.model.purchaseFeedback.length)[self.form addArrangedSubview:NMLabel(self.model.error.localizedDescription,13,UIFontWeightRegular)];
    if(self.model.working||self.model.loadingProducts){
        UIStackView *status=NMStack(UILayoutConstraintAxisVertical,3);status.accessibilityIdentifier=@"numie.coins.loading";status.isAccessibilityElement=YES;
        NSString *message=self.model.loadingProducts?NML(@"Loading coin packs…"):self.model.purchaseStatus;
        status.accessibilityLabel=message;status.accessibilityTraits=UIAccessibilityTraitUpdatesFrequently;
        NMLoadingMark *mark=NMLoadingMark.new;mark.animating=YES;[mark.heightAnchor constraintEqualToConstant:30].active=YES;[status addArrangedSubview:mark];
        UILabel *caption=NMLabel(message,12,UIFontWeightMedium);caption.textAlignment=NSTextAlignmentCenter;caption.textColor=NMColor(0x9b8580);[status addArrangedSubview:caption];[self.footer addArrangedSubview:status];
    }else if(self.model.purchaseFeedback.length){
        UILabel *feedback=NMLabel(self.model.purchaseFeedback,12,UIFontWeightMedium);feedback.textAlignment=NSTextAlignmentCenter;feedback.textColor=self.model.error?NMColor(0x9b8580):NMAccent();feedback.accessibilityIdentifier=@"numie.coins.purchaseFeedback";[self.footer addArrangedSubview:feedback];
    }
    UILabel *note=NMLabel(available?NML(@"Your purchase will use the price confirmed by the App Store. Coins are added after payment succeeds."):NML(@"Reference prices are shown in USD. The App Store confirms the final price and currency before purchase."),11,UIFontWeightRegular);note.textColor=NMColor(0x9b8580);[self.form addArrangedSubview:note];
    NSString *title=self.model.working?NML(@"Purchase in progress…"):selected?[NSString stringWithFormat:NML(@"Get %@ coins · %@"),selected[@"coins"],selected[@"price"]]:NML(@"Choose a coin pack");
    NMButton *buy=[NMButton button:title symbol:nil action:^{[w.model buy:w.selection];}];buy.gradient=YES;buy.enabled=!self.model.working&&!self.model.loadingProducts&&[selected[@"available"]boolValue];buy.accessibilityIdentifier=@"numie.coins.purchase";[self.footer addArrangedSubview:buy];
}
@end
