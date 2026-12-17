#import "NMLocalization.h"
#import "NMChatMessageCell.h"
#import "NMDesign.h"
#import "NMImageView.h"
@interface NMChatBubble : UIView
@property(nonatomic) BOOL incoming;
@property(nonatomic,strong) CAGradientLayer *fade;
@property(nonatomic,strong) CAShapeLayer *outline,*shape;
@end
@implementation NMChatBubble
- (instancetype)initWithIncoming:(BOOL)incoming {
    if((self=[super initWithFrame:CGRectZero])){
        _incoming=incoming;self.backgroundColor=incoming?UIColor.whiteColor:UIColor.clearColor;
        if(!incoming){self.fade=CAGradientLayer.layer;self.fade.colors=@[(id)NMColor(0xffe0c7).CGColor,(id)NMColor(0xffdaec).CGColor];self.fade.startPoint=CGPointMake(0,0);self.fade.endPoint=CGPointMake(1,1);[self.layer insertSublayer:self.fade atIndex:0];}
        self.shape=CAShapeLayer.layer;self.layer.mask=self.shape;
        self.outline=CAShapeLayer.layer;self.outline.fillColor=UIColor.clearColor.CGColor;self.outline.strokeColor=(incoming?NMColor(0xeee6e0):NMColor(0xffdbd8)).CGColor;self.outline.lineWidth=1;[self.layer addSublayer:self.outline];
    }return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];CGFloat w=self.bounds.size.width,h=self.bounds.size.height,r=MIN(18,h/2),tl=self.incoming?5:r,tr=self.incoming?r:5;
    UIBezierPath *p=UIBezierPath.bezierPath;[p moveToPoint:CGPointMake(tl,0)];[p addLineToPoint:CGPointMake(w-tr,0)];[p addQuadCurveToPoint:CGPointMake(w,tr) controlPoint:CGPointMake(w,0)];[p addLineToPoint:CGPointMake(w,h-r)];[p addQuadCurveToPoint:CGPointMake(w-r,h) controlPoint:CGPointMake(w,h)];[p addLineToPoint:CGPointMake(r,h)];[p addQuadCurveToPoint:CGPointMake(0,h-r) controlPoint:CGPointMake(0,h)];[p addLineToPoint:CGPointMake(0,tl)];[p addQuadCurveToPoint:CGPointMake(tl,0) controlPoint:CGPointMake(0,0)];[p closePath];
    [CATransaction begin];[CATransaction setDisableActions:YES];self.fade.frame=self.bounds;self.shape.frame=self.bounds;self.shape.path=p.CGPath;self.outline.frame=self.bounds;self.outline.path=p.CGPath;[CATransaction commit];
}
@end
@implementation NMChatMessageCell
- (void)configure:(NMChatMessage *)message person:(NMPerson *)person day:(NSString *)day groupStart:(BOOL)start groupEnd:(BOOL)end {
    for(UIView *v in self.contentView.subviews)[v removeFromSuperview];
    self.backgroundColor=UIColor.clearColor;self.contentView.backgroundColor=UIColor.clearColor;self.selectionStyle=UITableViewCellSelectionStyleNone;
    self.accessibilityIdentifier=[@"numie.chat.message." stringByAppendingString:message.identifier];
    UIView *top=self.contentView;NSLayoutYAxisAnchor *anchor=top.topAnchor;CGFloat gap=start?16:5;
    if(day.length){
        UIView *date=UIView.new;date.backgroundColor=NMColor(0xf3ede9);date.layer.cornerRadius=11;
        UILabel *text=NMLabel(day,10,UIFontWeightMedium);text.textColor=NMColor(0x94837a);text.accessibilityIdentifier=@"numie.chat.date";[date addSubview:text];NMPin(text,date,UIEdgeInsetsMake(4,12,4,12));
        [top addSubview:date];date.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[date.topAnchor constraintEqualToAnchor:top.topAnchor constant:14],[date.centerXAnchor constraintEqualToAnchor:top.centerXAnchor],[date.widthAnchor constraintLessThanOrEqualToAnchor:top.widthAnchor constant:-32]]];anchor=date.bottomAnchor;gap=22;
    }
    UIStackView *copy=NMStack(UILayoutConstraintAxisVertical,5);copy.alignment=message.incoming?UIStackViewAlignmentLeading:UIStackViewAlignmentTrailing;
    UILabel *text=NMLabel(message.text,14,UIFontWeightRegular);text.textColor=NMColor(0x302c29);text.font=[[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody]scaledFontForFont:text.font];text.adjustsFontForContentSizeCategory=YES;text.lineBreakMode=NSLineBreakByWordWrapping;
    NSMutableParagraphStyle *style=NSMutableParagraphStyle.new;style.lineSpacing=4;
    text.attributedText=[[NSAttributedString alloc]initWithString:message.text attributes:@{NSFontAttributeName:text.font,NSForegroundColorAttributeName:text.textColor,NSParagraphStyleAttributeName:style}];
    NMChatBubble *paper=[[NMChatBubble alloc]initWithIncoming:message.incoming];[paper addSubview:text];NMPin(text,paper,UIEdgeInsetsMake(10,13,10,13));[copy addArrangedSubview:paper];
    if(!message.incoming&&end){
        UILabel *status=NMLabel(message.readAt.length?NML(@"Read ✓✓"):NML(@"Delivered ✓"),10,UIFontWeightRegular);status.textColor=NMColor(0x9b8d86);status.textAlignment=NSTextAlignmentRight;[copy addArrangedSubview:status];
    }
    [top addSubview:copy];copy.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[
        [copy.topAnchor constraintEqualToAnchor:anchor constant:gap],
        [copy.bottomAnchor constraintEqualToAnchor:top.bottomAnchor constant:-1],
        [copy.widthAnchor constraintLessThanOrEqualToAnchor:top.widthAnchor constant:-76],
        [paper.widthAnchor constraintLessThanOrEqualToAnchor:copy.widthAnchor],
        message.incoming?[copy.leadingAnchor constraintEqualToAnchor:top.leadingAnchor constant:52]:[copy.trailingAnchor constraintEqualToAnchor:top.trailingAnchor constant:-16]
    ]];
    if(message.incoming&&start){
        NMImageView *avatar=NMImageView.new;avatar.layer.cornerRadius=14;[avatar loadPath:NMProfilePath(person.avatar,person.avatarPreset)];avatar.isAccessibilityElement=NO;
        [top addSubview:avatar];avatar.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[avatar.leadingAnchor constraintEqualToAnchor:top.leadingAnchor constant:16],[avatar.topAnchor constraintEqualToAnchor:copy.topAnchor constant:2],[avatar.widthAnchor constraintEqualToConstant:28],[avatar.heightAnchor constraintEqualToConstant:28]]];
    }
}
@end
