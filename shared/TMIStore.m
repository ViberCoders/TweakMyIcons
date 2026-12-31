#import "TMIStore.h"
#import <rootless.h>

@implementation TMIItem
@end

NSString *TMIRoot(NSString *path) { return ROOT_PATH_NS(path); }

static NSString *TMIDir(void) { return TMIRoot(@"/var/mobile/Library/TweakMyIcons"); }
static NSString *TMIIconDir(void) { return [TMIDir() stringByAppendingPathComponent:@"Icons"]; }
static NSFileManager *FM(void) { return NSFileManager.defaultManager; }

static void TMIEnsureDirs(void) {
    [FM() createDirectoryAtPath:TMIIconDir() withIntermediateDirectories:YES attributes:nil error:nil];
}

static NSString *TMIFlagsPath(void) { return [TMIDir() stringByAppendingPathComponent:@"settings.plist"]; }

BOOL TMIFlag(NSString *name) {
    NSNumber *n = [NSDictionary dictionaryWithContentsOfFile:TMIFlagsPath()][name];
    return n ? n.boolValue : YES;
}

void TMISetFlag(NSString *name, BOOL on) {
    TMIEnsureDirs();
    NSMutableDictionary *d = [NSMutableDictionary dictionaryWithContentsOfFile:TMIFlagsPath()] ?: [NSMutableDictionary new];
    d[name] = @(on);
    [d writeToFile:TMIFlagsPath() atomically:YES];
}

// Keys become file names, so refuse anything that could leave the folder.
static BOOL TMIValidKey(NSString *key) {
    return key.length && ![key containsString:@"/"] && ![key containsString:@"~"] && ![key hasPrefix:@"."];
}

// File names are "<key>~<stamp>@3x.png" or "<key>~hidden".
// A new name per change stops Zebra showing a cached old image.
static NSArray<NSString *> *TMIFiles(NSString *key) {
    NSString *prefix = [key stringByAppendingString:@"~"];
    NSMutableArray *out = [NSMutableArray new];
    for (NSString *f in [FM() contentsOfDirectoryAtPath:TMIIconDir() error:nil])
        if ([f hasPrefix:prefix]) [out addObject:f];
    return out;
}

NSString *TMIIconPath(NSString *key) {
    if (!TMIValidKey(key)) return nil;
    for (NSString *f in TMIFiles(key))
        if ([f hasSuffix:@".png"]) return [TMIIconDir() stringByAppendingPathComponent:f];
    return nil;
}

BOOL TMIIsHidden(NSString *key) {
    return TMIValidKey(key) && [TMIFiles(key) containsObject:[key stringByAppendingString:@"~hidden"]];
}

static void TMIDeleteExcept(NSString *key, NSString *keep) {
    for (NSString *f in TMIFiles(key))
        if (![f isEqualToString:keep])
            [FM() removeItemAtPath:[TMIIconDir() stringByAppendingPathComponent:f] error:nil];
}

static BOOL TMIWrite(NSData *data, NSString *key, NSString *file) {
    TMIEnsureDirs();
    if (![data writeToFile:[TMIIconDir() stringByAppendingPathComponent:file] atomically:YES]) return NO;
    TMIDeleteExcept(key, file);
    return YES;
}

static NSString *TMINewName(NSString *key) {
    return [NSString stringWithFormat:@"%@~%lld@3x.png", key, (long long)(NSDate.date.timeIntervalSince1970 * 1000)];
}

BOOL TMISetIcon(UIImage *image, NSString *key) {
    if (!TMIValidKey(key) || image.size.width <= 0 || image.size.height <= 0) return NO;
    CGFloat side = 180;
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat new];
    format.scale = 1;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:format];
    NSData *png = [r PNGDataWithActions:^(UIGraphicsImageRendererContext *c) {
        CGFloat k = MAX(side / image.size.width, side / image.size.height);
        CGSize s = CGSizeMake(image.size.width * k, image.size.height * k);
        [image drawInRect:CGRectMake((side - s.width) / 2, (side - s.height) / 2, s.width, s.height)];
    }];
    return TMIWrite(png, key, TMINewName(key));
}

BOOL TMIHide(NSString *key) {
    return TMIValidKey(key) && TMIWrite([NSData data], key, [key stringByAppendingString:@"~hidden"]);
}

void TMIRemove(NSString *key) {
    if (TMIValidKey(key)) TMIDeleteExcept(key, nil);
}

