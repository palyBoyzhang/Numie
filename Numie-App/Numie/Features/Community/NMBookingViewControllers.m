#import "NMLocalization.h"
#import "NMSharePresenter.h"
#import "NMCommunityUI.h"
#import "NMCommunityViewControllers.h"
#import "NMCommunityViewModel.h"
#import "NMImageView.h"
#import "NMRouter.h"
#import <CoreImage/CoreImage.h>
@interface NMEventRegistrationViewController ()
@property(nonatomic, strong) NMCommunityViewModel *model;
@property(nonatomic) NSInteger guests;
@end
@implementation NMEventRegistrationViewController
- (instancetype)initWithID:(NSInteger)identifier {
    if ((self = [super init])) {
        _model = [[NMCommunityViewModel alloc] initWithID:identifier groupName:@""];
        _guests = NMInteger(_model.snapshot.going[@(identifier).stringValue]);
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.registration";
    [self buildFormWithTitle:NML(@"Complete registration") close:self.presentingViewController != nil];
    self.scroll.delaysContentTouches = NO;
    __weak typeof(self) weakSelf = self;
    self.model.onChange = ^{
        [weakSelf render];
    };
    [self render];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.model refresh];
}
- (BOOL)hasUnsavedChanges {
    return self.model.working;
}
- (void)render {
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        [weakSelf renderContent];
    }];
}
- (void)renderContent {
    for (UIView *v in self.form.arrangedSubviews)
        [v removeFromSuperview];
    for (UIView *v in self.footer.arrangedSubviews)
        [v removeFromSuperview];
    __weak typeof(self) weakSelf = self;
    NMEvent *e = self.model.event;
    self.submitting = self.model.working;
    if (!e) {
        NMPageStateView *loading = NMPageStateView.new;
        if (self.model.loading) [loading showLoading];
        else [loading showMessage:self.model.error.localizedDescription ?: NML(@"Event unavailable") retry:nil];
        [self.form addArrangedSubview:loading];
        return;
    }
    [self.form
        addArrangedSubview:NMCommunityRow(e.title, [NSString stringWithFormat:@"%@ · %@", e.dateText, e.timeText],
                                          e.cover, e.coverURL,
                                          ^{
                                          })];
    [self.form addArrangedSubview:NMCommunityInfo(@"person.crop.circle.badge.checkmark",
                                                  self.model.snapshot.profile.name, NML(@"You're attending"))];
    [self.form addArrangedSubview:NMCommunityDivider()];
    [self.form addArrangedSubview:NMLabel(NML(@"Bring a guest"), 18, UIFontWeightSemibold)];
    UILabel *hint = NMLabel(NML(@"Good plans are better together."), 13, UIFontWeightRegular);
    hint.textColor = NMColor(0x93817b);
    [self.form addArrangedSubview:hint];
    NSInteger previous = self.model.snapshot.going[@(e.identifier).stringValue]
                             ? 1 + NMInteger(self.model.snapshot.going[@(e.identifier).stringValue])
                             : 0,
              remaining = e.capacity ? MAX(0, e.capacity - e.count + previous) : 4;
    NSInteger maximum = MIN(3, MAX(0, remaining - 1));
    if (remaining < 1)
        [self.form addArrangedSubview:NMLabel(NML(@"This event is full."), 14, UIFontWeightSemibold)];
    UIStackView *stepper = NMStack(UILayoutConstraintAxisHorizontal, 16);
    stepper.alignment = UIStackViewAlignmentCenter;
    NMButton *minus = [NMButton button:@"−"
                                symbol:nil
                                action:^{
                                    if (weakSelf.guests > 0)
                                        weakSelf.guests--;
                                    [weakSelf render];
                                }];
    minus.accessibilityLabel = NML(@"Remove guest");
    minus.enabled = self.guests > 0 && !self.model.working;
    UILabel *count = NMLabel([NSString stringWithFormat:@"%ld", (long)self.guests], 22, UIFontWeightSemibold);
    count.textAlignment = NSTextAlignmentCenter;
    count.accessibilityIdentifier = @"numie.registration.guests";
    NMButton *plus = [NMButton button:@"+"
                               symbol:nil
                               action:^{
                                   weakSelf.guests++;
                                   [weakSelf render];
                               }];
    plus.accessibilityLabel = NML(@"Add guest");
    plus.enabled = self.guests < maximum && !self.model.working;
    [stepper addArrangedSubview:minus];
    [stepper addArrangedSubview:count];
    [stepper addArrangedSubview:plus];
    [self.form addArrangedSubview:stepper];
    [self.form
        addArrangedSubview:NMCommunityInfo(@"ticket",
                                           [NSString stringWithFormat:NML(@"Total · %ld %@"), (long)self.guests + 1,
                                                                      self.guests ? @"people" : @"person"],
                                           NML(@"Each guest needs a ticket."))];
    [self.form addArrangedSubview:NMLabel(NML(@"By attending, you agree to respect the group's guidelines and let the host know if your plans change."),
                                          12, UIFontWeightRegular)];
    if (self.model.actionError)
        [self.form addArrangedSubview:NMLabel(self.model.actionError.localizedDescription, 13, UIFontWeightRegular)];
    if (self.model.error) {
        NMPageStateView *state = NMPageStateView.new;
        [state showMessage:self.model.error.localizedDescription
                     retry:^{
                         [weakSelf.model refresh];
                     }];
        [self.form addArrangedSubview:state];
    }
    NMButton *confirm = [NMButton button:self.model.working ? NML(@"Confirming…") : NML(@"Confirm registration")
                                  symbol:nil
                                  action:^{
                                      [weakSelf confirm];
                                  }];
    confirm.accessibilityLabel = NML(@"Confirm registration");
    confirm.gradient = YES;
    confirm.enabled = !self.model.working && ![e.status isEqual:@"cancelled"] &&
                      (!e.endAt || [e.endAt compare:NSDate.date] == NSOrderedDescending) && self.guests <= maximum &&
                      remaining > 0 && (previous > 0 || e.waitlistCount == 0);
    [self.footer addArrangedSubview:confirm];
    if ((remaining < 1 || e.waitlistCount > 0) && previous == 0)
        [self.footer addArrangedSubview:[NMButton button:NML(@"Join waitlist")
                                                  symbol:nil
                                                  action:^{
                                                      [NMRouter openRoute:@"waitlist"
                                                               parameters:@{
                                                                   @"id" : @(e.identifier)
                                                               }
                                                                     from:weakSelf
                                                                    modal:NO];
                                                  }]];
}
- (void)confirm {
    __weak typeof(self) weakSelf = self;
    [self.model registerGuests:self.guests
                    completion:^(NSDictionary *r, NSError *error) {
                        if (error) {
                            [weakSelf.model refresh];
                            return;
                        }
                        NSInteger identifier = weakSelf.model.identifier;
                        UIViewController *presenter = weakSelf.presentingViewController;
                        UIViewController *source = weakSelf.routePresenter
                                                       ?: ([presenter isKindOfClass:UINavigationController.class]
                                                               ? [(UINavigationController *)presenter topViewController]
                                                               : presenter);
                        if (source) {
                            [weakSelf dismissViewControllerAnimated:YES
                                                         completion:^{
                                                             dispatch_async(dispatch_get_main_queue(), ^{
                                                                 [NMRouter openRoute:@"registered"
                                                                          parameters:@{
                                                                              @"id" : @(identifier)
                                                                          }
                                                                                from:source
                                                                               modal:NO];
                                                             });
                                                         }];
                        } else {
                            UIViewController *page = [NMRouter controllerForRoute:@"registered"
                                                                       parameters:@{
                                                                           @"id" : @(weakSelf.model.identifier)
                                                                       }];
                            page.hidesBottomBarWhenPushed = YES;
                            NSMutableArray *stack = weakSelf.navigationController.viewControllers.mutableCopy;
                            [stack removeLastObject];
                            [stack addObject:page];
                            [weakSelf.navigationController setViewControllers:stack animated:YES];
                        }
                    }];
}
@end
@interface NMRegisteredViewController ()
@property(nonatomic, strong) NMCommunityViewModel *model;
@end
@implementation NMRegisteredViewController
- (instancetype)initWithID:(NSInteger)identifier {
    if ((self = [super init]))
        _model = [[NMCommunityViewModel alloc] initWithID:identifier groupName:@""];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.registered";
    [self buildFormWithTitle:NML(@"You're going!") close:NO];
    __weak typeof(self) weakSelf = self;
    self.model.onChange = ^{
        [weakSelf render];
    };
    [self render];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.model refresh];
    if (!UIAccessibilityIsReduceMotionEnabled()) {
        self.form.alpha = 0;
        self.form.transform = CGAffineTransformMakeTranslation(0, 12);
        [UIView animateWithDuration:.4
                              delay:0
             usingSpringWithDamping:.85
              initialSpringVelocity:0
                            options:UIViewAnimationOptionAllowUserInteraction
                         animations:^{
                             self.form.alpha = 1;
                             self.form.transform = CGAffineTransformIdentity;
                         }
                         completion:nil];
    }
}
- (void)render {
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        for (UIView *v in weakSelf.form.arrangedSubviews)
            [v removeFromSuperview];
        for (UIView *v in weakSelf.footer.arrangedSubviews)
            [v removeFromSuperview];
        NMEvent *e = weakSelf.model.event;
        if (!e) {
            [weakSelf.form addArrangedSubview:NMLabel(NML(@"Event unavailable"), 18, UIFontWeightSemibold)];
            return;
        }
        UIImageView *success = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"]];
        success.tintColor = NMAccent();
        success.contentMode = UIViewContentModeScaleAspectFit;
        [success.heightAnchor constraintEqualToConstant:82].active = YES;
        [weakSelf.form addArrangedSubview:success];
        UILabel *heading = NMLabel(NML(@"You're on the list!"), 28, UIFontWeightBold);
        heading.textAlignment = NSTextAlignmentCenter;
        [weakSelf.form addArrangedSubview:heading];
        UILabel *tagline = NMLabel(NML(@"Good plans. Great company."), 14, UIFontWeightRegular);
        tagline.textAlignment = NSTextAlignmentCenter;
        tagline.textColor = NMColor(0x93817b);
        [weakSelf.form addArrangedSubview:tagline];
        [weakSelf.form addArrangedSubview:NMCommunityCover(e.cover, e.coverURL, 170)];
        [weakSelf.form addArrangedSubview:NMLabel(e.title, 20, UIFontWeightSemibold)];
        [weakSelf.form addArrangedSubview:NMCommunityInfo(@"calendar", e.dateText, e.timeText)];
        [weakSelf.form addArrangedSubview:NMCommunityInfo(@"mappin.and.ellipse", e.location, @"")];
        NMButton *ticket =
            [NMButton button:NML(@"View your ticket")
                      symbol:@"ticket"
                      action:^{
                          [NMRouter openRoute:@"ticket" parameters:@{@"id" : @(e.identifier)} from:weakSelf modal:NO];
                      }];
        ticket.gradient = YES;
        [weakSelf.footer addArrangedSubview:ticket];
        [weakSelf.form addArrangedSubview:[NMButton button:NML(@"Add to calendar")
                                                    symbol:@"calendar.badge.plus"
                                                    action:^{
                                                        [NMRouter openRoute:@"calendar"
                                                                 parameters:@{
                                                                     @"id" : @(e.identifier)
                                                                 }
                                                                       from:weakSelf
                                                                      modal:NO];
                                                    }]];
        [weakSelf.footer addArrangedSubview:[NMButton button:NML(@"Back to Home")
                                                      symbol:nil
                                                      action:^{
                                                          NMCommunityHome(weakSelf);
                                                      }]];
    }];
}
@end
@interface NMTicketViewController ()
@property(nonatomic, strong) NMCommunityViewModel *model;
@property(nonatomic, strong) NSDictionary *ticket;
@property(nonatomic, strong) NSError *ticketError;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic, strong) UIView *paper;
@property(nonatomic, strong) UIImageView *qrView;
@property(nonatomic, strong) NMButton *downloadButton;
@property(nonatomic) BOOL ticketLoading;
@property(nonatomic) NSUInteger ticketGeneration;
@end
@implementation NMTicketViewController
- (instancetype)initWithID:(NSInteger)identifier {
    if ((self = [super init]))
        _model = [[NMCommunityViewModel alloc] initWithID:identifier groupName:@""];
    return self;
}
- (void)dealloc {
    [_task cancel];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.ticket";
    [self buildFormWithTitle:NML(@"Your ticket") close:NO];
    self.view.backgroundColor = NMColor(0xfaf7f5);
    self.scroll.alwaysBounceVertical = YES;
    self.scroll.refreshControl = NMRefreshControl.new;
    [self.scroll.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    __weak typeof(self) weakSelf = self;
    self.model.onChange = ^{
        [weakSelf render];
    };
    [self render];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refresh];
}
- (void)refresh {
    NSUInteger generation = ++self.ticketGeneration;
    self.ticket = nil;
    self.ticketLoading = YES;
    self.ticketError = nil;
    [self.task cancel];
    [self.model refresh];
    [self render];
    __weak typeof(self) weakSelf = self;
    self.task = [NMCommunityRepository.shared resource:NMCommunityTicket
                                            identifier:self.model.identifier
                                            completion:^(NSDictionary *json, NSError *error) {
                                                if (generation != weakSelf.ticketGeneration)
                                                    return;
                                                weakSelf.ticketLoading = NO;
                                                weakSelf.ticketError = error;
                                                weakSelf.ticket = error ? nil : NMDictionary(json[@"ticket"]);
                                                [weakSelf render];
                                            }];
}
- (void)render {
    __weak typeof(self) weakSelf = self;
    [self performContentUpdate:^{
        [weakSelf renderContent];
    }];
}
- (void)renderContent {
    if (!self.isViewLoaded)
        return;
    for (UIView *v in self.form.arrangedSubviews)
        [v removeFromSuperview];
    for (UIView *v in self.footer.arrangedSubviews)
        [v removeFromSuperview];
    self.paper = nil;
    NMEvent *e = self.model.event;
    __weak typeof(self) weakSelf = self;
    NSString *code = NMString(self.ticket[@"ticket_id"]);
    if (self.ticketError || !code.length || !e) {
        NMPageStateView *state = NMPageStateView.new;
        if ((self.ticketLoading || self.model.loading) && !self.ticketError)
            [state showLoading];
        else
            [state showMessage:self.ticketError                           ? self.ticketError.localizedDescription
                           : self.ticketLoading || self.model.loading ? NML(@"Loading ticket…")
                                                                      : NML(@"Ticket unavailable")
                     retry:^{
                         [weakSelf refresh];
                     }];
        [self.form addArrangedSubview:state];
        if (!self.ticketLoading)
            [self.scroll.refreshControl endRefreshing];
        return;
    }
    self.paper = UIView.new;
    self.paper.backgroundColor = UIColor.whiteColor;
    self.paper.layer.cornerRadius = 24;
    self.paper.layer.shadowColor = UIColor.blackColor.CGColor;
    self.paper.layer.shadowOpacity = .06;
    self.paper.layer.shadowRadius = 14;
    UIStackView *body = NMStack(UILayoutConstraintAxisVertical, 20);
    [self.paper addSubview:body];
    NMPin(body, self.paper, UIEdgeInsetsMake(30, 22, 25, 22));
    UIImageView *qr = UIImageView.new;
    self.qrView = qr;
    qr.contentMode = UIViewContentModeScaleAspectFit;
    qr.layer.magnificationFilter = kCAFilterNearest;
    qr.accessibilityLabel = NML(@"Registration QR code");
    [qr.heightAnchor constraintEqualToConstant:180].active = YES;
    [body addArrangedSubview:qr];
    __weak UIImageView *weakQR = qr;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        CIFilter *filter = [CIFilter filterWithName:@"CIQRCodeGenerator"];
        [filter setValue:[code dataUsingEncoding:NSUTF8StringEncoding] forKey:@"inputMessage"];
        [filter setValue:@"M" forKey:@"inputCorrectionLevel"];
        CIImage *output = [filter.outputImage imageByApplyingTransform:CGAffineTransformMakeScale(10, 10)];
        CIContext *context = [CIContext contextWithOptions:nil];
        CGImageRef cg = [context createCGImage:output fromRect:output.extent];
        UIImage *image = cg ? [UIImage imageWithCGImage:cg] : nil;
        if (cg)
            CGImageRelease(cg);
        dispatch_async(dispatch_get_main_queue(), ^{
            weakQR.image = image;
            if (weakSelf.qrView == weakQR)
                weakSelf.downloadButton.enabled = image != nil;
        });
    });
    [body addArrangedSubview:NMCommunityDivider()];
    [body addArrangedSubview:NMLabel(e.title, 20, UIFontWeightBold)];
    UILabel *location = NMLabel(e.location, 14, UIFontWeightRegular);
    location.textColor = NMColor(0x8b7b72);
    [body addArrangedSubview:location];
    for (NSArray *pair in @[
             @[ NML(@"Name"), self.model.snapshot.profile.name ], @[ NML(@"Group"), e.groupName ], @[ NML(@"Date"), e.dateText ],
             @[ NML(@"Time"), e.timeText ],
             @[ NML(@"Attendees"), [NSString stringWithFormat:@"%ld", (long)NMInteger(self.ticket[@"guests"]) + 1] ]
         ]) {
        UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 10);
        UILabel *label = NMLabel(pair[0], 12, UIFontWeightRegular);
        label.textColor = NMColor(0x93817b);
        [label.widthAnchor constraintEqualToConstant:68].active = YES;
        [row addArrangedSubview:label];
        UILabel *value = NMLabel(pair[1], 13, UIFontWeightMedium);
        value.textAlignment = NSTextAlignmentRight;
        [row addArrangedSubview:value];
        [body addArrangedSubview:row];
    }
    UILabel *reference = NMLabel([NML(@"Registration reference\n") stringByAppendingString:code], 10, UIFontWeightRegular);
    reference.accessibilityIdentifier = @"numie.ticket.reference";
    reference.textColor = NMColor(0xa18e84);
    [body addArrangedSubview:reference];
    if ([e.status isEqual:@"cancelled"])
        [body addArrangedSubview:NMLabel(NML(@"This event has been cancelled."), 14, UIFontWeightSemibold)];
    [self.form addArrangedSubview:self.paper];
    [self.form addArrangedSubview:NMLabel(NMString(self.ticket[@"checked_at"]).length
                                              ? NML(@"Checked in · This ticket and its guests have been admitted.")
                                              : NML(@"Not checked in · Show this QR code to the organizer."),
                                          12, UIFontWeightRegular)];
    NMButton *download = [NMButton button:NML(@"Download")
                                   symbol:@"square.and.arrow.down"
                                   action:^{
                                       [weakSelf download];
                                   }];
    download.gradient = YES;
    download.enabled = qr.image != nil;
    self.downloadButton = download;
    [self.footer addArrangedSubview:download];
    NMButton *calendar =
        [NMButton button:NML(@"Add to calendar")
                  symbol:@"calendar.badge.plus"
                  action:^{
                      [NMRouter openRoute:@"calendar" parameters:@{@"id" : @(e.identifier)} from:weakSelf modal:NO];
                  }];
    calendar.enabled = ![e.status isEqual:@"cancelled"];
    [self.form addArrangedSubview:calendar];
    [self.footer addArrangedSubview:[NMButton button:NML(@"Back to Home")
                                              symbol:nil
                                              action:^{
                                                  NMCommunityHome(weakSelf);
                                              }]];
    [self.scroll.refreshControl endRefreshing];
}
- (void)download {
    if (!self.paper || self.presentedViewController)
        return;
    [self.view layoutIfNeeded];
    CGSize size = self.paper.bounds.size;
    if (size.width < 1 || size.height < 1)
        return;
    UIGraphicsPDFRenderer *renderer =
        [[UIGraphicsPDFRenderer alloc] initWithBounds:CGRectMake(0, 0, size.width, size.height)];
    NSURL *url = [NSURL
        fileURLWithPath:[NSTemporaryDirectory()
                            stringByAppendingPathComponent:[NSString stringWithFormat:@"numie-ticket-%ld.pdf",
                                                                                      (long)self.model.identifier]]];
    NSError *error = nil;
    BOOL ok = [renderer writePDFToURL:url
                          withActions:^(UIGraphicsPDFRendererContext *context) {
                              [context beginPage];
                              [self.paper.layer renderInContext:context.CGContext];
                          }
                                error:&error];
    if (!ok) {
        [NMToast show:NML(@"Unable to prepare your ticket. Please try again.") inViewController:self];
        return;
    }
    [NMSharePresenter presentItems:@[url] from:self identifier:@"numie.ticket.share" completion:nil];
}
@end
