#import "TMIControllers.h"
#import <PhotosUI/PhotosUI.h>

enum { RowPhotos, RowFiles, RowPaste, RowMaker, RowCopy, RowCount };

@interface TMIIconController () <PHPickerViewControllerDelegate, UIDocumentPickerDelegate>
@end

@implementation TMIIconController {
    TMIItem *_item;
    BOOL _zebra;        // fall back to Zebra's icon in the preview
}

- (instancetype)initWithItem:(TMIItem *)item zebra:(BOOL)zebra {
    if ((self = [super initWithStyle:UITableViewStyleGrouped])) {
        _item = item;
        _zebra = zebra || item.isPackage;
        self.title = item.name;
    }
    return self;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refresh];
}

- (void)refresh {
    __weak typeof(self) weakSelf = self;
    UIImage *icon = TMIShownIcon(_item, 100, _zebra, ^{ [weakSelf refresh]; }) ?: TMIRound(TMIPlaceholder(), 100);
    UIImageView *view = [[UIImageView alloc] initWithImage:icon];
    view.contentMode = UIViewContentModeCenter;
    view.frame = CGRectMake(0, 0, 0, 140);
    self.tableView.tableHeaderView = view;
    [self.tableView reloadData];
}

- (void)apply:(UIImage *)image {
    if (!image || !TMISetIcon(image, _item.key)) TMIAlert(self, @"Couldn't save that image.");
    [self refresh];
}

// Offered when the tweak has its own icon and no custom one yet.
- (BOOL)canUseInZebra { return _item.originalPath && !TMIIconPath(_item.key); }

- (NSArray<NSString *> *)actions {
    NSMutableArray *list = [NSMutableArray new];
    if ([self canUseInZebra]) [list addObject:@"Use in Zebra"];
    [list addObject:@"Hide Icon"];
    // With a stock icon to go back to it's "Restore", otherwise "Remove".
    if (TMIIconPath(_item.key) || TMIIsHidden(_item.key))
        [list addObject:TMIHasStockIcon(_item) ? @"Restore" : @"Remove"];
    return list;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 0 ? RowCount : [self actions].count; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    if (ip.section == 0) {
        cell.textLabel.text = @[@"Photos", @"Files", @"Paste", @"Icon Maker", @"Copy From"][ip.row];
        cell.imageView.image = [UIImage systemImageNamed:@[@"photo", @"folder", @"doc.on.clipboard", @"paintbrush", @"square.on.square"][ip.row]];
        if (ip.row >= RowMaker) cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        NSString *title = [self actions][ip.row];
        cell.textLabel.text = title;
        cell.textLabel.textColor = [title isEqualToString:@"Remove"] ? UIColor.systemRedColor : self.view.tintColor;
    }
    return cell;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == 1) {
        NSString *title = [self actions][ip.row];
        if ([title isEqualToString:@"Use in Zebra"]) {
            [self apply:[UIImage imageWithContentsOfFile:_item.originalPath]];
            return;
        }
        if ([title isEqualToString:@"Hide Icon"]) { if (!TMIHide(_item.key)) TMIAlert(self, @"Couldn't save."); }
        else TMIRemove(_item.key);
        [self refresh];
        return;
    }
    if (ip.row == RowPhotos) {
        PHPickerConfiguration *config = [PHPickerConfiguration new];
        config.filter = [PHPickerFilter imagesFilter];
        PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:config];
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    } else if (ip.row == RowFiles) {
        UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeImage] asCopy:YES];
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    } else if (ip.row == RowPaste) {
        UIImage *image = UIPasteboard.generalPasteboard.image;
        if (image) [self apply:image];
        else TMIAlert(self, @"No image copied.");
    } else {
        UIViewController *next = ip.row == RowMaker ? [[TMIMakerController alloc] initWithItem:_item]
                                                    : [[TMICopyController alloc] initWithItem:_item];
        [self.navigationController pushViewController:next animated:YES];
    }
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    NSItemProvider *provider = results.firstObject.itemProvider;
    if (!provider) return;
    [provider loadDataRepresentationForTypeIdentifier:UTTypeImage.identifier completionHandler:^(NSData *data, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self apply:data ? [UIImage imageWithData:data] : nil]; });
    }];
}

- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    [self apply:[UIImage imageWithContentsOfFile:urls.firstObject.path]];
}

@end