void TMIRemoveAll(void) {
    for (NSString *f in [FM() contentsOfDirectoryAtPath:TMIIconDir() error:nil])
        [FM() removeItemAtPath:[TMIIconDir() stringByAppendingPathComponent:f] error:nil];
}

#pragma mark - Tweaks and packages

// settings plist file name -> package ID, from dpkg's file lists
static NSDictionary *TMIOwners(void) {
    static NSDictionary *owners;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableDictionary *map = [NSMutableDictionary new];
        NSString *info = TMIRoot(@"/var/lib/dpkg/info");
        for (NSString *f in [FM() contentsOfDirectoryAtPath:info error:nil]) {
            if (![f hasSuffix:@".list"]) continue;
            NSString *pkg = [f stringByDeletingPathExtension];
            pkg = [pkg componentsSeparatedByString:@":"].firstObject;
            NSString *text = [NSString stringWithContentsOfFile:[info stringByAppendingPathComponent:f] encoding:NSUTF8StringEncoding error:nil];
            if (![text containsString:@"/PreferenceLoader/Preferences/"]) continue;
            for (NSString *line in [text componentsSeparatedByString:@"\n"])
                if ([line containsString:@"/PreferenceLoader/Preferences/"] && [line hasSuffix:@".plist"])
                    map[line.lastPathComponent] = pkg;
        }
        owners = map;
    });
    return owners;
}

// The sharpest version of an icon file: @3x, then @2x, then the file itself.
static NSString *TMILargest(NSString *path) {
    NSString *ext = path.pathExtension.length ? path.pathExtension : @"png";
    NSString *base = path.stringByDeletingPathExtension;
    if ([base hasSuffix:@"@2x"] || [base hasSuffix:@"@3x"]) base = [base substringToIndex:base.length - 3];
    for (NSString *suffix in @[@"@3x", @"@2x", @""]) {
        NSString *p = [NSString stringWithFormat:@"%@%@.%@", base, suffix, ext];
        if ([FM() fileExistsAtPath:p]) return p;
    }
    return nil;
}

static UIImage *TMIOriginalIcon(NSDictionary *entry, NSString *folder, NSString **largest) {
    NSString *icon = entry[@"icon"];
    if (![icon isKindOfClass:NSString.class] || !icon.length) return nil;
    NSMutableArray *paths = [NSMutableArray new];
    if (icon.absolutePath) {
        [paths addObject:icon];
        [paths addObject:TMIRoot(icon)];
    } else {
        NSString *bundle = entry[@"bundle"];
        if ([entry[@"bundlePath"] isKindOfClass:NSString.class])
            [paths addObject:[entry[@"bundlePath"] stringByAppendingPathComponent:icon]];
        if ([bundle isKindOfClass:NSString.class])
            [paths addObject:[[TMIRoot(@"/Library/PreferenceBundles") stringByAppendingPathComponent:[bundle stringByAppendingString:@".bundle"]] stringByAppendingPathComponent:icon]];
        [paths addObject:[folder stringByAppendingPathComponent:icon]];
    }
    for (NSString *p in paths) {
        UIImage *img = [UIImage imageWithContentsOfFile:p];   // also finds @2x / @3x
        if (img) { *largest = TMILargest(p); return img; }
    }
    return nil;
}

// Calls block(file name, entry, folder) for every settings entry.
static void TMIEachEntry(void (^block)(NSString *, NSDictionary *, NSString *)) {
    NSString *base = TMIRoot(@"/Library/PreferenceLoader/Preferences");
    for (NSString *rel in [FM() subpathsOfDirectoryAtPath:base error:nil]) {
        if (![rel.pathExtension isEqualToString:@"plist"]) continue;
        NSString *path = [base stringByAppendingPathComponent:rel];
        NSDictionary *entry = [NSDictionary dictionaryWithContentsOfFile:path][@"entry"];
        if ([entry isKindOfClass:NSDictionary.class])
            block(rel.lastPathComponent, entry, path.stringByDeletingLastPathComponent);
    }
}

static NSString *TMILabel(NSDictionary *entry, NSString *file) {
    NSString *label = entry[@"label"];
    return [label isKindOfClass:NSString.class] && label.length ? label : file.stringByDeletingPathExtension;
}

static NSString *TMIKey(NSString *file) {
    return TMIOwners()[file] ?: [@"entry." stringByAppendingString:file.stringByDeletingPathExtension];
}

