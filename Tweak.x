#import "TMIStore.h"
#import <objc/runtime.h>

@interface PSSpecifier : NSObject
@property (nonatomic, retain) NSString *name;
- (id)propertyForKey:(NSString *)key;
- (void)setProperty:(id)value forKey:(NSString *)key;
@end

@interface PSTableCell : UITableViewCell
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier;
@end

@interface PSViewController : UIViewController
- (PSSpecifier *)specifier;
@end

@interface ZBPackage : NSObject
- (NSString *)identifier;
@end

@interface ZBProxyPackage : NSObject
- (NSString *)identifier;
@end

// The package key if this settings row belongs to a tweak, else nil.
static NSString *TMIKeyForSpecifier(PSSpecifier *spec) {
    NSString *key = TMIKeyForName(spec.name);
    if (!key) return nil;
    if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.creaturecoding.tweaksettings"]) return key;
    if ([spec propertyForKey:@"pl_bundle"]) return key;
    // Don't touch Apple rows or app rows that share a tweak's name.
    for (NSString *prop in @[@"lazy-bundle", @"bundle"]) {
        NSString *path = [spec propertyForKey:prop];
        if ([path isKindOfClass:NSString.class] && [path containsString:@"PreferenceBundles"] && ![path hasPrefix:@"/System/"])
            return key;
    }
    return nil;
}

%group Prefs

%hook PSTableCell
- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
    %orig;
    if (![specifier isKindOfClass:%c(PSSpecifier)] || !TMIFlag(@"enabled")) return;
    NSString *key = TMIKeyForSpecifier(specifier);
    if (!key) return;
    UIImage *icon = nil;
    NSString *path = TMIIconPath(key);
    if (path) {
        icon = TMIRound([UIImage imageWithContentsOfFile:path], 29);
    } else if (TMIIsHidden(key)) {
        UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(29, 29)];
        icon = [r imageWithActions:^(UIGraphicsImageRendererContext *c) {}];
    }
    if (!icon) return;
    [specifier setProperty:icon forKey:@"iconImage"];
    self.imageView.image = icon;
    [self setNeedsLayout];
}
%end

%hook PSViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (!TMIFlag(@"enabled") || !TMIFlag(@"headers")) return;
    if (self.navigationItem.titleView) return;      // keep the tweak's own header
    PSSpecifier *spec = [self specifier];
    NSString *key = spec ? TMIKeyForSpecifier(spec) : nil;
    NSString *path = key ? TMIIconPath(key) : nil;
    UIImage *icon = path ? [UIImage imageWithContentsOfFile:path] : nil;
    if (icon) self.navigationItem.titleView = TMITitleView(icon, self.navigationItem.title ?: spec.name);
}
%end

%end

// Zebra draws these itself, so only the icon address needs replacing.
%group Zebra

%hook ZBPackage
- (NSString *)iconPath {
    NSString *path = TMIFlag(@"enabled") ? TMIIconPath([self identifier]) : nil;
    return path ? [NSURL fileURLWithPath:path].absoluteString : %orig;
}
%end

%hook ZBProxyPackage
- (NSURL *)iconURL {
    NSString *path = TMIFlag(@"enabled") ? TMIIconPath([self identifier]) : nil;
    return path ? [NSURL fileURLWithPath:path] : %orig;
}
%end

%end

%ctor {
    if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"xyz.willy.Zebra"]) {
        %init(Zebra);
    } else if (objc_getClass("PSTableCell")) {
        %init(Prefs);
    }
}
