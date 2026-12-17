#import "NMLocalization.h"
#import "NMContentScrollView.h"
#import "NMAccountRepository.h"
#import "NMAppStore.h"
#import "NMAvatarPicker.h"
#import "NMImageView.h"
#import "NMProfileEditControllers.h"
@interface NMPortraitCell : UICollectionViewCell
@property(nonatomic, strong) NMImageView *photo;
@property(nonatomic, strong) UIImageView *check;
@end
@implementation NMPortraitCell
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.photo = NMImageView.new;
        self.photo.layer.cornerRadius = 18;
        [self.contentView addSubview:self.photo];
        NMPin(self.photo, self.contentView, UIEdgeInsetsMake(3, 3, 3, 3));
        self.layer.cornerRadius = 20;
        self.check = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"]];
        self.check.tintColor = NMAccent();
        self.check.backgroundColor = UIColor.whiteColor;
        self.check.layer.cornerRadius = 10;
        [self.contentView addSubview:self.check];
        self.check.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [self.check.widthAnchor constraintEqualToConstant:20],
            [self.check.heightAnchor constraintEqualToConstant:20],
            [self.check.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-6],
            [self.check.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-6]
        ]];
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
    }
    return self;
}
@end
@interface NMProfilePhotoViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout,
                                            UIAdaptivePresentationControllerDelegate>