static NSArray *TMISorted(NSArray *items) {
    return [items sortedArrayUsingComparator:^(TMIItem *a, TMIItem *b) {
        return [a.name localizedCaseInsensitiveCompare:b.name];
    }];
}

NSArray<TMIItem *> *TMITweaks(void) {
    NSMutableArray *out = [NSMutableArray new];
    TMIEachEntry(^(NSString *file, NSDictionary *entry, NSString *folder) {
        TMIItem *item = [TMIItem new];
        item.name = TMILabel(entry, file);
        item.key = TMIKey(file);
        NSString *largest = nil;
        item.original = TMIOriginalIcon(entry, folder, &largest);
        item.originalPath = largest;
        [out addObject:item];
    });
    return TMISorted(out);
}

NSString *TMIKeyForName(NSString *name) {
    static NSDictionary *names;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableDictionary *map = [NSMutableDictionary new];
        TMIEachEntry(^(NSString *file, NSDictionary *entry, NSString *folder) {
            map[TMILabel(entry, file)] = TMIKey(file);
        });
        names = map;
    });
    return name ? names[name] : nil;
}

NSArray<TMIItem *> *TMIPackages(void) {
    NSString *status = [NSString stringWithContentsOfFile:TMIRoot(@"/var/lib/dpkg/status") encoding:NSUTF8StringEncoding error:nil];
    NSSet *withSettings = [NSSet setWithArray:TMIOwners().allValues];
    NSMutableArray *out = [NSMutableArray new];
    for (NSString *block in [status componentsSeparatedByString:@"\n\n"]) {
        NSString *pkg = nil, *name = nil;
        BOOL installed = NO;
        for (NSString *line in [block componentsSeparatedByString:@"\n"]) {
            if ([line hasPrefix:@"Package: "]) pkg = [line substringFromIndex:9];
            else if ([line hasPrefix:@"Name: "]) name = [line substringFromIndex:6];
            else if ([line hasPrefix:@"Status: "]) installed = [line hasSuffix:@" installed"];
        }
        if (!pkg || !installed || [withSettings containsObject:pkg]) continue;
        if ([pkg hasPrefix:@"gsc."] || [pkg hasPrefix:@"cy+"]) continue;
        TMIItem *item = [TMIItem new];
        item.name = name ?: pkg;
        item.key = pkg;
        item.isPackage = YES;
        [out addObject:item];
    }
    return TMISorted(out);
}

#pragma mark - Zebra icons

// Adds "package -> Icon" from a dpkg-style file. The first one found wins.
static void TMIReadIcons(NSString *path, NSMutableDictionary *map) {
    @autoreleasepool {
        NSData *data = [NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:nil];
        if (!data) return;
        NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding]
                         ?: [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
        __block NSString *pkg = nil, *icon = nil;
        void (^flush)(void) = ^{
            if (pkg && icon && !map[pkg]) map[pkg] = icon;
            pkg = icon = nil;
        };
        [text enumerateLinesUsingBlock:^(NSString *line, BOOL *stop) {
            if (!line.length) flush();
            else if ([line hasPrefix:@"Package:"]) pkg = [[line substringFromIndex:8] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet].lowercaseString;
            else if ([line hasPrefix:@"Icon:"]) icon = [[line substringFromIndex:5] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        }];
        flush();
    }
}

static NSDictionary *TMIIconFields(void) {
    static NSDictionary *fields;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableDictionary *map = [NSMutableDictionary new];
        TMIReadIcons(TMIRoot(@"/var/lib/dpkg/status"), map);
        // Repo lists: Zebra's own, then apt's (used by Sileo).
        NSString *zebra = @"/var/mobile/Library/Application Support/xyz.willy.Zebra/lists";
        for (NSString *dir in @[zebra, TMIRoot(zebra), TMIRoot(@"/var/lib/apt/lists"), TMIRoot(@"/var/lib/apt/sileolists")])
            for (NSString *f in [FM() contentsOfDirectoryAtPath:dir error:nil])
                if ([f hasSuffix:@"Packages"]) TMIReadIcons([dir stringByAppendingPathComponent:f], map);
        fields = map;
    });
    return fields;
}

