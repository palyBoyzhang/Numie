#import "NMSharePresenter.h"
#import "NMDataExportViewController.h"
#import "NMAPIClient.h"
#import "NMDataExportViewModel.h"
#import "NMFormField.h"
@interface NMDataExportViewController ()
@property(nonatomic, strong) NMDataExportViewModel *model;
@property(nonatomic, strong) NMFormField *password, *code;
@property(nonatomic, strong) UILabel *status;
@property(nonatomic, strong) UIStackView *jobs;
@property(nonatomic, strong) NMButton *create, *refresh, *request, *support;
@property(nonatomic, strong) NSURLSessionDownloadTask *download;
@property(nonatomic, strong) NSURL *sharedFile;
@property(nonatomic) BOOL downloading;
@end
@implementation NMDataExportViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildFormWithTitle:@"Your data" close:NO];
    self.view.accessibilityIdentifier = @"numie.native.dataExport";
    self.model = NMDataExportViewModel.new;
    [self.form
        addArrangedSubview:
            NMLabel(@"Download a private copy of your account, activity, messages, coin records and uploaded photos.",
                    16, UIFontWeightSemibold)];
    [self.form
        addArrangedSubview:NMLabel(@"Copies expire after 24 hours. Verify with your current password or an email code. "
                                   @"Keep shared files safe; copies saved outside Numie remain until you delete them.",
                                   13, UIFontWeightRegular)];
    self.password = [[NMFormField alloc] initWithLabel:@"Current password"
                                           placeholder:@"Current password"
                                              password:YES];
    self.password.input.accessibilityIdentifier = @"numie.export.password";
    [self.form addArrangedSubview:self.password];
    __weak typeof(self) w = self;
    self.request = [NMButton button:@"Get verification code"
                             symbol:@"envelope"
                             action:^{
                                 [w.view endEditing:YES];
                                 [w.model requestCode];
                             }];
    [self.form addArrangedSubview:self.request];
    self.code = [[NMFormField alloc] initWithLabel:@"Verification code"
                                       placeholder:@"Six-digit code (optional)"
                                          password:NO];
    self.code.input.keyboardType = UIKeyboardTypeNumberPad;
    self.code.maximumLength = 6;
    [self.form addArrangedSubview:self.code];
    self.create = [NMButton button:@"Create export"
                            symbol:@"archivebox"
                            action:^{
                                [w.view endEditing:YES];
                                [w.model createWithPassword:w.password.input.text
                                                       code:w.code.input.text
                                                 completion:^(BOOL ok) {
                                                     if (ok)
                                                         [w clearProof];
                                                 }];
                            }];
    self.create.gradient = YES;
    [self.form addArrangedSubview:self.create];
    self.status = NMLabel(@"", 13, UIFontWeightRegular);
    self.status.accessibilityIdentifier = @"numie.export.status";
    [self.form addArrangedSubview:self.status];
    self.refresh = [NMButton button:@"Refresh status"
                             symbol:@"arrow.clockwise"
                             action:^{
                                 [w.model refresh];
                             }];
    [self.form addArrangedSubview:self.refresh];
    self.support=[NMButton button:@"Contact support" symbol:@"envelope" action:^{[UIApplication.sharedApplication openURL:[NSURL URLWithString:@"mailto:numieSupport@gmail.com"] options:@{} completionHandler:nil];}];self.support.hidden=YES;[self.form addArrangedSubview:self.support];
    self.jobs = NMStack(UILayoutConstraintAxisVertical, 16);
    [self.form addArrangedSubview:self.jobs];
    self.model.onChange = ^{
        [w render];
    };
    [self.model refresh];
}
- (void)clearProof {
    self.password.input.text = @"";
    self.code.input.text = @"";
}
- (void)render {
    BOOL busy = self.model.working || self.downloading;
    self.submitting=busy;
    self.password.hidden=!self.model.hasPassword;
    self.request.hidden=!self.model.emailCodeAvailable;
    self.code.hidden=!self.model.emailCodeAvailable;
    self.support.hidden=self.model.hasPassword||self.model.emailCodeAvailable;
    self.create.enabled = !busy&&(self.model.hasPassword||self.model.emailCodeAvailable);
    self.refresh.enabled = !busy;
    self.request.enabled = !busy;
    self.status.text = self.model.error.localizedDescription
                           ?: busy ? @"Working…"
                                   : @"Refresh to check a copy that is being prepared.";
    for (UIView *v in self.jobs.arrangedSubviews) {
        [self.jobs removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    if (!self.model.jobs.count)
        [self.jobs addArrangedSubview:NMLabel(@"No export copies yet.", 14, UIFontWeightRegular)];
    __weak typeof(self) w = self;
    NSDictionary *names = @{
        @"queued" : @"Waiting to prepare",
        @"processing" : @"Preparing your copy…",
        @"ready" : @"Ready to share",
        @"failed" : @"Could not prepare copy",
        @"expired" : @"Expired",
        @"cancelled" : @"Revoked"
    };
    for (NSDictionary *j in self.model.jobs) {
        NSString *identifier = j[@"id"], *state = j[@"status"];
        [self.jobs addArrangedSubview:NMLabel(names[state] ?: state, 17, UIFontWeightSemibold)];
        NSDate *expires = [NSDate dateWithTimeIntervalSince1970:[j[@"expiresAt"] doubleValue] / 1000];
        NSDateFormatter *formatter = NSDateFormatter.new;
        formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        formatter.dateFormat = @"MMM d, yyyy HH:mm";
        NSString *expiry = [formatter stringFromDate:expires];
        NSString *detail =
            [NSString stringWithFormat:@"Expires %@ · %@ records · %@ photos", expiry, j[@"records"], j[@"mediaCount"]];
        [self.jobs addArrangedSubview:NMLabel(detail, 12, UIFontWeightRegular)];
        if ([j[@"missingCount"] integerValue] > 0)
            [self.jobs
                addArrangedSubview:NMLabel(
                                       @"Some original photos are no longer available. The export lists missing files.",
                                       13, UIFontWeightRegular)];
        if ([j[@"error"] length])
            [self.jobs addArrangedSubview:NMLabel(j[@"error"], 13, UIFontWeightRegular)];
        if ([state isEqual:@"ready"]) {
            NMButton *share = [NMButton button:@"Verify and share copy"
                                        symbol:@"square.and.arrow.up"
                                        action:^{
                                            [w share:identifier];
                                        }];
            share.enabled = !busy;
            [self.jobs addArrangedSubview:share];
        }
        if ([@[ @"ready", @"queued", @"processing" ] containsObject:state]) {
            NMButton *revoke = [NMButton button:@"Delete export copy"
                                         symbol:@"trash"
                                         action:^{
                                             UIAlertController *a = [UIAlertController
                                                 alertControllerWithTitle:@"Delete this copy?"
                                                                  message:@"The download will stop being available. "
                                                                          @"Your account data stays in Numie."
                                                           preferredStyle:UIAlertControllerStyleAlert];
                                             [a addAction:[UIAlertAction actionWithTitle:@"Cancel"
                                                                                   style:UIAlertActionStyleCancel
                                                                                 handler:nil]];
                                             [a addAction:[UIAlertAction actionWithTitle:@"Delete copy"
                                                                                   style:UIAlertActionStyleDestructive
                                                                                 handler:^(UIAlertAction *x) {
                                                                                     [w.model revoke:identifier];
                                                                                 }]];
                                             [w presentViewController:a animated:YES completion:nil];
                                         }];
            revoke.enabled = !busy;
            [self.jobs addArrangedSubview:revoke];
        }
    }
}
- (void)share:(NSString *)identifier {
    [self.view endEditing:YES];__weak typeof(self) w=self;
    void (^authorized)(NSString *)=^(NSString *access){
                   if (!access || !w.view.window)
                       return;
                   [w clearProof];
                   w.downloading = YES;
                   [w render];
                   w.download = [NMAPIClient
                       downloadExport:identifier
                               access:access
                           completion:^(NSURL *file, NSString *error) {
                               w.downloading = NO;
                               w.download = nil;
                               [w render];
                               if (!file) {
                                   if (w.view.window)
                                       w.status.text = error;
                                   return;
                               }
                               if (!w.view.window) {
                                   [NSFileManager.defaultManager removeItemAtURL:file.URLByDeletingLastPathComponent
                                                                           error:nil];
                                   return;
                               }
                               w.sharedFile = file;
                               [NMSharePresenter presentItems:@[file] from:w identifier:@"numie.export.share" completion:^{
                                   [NSFileManager.defaultManager removeItemAtURL:file.URLByDeletingLastPathComponent error:nil];
                                   w.sharedFile=nil;
                               }];
                           }];

    };
    [self.model authorize:identifier password:self.password.input.text code:self.code.input.text completion:authorized];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.isMovingFromParentViewController || self.isBeingDismissed) {
        [self.download cancel];
        [self clearProof];
    }
}
- (void)dealloc {
    [self.download cancel];
    if (self.sharedFile)
        [NSFileManager.defaultManager removeItemAtURL:self.sharedFile.URLByDeletingLastPathComponent error:nil];
}
@end
