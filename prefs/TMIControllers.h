#import <UIKit/UIKit.h>
#import <Preferences/PSViewController.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "TMIStore.h"

@interface TMIRootController : PSViewController <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate, UIDocumentPickerDelegate>
@end

@interface TMIIconController : UITableViewController
- (instancetype)initWithItem:(TMIItem *)item zebra:(BOOL)zebra;
@end

@interface TMIMakerController : UITableViewController
- (instancetype)initWithItem:(TMIItem *)item;
@end

@interface TMICopyController : UITableViewController
- (instancetype)initWithItem:(TMIItem *)item;
@end

void TMIAlert(UIViewController *from, NSString *message);
UIImage *TMIPlaceholder(void);