void TMIFindZebraIcons(NSArray<TMIItem *> *items) {
    NSDictionary *fields = TMIIconFields();
    dispatch_async(dispatch_get_main_queue(), ^{
        for (TMIItem *item in items) {
            NSString *value = fields[item.key.lowercaseString];
            NSURL *url = value ? [NSURL URLWithString:value] : nil;
            if ([@[@"file", @"http", @"https"] containsObject:url.scheme.lowercaseString ?: @""]) item.zebraURL = url;
        }
    });
}

UIImage *TMIZebraImage(TMIItem *item, void (^loaded)(void)) {
    static NSCache *cache;
    static NSMutableSet *asked;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; asked = [NSMutableSet new]; });
    NSURL *url = item.zebraURL;
    if (!url) return nil;
    UIImage *image = [cache objectForKey:url];
    if (image) return image;
    if (url.isFileURL) {
        image = [UIImage imageWithContentsOfFile:url.path] ?: [UIImage imageWithContentsOfFile:TMIRoot(url.path)];
        if (image) [cache setObject:image forKey:url];
        return image;
    }
    if ([asked containsObject:url]) return nil;     // loading, or failed
    [asked addObject:url];
    [[NSURLSession.sharedSession dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        UIImage *got = data ? [UIImage imageWithData:data] : nil;
        if (!got) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            [cache setObject:got forKey:url];
            if (loaded) loaded();
        });
    }] resume];
    return nil;
}

UIImage *TMIShownIcon(TMIItem *item, CGFloat side, BOOL zebra, void (^loaded)(void)) {
    UIImage *image = TMIDisplayIcon(item, side);
    if (image || !zebra || TMIIsHidden(item.key)) return image;
    return TMIRound(TMIZebraImage(item, loaded), side);
}

BOOL TMIHasStockIcon(TMIItem *item) {
    return item.original || (item.isPackage && item.zebraURL);
}

#pragma mark - Drawing

UIImage *TMIRound(UIImage *image, CGFloat side) {
    if (!image) return nil;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *c) {
        CGRect rect = CGRectMake(0, 0, side, side);
        [[UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:side * 0.225] addClip];
        [image drawInRect:rect];
    }];
}

// What the row shows now. nil = nothing to show.
UIImage *TMIDisplayIcon(TMIItem *item, CGFloat side) {
    if (TMIIsHidden(item.key)) return nil;
    NSString *path = TMIIconPath(item.key);
    UIImage *image = path ? [UIImage imageWithContentsOfFile:path] : item.original;
    return TMIRound(image, side);
}

UIView *TMITitleView(UIImage *icon, NSString *title) {
    UIImageView *iv = [[UIImageView alloc] initWithImage:TMIRound(icon, 29)];
    UILabel *label = [UILabel new];
    label.text = title;
    label.font = [UIFont boldSystemFontOfSize:17];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[iv, label]];
    stack.spacing = 7;
    stack.alignment = UIStackViewAlignmentCenter;
    [iv setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    CGSize size = [stack systemLayoutSizeFittingSize:UILayoutFittingCompressedSize];
    stack.frame = CGRectMake(0, 0, size.width, size.height);
    return stack;
}

#pragma mark - Backup

NSData *TMIBackupData(void) {
    NSMutableDictionary *icons = [NSMutableDictionary new];
    for (NSString *f in [FM() contentsOfDirectoryAtPath:TMIIconDir() error:nil]) {
        NSString *key = [f componentsSeparatedByString:@"~"].firstObject;
        NSData *data = [NSData dataWithContentsOfFile:[TMIIconDir() stringByAppendingPathComponent:f]];
        if (data && TMIValidKey(key)) icons[key] = data;      // empty data = hidden
    }
    return [NSPropertyListSerialization dataWithPropertyList:@{ @"TweakMyIcons": @1, @"icons": icons }
                                                      format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
}

NSInteger TMIRestore(NSData *data) {
    if (!data) return -1;
    NSDictionary *d = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:nil];
    if (![d isKindOfClass:NSDictionary.class] || !d[@"TweakMyIcons"] || ![d[@"icons"] isKindOfClass:NSDictionary.class]) return -1;
    NSInteger count = 0;
    for (NSString *key in d[@"icons"]) {
        NSData *icon = d[@"icons"][key];
        if (![key isKindOfClass:NSString.class] || ![icon isKindOfClass:NSData.class]) continue;
        if (!icon.length) count += TMIHide(key);
        else count += TMISetIcon([UIImage imageWithData:icon], key);
    }
    return count;
}
