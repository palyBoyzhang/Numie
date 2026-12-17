#import "NMLocalization.h"
#import "NMKeyboardAccessory.h"
#import "NMCommunicationRepository.h"
#import "NMAvatarPicker.h"
#import "NMCommunityUI.h"
#import "NMCommunityViewControllers.h"
#import "NMCommunityViewModel.h"
#import "NMContentSheet.h"
#import "NMExploreViewModel.h"
#import "NMFormField.h"
#import "NMImageView.h"
#import "NMRouter.h"
#import "NMAppStore.h"
#import "NMProfileOptions.h"
@interface NMCreationCoverButton : NMButton
@property(nonatomic,strong) CAShapeLayer *outline;
@property(nonatomic,strong) CAGradientLayer *wash;
@property(nonatomic) BOOL hasCover;
@end
@implementation NMCreationCoverButton
- (void)layoutSubviews {
    [super layoutSubviews];
    if(!self.wash){self.wash=CAGradientLayer.layer;self.wash.colors=@[(id)NMColor(0xfff6ed).CGColor,(id)NMColor(0xfff0f6).CGColor];self.wash.startPoint=CGPointZero;self.wash.endPoint=CGPointMake(1,1);self.wash.zPosition=-1;[self.layer insertSublayer:self.wash atIndex:0];self.outline=CAShapeLayer.layer;self.outline.fillColor=UIColor.clearColor.CGColor;self.outline.strokeColor=NMColor(0xefbda9).CGColor;self.outline.lineDashPattern=@[@3,@3];self.outline.lineWidth=1;[self.layer addSublayer:self.outline];}
    [CATransaction begin];[CATransaction setDisableActions:YES];self.wash.frame=self.bounds;self.outline.frame=self.bounds;self.outline.path=[UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds,.5,.5) cornerRadius:18].CGPath;self.outline.hidden=self.hasCover;self.wash.hidden=self.hasCover;[CATransaction commit];
}
@end
static UILabel *NMCreationCaption(NSString *text) {
    UILabel *label=NMLabel(text,12,UIFontWeightRegular);label.textColor=NMColor(0x9b8580);return label;
}
static UILabel *NMCreationEyebrow(NSString *text) {
    UILabel *label=NMLabel(text,9,UIFontWeightSemibold);label.textColor=NMColor(0xb34965);
    label.attributedText=[[NSAttributedString alloc]initWithString:text attributes:@{NSKernAttributeName:@1.5}];return label;
}
static NMButton *NMCreationRow(NSString *title, NSString *value, NSString *symbol, void (^action)(void)) {
    NMButton *button=[NMButton button:@"" symbol:nil action:action];
    button.backgroundColor=UIColor.whiteColor;button.layer.cornerRadius=16;button.layer.borderWidth=1;button.layer.borderColor=NMColor(0xefddd6).CGColor;
    UIStackView *line=NMStack(UILayoutConstraintAxisHorizontal,10);line.alignment=UIStackViewAlignmentCenter;line.userInteractionEnabled=NO;
    if(symbol.length){UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:symbol]];icon.tintColor=NMAccent();icon.contentMode=UIViewContentModeScaleAspectFit;[icon.widthAnchor constraintEqualToConstant:19].active=YES;[line addArrangedSubview:icon];}
    UILabel *name=NMLabel(title,14,UIFontWeightMedium);name.tag=710;[name setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[line addArrangedSubview:name];
    UILabel *detail=NMCreationCaption(value);detail.textAlignment=NSTextAlignmentRight;detail.tag=711;[line addArrangedSubview:detail];
    UIImageView *arrow=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"chevron.right"]];arrow.tintColor=NMColor(0xb87580);[arrow.widthAnchor constraintEqualToConstant:8].active=YES;[line addArrangedSubview:arrow];
    [button addSubview:line];NMPin(line,button,UIEdgeInsetsMake(17,14,17,14));
    button.accessibilityLabel=title;button.accessibilityValue=value;return button;
}
static void NMCreationValue(NMButton *row,NSString *value){((UILabel *)[row viewWithTag:711]).text=value;row.accessibilityValue=value;}
static UIView *NMCreationCost(NSString *title,NSString *subtitle,void (^action)(void)) {
    NMButton *button=[NMButton button:@"" symbol:nil action:action ?: ^{}];button.backgroundColor=NMColor(0xfff4ed);button.layer.cornerRadius=14;button.layer.borderWidth=1;button.layer.borderColor=NMColor(0xf4dbd4).CGColor;
    UIStackView *line=NMStack(UILayoutConstraintAxisHorizontal,10);line.alignment=UIStackViewAlignmentCenter;line.userInteractionEnabled=NO;
    NMImageView *coin=NMImageView.new;[coin loadPath:@"numie/coin-star.png"];coin.backgroundColor=UIColor.clearColor;[coin.widthAnchor constraintEqualToConstant:22].active=YES;[coin.heightAnchor constraintEqualToConstant:22].active=YES;[line addArrangedSubview:coin];
    UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,4);UILabel *heading=NMLabel(title,12,UIFontWeightSemibold);heading.textColor=NMColor(0xa93453);[copy addArrangedSubview:heading];UILabel *note=NMCreationCaption(subtitle);note.font=[UIFont systemFontOfSize:10];note.tag=712;[copy addArrangedSubview:note];[line addArrangedSubview:copy];
    if(action){UIImageView *arrow=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"chevron.right"]];arrow.tintColor=NMAccent();[arrow.widthAnchor constraintEqualToConstant:9].active=YES;[line addArrangedSubview:arrow];}
    [button addSubview:line];NMPin(line,button,UIEdgeInsetsMake(14,14,14,14));button.accessibilityLabel=title;button.accessibilityValue=subtitle;if(!action){button.userInteractionEnabled=NO;button.accessibilityTraits=UIAccessibilityTraitStaticText;}return button;
}
@interface NMEventStartViewController ()
@property(nonatomic,copy) NSString *groupName;
@end
@implementation NMEventStartViewController
- (instancetype)initWithGroupName:(NSString *)name {if((self=[super init]))_groupName=name.copy;return self;}
- (void)viewDidLoad {[super viewDidLoad];self.view.accessibilityIdentifier=@"numie.native.eventStart";[self buildFormWithTitle:NML(@"New event") close:NO];[self renderStart];}
- (void)viewWillAppear:(BOOL)animated {[super viewWillAppear:animated];if(self.isViewLoaded)[self renderStart];}
- (void)renderStart {
    for(UIView *v in self.form.arrangedSubviews)[v removeFromSuperview];self.form.spacing=14;
    [self.form addArrangedSubview:NMCreationEyebrow(NML(@"MAKE A PLAN"))];
    [self.form addArrangedSubview:NMLabel(NML(@"Bring people together"),25,UIFontWeightBold)];
    [self.form addArrangedSubview:NMCreationCaption(NML(@"Choose a starting point for your next event."))];
    __weak typeof(self) w=self;
    NMButton *scratch=[self startCard:NML(@"Start from scratch") note:NML(@"Create a new plan, your way.") symbol:@"plus" dark:YES action:^{[w openEditor:@"blank" source:nil];}];[self.form addArrangedSubview:scratch];
    [self.form setCustomSpacing:24 afterView:scratch];[self.form addArrangedSubview:NMCreationEyebrow(NML(@"PICK UP WHERE YOU LEFT OFF"))];
    BOOL draft=NMAppRepository.shared.current.draft.count>0;
    NMButton *resume=[self startCard:[NSString stringWithFormat:NML(@"Continue from draft  %d"),draft?1:0] note:draft?NML(@"Finish the details and publish when ready."):NML(@"Your saved draft will appear here.") symbol:@"pencil" dark:NO action:^{[w openEditor:@"draft" source:nil];}];resume.enabled=draft;[self.form addArrangedSubview:resume];
    NSUInteger count=[self duplicateEvents].count;
    NMButton *duplicate=[self startCard:[NSString stringWithFormat:NML(@"Duplicate an event  %lu"),(unsigned long)count] note:NML(@"Reuse an event you hosted. Update its details.") symbol:@"square.on.square" dark:NO action:^{[w duplicates];}];duplicate.enabled=count>0;[self.form addArrangedSubview:duplicate];
    [self.form addArrangedSubview:NMCreationCost(NML(@"20 coins when you publish"),NML(@"Save a draft and publish when ready."),nil)];
}
- (NMButton *)startCard:(NSString *)title note:(NSString *)note symbol:(NSString *)symbol dark:(BOOL)dark action:(void (^)(void))action {
    NMButton *card=[NMButton button:@"" symbol:nil action:action];card.backgroundColor=dark?NMColor(0x191919):UIColor.whiteColor;card.layer.cornerRadius=18;card.layer.borderWidth=dark?0:1;card.layer.borderColor=NMColor(0xefddd6).CGColor;
    UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,12);row.alignment=UIStackViewAlignmentCenter;row.userInteractionEnabled=NO;
    UIView *tile=UIView.new;tile.backgroundColor=dark?NMColor(0xffbacf):[symbol isEqual:@"pencil"]?NMColor(0xe1f0f2):NMColor(0xffefdb);tile.layer.cornerRadius=13;[tile.widthAnchor constraintEqualToConstant:40].active=YES;[tile.heightAnchor constraintEqualToConstant:40].active=YES;
    UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:symbol]];icon.tintColor=dark?NMColor(0x252025):[symbol isEqual:@"pencil"]?NMColor(0x3f8790):NMColor(0xb67d31);icon.contentMode=UIViewContentModeScaleAspectFit;[tile addSubview:icon];NMPin(icon,tile,UIEdgeInsetsMake(10,10,10,10));[row addArrangedSubview:tile];
    UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,6);NSArray *parts=[title componentsSeparatedByString:@"  "];UILabel *name=NMLabel(parts.firstObject,14,UIFontWeightSemibold);name.textColor=dark?UIColor.whiteColor:NMColor(0xb43859);UIStackView *heading=NMStack(UILayoutConstraintAxisHorizontal,6);heading.alignment=UIStackViewAlignmentCenter;[heading addArrangedSubview:name];if(parts.count>1){UILabel *badge=NMLabel(parts.lastObject,10,UIFontWeightSemibold);badge.backgroundColor=NMColor(0xf8efeb);badge.textColor=NMColor(0x987e77);badge.textAlignment=NSTextAlignmentCenter;badge.layer.cornerRadius=8;badge.clipsToBounds=YES;[badge.widthAnchor constraintGreaterThanOrEqualToConstant:18].active=YES;[badge.heightAnchor constraintEqualToConstant:18].active=YES;[badge setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[heading addArrangedSubview:badge];}[copy addArrangedSubview:heading];UILabel *detail=NMCreationCaption(note);detail.font=[UIFont systemFontOfSize:10];detail.textColor=dark?NMColor(0xe7ddd9):NMColor(0x9b8580);[copy addArrangedSubview:detail];[row addArrangedSubview:copy];
    UIImageView *arrow=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:dark?@"arrow.right":@"chevron.right"]];arrow.tintColor=dark?NMColor(0xffb9ce):NMAccent();[arrow.widthAnchor constraintEqualToConstant:14].active=YES;[row addArrangedSubview:arrow];[card addSubview:row];NMPin(row,card,UIEdgeInsetsMake(19,14,19,14));card.accessibilityLabel=title;return card;
}
- (NSArray<NMEvent *> *)duplicateEvents {NMSnapshot *s=NMAppRepository.shared.current;return [s.events filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NMEvent *e,NSDictionary *b){return e.hostID==s.userID;}]];}
- (void)duplicates {
    __weak typeof(self) w=self;
    NMContentSheet *sheet=[[NMContentSheet alloc]initWithTitle:NML(@"Duplicate an event") build:^(NMContentSheet *page){__weak NMContentSheet *p=page;for(NMEvent *e in [w duplicateEvents]){[page.form addArrangedSubview:NMCommunityRow(e.title,e.groupName,e.cover,e.coverURL,^{[p closeThen:^{[w openEditor:@"duplicate" source:e];}];})];}}];NMPresentSheet(self,sheet);
}
- (void)openEditor:(NSString *)mode source:(NMEvent *)event {
    NMCommunityEditorViewController *page=[[NMCommunityEditorViewController alloc]initWithGroup:NO identifier:0 name:self.groupName];[page prepareCreationMode:mode source:event];page.hidesBottomBarWhenPushed=YES;[self.navigationController pushViewController:page animated:YES];
}
@end

