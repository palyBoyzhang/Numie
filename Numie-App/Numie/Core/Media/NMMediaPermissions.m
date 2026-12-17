#import "NMLocalization.h"
#import "NMMediaPermissions.h"
#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
@implementation NMMediaPermissions
+ (BOOL)isCaptureAuthorized:(NSString *)kind {
    if(![@[@"camera",@"microphone"] containsObject:kind])return NO;
    return [AVCaptureDevice authorizationStatusForMediaType:[kind isEqual:@"camera"]?AVMediaTypeVideo:AVMediaTypeAudio]==AVAuthorizationStatusAuthorized;
}
+ (void)deliver:(NSString *)status kind:(NSString *)kind presenter:(UIViewController *)presenter explainDenial:(BOOL)explain completion:(void (^)(NSDictionary *))completion {
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL granted=[@[@"authorized",@"limited"] containsObject:status];
        NSDictionary *result=@{@"permission":kind,@"status":status,@"granted":@(granted),@"limited":@([status isEqual:@"limited"])};
        if(explain&&[status isEqual:@"denied"]&&presenter.view.window&&!presenter.presentedViewController){
            NSString *name=[@{@"camera":NML(@"Camera"),@"microphone":NML(@"Microphone"),@"photos":NML(@"Photo library")} objectForKey:kind]?:NML(@"Media");
            UIAlertController *alert=[UIAlertController alertControllerWithTitle:[name stringByAppendingString:NML(@" access is off")] message:[NSString stringWithFormat:NML(@"Allow %@ access for Numie in Settings to use this feature."),name.lowercaseString] preferredStyle:UIAlertControllerStyleAlert];
            __weak UIAlertController *weakAlert=alert;
            [alert addAction:[UIAlertAction actionWithTitle:NML(@"Not now") style:UIAlertActionStyleCancel handler:^(UIAlertAction *action){[weakAlert dismissViewControllerAnimated:YES completion:^{completion(result);}];}]];
            [alert addAction:[UIAlertAction actionWithTitle:NML(@"Open Settings") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){[weakAlert dismissViewControllerAnimated:YES completion:^{[UIApplication.sharedApplication openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:^(BOOL opened){dispatch_async(dispatch_get_main_queue(),^{NSMutableDictionary *updated=result.mutableCopy;updated[@"settingsOpened"]=@(opened);completion(updated);});}];}];}]];
            [presenter presentViewController:alert animated:YES completion:nil];
        }else completion(result);
    });
}
+ (NSString *)captureStatus:(AVAuthorizationStatus)status {
    switch(status){case AVAuthorizationStatusAuthorized:return @"authorized";case AVAuthorizationStatusDenied:return @"denied";case AVAuthorizationStatusRestricted:return @"restricted";default:return @"notDetermined";}
}
+ (NSString *)photoStatus:(PHAuthorizationStatus)status {
    switch(status){case PHAuthorizationStatusAuthorized:return @"authorized";case PHAuthorizationStatusLimited:return @"limited";case PHAuthorizationStatusDenied:return @"denied";case PHAuthorizationStatusRestricted:return @"restricted";default:return @"notDetermined";}
}
+ (void)request:(NSString *)kind presenter:(UIViewController *)presenter completion:(void (^)(NSDictionary *))completion {
    if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self request:kind presenter:presenter completion:completion];});return;}
    if(!presenter.view.window||presenter.isBeingDismissed||presenter.isMovingFromParentViewController||presenter.presentedViewController){completion(@{@"permission":kind?:@"",@"status":@"cancelled",@"granted":@NO});return;}
    if([kind isEqual:@"photos"]){
        PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite];
        if(status==PHAuthorizationStatusNotDetermined){[PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelReadWrite handler:^(PHAuthorizationStatus updated){[self deliver:[self photoStatus:updated] kind:kind presenter:presenter explainDenial:YES completion:completion];}];}
        else [self deliver:[self photoStatus:status] kind:kind presenter:presenter explainDenial:YES completion:completion];
        return;
    }
    if(![@[@"camera",@"microphone"] containsObject:kind]){completion(@{@"permission":kind?:@"",@"status":@"unsupported",@"granted":@NO});return;}
    AVMediaType type=[kind isEqual:@"camera"]?AVMediaTypeVideo:AVMediaTypeAudio;
    AVAuthorizationStatus status=[AVCaptureDevice authorizationStatusForMediaType:type];
    if(status==AVAuthorizationStatusNotDetermined){[AVCaptureDevice requestAccessForMediaType:type completionHandler:^(BOOL granted){[self deliver:[self captureStatus:[AVCaptureDevice authorizationStatusForMediaType:type]] kind:kind presenter:presenter explainDenial:YES completion:completion];}];}
    else [self deliver:[self captureStatus:status] kind:kind presenter:presenter explainDenial:YES completion:completion];
}
@end
