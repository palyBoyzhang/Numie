#import "NMLocalization.h"
#import "NMGroupSettingsViewController.h"
#import "NMGroupFeaturesRepository.h"
#import "NMRouter.h"
#import "NMImageView.h"
#import "NMFormField.h"
#import "NMActionSheet.h"
#import "NMAvatarPicker.h"
#import "NMContentSheet.h"
@interface NMGroupSettingsViewController () <UITextViewDelegate>
@property(nonatomic) NSInteger groupID;
@property(nonatomic,copy) NSString *mode;
@property(nonatomic,strong) NMGroupFeaturesRepository *repository;
@property(nonatomic,strong) NSURLSessionDataTask *task;
@property(nonatomic,strong) NSDictionary *baseline,*groupData;
@property(nonatomic,strong) NSMutableDictionary *draft,*basic;
@property(nonatomic,strong) NMButton *saveButton;
@property(nonatomic,strong) NMLoadingMark *savingMark;
@property(nonatomic,strong) UILabel *welcomePlaceholder,*welcomeCounter;
@property(nonatomic,strong) NMAvatarPicker *picker;
@property(nonatomic) BOOL loading,working,picking;
@end
@implementation NMGroupSettingsViewController
- (instancetype)initWithGroup:(NSInteger)group mode:(NSString *)mode {if((self=[super init])){_groupID=group;_mode=mode.copy;_repository=NMGroupFeaturesRepository.new;}return self;}
- (void)dealloc {[_task cancel];}
- (BOOL)hasUnsavedChanges {return self.working||self.picking|| (self.baseline && ![self.values isEqual:self.baseline]);}
- (NSDictionary *)values {if([self.mode isEqual:@"basic"])return @{ @"basic":self.basic?:@{} };return self.draft?:@{};}
- (void)viewDidLoad {[super viewDidLoad];[self buildFormWithTitle:[self.mode isEqual:@"notifications"]?NML(@"Group notifications"):@"" close:![self.mode isEqual:@"notifications"]];self.view.accessibilityIdentifier=[@"numie.native.groupSettings." stringByAppendingString:self.mode];[self load];}
- (void)load {
    self.loading=YES;[self clearForm];NMPageStateView *state=NMPageStateView.new;[state showLoading];[self.form addArrangedSubview:state];
    __weak typeof(self) w=self;BOOL notifications=[self.mode isEqual:@"notifications"];
    self.task=[self.repository loadGroup:self.groupID component:notifications?@"notification-preferences":@"settings" query:nil completion:^(NSDictionary *r,NSError *e){
        w.loading=NO;if(e){[w clearForm];NMPageStateView *failure=NMPageStateView.new;[failure showMessage:e.localizedDescription retry:^{[w load];}];[w.form addArrangedSubview:failure];return;}
        if(notifications){w.draft=[NMDictionary(r[@"preferences"]) mutableCopy];w.groupData=NMDictionary(r[@"group"]);if(NMString(w.groupData[@"name"]).length)[w configureTitle:w.groupData[@"name"] close:NO];}
        else {NSDictionary *g=NMDictionary(r[@"group"]);w.draft=NSMutableDictionary.new;
            if([w.mode isEqual:@"members"])for(NSString *key in @[@"approval",@"requirePhoto",@"welcome"])w.draft[key]=g[key]?:([key isEqual:@"welcome"]?@"":@NO);
            if([w.mode isEqual:@"privacy"])w.draft[@"private"]=g[@"private"]?:@NO;
            if([w.mode isEqual:@"features"])w.draft[@"features"]=[NMDictionary(g[@"features"]) mutableCopy];
            w.basic=NSMutableDictionary.new;for(NSString *key in @[@"name",@"description",@"city",@"cover",@"coverURL",@"topics",@"country",@"zipCode",@"videoURL",@"memberLabel",@"slug"])if(g[key])w.basic[key]=g[key];
            w.groupData=g;
        }
        w.baseline=[[NSDictionary alloc]initWithDictionary:w.values copyItems:YES];[w render];
    }];
}
- (void)clearForm {for(UIView *v in self.form.arrangedSubviews.copy){[self.form removeArrangedSubview:v];[v removeFromSuperview];}for(UIView *v in self.footer.arrangedSubviews.copy){[self.footer removeArrangedSubview:v];[v removeFromSuperview];}}
- (void)changed {self.saveButton.enabled=!self.working&&!self.picking&&![self.values isEqual:self.baseline];}
- (void)paragraph:(NSString *)text {UILabel *label=NMLabel(text,14,UIFontWeightRegular);label.textColor=NMColor(0x888888);[self.form addArrangedSubview:label];}
- (void)header:(NSString *)title {
    [self.form addArrangedSubview:NMLabel(title,28,UIFontWeightBold)];NSDictionary *g=self.groupData;
    UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,20);row.alignment=UIStackViewAlignmentCenter;
    NMImageView *image=NMImageView.new;image.layer.cornerRadius=12;[image.widthAnchor constraintEqualToConstant:126].active=YES;[image.heightAnchor constraintEqualToConstant:76].active=YES;[image loadPath:NMCoverPath(NMInteger(g[@"cover"]),NMString([self.mode isEqual:@"basic"]?self.basic[@"coverURL"]:g[@"coverURL"]))];[row addArrangedSubview:image];
    UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,10);[copy addArrangedSubview:NMLabel(NMString(g[@"name"]),15,UIFontWeightSemibold)];UILabel *members=NMLabel([NSString stringWithFormat:NML(@"%ld members"),(long)NMInteger(g[@"members"])],14,UIFontWeightRegular);members.textColor=NMColor(0x888888);[copy addArrangedSubview:members];[row addArrangedSubview:copy];[self.form addArrangedSubview:row];[self.form setCustomSpacing:32 afterView:row];
}
- (void)toggle:(NSString *)key title:(NSString *)title detail:(NSString *)detail features:(BOOL)features {
    UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,20);row.alignment=UIStackViewAlignmentCenter;UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,6);[copy addArrangedSubview:NMLabel(title,15,UIFontWeightSemibold)];if(detail.length){UILabel *label=NMLabel(detail,13,UIFontWeightRegular);label.textColor=NMColor(0x888888);[copy addArrangedSubview:label];}[row addArrangedSubview:copy];UISwitch *control=UISwitch.new;control.onTintColor=NMColor(0x34c759);control.on=[(features?self.draft[@"features"]:self.draft)[key] boolValue];control.accessibilityLabel=title;control.accessibilityIdentifier=key;control.tag=features?1:0;control.enabled=!self.working&&(![self.mode isEqual:@"notifications"]||[key isEqual:@"enabled"]||[self.draft[@"enabled"]boolValue]);[control addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];[row addArrangedSubview:control];[control setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[row.heightAnchor constraintGreaterThanOrEqualToConstant:60].active=YES;[self.form addArrangedSubview:row];
}
- (void)toggleChanged:(UISwitch *)control {NSMutableDictionary *target=control.tag?self.draft[@"features"]:self.draft;target[control.accessibilityIdentifier]=@(control.on);if([self.mode isEqual:@"notifications"]&&[control.accessibilityIdentifier isEqual:@"enabled"])[self render];else [self changed];}
- (void)field:(NSString *)key title:(NSString *)title placeholder:(NSString *)placeholder {
    NMFormField *field=[[NMFormField alloc]initWithLabel:title placeholder:placeholder password:NO];field.input.text=NMString(self.basic[key]);field.input.accessibilityLabel=title;field.input.backgroundColor=UIColor.whiteColor;field.input.layer.borderWidth=1;field.input.layer.borderColor=NMColor(0xeee5e1).CGColor;field.input.autocorrectionType=UITextAutocorrectionTypeNo;
    __weak typeof(self) w=self;field.onChange=^(NSString *text){w.basic[key]=text;[w changed];};[self.form addArrangedSubview:field];
}
- (UITextView *)textArea:(NSString *)text title:(NSString *)title tag:(NSInteger)tag {
    [self.form addArrangedSubview:NMLabel(title,15,UIFontWeightSemibold)];UITextView *input=UITextView.new;input.text=text;input.delegate=self;input.tag=tag;input.accessibilityLabel=title;input.font=[UIFont systemFontOfSize:15];input.layer.borderWidth=1;input.layer.borderColor=NMColor(0xeee5e1).CGColor;input.layer.cornerRadius=12;input.textContainerInset=UIEdgeInsetsMake(14,12,14,12);[input.heightAnchor constraintEqualToConstant:160].active=YES;[self.form addArrangedSubview:input];return input;
}
- (void)textViewDidChange:(UITextView *)textView {if(textView.tag==1){self.draft[@"welcome"]=textView.text;self.welcomePlaceholder.hidden=textView.text.length>0;self.welcomeCounter.text=[NSString stringWithFormat:@"%lu / 2000",(unsigned long)textView.text.length];}else self.basic[@"description"]=textView.text;[self changed];}
- (BOOL)textView:(UITextView *)textView shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {return textView.text.length-range.length+text.length<=(textView.tag==1?2000:3000);}
- (void)render {
    [self clearForm];self.form.spacing=22;__weak typeof(self) w=self;
    if([self.mode isEqual:@"overview"]){[self header:NML(@"Group Settings")];
        for(NSArray *entry in @[@[NML(@"Basic information"),@"pencil",@"basic"],@[NML(@"New member settings"),@"person.2",@"members"],@[NML(@"Group Privacy"),@"lock",@"privacy"],@[NML(@"Optional features"),@"slider.horizontal.3",@"features"]]){
            NMButton *button=[NMButton button:@"" symbol:nil action:^{[NMRouter pushController:[[NMGroupSettingsViewController alloc]initWithGroup:w.groupID mode:entry[2]] from:w];}];button.backgroundColor=UIColor.whiteColor;button.layer.cornerRadius=22;button.layer.borderWidth=1;button.layer.borderColor=NMColor(0xeeeeee).CGColor;button.accessibilityLabel=entry[0];UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,20);copy.userInteractionEnabled=NO;UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:entry[1] withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:28]]];icon.contentMode=UIViewContentModeLeft;icon.tintColor=NMColor(0x9c3c50);[copy addArrangedSubview:icon];UILabel *name=NMLabel(entry[0],22,UIFontWeightSemibold);name.textColor=NMColor(0x9c3c50);[copy addArrangedSubview:name];[button addSubview:copy];NMPin(copy,button,UIEdgeInsetsMake(26,24,26,24));[button.heightAnchor constraintGreaterThanOrEqualToConstant:142].active=YES;[self.form addArrangedSubview:button];
        }return;
    }
    if([self.mode isEqual:@"notifications"]){
        [self toggle:@"enabled" title:NML(@"Get Group Notifications") detail:@"" features:NO];[self paragraph:NML(@"NOTIFICATIONS ABOUT GROUP ACTIVITY")];
        [self toggle:@"photosComments" title:NML(@"Photos and comments") detail:@"" features:NO];[self toggle:@"newEventAnnouncements" title:NML(@"New event announcements") detail:@"" features:NO];
    }else{
        NSString *title=@{@"basic":NML(@"Basic information"),@"members":NML(@"New Member Settings"),@"privacy":NML(@"Privacy Settings"),@"features":NML(@"Optional features")}[self.mode];[self header:title?:NML(@"Group Settings")];
        if([self.mode isEqual:@"members"]){
            [self toggle:@"approval" title:NML(@"Require approval for new members") detail:NML(@"Allow anyone to join, or require approval from the leadership team first.") features:NO];[self toggle:@"requirePhoto" title:NML(@"Require photo") detail:NML(@"Require a profile photo when people join or request to join the group.") features:NO];
            [self paragraph:NML(@"A welcome message is sent when someone joins. Introduce the group, share guidelines and help new members feel welcome.")];
            UITextView *welcome=[self textArea:NMString(self.draft[@"welcome"]) title:NML(@"Welcome message to new members") tag:1];self.welcomePlaceholder=NMLabel(NML(@"Give a warm welcome! A personalized message helps new members feel valued and connected."),15,UIFontWeightRegular);self.welcomePlaceholder.textColor=NMColor(0x999999);self.welcomePlaceholder.userInteractionEnabled=NO;self.welcomePlaceholder.hidden=welcome.text.length>0;[welcome addSubview:self.welcomePlaceholder];NMPin(self.welcomePlaceholder,welcome,UIEdgeInsetsMake(14,16,80,16));self.welcomeCounter=NMLabel([NSString stringWithFormat:@"%lu / 2000",(unsigned long)welcome.text.length],12,UIFontWeightRegular);self.welcomeCounter.textColor=NMColor(0x999999);[self.form addArrangedSubview:self.welcomeCounter];
        }else if([self.mode isEqual:@"features"]){
            for(NSArray *item in @[@[@"messageBoard",NML(@"Message board"),NML(@"message board")],@[@"photoAlbums",NML(@"Photo albums"),NML(@"photo albums")],@[@"mailingList",NML(@"Mailing list"),NML(@"mailing list")],@[@"memberIntroductions",NML(@"Member introductions"),NML(@"member introductions")]]) [self toggle:item[0] title:item[1] detail:[NSString stringWithFormat:NML(@"Let members use %@ in your group."),item[2]] features:YES];
        }else if([self.mode isEqual:@"privacy"]){
            [self.form addArrangedSubview:NMLabel(NML(@"Set group privacy"),18,UIFontWeightBold)];[self paragraph:NML(@"Private groups cannot be made public. This protects the privacy of members who joined a private group.")];
            BOOL isPrivate=[self.draft[@"private"]boolValue];
            for(NSString *option in @[@"Public",@"Private"]){BOOL selected=[option isEqual:@"Private"]==isPrivate;NMButton *button=[NMButton button:[NSString stringWithFormat:@"%@  %@",selected?@"◉":@"○",NML(option)] symbol:nil action:^{if([w.baseline[@"private"]boolValue])return;w.draft[@"private"]=@([option isEqual:@"Private"]);[w render];}];button.accessibilityLabel=NML(option);button.accessibilityTraits|=selected?UIAccessibilityTraitSelected:0;button.backgroundColor=UIColor.clearColor;button.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;button.enabled=![self.baseline[@"private"]boolValue];[self.form addArrangedSubview:button];[self paragraph:[option isEqual:@"Public"]?NML(@"The group’s members and event details are visible to the public."):NML(@"Only members can see the full group content. Once private, the group cannot be made public again.")];}
            [self.form addArrangedSubview:NMLabel(NML(@"Group information that is always public"),21,UIFontWeightBold)];[self paragraph:NML(@"The group name, cover, description, member count and basic event titles, dates and attendee counts remain discoverable. Detailed discussions and exact event locations are protected.")];
        }else if([self.mode isEqual:@"basic"]){
            [self field:@"name" title:NML(@"Group name") placeholder:NML(@"Group name")];[self textArea:NMString(self.basic[@"description"]) title:NML(@"Description") tag:2];
            NMButton *cover=[NMButton button:NML(@"Cover photo") symbol:@"camera" action:^{if(w.picking)return;w.picking=YES;[w changed];w.picker=NMAvatarPicker.new;[w.picker startCoverIn:w completion:^(NSDictionary *r,NSString *e){w.picking=NO;if(e)[NMToast show:e inViewController:w];else if(NMString(r[@"coverURL"]).length){w.basic[@"coverURL"]=r[@"coverURL"];[w render];}[w changed];}];}];[self.form addArrangedSubview:cover];
            [self field:@"city" title:NML(@"Location") placeholder:NML(@"City")];[self field:@"country" title:NML(@"Country") placeholder:@"United States"];[self field:@"zipCode" title:NML(@"ZIP Code") placeholder:NML(@"ZIP Code")];
            NMFormField *topics=[[NMFormField alloc]initWithLabel:NML(@"Topics") placeholder:@"Reading, Art, Creativity" password:NO];topics.input.text=[NMArray(self.basic[@"topics"]) componentsJoinedByString:@", "];topics.onChange=^(NSString *text){NSMutableArray *values=NSMutableArray.new;for(NSString *v in [text componentsSeparatedByString:@","]){NSString *t=[v stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(t.length)[values addObject:t];}w.basic[@"topics"]=values;[w changed];};[self.form addArrangedSubview:topics];
            [self field:@"videoURL" title:NML(@"Video link") placeholder:NML(@"YouTube or Vimeo (optional)")];[self field:@"memberLabel" title:NML(@"Member label") placeholder:NML(@"Members")];[self field:@"slug" title:NML(@"Group URL") placeholder:@"your-group-name"];
        }
    }
    self.saveButton=[NMButton button:NML(@"Save") symbol:nil action:^{[w save];}];self.saveButton.gradient=YES;[self.saveButton setTitleColor:NMColor(0x171717) forState:UIControlStateNormal];self.saveButton.accessibilityIdentifier=@"numie.groupSettings.save";if([self.mode isEqual:@"notifications"]||[self.mode isEqual:@"basic"]){[self.form addArrangedSubview:self.saveButton];}else {UIStackView *saveRow=NMStack(UILayoutConstraintAxisHorizontal,0);[self.saveButton.widthAnchor constraintEqualToConstant:88].active=YES;[saveRow addArrangedSubview:self.saveButton];[saveRow addArrangedSubview:UIView.new];[self.form addArrangedSubview:saveRow];}[self changed];
}
- (void)save {
    if(self.working||self.picking||[self.values isEqual:self.baseline])return;
    if([self.mode isEqual:@"privacy"]&&[self.draft[@"private"]boolValue]&&![self.baseline[@"private"]boolValue]){__weak typeof(self) w=self;[NMActionSheet presentFrom:self title:NML(@"Make this group private?") subtitle:NML(@"This cannot be undone. Members will receive an in-app notification.") actions:@[[NMActionSheetAction action:NML(@"Make private") detail:NML(@"Existing members and tickets are preserved.") symbol:@"lock" handler:^{[w submit:@{@"private":@YES,@"confirmation":@"PRIVATE"}];}]] identifier:@"numie.groupSettings.confirmPrivacy"];return;}
    [self submit:self.values];
}
- (void)setControls:(BOOL)enabled view:(UIView *)view {if([view isKindOfClass:UIControl.class])((UIControl *)view).enabled=enabled;if([view isKindOfClass:UITextView.class])((UITextView *)view).editable=enabled;for(UIView *child in view.subviews)[self setControls:enabled view:child];}
- (void)submit:(NSDictionary *)values {
    self.working=YES;self.submitting=YES;[self setControls:NO view:self.form];self.saveButton.enabled=NO;[self.view endEditing:YES];[self.saveButton setTitle:NML(@"Saving…") forState:UIControlStateNormal];self.savingMark=NMLoadingMark.new;[self.savingMark.heightAnchor constraintEqualToConstant:40].active=YES;self.savingMark.animating=YES;[self.footer addArrangedSubview:self.savingMark];__weak typeof(self) w=self;
    [self.repository saveGroup:self.groupID component:[self.mode isEqual:@"notifications"]?@"notification-preferences":@"settings" method:@"PATCH" values:values completion:^(NSDictionary *r,NSError *e){w.working=NO;w.submitting=NO;w.savingMark.animating=NO;[w.savingMark removeFromSuperview];w.savingMark=nil;[w.saveButton setTitle:NML(@"Save") forState:UIControlStateNormal];if(e){[NMToast show:e.localizedDescription inViewController:w];[w render];return;}w.baseline=[[NSDictionary alloc]initWithDictionary:w.values copyItems:YES];[NMAppRepository.shared refresh:^(NSError *error){}];[NMToast show:NML(@"Changes saved") inViewController:w];[w.navigationController popViewControllerAnimated:YES];}];
}
@end