@property(nonatomic, strong) UICollectionView *grid;
@property(nonatomic, strong) NMAccountRepository *repository;
@property(nonatomic, strong) NMAvatarPicker *picker;
@property(nonatomic) BOOL working;
@property(nonatomic, strong) NMButton *upload, *remove;
@end
@implementation NMProfilePhotoViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.accessibilityIdentifier = @"numie.native.profilePhoto";
    [self configureTitle:NML(@"Profile photo") close:YES];
    self.repository = NMAccountRepository.new;
    UICollectionViewFlowLayout *layout = UICollectionViewFlowLayout.new;
    layout.minimumInteritemSpacing = 12;
    layout.minimumLineSpacing = 12;
    layout.sectionInset = UIEdgeInsetsMake(12, 20, 20, 20);
    layout.headerReferenceSize = CGSizeMake(1, 60);
    layout.footerReferenceSize = CGSizeMake(1, 70);
    self.grid = [[NMContentCollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    self.grid.backgroundColor = UIColor.whiteColor;
    self.grid.delegate = self;
    self.grid.dataSource = self;
    [self.grid registerClass:NMPortraitCell.class forCellWithReuseIdentifier:@"portrait"];
    [self.grid registerClass:UICollectionReusableView.class
        forSupplementaryViewOfKind:UICollectionElementKindSectionHeader
               withReuseIdentifier:@"header"];
    [self.grid registerClass:UICollectionReusableView.class
        forSupplementaryViewOfKind:UICollectionElementKindSectionFooter
               withReuseIdentifier:@"footer"];
    [self.view addSubview:self.grid];
    self.grid.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.grid.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor],
        [self.grid.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [self.grid.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.grid.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    self.presentationController.delegate = self;
}
- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return 18;
}
- (CGSize)collectionView:(UICollectionView *)collectionView
                    layout:(UICollectionViewLayout *)layout
    sizeForItemAtIndexPath:(NSIndexPath *)path {
    CGFloat width = floor((collectionView.bounds.size.width - 64) / 3);
    return CGSizeMake(width, width);
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)path {
    NMPortraitCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"portrait" forIndexPath:path];
    NSInteger index = path.item + 1;
    [cell.photo loadPath:NMProfilePath(@"", index)];
    BOOL selected = NMAppRepository.shared.current.profile.avatarPreset == index;
    cell.layer.borderColor = NMColor(0xff8b56).CGColor;
    cell.layer.borderWidth = selected ? 2 : 0;
    cell.check.hidden = !selected;
    cell.accessibilityLabel = [NSString stringWithFormat:NML(@"Use profile photo %ld"), (long)index];
    cell.accessibilityIdentifier = [NSString stringWithFormat:@"numie.portrait.%ld", (long)index];
    return cell;
}
- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView
           viewForSupplementaryElementOfKind:(NSString *)kind
                                 atIndexPath:(NSIndexPath *)path {
    BOOL header = [kind isEqual:UICollectionElementKindSectionHeader];
    UICollectionReusableView *view =
        [collectionView dequeueReusableSupplementaryViewOfKind:kind
                                           withReuseIdentifier:header ? @"header" : @"footer"
                                                  forIndexPath:path];
    for (UIView *v in view.subviews)
        [v removeFromSuperview];
    __weak typeof(self) weakSelf = self;
    if (header) {
        UIStackView *row = NMStack(UILayoutConstraintAxisHorizontal, 8);
        row.alignment = UIStackViewAlignmentCenter;
        UILabel *hint = NMLabel(NML(@"Choose your profile photo."), 13, UIFontWeightRegular);
        hint.textColor = NMColor(0x777777);
        [row addArrangedSubview:hint];
        self.upload = [NMButton button:NML(@"Upload photo")
                                symbol:nil
                                action:^{
                                    [weakSelf uploadPhoto];
                                }];
        self.upload.backgroundColor = UIColor.clearColor;
        self.upload.enabled = !self.working;
        [row addArrangedSubview:self.upload];
        [view addSubview:row];
        NMPin(row, view, UIEdgeInsetsMake(8, 20, 0, 20));
    } else if (NMAppRepository.shared.current.profile.avatar.length) {
        self.remove = [NMButton button:NML(@"Remove photo")
                                symbol:nil
                                action:^{
                                    [weakSelf removePhoto];
                                }];
        self.remove.backgroundColor = UIColor.clearColor;
        self.remove.enabled = !self.working;
        [view addSubview:self.remove];
        NMPin(self.remove, view, UIEdgeInsetsMake(8, 20, 18, 20));
    }
    return view;
}
- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)path {
    if (self.working)
        return;
    [self busy:YES];
    __weak typeof(self) weakSelf = self;
    [self.repository choosePortrait:path.item + 1
                         completion:^(NSError *error) {
                             [weakSelf finish:error cancelled:NO];
                         }];
}
- (void)busy:(BOOL)busy {
    self.working = busy;
    self.grid.userInteractionEnabled = !busy;
    self.upload.enabled = !busy;
    self.remove.enabled = !busy;
}
- (void)finish:(NSError *)error cancelled:(BOOL)cancelled {
    [self busy:NO];
    if (error) {
        [NMToast show:error.localizedDescription inViewController:self];
        return;
    }
    if (!cancelled)
        [super goBack];
}
- (void)uploadPhoto {
    if (self.working)
        return;
    self.picker = NMAvatarPicker.new;
    [self busy:YES];
    __weak typeof(self) weakSelf = self;
    [self.picker startIn:self
              completion:^(NSDictionary *result, NSString *failure) {
                  BOOL cancelled = [result[@"cancelled"] boolValue];
                  NSError *error = failure ? [NSError errorWithDomain:@"Numie.Media"
                                                                 code:0
                                                             userInfo:@{NSLocalizedDescriptionKey : failure}]
                                           : nil;
                  if (!error && !cancelled)
                      [NMAppStore.shared acceptPatch:result];
                  [weakSelf finish:error cancelled:cancelled];
              }];
}
- (void)removePhoto {
    if (self.working)
        return;
    [self busy:YES];
    __weak typeof(self) weakSelf = self;
    [self.repository removePortrait:^(NSError *error) {
        [weakSelf finish:error cancelled:NO];
    }];
}
- (void)goBack {
    if (self.working) {
        [NMToast show:NML(@"Please wait for your photo to finish uploading.") inViewController:self];
        return;
    }
    [super goBack];
}
- (BOOL)presentationControllerShouldDismiss:(UIPresentationController *)presentationController {
    return !self.working;
}
@end
