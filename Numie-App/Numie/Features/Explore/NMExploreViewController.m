#import "NMActionSheet.h"
#import "NMEventActionsRepository.h"
#import "NMGroupActionsRepository.h"
#import "NMContentScrollView.h"
#import "NMSharePresenter.h"
#import "NMContentSheet.h"
#import "NMExploreViewControllers.h"
#import "NMExploreViewModel.h"
#import "NMFormField.h"
#import "NMFormViewController.h"
#import "NMImageView.h"
#import "NMRouter.h"
@interface NMExploreSegmentFill : UIView
@end
@implementation NMExploreSegmentFill
+ (Class)layerClass {return CAGradientLayer.class;}
- (instancetype)initWithFrame:(CGRect)frame {if((self=[super initWithFrame:frame])){self.userInteractionEnabled=NO;self.layer.cornerRadius=10;self.clipsToBounds=YES;self.layer.zPosition=-1;((CAGradientLayer *)self.layer).colors=@[(id)NMColor(0xff925f).CGColor,(id)NMColor(0xffc1df).CGColor];}return self;}
@end
@interface NMDiscoveryCard : UIView
- (instancetype)initWithEvent:(NMEvent *)event
                        saved:(BOOL)saved
                         busy:(BOOL)busy
                        going:(BOOL)going
                         open:(void (^)(void))open
                         save:(void (^)(void))save
                        share:(void (^)(void))share more:(void (^)(void))more;
