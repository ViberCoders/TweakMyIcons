#import <UIKit/UIKit.h>

#define TMI_VERSION @"1.0.1"

// One tweak (a PreferenceLoader entry) or one installed package.
@interface TMIItem : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *key;          // package ID, or "entry.<file>"
@property (nonatomic, strong) UIImage *original;    // nil = no icon of its own
@property (nonatomic, copy) NSString *originalPath; // largest file of that icon
@property (nonatomic) BOOL isPackage;               // no settings page
@property (nonatomic, strong) NSURL *zebraURL;      // the icon Zebra shows
@end

NSString *TMIRoot(NSString *path);                  // adds the rootless prefix
BOOL TMIFlag(NSString *name);                       // settings, default YES
void TMISetFlag(NSString *name, BOOL on);

NSString *TMIIconPath(NSString *key);               // custom icon file, or nil
BOOL TMIIsHidden(NSString *key);
BOOL TMISetIcon(UIImage *image, NSString *key);     // crops to a square
BOOL TMIHide(NSString *key);
void TMIRemove(NSString *key);
void TMIRemoveAll(void);

NSArray<TMIItem *> *TMITweaks(void);
NSArray<TMIItem *> *TMIPackages(void);              // installed, without a settings page
NSString *TMIKeyForName(NSString *name);            // settings row label -> key

UIImage *TMIRound(UIImage *image, CGFloat side);
UIImage *TMIDisplayIcon(TMIItem *item, CGFloat side);
UIView *TMITitleView(UIImage *icon, NSString *title);

// Zebra's icons. Find the addresses off the main thread, then load on it.
void TMIFindZebraIcons(NSArray<TMIItem *> *items);
UIImage *TMIZebraImage(TMIItem *item, void (^loaded)(void));  // nil until loaded
UIImage *TMIShownIcon(TMIItem *item, CGFloat side, BOOL zebra, void (^loaded)(void));
BOOL TMIHasStockIcon(TMIItem *item);

NSData *TMIBackupData(void);
NSInteger TMIRestore(NSData *data);                 // -1 = not a backup
