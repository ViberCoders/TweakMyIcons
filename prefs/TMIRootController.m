#import "TMIControllers.h"

enum { SecToggles, SecFilters, SecList, SecActions, SecCount };

void TMIAlert(UIViewController *from, NSString *message) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [from presentViewController:a animated:YES completion:nil];
}

// Dashed empty tile: "no icon".
UIImage *TMIPlaceholder(void) {
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(29, 29)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *c) {
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 1, 27, 27) cornerRadius:6];
        CGFloat dash[] = {5, 4};
        [p setLineDash:dash count:2 phase:0];
        p.lineWidth = 1.5;
        [[UIColor systemGrayColor] setStroke];
        [p stroke];
    }];
}

@implementation TMIRootController {
    UITableView *_table;
    UISearchBar *_search;
    NSArray<TMIItem *> *_tweaks, *_packages, *_shown;
    BOOL _missingOnly, _allPackages, _customized;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.dataSource = self;
    _table.delegate = self;
    _table.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:_table];

    _search = [UISearchBar new];
    _search.searchBarStyle = UISearchBarStyleMinimal;
    _search.placeholder = @"Search";
    _search.delegate = self;

    UILabel *version = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 0, 50)];
    version.text = [@"Version " stringByAppendingString:TMI_VERSION];
    version.font = [UIFont systemFontOfSize:13];
    version.textColor = UIColor.secondaryLabelColor;
    version.textAlignment = NSTextAlignmentCenter;
    _table.tableFooterView = version;

    UIImage *icon = [UIImage imageNamed:@"icon" inBundle:[NSBundle bundleForClass:self.class] compatibleWithTraitCollection:nil];
    self.navigationItem.title = @"TweakMyIcons";
    self.navigationItem.titleView = TMITitleView(icon, @"TweakMyIcons");
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    _tweaks = TMITweaks();
    if (_allPackages || _customized) _packages = TMIPackages();
    [self filter];
    [_table reloadData];
    [self findZebraIcons];
}

- (void)findZebraIcons {
    if (!_allPackages && !_customized) return;
    NSArray *items = [_tweaks arrayByAddingObjectsFromArray:_packages ?: @[]];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        TMIFindZebraIcons(items);       // sets the addresses on the main queue first
        dispatch_async(dispatch_get_main_queue(), ^{ [self refreshList]; });
    });
}

- (void)filter {
    NSArray *all = (_allPackages || _customized) ? [_tweaks arrayByAddingObjectsFromArray:_packages ?: @[]] : _tweaks;
    NSString *q = _search.text;
    _shown = [all filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(TMIItem *item, NSDictionary *b) {
        if (q.length && ![item.name localizedCaseInsensitiveContainsString:q]) return NO;
        if (self->_customized) return TMIIconPath(item.key) || TMIIsHidden(item.key);
        return !self->_missingOnly || (!TMIHasStockIcon(item) && !TMIIconPath(item.key) && !TMIIsHidden(item.key));
    }]];
}

- (void)reloadItem:(TMIItem *)item in:(UITableView *)table {
    NSUInteger row = [_shown indexOfObjectIdenticalTo:item];
    if (row == NSNotFound) return;
    NSIndexPath *ip = [NSIndexPath indexPathForRow:row inSection:SecList];
    if ([table.indexPathsForVisibleRows containsObject:ip])
        [table reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone];
}

- (void)refreshList {
    [self filter];
    [_table reloadSections:[NSIndexSet indexSetWithIndex:SecList] withRowAnimation:UITableViewRowAnimationNone];
}

- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text { [self refreshList]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar { [bar resignFirstResponder]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return SecCount; }

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    if (s == SecToggles) return 2;
    if (s == SecFilters) return 4;
    if (s == SecList) return _shown.count;
    return 3;
}

- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    return s == SecList ? @"Tweaks" : nil;
}

- (UITableViewCell *)switchCell:(NSString *)title on:(BOOL)on tag:(NSInteger)tag {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.textLabel.text = title;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UISwitch *sw = [UISwitch new];
    sw.on = on;
    sw.tag = tag;
    [sw addTarget:self action:@selector(toggled:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

- (void)toggled:(UISwitch *)sw {
    if (sw.tag == 0) TMISetFlag(@"enabled", sw.on);
    else if (sw.tag == 1) TMISetFlag(@"headers", sw.on);
    else {
        if (sw.tag == 3) _allPackages = sw.on;
        else {
            // Missing Only and Customized can't both be on.
            _missingOnly = sw.tag == 2 && sw.on;
            _customized = sw.tag == 4 && sw.on;
            for (NSInteger row = 1; row < 4; row += 2) {
                UITableViewCell *cell = [_table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:SecFilters]];
                [(UISwitch *)cell.accessoryView setOn:(row == 1 ? _missingOnly : _customized) animated:YES];
            }
        }
        if ((_allPackages || _customized) && !_packages) _packages = TMIPackages();
        [self refreshList];
        [self findZebraIcons];
    }
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == SecToggles)
        return ip.row == 0 ? [self switchCell:@"Enabled" on:TMIFlag(@"enabled") tag:0]
                           : [self switchCell:@"Header Icons" on:TMIFlag(@"headers") tag:1];
    if (ip.section == SecFilters) {
        if (ip.row == 1) return [self switchCell:@"Missing Only" on:_missingOnly tag:2];
        if (ip.row == 2) return [self switchCell:@"All Packages" on:_allPackages tag:3];
        if (ip.row == 3) return [self switchCell:@"Customized" on:_customized tag:4];
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        _search.frame = cell.contentView.bounds;
        _search.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [cell.contentView addSubview:_search];
        return cell;
    }
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    if (ip.section == SecList) {
        TMIItem *item = _shown[ip.row];
        cell.textLabel.text = item.name;
        __weak UITableView *table = t;
        __weak typeof(self) weakSelf = self;
        cell.imageView.image = TMIShownIcon(item, 29, item.isPackage || _allPackages, ^{ [weakSelf reloadItem:item in:table]; }) ?: TMIPlaceholder();
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        cell.textLabel.text = @[@"Back Up", @"Restore Back Up", @"Reset All"][ip.row];
        cell.textLabel.textColor = ip.row == 2 ? UIColor.systemRedColor : self.view.tintColor;
    }
    return cell;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == SecList) {
        [_search resignFirstResponder];
        [self.navigationController pushViewController:[[TMIIconController alloc] initWithItem:_shown[ip.row] zebra:_allPackages] animated:YES];
    } else if (ip.section == SecActions) {
        if (ip.row == 0) [self backUpFrom:[t cellForRowAtIndexPath:ip]];
        else if (ip.row == 1) [self restore];
        else [self confirmReset];
    }
}

- (void)backUpFrom:(UIView *)source {
    NSURL *url = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"TweakMyIcons Backup.tmibackup"]];
    if (![TMIBackupData() writeToURL:url atomically:YES]) { TMIAlert(self, @"Backup failed."); return; }
    UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    share.popoverPresentationController.sourceView = source;
    [self presentViewController:share animated:YES completion:nil];
}

- (void)restore {
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeData] asCopy:YES];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSInteger n = TMIRestore([NSData dataWithContentsOfURL:urls.firstObject]);
    [self refreshList];
    TMIAlert(self, n < 0 ? @"Not a backup file." : [NSString stringWithFormat:@"Restored %ld.", (long)n]);
}

- (void)confirmReset {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Reset All?" message:@"Removes every custom icon." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Reset" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        TMIRemoveAll();
        [self refreshList];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

@end