@end
@implementation NMDiscoveryCard
- (instancetype)initWithEvent:(NMEvent *)event
                        saved:(BOOL)saved
                         busy:(BOOL)busy
                        going:(BOOL)going
                         open:(void (^)(void))open
                         save:(void (^)(void))save
                        share:(void (^)(void))share more:(void (^)(void))more {
    if ((self = [super initWithFrame:CGRectZero])) {
        self.backgroundColor = UIColor.whiteColor;
        self.layer.cornerRadius = 22;
        self.layer.borderColor = NMColor(0xf0e5e0).CGColor;
        self.layer.borderWidth = 1;
        UIStackView *stack = NMStack(UILayoutConstraintAxisVertical, 10);
        [self addSubview:stack];
        NMPin(stack, self, UIEdgeInsetsMake(11, 12, 0, 12));
        UIStackView *main = NMStack(UILayoutConstraintAxisHorizontal, 13);
        main.alignment = UIStackViewAlignmentTop;
        NMButton *imageButton = [NMButton button:@"" symbol:nil action:open];
        imageButton.accessibilityLabel = [@"Open " stringByAppendingString:event.title];
        imageButton.backgroundColor = NMColor(0xfff0ea);
        imageButton.layer.cornerRadius = 15;
        [imageButton.widthAnchor constraintEqualToConstant:112].active = YES;
        [imageButton.heightAnchor constraintEqualToConstant:130].active = YES;
        NMImageView *image = NMImageView.new;
        image.layer.cornerRadius = 15;
        image.userInteractionEnabled = NO;
        [image loadPath:NMCoverPath(event.cover, event.coverURL)];
        [imageButton addSubview:image];
        NMPin(image, imageButton, UIEdgeInsetsZero);
        [main addArrangedSubview:imageButton];
        UIStackView *info = NMStack(UILayoutConstraintAxisVertical, 6);
        NSString *dateText=event.dateText;
        if(event.startAt){NSDateFormatter *formatter=NSDateFormatter.new;formatter.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];formatter.timeZone=[NSTimeZone timeZoneWithName:event.timeZone]?:NSTimeZone.localTimeZone;formatter.dateFormat=@"EEEE, MMM d";dateText=[formatter stringFromDate:event.startAt];}
        UILabel *date = NMLabel(@"", 10, UIFontWeightSemibold);date.attributedText=NMSymbolText(@"calendar",dateText,10,NMAccent());
        date.textColor = NMAccent();
        date.numberOfLines = 1;
        [info addArrangedSubview:date];
        NMButton *copy = [NMButton button:@"" symbol:nil action:open];
        copy.backgroundColor = UIColor.clearColor;
        copy.layer.cornerRadius = 0;
        copy.accessibilityLabel = [@"View event " stringByAppendingString:event.title];
        UIStackView *text = NMStack(UILayoutConstraintAxisVertical, 6);
        text.userInteractionEnabled = NO;
        UILabel *name = NMLabel(event.title, 16, UIFontWeightSemibold);
        name.numberOfLines = 2;name.textColor=NMColor(0xa83f57);
        [text addArrangedSubview:name];
        UILabel *time = NMLabel([[event.timeText componentsSeparatedByString:@" – "] firstObject], 11, UIFontWeightMedium);
        time.textColor = NMColor(0x5f5551);
        time.numberOfLines = 1;
        [text addArrangedSubview:time];
        UILabel *group = NMLabel(event.groupName, 11, UIFontWeightRegular);
        group.textColor = NMColor(0x938680);
        group.numberOfLines = 1;
        [text addArrangedSubview:group];
        [copy addSubview:text];
        NMPin(text, copy, UIEdgeInsetsZero);
        [info addArrangedSubview:copy];
        UIStackView *metadata=NMStack(UILayoutConstraintAxisHorizontal,5);metadata.alignment=UIStackViewAlignmentCenter;
        UILabel *distance=NMLabel(@"",10,UIFontWeightRegular);distance.attributedText=NMSymbolText(@"mappin.circle",@"Unknown",10,NMColor(0x948078));distance.accessibilityLabel=@"Distance unknown";[metadata addArrangedSubview:distance];
        [metadata addArrangedSubview:NMLabel(@"·",10,UIFontWeightRegular)];
        UILabel *favorites=NMLabel(@"",10,UIFontWeightRegular);favorites.attributedText=NMSymbolText(@"heart.fill",[NSString stringWithFormat:@"%ld",(long)event.favoriteCount],10,NMColor(0xa83f57));favorites.accessibilityLabel=[NSString stringWithFormat:@"%ld saves",(long)event.favoriteCount];favorites.accessibilityIdentifier=[NSString stringWithFormat:@"numie.explore.favorites.%ld",(long)event.identifier];[metadata addArrangedSubview:favorites];[metadata addArrangedSubview:UIView.new];
        [info addArrangedSubview:metadata];
        [main addArrangedSubview:info];
        [stack addArrangedSubview:main];
        UIView *line = UIView.new;
        line.backgroundColor = NMColor(0xf5eeea);
        [line.heightAnchor constraintEqualToConstant:1].active = YES;
        [stack addArrangedSubview:line];
        [stack setCustomSpacing:0 afterView:line];
        UIStackView *footer = NMStack(UILayoutConstraintAxisHorizontal, 7);
        footer.alignment=UIStackViewAlignmentCenter;
        [footer.heightAnchor constraintEqualToConstant:48].active = YES;
        NSString *attendance =
            going ? (event.count > 1 ? [NSString stringWithFormat:@"You + %ld going", (long)event.count - 1]
                                     : @"You're going")
                  : [NSString stringWithFormat:@"%ld going", (long)event.count];
        UILabel *count = NMLabel(attendance, 12, UIFontWeightRegular);
        count.textColor = NMColor(0x6f615b);
        // Avatars come from the same backend event feed and respect discussion visibility.
        if(event.attendeePreviews.count){
         UIView *avatars=UIView.new;NSUInteger total=MIN(3,event.attendeePreviews.count);[avatars.widthAnchor constraintEqualToConstant:20+(total-1)*14].active=YES;[avatars.heightAnchor constraintEqualToConstant:22].active=YES;
         for(NSUInteger i=0;i<total;i++){NSDictionary *p=event.attendeePreviews[i];NMImageView *avatar=NMImageView.new;avatar.frame=CGRectMake(i*14,1,20,20);avatar.layer.cornerRadius=10;avatar.layer.borderColor=UIColor.whiteColor.CGColor;avatar.layer.borderWidth=1.5;[avatar loadPath:NMProfilePath(NMString(p[@"avatar"]),NMInteger(p[@"avatarPreset"]))];avatar.isAccessibilityElement=NO;[avatars addSubview:avatar];}[footer addArrangedSubview:avatars];
        }
        count.font=[UIFont systemFontOfSize:11];
        [footer addArrangedSubview:count];
        NMButton *shareButton = [NMButton button:@"" symbol:@"square.and.arrow.up" action:share];
        shareButton.backgroundColor = NMColor(0xfff0ea);
        shareButton.accessibilityLabel = [@"Share " stringByAppendingString:event.title];
        [shareButton.widthAnchor constraintEqualToConstant:44].active = YES;
        shareButton.backgroundColor=UIColor.clearColor;
        UIView *shareButtonFill=UIView.new;shareButtonFill.userInteractionEnabled=NO;shareButtonFill.layer.zPosition=-1;shareButtonFill.backgroundColor=NMColor(0xfff0ea);shareButtonFill.layer.cornerRadius=17;[shareButton insertSubview:shareButtonFill atIndex:0];shareButtonFill.translatesAutoresizingMaskIntoConstraints=NO;
        [NSLayoutConstraint activateConstraints:@[[shareButtonFill.centerXAnchor constraintEqualToAnchor:shareButton.centerXAnchor],[shareButtonFill.centerYAnchor constraintEqualToAnchor:shareButton.centerYAnchor],[shareButtonFill.widthAnchor constraintEqualToConstant:34],[shareButtonFill.heightAnchor constraintEqualToConstant:34]]];
        [footer addArrangedSubview:shareButton];
        NMButton *saveButton = [NMButton button:@"" symbol:saved ? @"heart.fill" : @"heart" action:save];
        saveButton.accessibilityLabel = [NSString stringWithFormat:saved ? @"Unsave %@" : @"Save %@", event.title];
        saveButton.backgroundColor = NMColor(0xe6397c);
        saveButton.tintColor=UIColor.whiteColor;
        saveButton.enabled = !busy;
        [saveButton.widthAnchor constraintEqualToConstant:44].active = YES;
        saveButton.backgroundColor=UIColor.clearColor;
        UIView *saveButtonFill=UIView.new;saveButtonFill.userInteractionEnabled=NO;saveButtonFill.layer.zPosition=-1;saveButtonFill.backgroundColor=NMColor(0xe6397c);saveButtonFill.layer.cornerRadius=17;[saveButton insertSubview:saveButtonFill atIndex:0];saveButtonFill.translatesAutoresizingMaskIntoConstraints=NO;
        [NSLayoutConstraint activateConstraints:@[[saveButtonFill.centerXAnchor constraintEqualToAnchor:saveButton.centerXAnchor],[saveButtonFill.centerYAnchor constraintEqualToAnchor:saveButton.centerYAnchor],[saveButtonFill.widthAnchor constraintEqualToConstant:34],[saveButtonFill.heightAnchor constraintEqualToConstant:34]]];
        [footer addArrangedSubview:saveButton];
        NMButton *moreButton=[NMButton button:@"" symbol:@"ellipsis" action:more];moreButton.backgroundColor=UIColor.clearColor;moreButton.accessibilityLabel=[@"Event options " stringByAppendingString:event.title];[moreButton.widthAnchor constraintEqualToConstant:44].active=YES;
        UIView *moreFill=UIView.new;moreFill.backgroundColor=NMColor(0xfff0ea);moreFill.layer.cornerRadius=17;moreFill.layer.zPosition=-1;moreFill.userInteractionEnabled=NO;[moreButton insertSubview:moreFill atIndex:0];moreFill.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[moreFill.centerXAnchor constraintEqualToAnchor:moreButton.centerXAnchor],[moreFill.centerYAnchor constraintEqualToAnchor:moreButton.centerYAnchor],[moreFill.widthAnchor constraintEqualToConstant:34],[moreFill.heightAnchor constraintEqualToConstant:34]]];[footer addArrangedSubview:moreButton];
        [stack addArrangedSubview:footer];
    }
    return self;
}
@end
@interface NMSearchPillButton : NMButton
@property(nonatomic,strong) CAShapeLayer *plate;
@end
@implementation NMSearchPillButton
- (void)layoutSubviews {[super layoutSubviews];if(!self.plate){self.plate=CAShapeLayer.layer;self.plate.fillColor=NMColor(0xfff5ef).CGColor;self.plate.strokeColor=NMColor(0xf1ded6).CGColor;self.plate.lineWidth=1;self.plate.zPosition=-1;[self.layer insertSublayer:self.plate atIndex:0];}[CATransaction begin];[CATransaction setDisableActions:YES];self.plate.frame=self.bounds;self.plate.path=[UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds,.5,3.5) cornerRadius:19].CGPath;[CATransaction commit];}
@end
@interface NMSearchTopicsView : UIView
@property(nonatomic,strong) NSArray<NMButton *> *pills;
@property(nonatomic) CGFloat measuredWidth,measuredHeight;
@end
@implementation NMSearchTopicsView
- (instancetype)initWithAction:(void (^)(NSString *))action {
    if((self=[super initWithFrame:CGRectZero])){NSMutableArray *items=NSMutableArray.new;
        for(NSArray *pair in @[@[@"Social Activities",@"🥂"],@[@"Reading",@"📚"],@[@"Hiking",@"🥾"],@[@"Coffee and Tea Socials",@"☕"],@[@"New In Town",@"📍"]]){
            NSString *topic=pair[0];NMButton *b=[NMSearchPillButton button:[NSString stringWithFormat:@"%@  %@",pair[1],topic] symbol:nil action:^{action(topic);}];
            // Compact visual pills retain the shared button's 44-point touch height.
            b.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];b.backgroundColor=UIColor.clearColor;b.clipsToBounds=NO;b.contentEdgeInsets=UIEdgeInsetsMake(8,10,8,10);b.accessibilityLabel=topic;[self addSubview:b];[items addObject:b];
        }self.pills=items;
    }return self;
}
- (CGFloat)layoutPills:(CGFloat)width apply:(BOOL)apply {
    CGFloat x=0,y=0,h=0;for(NMButton *button in self.pills){CGSize size=[button sizeThatFits:CGSizeMake(width,CGFLOAT_MAX)];size.width=MIN(width,ceil(size.width));size.height=44;
        if(x>0&&x+size.width>width){x=0;y+=h+2;h=0;}if(apply)button.frame=CGRectMake(x,y,size.width,size.height);x+=size.width+8;h=MAX(h,size.height);
    }return y+h;
}
- (CGSize)intrinsicContentSize {CGFloat width=self.bounds.size.width?:UIScreen.mainScreen.bounds.size.width-40;return CGSizeMake(UIViewNoIntrinsicMetric,[self layoutPills:width apply:NO]);}
- (void)layoutSubviews {[super layoutSubviews];CGFloat h=[self layoutPills:self.bounds.size.width apply:YES];if(fabs(self.measuredWidth-self.bounds.size.width)>.5||fabs(self.measuredHeight-h)>.5){self.measuredWidth=self.bounds.size.width;self.measuredHeight=h;[self invalidateIntrinsicContentSize];}}
@end
@interface NMExploreSearchController : NMFormViewController
- (instancetype)initWithModel:(NMExploreViewModel *)model apply:(void (^)(void))apply;
@property(nonatomic,strong) NMExploreViewModel *model;
@property(nonatomic,copy) void (^apply)(void);
@property(nonatomic,copy) NSString *kind;
@property(nonatomic,strong) NMFormField *query,*city;
@property(nonatomic,strong) UIStackView *segments;
@property(nonatomic,strong) NSArray<NMButton *> *locationRows;
@property(nonatomic,strong) UILabel *topicsTitle;
@end
@implementation NMExploreSearchController
- (instancetype)initWithModel:(NMExploreViewModel *)model apply:(void (^)(void))apply {
    if((self=[super init])){_model=model;_apply=[apply copy];_kind=model.searchType;}return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];self.view.accessibilityIdentifier=@"numie.native.exploreSearch";[self buildFormWithTitle:@"Search" close:NO];self.form.spacing=0;
    for(NSLayoutConstraint *c in self.scroll.constraints)if(c.firstItem==self.form&&c.firstAttribute==NSLayoutAttributeTop)c.constant=12;
    __weak typeof(self) w=self;
    UIView *segmentBox=UIView.new;segmentBox.backgroundColor=NMColor(0xf5f2f0);segmentBox.layer.cornerRadius=20;
    self.segments=NMStack(UILayoutConstraintAxisHorizontal,6);self.segments.distribution=UIStackViewDistributionFillEqually;[segmentBox addSubview:self.segments];NMPin(self.segments,segmentBox,UIEdgeInsetsMake(5,5,5,5));[self.form addArrangedSubview:segmentBox];[self.form setCustomSpacing:20 afterView:segmentBox];
    self.query=[[NMFormField alloc]initWithLabel:@"What are you looking for?" placeholder:@"Search events or topics" password:NO];self.query.input.accessibilityLabel=@"Search";self.query.input.text=self.model.query;self.query.input.returnKeyType=UIReturnKeySearch;self.query.onReturn=^{[w submit];};[self styleField:self.query symbol:@"magnifyingglass"];[self.form addArrangedSubview:self.query];[self.form setCustomSpacing:14 afterView:self.query];
    self.city=[[NMFormField alloc]initWithLabel:@"Location" placeholder:@"Enter a city" password:NO];self.city.input.text=self.model.city;self.city.input.returnKeyType=UIReturnKeySearch;self.city.onReturn=^{[w submit];};self.city.onChange=^(NSString *text){[w updateLocations];};[self styleField:self.city symbol:@"mappin.circle"];[self.form addArrangedSubview:self.city];[self.form setCustomSpacing:22 afterView:self.city];
    self.topicsTitle=NMLabel(@"Popular topics",16,UIFontWeightSemibold);[self.form addArrangedSubview:self.topicsTitle];[self.form setCustomSpacing:12 afterView:self.topicsTitle];
    NMSearchTopicsView *topics=[[NMSearchTopicsView alloc]initWithAction:^(NSString *topic){w.query.input.text=topic;[w updateTopicTitle];}];[self.form addArrangedSubview:topics];[self.form setCustomSpacing:22 afterView:topics];self.query.onChange=^(NSString *text){[w updateTopicTitle];};
    UILabel *locationsTitle=NMLabel(@"Popular locations",16,UIFontWeightSemibold);[self.form addArrangedSubview:locationsTitle];[self.form setCustomSpacing:12 afterView:locationsTitle];
    UIView *group=UIView.new;group.layer.cornerRadius=19;group.layer.borderWidth=1;group.layer.borderColor=NMColor(0xeee4df).CGColor;group.clipsToBounds=YES;UIStackView *rows=NMStack(UILayoutConstraintAxisVertical,0);[group addSubview:rows];NMPin(rows,group,UIEdgeInsetsZero);NSMutableArray *items=NSMutableArray.new;
    for(NSString *city in @[@"New York, NY",@"San Francisco, CA",@"Los Angeles, CA"]){
        if(items.count){UIView *line=UIView.new;line.backgroundColor=NMColor(0xf2e9e4);[line.heightAnchor constraintEqualToConstant:.5].active=YES;[rows addArrangedSubview:line];}
        NMButton *button=[NMButton button:@"" symbol:nil action:^{w.city.input.text=city;[w.view endEditing:YES];[w updateLocations];}];button.layer.cornerRadius=0;button.accessibilityLabel=city;[button.heightAnchor constraintEqualToConstant:54].active=YES;
        UIStackView *row=NMStack(UILayoutConstraintAxisHorizontal,11);row.alignment=UIStackViewAlignmentCenter;row.userInteractionEnabled=NO;
        UIView *badge=UIView.new;badge.backgroundColor=NMColor(0xfff2ec);badge.layer.cornerRadius=15;[badge.widthAnchor constraintEqualToConstant:30].active=YES;[badge.heightAnchor constraintEqualToConstant:30].active=YES;UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"mappin.circle"]];icon.tintColor=NMAccent();icon.contentMode=UIViewContentModeScaleAspectFit;[badge addSubview:icon];NMPin(icon,badge,UIEdgeInsetsMake(6,6,6,6));[row addArrangedSubview:badge];
        UILabel *name=NMLabel(city,13,UIFontWeightRegular);name.textColor=NMColor(0x79424e);[row addArrangedSubview:name];UIImageView *arrow=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"chevron.right"]];arrow.tag=740;arrow.tintColor=NMAccent();arrow.contentMode=UIViewContentModeScaleAspectFit;[arrow.widthAnchor constraintEqualToConstant:16].active=YES;[arrow.heightAnchor constraintEqualToConstant:16].active=YES;[row addArrangedSubview:arrow];[button addSubview:row];NMPin(row,button,UIEdgeInsetsMake(8,12,8,12));[rows addArrangedSubview:button];[items addObject:button];
    }
    self.locationRows=items;[self.form addArrangedSubview:group];[self.form setCustomSpacing:22 afterView:group];
    NMButton *show=[NMButton button:@"Show results" symbol:@"magnifyingglass" action:^{[w submit];}];show.gradient=YES;[show setTitleColor:NMColor(0x202124) forState:UIControlStateNormal];show.tintColor=NMColor(0x202124);[show.heightAnchor constraintEqualToConstant:48].active=YES;[self.form addArrangedSubview:show];
    [self updateSegments];[self updateLocations];[self updateTopicTitle];
}
- (void)styleField:(NMFormField *)field symbol:(NSString *)symbol {
    field.spacing=7;UILabel *label=(id)field.arrangedSubviews.firstObject;label.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];label.textColor=NMColor(0x82716b);
    field.input.font=[UIFont systemFontOfSize:14];field.input.backgroundColor=NMColor(0xfffcfa);field.input.layer.cornerRadius=17;field.input.layer.borderWidth=1;field.input.layer.borderColor=NMColor(0xefdfd9).CGColor;field.input.autocorrectionType=UITextAutocorrectionTypeNo;
    for(NSLayoutConstraint *c in field.input.constraints)if(c.firstAttribute==NSLayoutAttributeHeight&&c.relation==NSLayoutRelationEqual)c.constant=52;
    UIView *inset=[[UIView alloc]initWithFrame:CGRectMake(0,0,44,52)];UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:symbol]];icon.frame=CGRectMake(13,15,21,21);icon.contentMode=UIViewContentModeScaleAspectFit;icon.tintColor=NMAccent();[inset addSubview:icon];field.input.leftView=inset;
    [field.input addTarget:self action:@selector(fieldEditingChanged:) forControlEvents:UIControlEventEditingDidBegin|UIControlEventEditingDidEnd];
}
- (void)fieldEditingChanged:(UITextField *)field {self.query.input.layer.borderColor=(self.query.input.isFirstResponder?NMColor(0xd76b8b):NMColor(0xefdfd9)).CGColor;self.city.input.layer.borderColor=(self.city.input.isFirstResponder?NMColor(0xd76b8b):NMColor(0xefdfd9)).CGColor;}
- (void)updateTopicTitle {self.topicsTitle.text=self.query.input.text.length?@"Suggested topics":@"Popular topics";}
- (void)updateLocations {
    NSString *city=[self.city.input.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    for(NMButton *button in self.locationRows){BOOL selected=[button.accessibilityLabel caseInsensitiveCompare:city]==NSOrderedSame;button.backgroundColor=selected?NMColor(0xfff5f0):UIColor.whiteColor;button.accessibilityTraits=UIAccessibilityTraitButton|(selected?UIAccessibilityTraitSelected:0);button.accessibilityValue=selected?@"Selected":@"Not selected";UIImageView *arrow=(id)[button viewWithTag:740];arrow.image=[UIImage systemImageNamed:selected?@"checkmark":@"chevron.right"];}
}
- (void)updateSegments {
    if(!self.segments.arrangedSubviews.count){__weak typeof(self) w=self;for(NSString *kind in @[@"Events",@"Groups"]){NMButton *button=[NMButton button:kind symbol:[kind isEqual:@"Events"]?@"calendar":@"person.2" action:^{w.kind=kind;[w updateSegments];}];button.layer.cornerRadius=16;button.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];[self.segments addArrangedSubview:button];}}
    for(NMButton *button in self.segments.arrangedSubviews){BOOL selected=[[button titleForState:UIControlStateNormal]isEqual:self.kind];button.gradient=selected;button.backgroundColor=UIColor.clearColor;UIColor *color=selected?NMColor(0x202124):NMColor(0x79424e);[button setTitleColor:color forState:UIControlStateNormal];button.tintColor=color;button.accessibilityTraits=UIAccessibilityTraitButton|(selected?UIAccessibilityTraitSelected:0);}
    self.query.input.placeholder=[self.kind isEqual:@"Groups"]?@"Search groups or interests":@"Search events or topics";
}
- (void)submit {
    self.model.query=[self.query.input.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];self.model.city=[self.city.input.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];BOOL changedType=![self.model.searchType isEqual:self.kind];self.model.searchType=self.kind;
    if(!changedType)[self.model refreshFilters];if(self.apply)self.apply();[self finishEditing];
}
@end
@interface NMExploreFiltersViewController ()
@property(nonatomic, strong) NMExploreViewModel *model;
@property(nonatomic, copy) void (^apply)(void);
@property(nonatomic, copy) NSString *source;
@property(nonatomic, strong) UIStackView *choices;
@end
@implementation NMExploreFiltersViewController
- (instancetype)initWithCount:(NSInteger)count {
    if ((self = [super init]))
        _model = [[NMExploreViewModel alloc] initWithRepository:NMAppRepository.shared];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.filters";
    self.source = self.model.source ?: @"All groups";
    [self buildFormWithTitle:@"Filters" close:YES];
    [self.form addArrangedSubview:NMLabel(@"Distance", 17, UIFontWeightSemibold)];
    UIStackView *distance = NMStack(UILayoutConstraintAxisHorizontal, 8);
    distance.distribution = UIStackViewDistributionFillEqually;
    for (NSString *value in @[ @"5 miles", @"25 miles", @"50 miles" ]) {
        NMButton *b = [NMButton button:value
                                symbol:nil
                                action:^{
                                }];
        b.enabled = NO;
        [distance addArrangedSubview:b];
    }
    [self.form addArrangedSubview:distance];
    UILabel *hint =
        NMLabel(@"Distance filtering will be available when nearby event data is connected.", 13, UIFontWeightRegular);
    hint.textColor = NMColor(0x96857d);
    [self.form addArrangedSubview:hint];
    [self.form addArrangedSubview:NMLabel(@"Event source", 17, UIFontWeightSemibold)];
    self.choices = NMStack(UILayoutConstraintAxisHorizontal, 8);
    self.choices.distribution = UIStackViewDistributionFillEqually;
    [self.form addArrangedSubview:self.choices];
    [self updateChoices];
    __weak typeof(self) weakSelf = self;
    NMButton *show = [NMButton button:@"Show results"
                               symbol:nil
                               action:^{
                                   weakSelf.model.source = weakSelf.source;
                                   if (weakSelf.apply)
                                       weakSelf.apply();
                                   [weakSelf finishEditing];
                               }];
    show.gradient = YES;
    [self.footer addArrangedSubview:show];
    [self.footer addArrangedSubview:[NMButton button:@"Reset filters"
                                              symbol:nil
                                              action:^{
                                                  weakSelf.source = @"All groups";
                                                  [weakSelf updateChoices];
                                              }]];
}
- (void)updateChoices {
    for (UIView *v in self.choices.arrangedSubviews)
        [v removeFromSuperview];
    __weak typeof(self) weakSelf = self;
    for (NSString *value in @[ @"All groups", @"Your groups" ]) {
        NMButton *button = [NMButton button:value
                                     symbol:nil
                                     action:^{
                                         weakSelf.source = value;
                                         [weakSelf updateChoices];
                                     }];
        button.gradient = [self.source isEqual:value];
        button.accessibilityTraits |= [self.source isEqual:value] ? UIAccessibilityTraitSelected : 0;
        [self.choices addArrangedSubview:button];
    }
}
@end
@interface NMExploreViewController () <UITableViewDataSource, UITableViewDelegate>
@property(nonatomic, strong) NMExploreViewModel *model;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) NSArray *shown;
@property(nonatomic) CGFloat headerWidth;
@property(nonatomic, copy) NSString *headerSignature;
@property(nonatomic, strong) UILabel *resultCount;
@property(nonatomic,strong) UIScrollView *categoryRail;
@property(nonatomic,strong) UIView *navigationHeader;
@property(nonatomic,strong) NMButton *cityButton;
@property(nonatomic) BOOL moderating,topicContext;
@end
@implementation NMExploreViewController
- (instancetype)initWithQuery:(NSString *)query city:(NSString *)city {if((self=[self init])){self.model.query=query?:@"";self.model.city=city?:@"";self.topicContext=YES;}return self;}
- (instancetype)init {
    if ((self = [super init]))
        _model = [[NMExploreViewModel alloc] initWithRepository:NMAppRepository.shared];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.explore";
    [self buildNavigationHeader];
    self.table = [[NMContentTableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.backgroundColor = UIColor.whiteColor;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.delaysContentTouches = NO;
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.estimatedRowHeight = 215;
    self.table.rowHeight = UITableViewAutomaticDimension;
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.table];
    [NSLayoutConstraint activateConstraints:@[
        [self.table.topAnchor constraintEqualToAnchor:self.navigationHeader.bottomAnchor],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]
    ]];
    self.table.refreshControl = NMRefreshControl.new;
    [self.table.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    __weak typeof(self) weakSelf = self;
    self.model.onChange = ^{
        [weakSelf render];
    };
    [self render];
}
- (void)buildNavigationHeader {
 __weak typeof(self) weakSelf=self;
 self.navigationHeader=UIView.new;self.navigationHeader.backgroundColor=UIColor.whiteColor;self.navigationHeader.accessibilityIdentifier=@"numie.explore.navigation";[self.view addSubview:self.navigationHeader];self.navigationHeader.translatesAutoresizingMaskIntoConstraints=NO;
 [NSLayoutConstraint activateConstraints:@[[self.navigationHeader.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],[self.navigationHeader.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.navigationHeader.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]]];
    UIStackView *heading = NMStack(UILayoutConstraintAxisHorizontal, 8);
    heading.alignment = UIStackViewAlignmentCenter;
    if(self.topicContext){NMButton *back=[NMButton button:@"" symbol:@"chevron.left" action:^{[weakSelf goBack];}];back.accessibilityLabel=@"Back";[back.widthAnchor constraintEqualToConstant:44].active=YES;[heading addArrangedSubview:back];}
    UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 6);
    [copy addArrangedSubview:NMLabel(@"Explore", 28, UIFontWeightBold)];
    UILabel *subtitle = NMLabel(@"Good plans. Great company.", 11, UIFontWeightRegular);
    subtitle.textColor = NMColor(0x8c7671);
    [copy addArrangedSubview:subtitle];
    [heading addArrangedSubview:copy];
    NMButton *city = [NMButton button:self.model.city.length ? self.model.city : @"All locations"
                               symbol:@"mappin.and.ellipse"
                               action:^{
                                   [weakSelf search];
                               }];
    city.accessibilityLabel = @"Location";
    city.titleLabel.font = [UIFont systemFontOfSize:11];city.backgroundColor=UIColor.clearColor;city.tintColor=NMColor(0x8b5558);[city setTitleColor:NMColor(0x8b5558) forState:UIControlStateNormal];
    UIView *cityFill=UIView.new;cityFill.backgroundColor=NMColor(0xfffaf7);cityFill.layer.borderColor=NMColor(0xf0e5e0).CGColor;cityFill.layer.borderWidth=1;cityFill.layer.cornerRadius=15;cityFill.userInteractionEnabled=NO;cityFill.layer.zPosition=-1;[city insertSubview:cityFill atIndex:0];cityFill.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[cityFill.leadingAnchor constraintEqualToAnchor:city.leadingAnchor],[cityFill.trailingAnchor constraintEqualToAnchor:city.trailingAnchor],[cityFill.centerYAnchor constraintEqualToAnchor:city.centerYAnchor],[cityFill.heightAnchor constraintEqualToConstant:30]]];
    [city setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [city.widthAnchor constraintLessThanOrEqualToConstant:self.view.bounds.size.width * .45].active = YES;
    [heading addArrangedSubview:city];
    self.cityButton=city;
    [self.navigationHeader addSubview:heading];NMPin(heading,self.navigationHeader,UIEdgeInsetsMake(7,20,12,20));
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refresh];
}
- (void)refresh {
    [self.model refresh];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (fabs(self.headerWidth - self.table.bounds.size.width) > 1)
        [self render];
}
- (void)render {
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        [weakSelf renderContent];
    }];
}
- (UIView *)rail:(NSArray<NSString *> *)values
        selected:(NSString *)selected
          change:(void (^)(NSString *))change
      categories:(BOOL)categories {
    UIScrollView *scroll = NMContentScrollView.new;
    scroll.showsHorizontalScrollIndicator = NO;
    scroll.delaysContentTouches = NO;
    UIStackView *track = NMStack(UILayoutConstraintAxisHorizontal, categories ? 9 : 3);
    [scroll addSubview:track];
    track.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [track.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],
        [track.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],
        [track.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [track.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],
        [track.heightAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.heightAnchor],
        [scroll.heightAnchor constraintEqualToConstant:categories ? 72 : 44]
    ]];
    if (!categories) {
        scroll.backgroundColor = UIColor.clearColor;
        UIView *bar=UIView.new;bar.backgroundColor=NMColor(0xf7f4f2);bar.layer.cornerRadius=12;bar.userInteractionEnabled=NO;bar.layer.zPosition=-1;[scroll insertSubview:bar atIndex:0];bar.translatesAutoresizingMaskIntoConstraints=NO;
        [NSLayoutConstraint activateConstraints:@[[bar.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor],[bar.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor],[bar.centerYAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.centerYAnchor],[bar.heightAnchor constraintEqualToConstant:35]]];
        scroll.layer.cornerRadius = 15;
        [track.widthAnchor constraintGreaterThanOrEqualToAnchor:scroll.frameLayoutGuide.widthAnchor].active = YES;
        track.distribution = UIStackViewDistributionFillEqually;
    }
    for (NSUInteger i = 0; i < values.count; i++) {
        NSString *value = values[i];
        NMButton *button = [NMButton button:categories ? @"" : value
                                     symbol:nil
                                     action:^{
                                         change(value);
                                     }];
        button.accessibilityLabel = value;
        button.accessibilityTraits |= [value isEqual:selected] ? UIAccessibilityTraitSelected : 0;
        button.backgroundColor = UIColor.clearColor;
        button.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        if (categories) {
            button.layer.cornerRadius=16;button.gradient=[value isEqual:selected];button.layer.borderWidth=[value isEqual:selected]?1:0;button.layer.borderColor=NMColor(0xffd7c8).CGColor;
            if(![value isEqual:selected])button.backgroundColor=UIColor.clearColor;
            [button.widthAnchor constraintEqualToConstant:78].active = YES;
            UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 6);
            copy.userInteractionEnabled = NO;
            copy.alignment = UIStackViewAlignmentCenter;
            UIView *art = UIView.new;
            art.backgroundColor = [value isEqual:selected]?[UIColor.whiteColor colorWithAlphaComponent:.65]:NMColor(0xf7f4f2);
            art.layer.cornerRadius = 12;
            [art.widthAnchor constraintEqualToConstant:32].active = YES;
            [art.heightAnchor constraintEqualToConstant:32].active = YES;
            UIImageView *image = [[UIImageView alloc]
                initWithImage:[UIImage imageNamed:[NSString stringWithFormat:@"Category%lu", (unsigned long)i]]];
            image.contentMode = UIViewContentModeScaleAspectFit;
            [art addSubview:image];
            NMPin(image, art, UIEdgeInsetsMake(2, 2, 2, 2));
            [copy addArrangedSubview:art];
            UILabel *label = NMLabel(value, 10, UIFontWeightMedium);
            label.numberOfLines = 1;label.adjustsFontSizeToFitWidth=YES;label.minimumScaleFactor=.8;
            label.textColor = [value isEqual:selected] ? NMAccent() : NMColor(0x615653);
            [copy addArrangedSubview:label];
            [button addSubview:copy];
            NMPin(copy, button, UIEdgeInsetsMake(9, 2, 9, 2));
        } else {
            button.titleLabel.font=[UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
            if([value isEqual:selected]){UIView *fill=NMExploreSegmentFill.new;[button insertSubview:fill atIndex:0];fill.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[fill.leadingAnchor constraintEqualToAnchor:button.leadingAnchor],[fill.trailingAnchor constraintEqualToAnchor:button.trailingAnchor],[fill.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],[fill.heightAnchor constraintEqualToConstant:35]]];}
        }
        [track addArrangedSubview:button];
    }
    if(categories){scroll.accessibilityIdentifier=@"numie.explore.categories";self.categoryRail=scroll;}
    return scroll;
}
- (void)renderContent {
    if (!self.isViewLoaded)
        return;
    [self.cityButton setTitle:self.model.city.length?self.model.city:@"All locations" forState:UIControlStateNormal];
    self.headerWidth = self.table.bounds.size.width;
    NSString *signature =
        [NSString stringWithFormat:@"%@|%@|%@|%@|%@|%@|%.1f", self.model.query, self.model.city, self.model.category,
                                   self.model.period, self.model.source, self.model.searchType, self.headerWidth];
    self.shown = self.model.switchingFilter ? @[] :
        [self.model.searchType isEqual:@"Groups"] ? (NSArray *)self.model.groups : (NSArray *)self.model.events;
    if ([signature isEqual:self.headerSignature] && self.table.tableHeaderView) {
        self.resultCount.text = [self resultDescription];
        [self.table reloadData];
        if (!self.model.loading)
            [self.table.refreshControl endRefreshing];
        return;
    }
    self.headerSignature = signature;

    __weak typeof(self) weakSelf = self;
    UIView *header = UIView.new;
    CGPoint categoryOffset=self.categoryRail.contentOffset;
    UIStackView *stack = NMStack(UILayoutConstraintAxisVertical, 12);
    [header addSubview:stack];
    NMPin(stack, header, UIEdgeInsetsMake(0, 20, 14, 20));
    UIStackView *searchRow = NMStack(UILayoutConstraintAxisHorizontal, 8);
    NMButton *search = [NMButton button:self.model.query.length ? self.model.query : @"Search events or groups"
                                 symbol:@"magnifyingglass"
                                 action:^{
                                     [weakSelf search];
                                 }];
    search.accessibilityLabel = @"Search events or groups";
    search.backgroundColor = NMColor(0xfaf7f5);search.layer.cornerRadius=15;search.titleLabel.font=[UIFont systemFontOfSize:12];[search setTitleColor:NMColor(0x655d59) forState:UIControlStateNormal];
    search.layer.borderWidth = 1;
    search.layer.borderColor = NMColor(0xeee4df).CGColor;
    search.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [searchRow addArrangedSubview:search];
    NMButton *filters = [NMButton button:@""
                                  symbol:@"slider.horizontal.3"
                                  action:^{
                                      [weakSelf filters];
                                  }];
    filters.accessibilityLabel = @"Filters";filters.layer.cornerRadius=14;
    [filters.widthAnchor constraintEqualToConstant:46].active = YES;
    [searchRow addArrangedSubview:filters];
    [stack addArrangedSubview:searchRow];
    if ([self.model.searchType isEqual:@"Events"])
        [stack addArrangedSubview:[self rail:@[ @"Upcoming", @"Today", @"Tomorrow", @"Weekend" ]
                                        selected:self.model.period
                                          change:^(NSString *value) {
                                              weakSelf.model.period = value;
                                              [weakSelf render];
                                          }
                                      categories:NO]];
    UIStackView *activity = NMStack(UILayoutConstraintAxisHorizontal, 6);
    UILabel *activityTitle = NMLabel(@"Activity type", 12, UIFontWeightSemibold);
    activityTitle.textColor = NMColor(0x89756e);
    [activity addArrangedSubview:activityTitle];
    NMButton *groups =
        [NMButton button:[self.model.searchType isEqual:@"Groups"] ? @"Discover events ›" : @"Discover groups ›"
                  symbol:@"person.2"
                  action:^{
                      weakSelf.model.searchType = [weakSelf.model.searchType isEqual:@"Groups"] ? @"Events" : @"Groups";
                      [weakSelf render];
                  }];
    groups.backgroundColor = UIColor.clearColor;
    groups.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    [groups setPreferredSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13] forImageInState:UIControlStateNormal];
    [activity addArrangedSubview:UIView.new];
    [activity addArrangedSubview:groups];
    [stack addArrangedSubview:activity];
    if ([self.model.searchType isEqual:@"Events"])
        [stack addArrangedSubview:[self rail:NMExploreCategories()
                                        selected:self.model.category
                                          change:^(NSString *value) {
                                              weakSelf.model.category = value;
                                              [weakSelf render];
                                          }
                                      categories:YES]];
    self.shown = self.model.switchingFilter ? @[] :
        [self.model.searchType isEqual:@"Groups"] ? (NSArray *)self.model.groups : (NSArray *)self.model.events;
    NSString *title = self.model.query.length                       ? @"Search results"
                      : [self.model.searchType isEqual:@"Groups"]   ? @"Discover groups"
                      : [self.model.category isEqual:@"All Events"] ? @"Find your next plan"
                                                                    : self.model.category;
    [stack addArrangedSubview:NMLabel(title, 18, UIFontWeightBold)];
    [stack setCustomSpacing:4 afterView:stack.arrangedSubviews.lastObject];
    UILabel *count = NMLabel([self resultDescription], 12, UIFontWeightRegular);
    self.resultCount = count;
    count.textColor = NMColor(0x988680);
    [stack addArrangedSubview:count];
    CGFloat width = MAX(self.table.bounds.size.width, self.view.bounds.size.width);
    CGSize size = [header systemLayoutSizeFittingSize:CGSizeMake(width, UILayoutFittingCompressedSize.height)
                        withHorizontalFittingPriority:UILayoutPriorityRequired
                              verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    header.frame = CGRectMake(0, 0, width, size.height);
    self.table.tableHeaderView = header;
    [header layoutIfNeeded];self.categoryRail.contentOffset=categoryOffset;
    [self.table reloadData];
    if (!self.model.loading)
        [self.table.refreshControl endRefreshing];
}
- (NSString *)resultDescription {
    if(self.model.switchingFilter)return @"Finding your next plan…";
    NSString *kind = [self.model.searchType isEqual:@"Groups"] ? @"group" : @"event";
    NSString *context = [self.model.searchType isEqual:@"Groups"]
                            ? (self.model.city.length ? self.model.city : @"All locations")
                            : self.model.period;
    return [NSString stringWithFormat:@"%lu %@%@ · %@%@", (unsigned long)self.shown.count, kind,
                                      self.shown.count == 1 ? @"" : @"s", context,
                                      [self.model.source isEqual:@"Your groups"] ? @" · Your groups" : @""];
}
- (void)showEventOptions:(NMEvent *)event {
 __weak typeof(self) w=self;
 NMActionSheetAction *report=[NMActionSheetAction action:@"Report event" detail:@"Tell us about a problem with this event." symbol:@"flag" handler:^{[NMRouter openRoute:@"composeContent" parameters:@{@"mode":@"report",@"target":@"event",@"id":@(event.identifier)} from:w modal:NO];}];report.enabled=!event.hosted&&!self.moderating;
 NMActionSheetAction *block=[NMActionSheetAction action:@"Block event" detail:event.hosted?@"You can’t block an event you organize.":@"Hide this event. Your registration and ticket stay valid." symbol:@"hand.raised" handler:^{
  if(w.moderating)return;w.moderating=YES;
  [NMEventActionsRepository.new setBlocked:YES event:event.identifier completion:^(NSDictionary *r,NSError *error){w.moderating=NO;[NMToast show:error?error.localizedDescription:@"Event blocked. Your registration is preserved." inViewController:w];}];
 }];block.enabled=!event.hosted&&!self.moderating;
 [NMActionSheet presentFrom:self title:@"Event options" subtitle:event.title actions:@[report,block] identifier:@"numie.explore.eventOptions"];
}
- (void)showGroupOptions:(NMGroup *)group {
 __weak typeof(self) w=self;BOOL owner=group.ownerID==self.model.snapshot.userID;
 NMActionSheetAction *report=[NMActionSheetAction action:@"Report group" detail:@"Tell us about a problem with this group." symbol:@"flag" handler:^{[NMRouter openRoute:@"composeContent" parameters:@{@"mode":@"report",@"target":@"group",@"id":@(group.identifier)} from:w modal:NO];}];report.enabled=!self.moderating;
 NMActionSheetAction *change=[NMActionSheetAction action:owner?@"Dissolve group":@"Block group" detail:owner?@"Remove this group and cancel upcoming activities.":@"Hide this group and its events from your feeds." symbol:owner?@"trash":@"hand.raised" handler:^{
  NMActionSheetAction *confirm=[NMActionSheetAction action:owner?@"Dissolve group":@"Block group" detail:owner?@"This cannot be undone. Membership and ticket history stay on record.":@"Memberships and bookings stay on record. You can unblock it in Settings → Blocked groups." symbol:owner?@"trash":@"hand.raised" handler:^{
   if(w.moderating)return;w.moderating=YES;
   NMCommunityResponse done=^(NSDictionary *r,NSError *error){w.moderating=NO;[NMToast show:error?error.localizedDescription:owner?@"Group dissolved":@"Group blocked" inViewController:w];};
   NMGroupActionsRepository *repository=NMGroupActionsRepository.new;if(owner)[repository dissolve:group.identifier completion:done];else[repository setBlocked:YES group:group.identifier completion:done];
  }];[NMActionSheet presentFrom:w title:owner?@"Dissolve this group?":@"Block this group?" subtitle:group.name actions:@[confirm] identifier:@"numie.explore.groupConfirm"];
 }];change.enabled=!self.moderating;
 [NMActionSheet presentFrom:self title:@"Group options" subtitle:group.name actions:owner?@[change]:@[report,change] identifier:@"numie.explore.groupOptions"];
}
- (void)search {
    __weak typeof(self) weakSelf = self;
    [NMRouter pushController:[[NMExploreSearchController alloc] initWithModel:self.model
                                                                        apply:^{
                                                                            [weakSelf render];
                                                                        }]
                        from:self];
}
- (void)filters {
    NMExploreFiltersViewController *sheet = NMExploreFiltersViewController.new;
    sheet.model = self.model;
    __weak typeof(self) weakSelf = self;
    sheet.apply = ^{
        [weakSelf render];
    };
    sheet.modalPresentationStyle = UIModalPresentationPageSheet;
    sheet.sheetPresentationController.detents = @[ UISheetPresentationControllerDetent.largeDetent ];
    sheet.sheetPresentationController.prefersGrabberVisible = YES;
    sheet.sheetPresentationController.preferredCornerRadius = 28;
    [self presentViewController:sheet animated:YES completion:nil];
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return MAX(1, self.shown.count) + (self.model.error && self.shown.count ? 1 : 0);
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"discovery"];
    if (!cell)
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"discovery"];
    for (UIView *v in cell.contentView.subviews)
        [v removeFromSuperview];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    __weak typeof(self) weakSelf = self;
    if (!self.shown.count || path.row >= self.shown.count) {
        NMPageStateView *state = NMPageStateView.new;
        BOOL failed = self.model.error != nil;
        state.isAccessibilityElement=self.model.switchingFilter;state.accessibilityLabel=@"Loading events";
        state.accessibilityIdentifier=self.model.switchingFilter?@"numie.explore.filterLoading":@"numie.explore.resultState";
        if ((self.model.switchingFilter || self.model.loading) && !failed)
            [state showLoading];
        else
            [state showMessage:failed?self.model.error.localizedDescription:self.model.loading?@"Loading…":@"We couldn't find any results.\nTry another category or location." retry:failed?^{[weakSelf refresh];}:self.model.loading?nil:^{weakSelf.model.query=@"";weakSelf.model.city=@"";weakSelf.model.category=@"All Events";weakSelf.model.period=@"Upcoming";weakSelf.model.source=@"All groups";[weakSelf render];}];
        [cell.contentView addSubview:state];
        NMPin(state, cell.contentView, UIEdgeInsetsMake(15, 20, 20, 20));
        [state.heightAnchor constraintGreaterThanOrEqualToConstant:150].active = YES;
        return cell;
    }
    id item = self.shown[path.row];
    UIView *card;
    if ([item isKindOfClass:NMEvent.class]) {
        NMEvent *event = item;
        card = [[NMDiscoveryCard alloc] initWithEvent:event
            saved:[self.model.snapshot.saved containsObject:@(event.identifier)]
            busy:[self.model isSaving:event.identifier]
            going:self.model.snapshot.going[@(event.identifier).stringValue] != nil
            open:^{
                [NMRouter openRoute:@"event" parameters:@{@"id" : @(event.identifier)} from:weakSelf modal:NO];
            }
            save:^{
                [weakSelf.model toggleSaved:event
                                 completion:^(NSError *error) {
                                     if (error)
                                         [NMToast show:error.localizedDescription inViewController:weakSelf];
                                 }];
            }
            share:^{
                [NMSharePresenter presentItems:@[[NSString stringWithFormat:@"%@\n%@\n%@",event.title,event.dateText,event.location]] from:weakSelf identifier:nil completion:nil];
            } more:^{[weakSelf showEventOptions:event];}];
    } else {
        NMGroup *group = item;
        UIView *button=UIView.new;button.clipsToBounds=YES;
        NMButton *openButton = [NMButton button:@""
                                     symbol:nil
                                     action:^{
                                         [NMRouter openRoute:@"group"
                                                  parameters:@{@"name" : group.name}
                                                        from:weakSelf
                                                       modal:NO];
                                     }];
        openButton.accessibilityLabel = [@"Open group " stringByAppendingString:group.name];openButton.backgroundColor=UIColor.clearColor;[button addSubview:openButton];NMPin(openButton,button,UIEdgeInsetsZero);
        button.backgroundColor = UIColor.whiteColor;
        button.layer.cornerRadius = 22;
        button.layer.borderWidth = 1;
        button.layer.borderColor = NMColor(0xf0e5e0).CGColor;
        UIStackView *stack = NMStack(UILayoutConstraintAxisVertical, 10);
        stack.userInteractionEnabled = NO;
        NMImageView *image = NMImageView.new;
        [image.heightAnchor constraintEqualToConstant:145].active = YES;
        [image loadPath:NMCoverPath(group.cover, group.coverURL)];
        [stack addArrangedSubview:image];
        UIStackView *copy = NMStack(UILayoutConstraintAxisVertical, 5);
        [copy addArrangedSubview:NMLabel(group.name, 18, UIFontWeightSemibold)];
        [copy addArrangedSubview:NMLabel([NSString stringWithFormat:@"%ld members", (long)group.members], 12,
                                         UIFontWeightRegular)];
        UIView *wrapper = UIView.new;
        [wrapper addSubview:copy];
        NMPin(copy, wrapper, UIEdgeInsetsMake(0, 14, 14, 14));
        [stack addArrangedSubview:wrapper];
        [button addSubview:stack];
        NMPin(stack, button, UIEdgeInsetsZero);
        NMButton *more=[NMButton button:@"" symbol:nil action:^{[weakSelf showGroupOptions:group];}];more.backgroundColor=UIColor.clearColor;more.accessibilityLabel=[@"Group options " stringByAppendingString:group.name];more.accessibilityIdentifier=[NSString stringWithFormat:@"numie.explore.groupMore.%ld",(long)group.identifier];[button addSubview:more];more.translatesAutoresizingMaskIntoConstraints=NO;
        UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"ellipsis" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold]]];icon.tintColor=NMColor(0xffb4cd);icon.backgroundColor=NMColor(0x171717);icon.layer.cornerRadius=14;icon.clipsToBounds=YES;icon.contentMode=UIViewContentModeCenter;icon.userInteractionEnabled=NO;[more addSubview:icon];icon.translatesAutoresizingMaskIntoConstraints=NO;
        [NSLayoutConstraint activateConstraints:@[[more.topAnchor constraintEqualToAnchor:button.topAnchor constant:4],[more.trailingAnchor constraintEqualToAnchor:button.trailingAnchor constant:-4],[more.widthAnchor constraintEqualToConstant:44],[more.heightAnchor constraintEqualToConstant:44],[icon.centerXAnchor constraintEqualToAnchor:more.centerXAnchor],[icon.centerYAnchor constraintEqualToAnchor:more.centerYAnchor],[icon.widthAnchor constraintEqualToConstant:28],[icon.heightAnchor constraintEqualToConstant:28]]];
        card = button;
    }
    [cell.contentView addSubview:card];
    NMPin(card, cell.contentView, UIEdgeInsetsMake(0, 20, 14, 20));
    return cell;
}
@end
