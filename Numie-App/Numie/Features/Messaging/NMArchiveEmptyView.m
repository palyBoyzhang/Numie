#import "NMLocalization.h"
#import "NMArchiveEmptyView.h"
#import "NMDesign.h"
// Native rendering of the original ZIP's empty-messages vector (220 × 190).
@interface NMArchiveEnvelopeView : UIView
@end
@implementation NMArchiveEnvelopeView
- (void)drawRect:(CGRect)rect {
    CGContextRef context=UIGraphicsGetCurrentContext();CGFloat scale=MIN(self.bounds.size.width/220,self.bounds.size.height/190);
    CGContextSaveGState(context);CGContextTranslateCTM(context,(self.bounds.size.width-220*scale)/2,(self.bounds.size.height-190*scale)/2);CGContextScaleCTM(context,scale,scale);
    UIColor *ink=NMColor(0x20201e);[ink setStroke];
    void (^stroke)(UIBezierPath *,CGFloat)=^(UIBezierPath *p,CGFloat width){p.lineWidth=width;p.lineCapStyle=kCGLineCapRound;p.lineJoinStyle=kCGLineJoinRound;[p stroke];};
    UIBezierPath *p=UIBezierPath.bezierPath;
    [p moveToPoint:CGPointMake(29,166)];[p addQuadCurveToPoint:CGPointMake(49,165) controlPoint:CGPointMake(41,157)];[p addQuadCurveToPoint:CGPointMake(43,174) controlPoint:CGPointMake(57,173)];[p addQuadCurveToPoint:CGPointMake(44,165) controlPoint:CGPointMake(33,171)];[p addQuadCurveToPoint:CGPointMake(64,164) controlPoint:CGPointMake(55,156)];[p moveToPoint:CGPointMake(175,37)];[p addLineToPoint:CGPointMake(184,28)];[p moveToPoint:CGPointMake(179,51)];[p addLineToPoint:CGPointMake(191,49)];stroke(p,2.3);
    p=UIBezierPath.bezierPath;[p moveToPoint:CGPointMake(53,79)];[p addQuadCurveToPoint:CGPointMake(60,73) controlPoint:CGPointMake(51,74)];[p addLineToPoint:CGPointMake(163,66)];[p addQuadCurveToPoint:CGPointMake(172,75) controlPoint:CGPointMake(171,65)];[p addLineToPoint:CGPointMake(179,132)];[p addQuadCurveToPoint:CGPointMake(169,140) controlPoint:CGPointMake(179,139)];[p addLineToPoint:CGPointMake(63,148)];[p addQuadCurveToPoint:CGPointMake(54,139) controlPoint:CGPointMake(54,148)];[p closePath];[NMColor(0xff98d9)setFill];[p fill];stroke(p,3.4);
    p=UIBezierPath.bezierPath;[p moveToPoint:CGPointMake(56,78)];[p addLineToPoint:CGPointMake(113,113)];[p addLineToPoint:CGPointMake(171,72)];[p moveToPoint:CGPointMake(57,143)];[p addLineToPoint:CGPointMake(94,103)];[p moveToPoint:CGPointMake(175,135)];[p addLineToPoint:CGPointMake(138,99)];stroke(p,3.4);
    p=UIBezierPath.bezierPath;[p moveToPoint:CGPointMake(76,147)];[p addLineToPoint:CGPointMake(72,165)];[p addQuadCurveToPoint:CGPointMake(54,170) controlPoint:CGPointMake(56,164)];[p moveToPoint:CGPointMake(147,143)];[p addLineToPoint:CGPointMake(154,161)];[p addQuadCurveToPoint:CGPointMake(172,163) controlPoint:CGPointMake(165,157)];[p moveToPoint:CGPointMake(53,101)];[p addQuadCurveToPoint:CGPointMake(30,81) controlPoint:CGPointMake(32,96)];[p addLineToPoint:CGPointMake(25,76)];[p moveToPoint:CGPointMake(30,81)];[p addLineToPoint:CGPointMake(35,72)];[p moveToPoint:CGPointMake(175,102)];[p addQuadCurveToPoint:CGPointMake(196,85) controlPoint:CGPointMake(195,101)];stroke(p,3.4);
    p=UIBezierPath.bezierPath;[p moveToPoint:CGPointMake(91,53)];[p addCurveToPoint:CGPointMake(80,77) controlPoint1:CGPointMake(78,47) controlPoint2:CGPointMake(75,66)];[p addCurveToPoint:CGPointMake(101,65) controlPoint1:CGPointMake(87,90) controlPoint2:CGPointMake(101,77)];[p addCurveToPoint:CGPointMake(91,53) controlPoint1:CGPointMake(102,57) controlPoint2:CGPointMake(98,51)];[p closePath];[UIColor.whiteColor setFill];[p fill];stroke(p,3.4);
    p=UIBezierPath.bezierPath;[p moveToPoint:CGPointMake(112,47)];[p addCurveToPoint:CGPointMake(103,73) controlPoint1:CGPointMake(102,46) controlPoint2:CGPointMake(99,61)];[p addCurveToPoint:CGPointMake(123,63) controlPoint1:CGPointMake(108,85) controlPoint2:CGPointMake(121,77)];[p addCurveToPoint:CGPointMake(112,47) controlPoint1:CGPointMake(125,53) controlPoint2:CGPointMake(119,45)];[p closePath];[p fill];stroke(p,3.4);
    [ink setFill];for(NSValue *point in @[[NSValue valueWithCGPoint:CGPointMake(92,66)],[NSValue valueWithCGPoint:CGPointMake(115,60)]]){CGPoint c=point.CGPointValue;CGContextSaveGState(context);CGContextTranslateCTM(context,c.x,c.y);CGContextRotateCTM(context,12*M_PI/180);[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(-3.5,-6,7,12)]fill];CGContextRestoreGState(context);}
    p=UIBezierPath.bezierPath;[p moveToPoint:CGPointMake(95,121)];[p addQuadCurveToPoint:CGPointMake(120,117) controlPoint:CGPointMake(109,132)];[p moveToPoint:CGPointMake(81,48)];[p addQuadCurveToPoint:CGPointMake(96,44) controlPoint:CGPointMake(89,39)];[p moveToPoint:CGPointMake(108,41)];[p addQuadCurveToPoint:CGPointMake(123,39) controlPoint:CGPointMake(115,32)];stroke(p,3.4);
    CGContextRestoreGState(context);
}
@end
@implementation NMArchiveEmptyView
- (instancetype)initWithFrame:(CGRect)frame {
    if((self=[super initWithFrame:frame])){
        self.backgroundColor=UIColor.whiteColor;self.accessibilityIdentifier=@"numie.archive.empty";self.userInteractionEnabled=NO;
        UIStackView *content=NMStack(UILayoutConstraintAxisVertical,8);content.alignment=UIStackViewAlignmentCenter;[self addSubview:content];content.translatesAutoresizingMaskIntoConstraints=NO;
        [NSLayoutConstraint activateConstraints:@[[content.topAnchor constraintEqualToAnchor:self.topAnchor constant:80],[content.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],[content.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-8]]];
        NMArchiveEnvelopeView *art=NMArchiveEnvelopeView.new;art.backgroundColor=UIColor.clearColor;art.contentMode=UIViewContentModeRedraw;art.accessibilityElementsHidden=YES;[content addArrangedSubview:art];
        [NSLayoutConstraint activateConstraints:@[[art.widthAnchor constraintEqualToAnchor:self.widthAnchor multiplier:220.0/392],[art.heightAnchor constraintEqualToAnchor:art.widthAnchor multiplier:190.0/220]]];[content setCustomSpacing:26 afterView:art];
        UILabel *title=NMLabel(NML(@"No archived conversations"),16,UIFontWeightSemibold);title.textAlignment=NSTextAlignmentCenter;title.textColor=NMColor(0x262626);[content addArrangedSubview:title];
        UILabel *detail=NMLabel(NML(@"Conversations you archive will appear here."),14,UIFontWeightRegular);detail.textAlignment=NSTextAlignmentCenter;detail.textColor=NMColor(0x777777);[content addArrangedSubview:detail];
    }return self;
}
@end