@interface NMCommunityEditorViewController () <UITextViewDelegate>
@property(nonatomic, strong) NMCommunityEditorViewModel *model;
@property(nonatomic, strong) NMButton *submit, *save, *startButton, *endButton;
@property(nonatomic, strong) UILabel *failure, *draftNotice;
@property(nonatomic, strong) NMLoadingMark *paymentLoading;
@property(nonatomic, strong) NMImageView *preview;
@property(nonatomic, strong) NMAvatarPicker *picker;
@property(nonatomic, strong) NSMutableDictionary *limits, *placeholders;
@property(nonatomic, copy) NSString *previewPath;
@property(nonatomic) BOOL uploading, finishing, checkingFee, resumePayment, coverChosen;
@property(nonatomic) NSInteger wizardStep;
@property(nonatomic,copy) NSString *creationMode, *contextGroup;
@property(nonatomic,strong) NSMutableDictionary *creationRows;
@property(nonatomic,strong) UIView *costBanner;
@property(nonatomic,strong) NMButton *coverButton;
@end
@implementation NMCommunityEditorViewController
- (instancetype)initWithGroup:(BOOL)group identifier:(NSInteger)identifier name:(NSString *)name {
    if ((self = [super init])) {
        _model = [[NMCommunityEditorViewModel alloc] initWithGroup:group identifier:identifier groupName:name];
        _contextGroup=name.copy;
    }
    return self;
}
- (void)prepareCreationMode:(NSString *)mode source:(NMEvent *)event {
    self.creationMode=mode; self.coverChosen=event!=nil || [mode isEqual:@"draft"];
    if(self.contextGroup.length && [mode isEqual:@"blank"])for(NMGroup *g in [self.model ownedGroups])if([g.name isEqual:self.contextGroup]){self.model.values[@"groupId"]=@(g.identifier);self.model.values[@"group"]=g.name;break;}
    [self.model prepareCreationMode:mode source:event keepGroup:self.contextGroup.length>0];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier=self.model.isGroup?@"numie.native.createGroup":@"numie.native.create";
    [self buildFormWithTitle:self.model.isGroup?(self.model.editing?NML(@"Edit group"):NML(@"New group")):(self.model.editing?NML(@"Edit event"):NML(@"New event")) close:!self.model.isGroup];
    self.form.spacing=12;self.scroll.delaysContentTouches=NO;
    self.limits=NSMutableDictionary.new;self.placeholders=NSMutableDictionary.new;self.creationRows=NSMutableDictionary.new;
    __weak typeof(self) w=self;self.dirtyCheck=^BOOL{return w.model.dirty;};
    self.submit=[NMButton button:@"" symbol:self.model.isGroup?nil:@"checkmark" action:^{if(w.model.isGroup&&!w.model.editing&&w.wizardStep<4){[w advanceWizard];}else [w submitForm];}];self.submit.gradient=YES;
    if(!self.model.isGroup){self.submit.accessibilityLabel=self.model.editing?NML(@"Save changes"):NML(@"Publish event");[self.submit.widthAnchor constraintEqualToConstant:44].active=YES;[self.submit.heightAnchor constraintEqualToConstant:44].active=YES;self.submit.layer.cornerRadius=20;[self.toolbarActions addArrangedSubview:self.submit];}
    if(self.model.isGroup&&!self.model.editing){NMButton *exit=[NMButton button:NML(@"Exit") symbol:nil action:^{[w requestBack];}];exit.backgroundColor=UIColor.clearColor;[self.toolbarActions addArrangedSubview:exit];}
    self.paymentLoading=NMLoadingMark.new;[self.paymentLoading.heightAnchor constraintEqualToConstant:26].active=YES;self.paymentLoading.hidden=YES;[self.footer addArrangedSubview:self.paymentLoading];
    if(self.model.isGroup)[self.footer addArrangedSubview:self.submit];
    self.failure=NMLabel(@"",13,UIFontWeightRegular);self.failure.textColor=NMAccent();self.failure.accessibilityIdentifier=@"numie.community.error";self.failure.hidden=YES;
    self.draftNotice=NMCreationCaption(NML(@"Draft saved"));self.draftNotice.hidden=YES;
    if(self.model.isGroup&&!self.model.editing)[self buildGroupStep];else [self buildEditor];
    self.model.onChange=^{[w updateControls];};[self updateControls];
}
- (void)addIntro:(NSString *)eyebrow title:(NSString *)title note:(NSString *)note {
    [self.form addArrangedSubview:NMCreationEyebrow(eyebrow)];[self.form addArrangedSubview:NMLabel(title,24,UIFontWeightBold)];[self.form addArrangedSubview:NMCreationCaption(note)];
}
- (void)addCostBanner {
    __weak typeof(self) w=self;NSInteger balance=NMInteger(NMAppStore.shared.snapshot[@"balance"]);
    self.costBanner=NMCreationCost(self.model.editing?NML(@"Edit details"):self.model.isGroup?NML(@"Create for 20 coins"):NML(@"Publish for 20 coins"),[NSString stringWithFormat:NML(@"%@ · Balance: %ld coins"),self.model.isGroup?NML(@"One-time fee"):NML(@"Pay when you publish"),(long)balance],^{[NMRouter openRoute:@"wallet" parameters:@{} from:w modal:NO];});[self.form addArrangedSubview:self.costBanner];
}
- (void)addCover {
    __weak typeof(self) w=self;
    self.coverButton=[NMCreationCoverButton button:@"" symbol:nil action:^{[w coverOptions];}];self.coverButton.backgroundColor=NMColor(0xfff4f3);self.coverButton.layer.cornerRadius=18;self.coverButton.layer.borderWidth=0;self.coverButton.layer.borderColor=NMColor(0xf0cfc4).CGColor;self.coverButton.clipsToBounds=YES;[self.coverButton.heightAnchor constraintEqualToConstant:124].active=YES;self.coverButton.accessibilityLabel=NML(@"Choose cover photo");
    self.preview=NMImageView.new;self.preview.userInteractionEnabled=NO;[self.coverButton addSubview:self.preview];NMPin(self.preview,self.coverButton,UIEdgeInsetsZero);
    UIStackView *empty=NMStack(UILayoutConstraintAxisVertical,6);empty.tag=720;empty.alignment=UIStackViewAlignmentCenter;empty.userInteractionEnabled=NO;
    UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"camera.badge.ellipsis"]];icon.tintColor=NMAccent();[icon.heightAnchor constraintEqualToConstant:27].active=YES;[empty addArrangedSubview:icon];UILabel *label=NMLabel(NML(@"Add a cover photo"),14,UIFontWeightSemibold);label.textColor=NMColor(0xb43859);[empty addArrangedSubview:label];[empty addArrangedSubview:NMCreationCaption(self.model.isGroup?NML(@"Give your community a first impression"):NML(@"Give your event a first impression"))];[self.coverButton addSubview:empty];NMPin(empty,self.coverButton,UIEdgeInsetsMake(20,12,20,12));
    [self.form addArrangedSubview:self.coverButton];
}
- (void)coverOptions {
    __weak typeof(self) w=self;
    NMChoose(self,NML(@"Cover photo"),@[NML(@"Choose from gallery"),NML(@"Upload a photo")],@"",^(NSUInteger index){if(index==0)[w covers];else [w upload];});
}
- (void)addCreationRow:(NSString *)key title:(NSString *)title value:(NSString *)value symbol:(NSString *)symbol action:(void (^)(void))action {
    NMButton *row=NMCreationRow(title,value,symbol,action);self.creationRows[key]=row;[self.form addArrangedSubview:row];
}
- (void)buildEditor {
    __weak typeof(self) w=self;
    if(self.model.isGroup){[self addIntro:NML(@"YOUR COMMUNITY") title:NML(@"Group details") note:NML(@"Keep your community up to date.")];[self addCostBanner];[self addCover];[self field:@"name" label:NML(@"Group name") max:120 keyboard:UIKeyboardTypeDefault];[self field:@"city" label:NML(@"City") max:120 keyboard:UIKeyboardTypeDefault];[self text:@"description" label:NML(@"About this group") max:3000 hint:NML(@"Tell people about your group.")];[self field:@"topics" label:NML(@"Topics") max:800 keyboard:UIKeyboardTypeDefault];[self text:@"rules" label:NML(@"Group rules") max:3000 hint:NML(@"Set a few friendly guidelines.")];}
    else {
        BOOL draft=[self.creationMode isEqual:@"draft"],copy=[self.creationMode isEqual:@"duplicate"];
        [self addIntro:self.model.editing?NML(@"MANAGE EVENT"):copy?NML(@"NEW COPY"):draft?NML(@"DRAFT · ONLY YOU"):NML(@"A NEW PLAN") title:self.model.editing?NML(@"Event details"):copy?NML(@"Make it yours"):draft?NML(@"Finish your event"):NML(@"Plan something good") note:self.model.editing?NML(@"Update the details your guests need to know."):copy?NML(@"Your original is unchanged. Check the date and location."):draft?NML(@"Your progress is saved. Pick up where you left off."):NML(@"Add the essentials. Bring your people together.")];
        [self addCostBanner];[self addCover];[self field:@"title" label:NML(@"Event name") max:120 keyboard:UIKeyboardTypeDefault];
        [self.form addArrangedSubview:NMLabel(NML(@"When & where"),16,UIFontWeightSemibold)];
        UIStackView *dates=NMStack(UILayoutConstraintAxisVertical,0);dates.layer.cornerRadius=16;dates.layer.borderWidth=1;dates.layer.borderColor=NMColor(0xefddd6).CGColor;dates.clipsToBounds=YES;
        self.startButton=NMCreationRow(NML(@"Start"),NML(@"Choose date & time"),nil,^{[w date:@"localStart"];});self.endButton=NMCreationRow(NML(@"End"),NML(@"Choose end time"),nil,^{[w date:@"localEnd"];});
        for(NMButton *b in @[self.startButton,self.endButton]){b.layer.borderWidth=0;b.layer.cornerRadius=0;for(NSLayoutConstraint *c in b.constraints)if(c.firstAttribute==NSLayoutAttributeTop)c.constant=12;else if(c.firstAttribute==NSLayoutAttributeBottom)c.constant=-12;UIStackView *line=(UIStackView *)b.subviews.lastObject;line.arrangedSubviews.lastObject.hidden=YES;}
        [dates addArrangedSubview:self.startButton];[dates addArrangedSubview:NMCommunityDivider()];[dates addArrangedSubview:self.endButton];[self.form addArrangedSubview:dates];
        [self addCreationRow:@"group" title:NML(@"Group") value:NML(@"Choose a group") symbol:@"person.2" action:^{[w chooseGroup];}];
        UIStackView *location=NMStack(UILayoutConstraintAxisVertical,0);location.layer.cornerRadius=16;location.layer.borderWidth=1;location.layer.borderColor=NMColor(0xefddd6).CGColor;location.clipsToBounds=YES;
        UIView *locationHeading=UIView.new;UILabel *locationLabel=NMLabel(@"",14,UIFontWeightMedium);locationLabel.attributedText=NMSymbolText(@"mappin.and.ellipse",NML(@"Location"),14,NMColor(0x292629));[locationHeading addSubview:locationLabel];NMPin(locationLabel,locationHeading,UIEdgeInsetsMake(12,14,12,14));[location addArrangedSubview:locationHeading];[location addArrangedSubview:NMCommunityDivider()];
        NMButton *locationRow=NMCreationRow(@"",NML(@"Add location"),nil,^{[w editValue:@"location" title:NML(@"Location") multiline:NO];});locationRow.layer.borderWidth=0;locationRow.layer.cornerRadius=0;locationRow.accessibilityLabel=NML(@"Location");((UILabel *)[locationRow viewWithTag:710]).hidden=YES;((UILabel *)[locationRow viewWithTag:711]).textAlignment=NSTextAlignmentLeft;self.creationRows[@"location"]=locationRow;[location addArrangedSubview:locationRow];[self.form addArrangedSubview:location];
        [self.form addArrangedSubview:NMLabel(NML(@"About this event"),16,UIFontWeightSemibold)];
        [self addCreationRow:@"description" title:NML(@"Description") value:NML(@"Add description") symbol:@"text.book.closed" action:^{[w editValue:@"description" title:NML(@"Description") multiline:YES];}];
        [self addCreationRow:@"category" title:NML(@"Topics") value:NML(@"Choose topics") symbol:@"tag" action:^{NSArray *a=[NMExploreCategories() subarrayWithRange:NSMakeRange(1,NMExploreCategories().count-1)];NMChoose(w,NML(@"Topics"),a,w.model.values[@"category"],^(NSUInteger i){[w.model change:@"category" value:a[i]];});}];
        [self.form addArrangedSubview:NMLabel(NML(@"More options"),16,UIFontWeightSemibold)];
        [self addCreationRow:@"timeZone" title:NML(@"Time zone") value:@"" symbol:@"globe" action:^{[w chooseTimeZone];}];
        [self addCreationRow:@"capacity" title:NML(@"Attendee limit") value:@"" symbol:@"person.3" action:^{[w editValue:@"capacity" title:NML(@"Attendee limit") multiline:NO];}];
        [self.form addArrangedSubview:NMCreationCaption(NML(@"Each attendee can bring up to 3 guests, subject to capacity. Publishing an event costs 20 coins."))];
        if(!self.model.editing){self.save=[NMButton button:NML(@"Save draft") symbol:@"square.and.arrow.down" action:^{[w saveDraft];}];self.save.backgroundColor=NMColor(0xfff2ec);[self.form addArrangedSubview:self.save];}
        [self.form addArrangedSubview:NMCreationCaption(NML(@"Edit details. Canceling a published event does not refund the publishing fee."))];
    }
    [self.form addArrangedSubview:self.failure];[self.form addArrangedSubview:self.draftNotice];
}
- (void)editValue:(NSString *)key title:(NSString *)title multiline:(BOOL)multiline {
    __weak typeof(self) w=self;
    NMContentSheet *sheet=[[NMContentSheet alloc]initWithTitle:title build:^(NMContentSheet *page){
        __weak NMContentSheet *p=page;UITextView *text=nil;NMFormField *field=nil;
        if(multiline){text=UITextView.new;NMInstallKeyboardAccessory(text);text.font=[UIFont systemFontOfSize:16];text.text=NMString(w.model.values[key]);text.backgroundColor=NMColor(0xfff9f6);text.layer.cornerRadius=16;text.textContainerInset=UIEdgeInsetsMake(15,12,15,12);[text.heightAnchor constraintEqualToConstant:220].active=YES;[page.form addArrangedSubview:text];}
        else {field=[[NMFormField alloc]initWithLabel:title placeholder:title password:NO];field.input.text=[w.model.values[key] description];field.maximumLength=[key isEqual:@"capacity"]?5:250;field.input.keyboardType=[key isEqual:@"capacity"]?UIKeyboardTypeNumberPad:UIKeyboardTypeDefault;[page.form addArrangedSubview:field];}
        NMButton *done=[NMButton button:NML(@"Save changes") symbol:nil action:^{NSString *value=multiline?text.text:field.input.text;if(value.length>(multiline?10000:250)){[NMToast show:NML(@"Please shorten your text.") inViewController:p];return;}if([key isEqual:@"capacity"]&&(value.integerValue<1||value.integerValue>10000||[value rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location!=NSNotFound)){[NMToast show:NML(@"Choose a limit between 1 and 10,000.") inViewController:p];return;}[p.view endEditing:YES];[w.model change:key value:[key isEqual:@"capacity"]?@(value.integerValue):value];[p closeThen:^{}];}];done.gradient=YES;[page.footer addArrangedSubview:done];
    }];NMPresentSheet(self,sheet);
}
- (BOOL)wizardValid {
    switch(self.wizardStep){case 0:return NMString(self.model.values[@"city"]).length>2;case 1:return NMArray(self.model.values[@"topics"]).count>=3;case 2:return [NMString(self.model.values[@"name"]) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length>=5;case 3:return [NMString(self.model.values[@"description"]) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length>=50;default:return self.coverChosen&&self.model.valid;}
}
- (void)advanceWizard {
    if(![self wizardValid])return;[self.view endEditing:YES];self.wizardStep++;[self buildGroupStep];[self updateControls];
    if(!UIAccessibilityIsReduceMotionEnabled()){self.form.alpha=0;self.form.transform=CGAffineTransformMakeTranslation(12,0);[UIView animateWithDuration:.22 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{self.form.alpha=1;self.form.transform=CGAffineTransformIdentity;} completion:nil];}
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,self.form);
}
- (void)goBack {
    if(self.model.isGroup&&!self.model.editing&&self.wizardStep>0&&!self.submitting){[self.view endEditing:YES];self.wizardStep--;[self buildGroupStep];[self updateControls];return;}[super goBack];
}
- (void)buildGroupStep {
    for(UIView *v in self.form.arrangedSubviews)[v removeFromSuperview];[self.placeholders removeAllObjects];[self.limits removeAllObjects];self.preview=nil;self.previewPath=nil;self.costBanner=nil;self.creationRows=NSMutableDictionary.new;
    self.form.spacing=18;
    UIStackView *progress=NMStack(UILayoutConstraintAxisHorizontal,6);progress.distribution=UIStackViewDistributionFillEqually;
    for(NSInteger i=0;i<5;i++){UIView *bar=UIView.new;bar.backgroundColor=i<=self.wizardStep?NMAccent():NMColor(0xf3ece8);bar.layer.cornerRadius=2;[bar.heightAnchor constraintEqualToConstant:4].active=YES;[progress addArrangedSubview:bar];}progress.isAccessibilityElement=YES;progress.accessibilityLabel=[NSString stringWithFormat:NML(@"Step %ld of 5"),(long)self.wizardStep+1];[self.form addArrangedSubview:progress];
    NSArray *titles=@[NML(@"Where will your group be based?"),NML(@"Choose the topics for your group"),NML(@"Name your group"),NML(@"Describe your group"),NML(@"Start your community")];
    [self.form addArrangedSubview:NMLabel(titles[self.wizardStep],26,UIFontWeightBold)];__weak typeof(self) w=self;
    if(self.wizardStep==0){[self addCostBanner];[self.form addArrangedSubview:NMCreationCaption(NML(@"Connect with people near you. You can change this later."))];[self field:@"city" label:NML(@"City") max:120 keyboard:UIKeyboardTypeDefault];[self.form addArrangedSubview:NMCreationCaption(NML(@"One-time creation fee. No subscription. Update your group details anytime."))];}
    else if(self.wizardStep==1){[self.form addArrangedSubview:NMCreationCaption(NML(@"Choose at least 3 topics to help people discover your group."))];
        NSArray *topics=NMInterestOptions();for(NSUInteger i=0;i<topics.count;i+=2){UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,8);row.distribution=UIStackViewDistributionFillEqually;for(NSUInteger j=i;j<MIN(i+2,topics.count);j++){NSString *topic=topics[j];BOOL selected=[NMArray(self.model.values[@"topics"]) containsObject:topic];NMButton *chip=[NMButton button:topic symbol:selected?@"checkmark":@"plus" action:^{NSMutableArray *a=[NMArray(w.model.values[@"topics"]) mutableCopy];if([a containsObject:topic])[a removeObject:topic];else if(a.count<10)[a addObject:topic];else{[NMToast show:NML(@"Choose up to 10 topics.") inViewController:w];return;}CGPoint offset=w.scroll.contentOffset;[w.model change:@"topics" value:a];[w buildGroupStep];[w.scroll setContentOffset:offset animated:NO];[w updateControls];}];chip.gradient=selected;chip.backgroundColor=NMColor(0xfff0eb);chip.titleLabel.numberOfLines=2;chip.accessibilityValue=selected?NML(@"Selected"):NML(@"Not selected");[row addArrangedSubview:chip];}if(row.arrangedSubviews.count<2)[row addArrangedSubview:UIView.new];[self.form addArrangedSubview:row];}
        [self.form addArrangedSubview:NMCreationCaption([NSString stringWithFormat:NML(@"%lu selected"),(unsigned long)NMArray(self.model.values[@"topics"]).count])];}
    else if(self.wizardStep==2){[self.form addArrangedSubview:NMCreationCaption(NML(@"Choose a name that gives people a clear idea of what the group is about."))];[self field:@"name" label:NML(@"Your group name") max:120 keyboard:UIKeyboardTypeDefault];[self.form addArrangedSubview:NMCreationCaption(NML(@"Minimum 5 characters"))];[self.form addArrangedSubview:NMCommunityInfo(@"lightbulb",NML(@"Tip"),NML(@"Choose a name that feels welcoming and reflects what your community will do together."))];}
    else if(self.wizardStep==3){[self.form addArrangedSubview:NMCreationCaption(NML(@"People will see this when they discover your group. You can update it later."))];[self text:@"description" label:NML(@"About your group") max:3000 hint:NML(@"Minimum 50 characters")];[self.form addArrangedSubview:NMCreationCaption(NML(@"50 characters minimum"))];[self.form addArrangedSubview:NMLabel(NML(@"Tips for a great description"),17,UIFontWeightSemibold)];[self.form addArrangedSubview:NMCreationCaption(NML(@"What's the group goal?\nWho are you hoping to meet?\nWhat will you do at your events?"))];}
    else {[self addCostBanner];[self addCover];[self.form addArrangedSubview:NMLabel(NMString(self.model.values[@"name"]),23,UIFontWeightBold)];[self.form addArrangedSubview:NMCreationCaption(NMString(self.model.values[@"city"]))];[self.form addArrangedSubview:NMLabel(NMString(self.model.values[@"description"]),14,UIFontWeightRegular)];[self.form addArrangedSubview:NMCreationCaption([NMArray(self.model.values[@"topics"]) componentsJoinedByString:@" · "])];}
    [self.form addArrangedSubview:self.failure];[self.form addArrangedSubview:self.draftNotice];[self.scroll setContentOffset:CGPointZero animated:NO];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.model selectDefaultGroupIfNeeded];
    if (self.isViewLoaded)
        [self updateControls];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.resumePayment) {
        self.resumePayment = NO;
        [self submitForm];
        return;
    }
    __weak typeof(self) weakSelf = self;
    [NMAppRepository.shared refresh:^(NSError *error) {
        [weakSelf.model selectDefaultGroupIfNeeded];
        [weakSelf updateControls];
    }];
}
- (BOOL)hasUnsavedChanges {
    return self.model.working || self.uploading || self.finishing || self.model.dirty;
}
- (void)field:(NSString *)key label:(NSString *)label max:(NSInteger)maximum keyboard:(UIKeyboardType)keyboard {
    NMFormField *field = [[NMFormField alloc] initWithLabel:label placeholder:label password:NO];
    field.maximumLength = maximum;
    field.spacing=7;
    field.input.backgroundColor=UIColor.whiteColor;
    field.input.layer.borderWidth=1;field.input.layer.borderColor=NMColor(0xefddd6).CGColor;
    if([key isEqual:@"title"]){field.input.font=[UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];field.input.attributedPlaceholder=[[NSAttributedString alloc]initWithString:NML(@"Event title") attributes:@{NSForegroundColorAttributeName:NMColor(0x918b88)}];}
    for(NSLayoutConstraint *c in field.input.constraints)if(c.firstAttribute==NSLayoutAttributeHeight)c.constant=48;
    field.input.keyboardType = keyboard;
    field.input.returnKeyType = UIReturnKeyDone;
    id value = self.model.values[key];
    field.input.text = [value isKindOfClass:NSArray.class]    ? [value componentsJoinedByString:@", "]
                       : [value isKindOfClass:NSNumber.class] ? [value stringValue]
                                                              : NMString(value);
    __weak typeof(self) weakSelf = self;
    field.onChange = ^(NSString *text) {
        id value = text;
        if ([key isEqual:@"topics"]) {
            NSMutableArray *tags = NSMutableArray.new;
            for (NSString *raw in [text componentsSeparatedByString:@","]) {
                NSString *tag = [raw stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                if (tag.length)
                    [tags addObject:tag];
            }
            value = tags;
        } else if ([key isEqual:@"capacity"]) {
            NSCharacterSet *bad = NSCharacterSet.decimalDigitCharacterSet.invertedSet;
            value = @([text rangeOfCharacterFromSet:bad].location == NSNotFound ? text.integerValue : 0);
        }
        [weakSelf.model change:key value:value];
        weakSelf.draftNotice.hidden = YES;
    };
    [self.form addArrangedSubview:field];
}
- (void)text:(NSString *)key label:(NSString *)label max:(NSInteger)maximum hint:(NSString *)hint {
    [self.form addArrangedSubview:NMLabel(label, 13, UIFontWeightSemibold)];
    UITextView *text = UITextView.new;
    NMInstallKeyboardAccessory(text);
    text.delegate = self;
    text.accessibilityLabel = label;
    text.accessibilityIdentifier = key;
    text.font = [UIFont systemFontOfSize:16];
    text.backgroundColor = UIColor.whiteColor;
    text.layer.borderWidth=1;text.layer.borderColor=NMColor(0xefddd6).CGColor;
    text.layer.cornerRadius = 16;
    text.textContainerInset = UIEdgeInsetsMake(14, 12, 14, 12);
    text.text = NMString(self.model.values[key]);
    [text.heightAnchor constraintEqualToConstant:[key isEqual:@"rules"] ? 115 : 165].active = YES;
    UILabel *placeholder = NMLabel(hint, 16, UIFontWeightRegular);
    placeholder.textColor = UIColor.placeholderTextColor;
    placeholder.userInteractionEnabled = NO;
    placeholder.hidden = text.text.length > 0;
    [text addSubview:placeholder];
    placeholder.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [placeholder.topAnchor constraintEqualToAnchor:text.topAnchor constant:14],
        [placeholder.leadingAnchor constraintEqualToAnchor:text.leadingAnchor constant:17],
        [placeholder.widthAnchor constraintEqualToAnchor:text.widthAnchor constant:-34]
    ]];
    self.placeholders[key] = placeholder;
    self.limits[key] = @(maximum);
    [self.form addArrangedSubview:text];
}
- (BOOL)textView:(UITextView *)text shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)replacement {
    return NMTextReplacementAllowed(text.text ?: @"", range, replacement, NMInteger(self.limits[text.accessibilityIdentifier]), text.markedTextRange != nil);
}
- (void)textViewDidChange:(UITextView *)text {
    [self.model change:text.accessibilityIdentifier value:text.text ?: @""];
    [(UILabel *)self.placeholders[text.accessibilityIdentifier] setHidden:text.text.length > 0];
    self.draftNotice.hidden = YES;
}
- (void)updateControls {
    BOOL pending=self.model.working||self.uploading||self.finishing||self.checkingFee;
    self.submitting=pending;self.paymentLoading.hidden=!pending;self.paymentLoading.animating=pending;
    BOOL wizard=self.model.isGroup&&!self.model.editing;
    self.submit.enabled=(wizard?[self wizardValid]:self.model.valid)&&!pending;
    if(self.model.isGroup)[self.submit setTitle:self.model.editing?NML(@"Save changes"):self.wizardStep<4?NML(@"Next"):NML(@"Create group") forState:UIControlStateNormal];
    self.save.enabled=!pending;self.form.userInteractionEnabled=!pending;self.footer.userInteractionEnabled=!pending;
    self.failure.hidden=!self.model.error;self.failure.text=self.model.error.localizedDescription;
    BOOL chosen=self.model.editing||self.coverChosen||NMString(self.model.values[@"coverURL"]).length;
    ((NMCreationCoverButton *)self.coverButton).hasCover=chosen;[self.coverButton setNeedsLayout];
    self.preview.hidden=!chosen;[self.coverButton viewWithTag:720].hidden=chosen;
    NSString *path=NMCoverPath(NMInteger(self.model.values[@"cover"]),NMString(self.model.values[@"coverURL"]));
    if(chosen&&self.preview&&![path isEqual:self.previewPath]){self.previewPath=path;[self.preview loadPath:path];}
    UILabel *balance=(UILabel *)[self.costBanner viewWithTag:712];balance.text=[NSString stringWithFormat:NML(@"%@ · Balance: %ld coins"),self.model.isGroup?NML(@"One-time fee"):NML(@"Pay when you publish"),(long)NMInteger(NMAppStore.shared.snapshot[@"balance"])];self.costBanner.accessibilityValue=balance.text;
    if(!self.model.isGroup){
        NSString *start=NMString(self.model.values[@"localStart"]),*end=NMString(self.model.values[@"localEnd"]);
        NMCreationValue(self.startButton,start.length?[self displayDate:start]:NML(@"Choose date & time"));NSString *endText=end.length?[self displayDate:end]:NML(@"Choose end time");if(start.length>=10&&end.length>=10&&[[start substringToIndex:10] isEqual:[end substringToIndex:10]])endText=[endText componentsSeparatedByString:@" · "].lastObject;NMCreationValue(self.endButton,endText);
        NSDictionary *fallback=@{@"group":NML(@"Choose a group"),@"location":NML(@"Add location"),@"description":NML(@"Add description"),@"category":NML(@"Choose topics"),@"capacity":NML(@"Not set"),@"timeZone":NML(@"Choose time zone")};
        for(NSString *key in fallback){id raw=self.model.values[key];NSString *value=[raw isKindOfClass:NSNumber.class]?[raw stringValue]:NMString(raw);if([key isEqual:@"description"]&&value.length>55)value=[[value substringToIndex:55] stringByAppendingString:@"…"];NMCreationValue(self.creationRows[key],value.length?value:fallback[key]);}
    }
}
- (NSString *)displayDate:(NSString *)value {
    if(!value.length)return NML(@"Choose date & time");
    NSDateFormatter *f=NSDateFormatter.new;f.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];f.timeZone=[NSTimeZone timeZoneWithName:NMString(self.model.values[@"timeZone"])];f.dateFormat=@"yyyy-MM-dd'T'HH:mm";NSDate *date=[f dateFromString:value];if(!date)return value;f.locale=NMAppLocale();f.dateFormat=[NSDateFormatter dateFormatFromTemplate:@"yyyyMMMdjm" options:0 locale:NMAppLocale()];return [f stringFromDate:date];
}
- (void)chooseGroup {
    NSArray *groups=[self.model ownedGroups];NSMutableArray *names=NSMutableArray.new;for(NMGroup *g in groups)[names addObject:g.name];[names addObject:NML(@"Create a new group")];
    __weak typeof(self) w=self;NMChoose(self,NML(@"Choose a group"),names,NMString(self.model.values[@"group"]),^(NSUInteger i){if(i==groups.count){[NMRouter openRoute:@"createGroup" parameters:@{} from:w modal:NO];return;}NMGroup *g=groups[i];[w.model change:@"groupId" value:@(g.identifier)];[w.model change:@"group" value:g.name];});
}
- (void)chooseTimeZone {
    NSMutableOrderedSet *zones = [NSMutableOrderedSet orderedSetWithArray:@[
        NSTimeZone.localTimeZone.name, @"America/New_York", @"America/Los_Angeles", @"Europe/London", @"Asia/Shanghai",
        @"UTC"
    ]];
    __weak typeof(self) weakSelf = self;
    NMChoose(self, NML(@"Time zone"), zones.array, self.model.values[@"timeZone"], ^(NSUInteger i) {
        [weakSelf.model change:@"timeZone" value:zones.array[i]];
    });
}
- (void)date:(NSString *)key {
    __weak typeof(self) weakSelf = self;
    NMCommunityDate(self, NMString(self.model.values[key]), self.model.values[@"timeZone"], ^(NSString *value) {
        [weakSelf.model change:key value:value];
        if ([key isEqual:@"localStart"] && !NMString(weakSelf.model.values[@"localEnd"]).length) {
            NSDateFormatter *formatter = NSDateFormatter.new;
            formatter.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
            formatter.timeZone = [NSTimeZone timeZoneWithName:weakSelf.model.values[@"timeZone"]];
            formatter.dateFormat = @"yyyy-MM-dd'T'HH:mm";
            NSDate *start = [formatter dateFromString:value];
            if (start)
                [weakSelf.model change:@"localEnd"
                                 value:[formatter stringFromDate:[start dateByAddingTimeInterval:7200]]];
        }
    });
}
- (void)covers {
    __weak typeof(self) weakSelf = self;
    NMContentSheet *sheet = [[NMContentSheet alloc]
        initWithTitle:NML(@"Cover photo")
                build:^(NMContentSheet *page) {
                    __weak NMContentSheet *weakPage = page;
                    for (NSInteger row = 0; row < 5; row++) {
                        UIStackView *rail = NMStack(UILayoutConstraintAxisHorizontal, 8);
                        rail.distribution = UIStackViewDistributionFillEqually;
                        for (NSInteger column = 1; column <= 3; column++) {
                            NSInteger cover = row * 3 + column;
                            NMButton *button = [NMButton button:@""
                                                         symbol:nil
                                                         action:^{
                                                             [weakPage closeThen:^{
                                                                 weakSelf.coverChosen=YES;
                                                                 [weakSelf.model change:@"cover" value:@(cover)];
                                                                 [weakSelf.model change:@"coverURL" value:@""];
                                                             }];
                                                         }];
                            button.accessibilityLabel = [NSString stringWithFormat:NML(@"Cover photo %ld"), (long)cover];
                            UIView *image = NMCommunityCover(cover, @"", 75);
                            image.userInteractionEnabled = NO;
                            [button addSubview:image];
                            NMPin(image, button, UIEdgeInsetsZero);
                            [rail addArrangedSubview:button];
                        }
                        [page.form addArrangedSubview:rail];
                    }
                }];
    NMPresentSheet(self, sheet);
}
- (void)upload {
    if (self.uploading)
        return;
    [self.view endEditing:YES];
    self.uploading = YES;
    [self updateControls];
    self.picker = NMAvatarPicker.new;
    __weak typeof(self) weakSelf = self;
    [self.picker startCoverIn:self
                   completion:^(NSDictionary *result, NSString *error) {
                       weakSelf.uploading = NO;
                       weakSelf.picker = nil;
                       if (NMString(result[@"coverURL"]).length) {
                           weakSelf.coverChosen=YES;
                           [weakSelf.model change:@"coverURL" value:result[@"coverURL"]];
                       }
                       [weakSelf updateControls];
                       if (error.length)
                           [NMToast show:error inViewController:weakSelf];
                   }];
}
- (void)saveDraft {
    [self.view endEditing:YES];
    __weak typeof(self) weakSelf = self;
    [self.model saveDraft:^(NSError *error) {
        if (!error)
            weakSelf.draftNotice.hidden = NO;
    }];
}
- (void)submitForm {
    [self.view endEditing:YES];
    if (self.model.working || self.checkingFee || !self.model.valid) return;
    if (self.model.editing) { [self performSubmit]; return; }
    self.checkingFee = YES;
    [self updateControls];
    __weak typeof(self) w = self;
    [NMCommunicationRepository.new wallet:^(NSDictionary *result, NSError *error) {
        w.checkingFee = NO;
        [w updateControls];
        if (!w || w.navigationController.topViewController != w) return;
        if (error) { [NMToast show:error.localizedDescription inViewController:w]; return; }
        NSInteger balance = NMInteger(result[@"balance"]);
        NMContentSheet *sheet = [[NMContentSheet alloc] initWithTitle:NML(@"Confirm payment") build:^(NMContentSheet *page) {
            __weak NMContentSheet *p = page;
            [page.form addArrangedSubview:NMLabel(NMString(w.model.values[w.model.isGroup ? @"name" : @"title"]), 23, UIFontWeightBold)];
            [page.form addArrangedSubview:NMCommunityInfo(@"sparkles", w.model.isGroup ? NML(@"Create one group · 20 coins") : NML(@"Publish one event · 20 coins"), NML(@"One-time fee"))];
            [page.form addArrangedSubview:NMLabel([NSString stringWithFormat:NML(@"Your balance: %ld coins"), (long)balance], 16, UIFontWeightMedium)];
            [page.form addArrangedSubview:NMLabel(balance >= 20 ? [NSString stringWithFormat:NML(@"Balance after %@: %ld coins"), w.model.isGroup ? @"creating" : @"publishing", (long)(balance - 20)] : [NSString stringWithFormat:NML(@"You need %ld more coins. Your details and cover are kept here."), (long)(20 - balance)], 14, UIFontWeightRegular)];
            [page.form addArrangedSubview:NMLabel(w.model.isGroup ? NML(@"No subscription. Update your group details anytime. Publishing events costs coins separately.") : NML(@"Update this event’s details anytime. Canceling a published event does not refund the publishing fee."), 13, UIFontWeightRegular)];
            NMButton *pay = [NMButton button:balance >= 20 ? (w.model.isGroup ? NML(@"Pay 20 coins & create group") : NML(@"Pay 20 coins & publish")) : NML(@"Add coins") symbol:nil action:^{
                p.view.userInteractionEnabled = NO;
                [p closeThen:^{
                    if (balance >= 20) [w performSubmit];
                    else { w.resumePayment = YES; [NMRouter openRoute:@"wallet" parameters:@{} from:w modal:NO]; }
                }];
            }];
            pay.gradient = YES;
            [page.footer addArrangedSubview:pay];
            [page.footer addArrangedSubview:[NMButton button:NML(@"Keep editing") symbol:nil action:^{ [p closeThen:^{}]; }]];
        }];
        NMPresentSheet(w, sheet);
    }];
}
- (void)performSubmit {
    [self.view endEditing:YES];
    __weak typeof(self) weakSelf = self;
    [self.model submit:^(NSDictionary *result, NSError *error) {
        if (error)
            return;
        NSInteger identifier = NMInteger(result[@"id"]);
        if (weakSelf.model.editing) {
            weakSelf.dirtyCheck = nil;
            [weakSelf finishEditing];
            return;
        }
        if (!weakSelf.model.isGroup) {
            weakSelf.finishing = YES;
            [weakSelf updateControls];
            [NMCommunityRepository.shared saveDraft:nil
                                         completion:^(NSDictionary *r, NSError *error) {
                                             weakSelf.finishing = NO;
                                             if (error)
                                                 [NMToast show:NML(@"Published. Your saved draft could not be cleared.")
                                                     inViewController:weakSelf];
                                             [weakSelf showCreated:identifier];
                                         }];
        } else
            [weakSelf showCreated:identifier];
    }];
}
- (void)showCreated:(NSInteger)identifier {
    self.dirtyCheck = nil;
    NSArray *stack = self.navigationController.viewControllers;
    if (self.model.isGroup && stack.count > 1 &&
        [stack[stack.count - 2] isKindOfClass:NMCommunityEditorViewController.class]) {
        [self finishEditing];
        return;
    }
    UIViewController *page =
        [NMRouter controllerForRoute:self.model.isGroup ? @"group" : @"event"
                          parameters:@{@"id" : @(identifier), @"name" : NMString(self.model.values[@"name"])}];
    page.hidesBottomBarWhenPushed = YES;
    NSMutableArray *controllers = stack.mutableCopy;
    if (controllers.count)
        [controllers removeLastObject];
    [controllers addObject:page];
    [self.navigationController setViewControllers:controllers animated:YES];
}
@end
