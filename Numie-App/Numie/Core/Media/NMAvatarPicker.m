#import "NMLocalization.h"
#import "NMActionSheet.h"
#import "NMAvatarPicker.h"
#import "NMAPIClient.h"
#import "NMMediaPermissions.h"
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
@interface NMAvatarPicker () <PHPickerViewControllerDelegate,UIImagePickerControllerDelegate,UINavigationControllerDelegate,UIAdaptivePresentationControllerDelegate>
@property(nonatomic) BOOL isCover, isEventPhoto;
@property(nonatomic,copy) void (^completion)(NSDictionary *,NSString *);
@end
@implementation NMAvatarPicker
- (void)finish:(NSDictionary *)result error:(NSString *)error {
    void (^completion)(NSDictionary *,NSString *)=self.completion;self.completion=nil;
    if(completion)completion(result,error);
}
- (void)startIn:(UIViewController *)presenter completion:(void (^)(NSDictionary *,NSString *))completion { [self startImageIn:presenter cover:NO photo:NO completion:completion]; }
- (void)startCoverIn:(UIViewController *)presenter completion:(void (^)(NSDictionary *,NSString *))completion { [self startImageIn:presenter cover:YES photo:NO completion:completion]; }
- (void)startEventPhotoIn:(UIViewController *)presenter completion:(void (^)(NSDictionary *,NSString *))completion { [self startImageIn:presenter cover:YES photo:YES completion:completion]; }
- (void)startImageIn:(UIViewController *)presenter cover:(BOOL)cover photo:(BOOL)photo completion:(void (^)(NSDictionary *,NSString *))completion {
    if(self.completion||presenter.presentedViewController){completion(nil,NML(@"Please finish the current operation first."));return;}
    if(![NMAPIClient hasSession]){completion(nil,NML(@"Please log in to upload a photo."));return;}
    self.isCover=cover;self.isEventPhoto=photo;self.completion=completion;
    __weak typeof(self) w=self;__weak UIViewController *source=presenter;
    NMActionSheetAction *library=[NMActionSheetAction action:NML(@"Choose Photo") detail:NML(@"Pick an image from your photo library.") symbol:@"photo.on.rectangle" handler:^{if(source.view.window)[w showPhotosIn:source];else[w finish:@{@"cancelled":@YES} error:nil];}];library.primary=YES;
    NMActionSheetAction *camera=[NMActionSheetAction action:NML(@"Take Photo") detail:NML(@"Use your camera to capture a new photo.") symbol:@"camera" handler:^{if(source.view.window)[w showCameraIn:source];else[w finish:@{@"cancelled":@YES} error:nil];}];
    [NMActionSheet presentFrom:presenter title:self.isEventPhoto?NML(@"Event photo"):self.isCover?NML(@"Cover photo"):NML(@"Profile photo") subtitle:NML(@"Choose how you’d like to add your photo.") actions:@[library,camera] identifier:@"numie.media.sourceSheet" cancelled:^{[w finish:@{@"cancelled":@YES} error:nil];}];
}
- (void)showPhotosIn:(UIViewController *)presenter {
    // All upload entry points explicitly request permission after Choose Photo.
    // Limited access is a valid user choice; never require full-library access.
    [NMMediaPermissions request:@"photos" presenter:presenter completion:^(NSDictionary *result){
        if(!self.completion)return;
        if(![result[@"granted"] boolValue]){
            if([result[@"status"] isEqual:@"restricted"])[self finish:nil error:NML(@"Photo library access is restricted on this device.")];
            else [self finish:@{@"cancelled":@YES,@"permissionStatus":result[@"status"]?:@"denied"} error:nil];
            return;
        }
        if(!presenter.view.window||presenter.presentedViewController){[self finish:@{@"cancelled":@YES} error:nil];return;}
        PHPickerConfiguration *configuration=PHPickerConfiguration.new;
        configuration.filter=PHPickerFilter.imagesFilter;
        configuration.selectionLimit=1;
        configuration.preferredAssetRepresentationMode=PHPickerConfigurationAssetRepresentationModeCurrent;
        PHPickerViewController *picker=[[PHPickerViewController alloc] initWithConfiguration:configuration];
        picker.delegate=self;
        [presenter presentViewController:picker animated:YES completion:nil];picker.presentationController.delegate=self;
    }];
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    if(!results.count){[picker dismissViewControllerAnimated:YES completion:^{[self finish:@{@"cancelled":@YES} error:nil];}];return;}
    [picker dismissViewControllerAnimated:YES completion:^{
    NSItemProvider *provider=results.firstObject.itemProvider;
    if(![provider hasItemConformingToTypeIdentifier:UTTypeImage.identifier]){[self finish:nil error:NML(@"Please choose a photo.")];return;}
    [provider loadFileRepresentationForTypeIdentifier:UTTypeImage.identifier completionHandler:^(NSURL *url,NSError *error){
        CGImageSourceRef source=url?CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL):NULL;
        CGImageRef thumbnail=source?CGImageSourceCreateThumbnailAtIndex(source,0,(__bridge CFDictionaryRef)@{(__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,(__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform:@YES,(__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@1024}):NULL;
        if(source)CFRelease(source);
        if(!thumbnail){dispatch_async(dispatch_get_main_queue(),^{[self finish:nil error:NML(@"Unable to open this photo. Please choose another.")];});return;}
        UIImage *image=[UIImage imageWithCGImage:thumbnail];CGImageRelease(thumbnail);
        [self prepareAndUpload:image];
    }];
    }];
}

- (void)presentationControllerDidDismiss:(UIPresentationController *)presentationController {
 if([presentationController.presentedViewController isKindOfClass:PHPickerViewController.class])[self finish:@{@"cancelled":@YES} error:nil];
}
- (void)showCameraIn:(UIViewController *)presenter {
    if(![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera]){[self finish:nil error:NML(@"The camera is not available on this device.")];return;}
    [NMMediaPermissions request:@"camera" presenter:presenter completion:^(NSDictionary *result){
        if(![result[@"granted"] boolValue]){
            if([result[@"status"] isEqual:@"restricted"])[self finish:nil error:NML(@"Camera access is restricted on this device.")];
            else [self finish:@{@"cancelled":@YES,@"permissionStatus":result[@"status"]} error:nil];
            return;
        }
        if(!self.completion||!presenter.view.window||presenter.presentedViewController){[self finish:@{@"cancelled":@YES} error:nil];return;}
        UIImagePickerController *camera=UIImagePickerController.new;
        camera.sourceType=UIImagePickerControllerSourceTypeCamera;camera.mediaTypes=@[UTTypeImage.identifier];camera.delegate=self;
        camera.modalPresentationStyle=UIModalPresentationFullScreen;
        [presenter presentViewController:camera animated:YES completion:nil];
    }];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    [picker dismissViewControllerAnimated:YES completion:^{[self finish:@{@"cancelled":@YES} error:nil];}];
}
- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary<UIImagePickerControllerInfoKey,id> *)info {
    UIImage *image=info[UIImagePickerControllerOriginalImage];
    [picker dismissViewControllerAnimated:YES completion:^{
        if(!image){[self finish:nil error:NML(@"Unable to open this photo.")];return;}
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{[self prepareAndUpload:image];});
    }];
}
- (void)prepareAndUpload:(UIImage *)image {
    UIGraphicsImageRendererFormat *format=UIGraphicsImageRendererFormat.defaultFormat;format.scale=1;format.opaque=YES;
    CGFloat photoScale=MIN(1,1600/MAX(image.size.width,image.size.height));
    CGFloat targetWidth=self.isEventPhoto?MAX(1,image.size.width*photoScale):self.isCover?960:512,targetHeight=self.isEventPhoto?MAX(1,image.size.height*photoScale):self.isCover?540:512;
    UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(targetWidth,targetHeight) format:format];
    UIImage *square=[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){
        [UIColor.whiteColor setFill];UIRectFill(CGRectMake(0,0,targetWidth,targetHeight));
        CGFloat scale=MAX(targetWidth/image.size.width,targetHeight/image.size.height);
        CGSize size=CGSizeMake(image.size.width*scale,image.size.height*scale);
        [image drawInRect:CGRectMake((targetWidth-size.width)/2,(targetHeight-size.height)/2,size.width,size.height)];
    }];
    NSData *jpeg=UIImageJPEGRepresentation(square,0.88);
    dispatch_async(dispatch_get_main_queue(),^{
        if(!jpeg){[self finish:nil error:NML(@"Unable to prepare this photo.")];return;}
        [NMAPIClient requestPath:self.isEventPhoto?@"/api/v1/media/photos":self.isCover?@"/api/v1/media/covers":@"/api/v1/me/avatar" method:@"POST" body:@{@"image":[jpeg base64EncodedStringWithOptions:0]} completion:^(NSDictionary *result,NSInteger status,NSString *failure){
            [self finish:result error:failure?:((status>=200&&status<300)?nil:result[@"error"]?:NML(@"Unable to upload your photo."))];
        }];
    });
}
@end
