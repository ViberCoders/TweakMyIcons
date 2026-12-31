#import "TMIControllers.h"

#define RGB(v) [UIColor colorWithRed:((v >> 16) & 255) / 255.0 green:((v >> 8) & 255) / 255.0 blue:(v & 255) / 255.0 alpha:1]

// {name, value}, shown A to Z.
static NSArray<NSArray<NSString *> *> *TMISort(NSArray *list) {
    return [list sortedArrayUsingComparator:^(NSArray *a, NSArray *b) {
        return [a[0] localizedCaseInsensitiveCompare:b[0]];
    }];
}

static NSArray<NSArray<NSString *> *> *TMISymbols(void) {
    return TMISort(@[
        @[@"Airplane", @"airplane"], @[@"Antenna", @"antenna.radiowaves.left.and.right"], @[@"Apps", @"apps.iphone"],
        @[@"Battery", @"battery.100"], @[@"Bell", @"bell.fill"], @[@"Bolt", @"bolt.fill"], @[@"Calendar", @"calendar"],
        @[@"Camera", @"camera.fill"], @[@"Clock", @"clock.fill"], @[@"Cloud", @"cloud.fill"], @[@"Envelope", @"envelope.fill"],
        @[@"Eye", @"eye.fill"], @[@"Flame", @"flame.fill"], @[@"Game Controller", @"gamecontroller.fill"],
        @[@"Gear", @"gearshape.fill"], @[@"Grid", @"square.grid.2x2.fill"], @[@"Hammer", @"hammer.fill"],
        @[@"Heart", @"heart.fill"], @[@"Key", @"key.fill"], @[@"Keyboard", @"keyboard"], @[@"Leaf", @"leaf.fill"],
        @[@"Location", @"location.fill"], @[@"Lock", @"lock.fill"], @[@"Magnifying Glass", @"magnifyingglass"],
        @[@"Message", @"message.fill"], @[@"Moon", @"moon.fill"], @[@"Music Note", @"music.note"],
        @[@"Paintbrush", @"paintbrush.fill"], @[@"Phone", @"phone.fill"], @[@"Photo", @"photo.fill"],
        @[@"Scissors", @"scissors"], @[@"Sliders", @"slider.horizontal.3"], @[@"Sparkles", @"sparkles"],
        @[@"Speaker", @"speaker.wave.2.fill"], @[@"Star", @"star.fill"], @[@"Sun", @"sun.max.fill"],
        @[@"Tap", @"hand.tap.fill"], @[@"Wand", @"wand.and.stars"], @[@"Wi-Fi", @"wifi"], @[@"Wrench", @"wrench.fill"]]);
}

static NSArray<NSArray<NSString *> *> *TMIEmoji(void) {
    return TMISort(@[
        @[@"Airplane", @"✈️"], @[@"Alien", @"👽"], @[@"Art", @"🎨"], @[@"Battery", @"🔋"], @[@"Bell", @"🔔"],
        @[@"Bolt", @"⚡️"], @[@"Calendar", @"📅"], @[@"Camera", @"📷"], @[@"Cat", @"🐱"], @[@"Clock", @"⏰"],
        @[@"Cloud", @"☁️"], @[@"Dog", @"🐶"], @[@"Envelope", @"✉️"], @[@"Eyes", @"👀"], @[@"Fire", @"🔥"],
        @[@"Game", @"🎮"], @[@"Gear", @"⚙️"], @[@"Ghost", @"👻"], @[@"Hammer", @"🔨"], @[@"Heart", @"❤️"],
        @[@"Key", @"🔑"], @[@"Keyboard", @"⌨️"], @[@"Lightbulb", @"💡"], @[@"Lock", @"🔒"], @[@"Magic Wand", @"🪄"],
        @[@"Magnifying Glass", @"🔍"], @[@"Mango", @"🥭"], @[@"Message", @"💬"], @[@"Moon", @"🌙"], @[@"Music", @"🎵"],
        @[@"Package", @"📦"], @[@"Phone", @"📱"], @[@"Rocket", @"🚀"], @[@"Scissors", @"✂️"], @[@"Sparkles", @"✨"],
        @[@"Speaker", @"🔊"], @[@"Star", @"⭐️"], @[@"Sun", @"☀️"], @[@"Wrench", @"🔧"]]);
}

// A text field that opens on the emoji keyboard.
@interface TMIEmojiField : UITextField
@end
@implementation TMIEmojiField
- (NSString *)textInputContextIdentifier { return @""; }
- (UITextInputMode *)textInputMode {
    for (UITextInputMode *mode in UITextInputMode.activeInputModes)
        if ([mode.primaryLanguage isEqualToString:@"emoji"]) return mode;
    return [super textInputMode];
}
@end

// A nil foreground means "draw an emoji".
static UIImage *TMIMake(NSString *value, UIColor *background, BOOL gradient, UIColor *foreground) {
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat new];
    format.scale = 1;
    format.opaque = YES;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(180, 180) format:format];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *c) {
        if (gradient) {
            CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
            NSArray *colors = @[(id)RGB(0xa66ef8).CGColor, (id)RGB(0x622dca).CGColor];
            CGGradientRef g = CGGradientCreateWithColors(space, (__bridge CFArrayRef)colors, NULL);
            CGContextDrawLinearGradient(c.CGContext, g, CGPointZero, CGPointMake(0, 180), 0);
            CGGradientRelease(g);
            CGColorSpaceRelease(space);
        } else {
            [background setFill];
            UIRectFill(CGRectMake(0, 0, 180, 180));
        }
        if (!foreground) {
            NSDictionary *attrs = @{ NSFontAttributeName: [UIFont systemFontOfSize:112] };
            CGSize size = [value sizeWithAttributes:attrs];
            [value drawAtPoint:CGPointMake((180 - size.width) / 2, (180 - size.height) / 2) withAttributes:attrs];
            return;
        }
        UIImage *s = [UIImage systemImageNamed:value withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:96 weight:UIImageSymbolWeightSemibold]];
        s = [s imageWithTintColor:foreground renderingMode:UIImageRenderingModeAlwaysOriginal];
        if (!s) return;
        CGFloat k = MIN(1, 120 / MAX(s.size.width, s.size.height));
        CGSize size = CGSizeMake(s.size.width * k, s.size.height * k);
        [s drawInRect:CGRectMake((180 - size.width) / 2, (180 - size.height) / 2, size.width, size.height)];
    }];
}

enum { MakerType, MakerBackground, MakerColor, MakerTyped, MakerList };

@interface TMIMakerController () <UIColorPickerViewControllerDelegate, UITextFieldDelegate>
@end

@implementation TMIMakerController {
    TMIItem *_item;
    UISegmentedControl *_type, *_bg, *_fg;
    UIColor *_customBg, *_customFg;     // nil = use the segment
    BOOL _pickingBg;
    NSString *_symbol, *_emoji;
    TMIEmojiField *_field;
    UIImageView *_preview;
}

- (instancetype)initWithItem:(TMIItem *)item {
    if ((self = [super initWithStyle:UITableViewStyleGrouped])) {
        _item = item;
        self.title = @"Icon Maker";
    }
    return self;
}

- (UISegmentedControl *)segments:(NSArray *)items selected:(NSInteger)selected {
    UISegmentedControl *s = [[UISegmentedControl alloc] initWithItems:items];
    s.selectedSegmentIndex = selected;
    [s addTarget:self action:@selector(segmentChanged:) forControlEvents:UIControlEventValueChanged];
    return s;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    _type = [self segments:@[@"Symbol", @"Emoji"] selected:0];
    _bg = [self segments:@[@"Purple", @"White", @"Blue"] selected:0];
    _fg = [self segments:@[@"Purple", @"White", @"Blue"] selected:1];
    _symbol = TMISymbols().firstObject[1];
    _emoji = TMIEmoji().firstObject[1];
    _field = [TMIEmojiField new];
    _field.placeholder = @"Type Any Emoji";
    _field.delegate = self;
    _preview = [UIImageView new];
    _preview.contentMode = UIViewContentModeCenter;
    _preview.frame = CGRectMake(0, 0, 0, 130);
    self.tableView.tableHeaderView = _preview;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSave target:self action:@selector(save)];
    [self updatePreview];
}

- (BOOL)isEmoji { return _type.selectedSegmentIndex == 1; }

- (NSArray<NSNumber *> *)sections {
    return [self isEmoji] ? @[@(MakerType), @(MakerBackground), @(MakerTyped), @(MakerList)]
                          : @[@(MakerType), @(MakerBackground), @(MakerColor), @(MakerList)];
}

- (NSArray *)list { return [self isEmoji] ? TMIEmoji() : TMISymbols(); }

- (UIColor *)presetColor:(NSInteger)index { return @[RGB(0x8a4be4), RGB(0xffffff), RGB(0x72c6ff)][MAX(index, 0)]; }

- (UIImage *)image {
    UIColor *bg = _customBg ?: [self presetColor:_bg.selectedSegmentIndex];
    UIColor *fg = [self isEmoji] ? nil : _customFg ?: [self presetColor:_fg.selectedSegmentIndex];
    BOOL gradient = !_customBg && _bg.selectedSegmentIndex == 0;
    return TMIMake([self isEmoji] ? _emoji : _symbol, bg, gradient, fg);
}

- (void)updatePreview { _preview.image = TMIRound([self image], 100); }

- (void)segmentChanged:(UISegmentedControl *)s {
    if (s == _bg) _customBg = nil;
    if (s == _fg) _customFg = nil;
    [self.view endEditing:YES];
    [self.tableView reloadData];
    [self updatePreview];
}

- (void)save {
    if (!TMISetIcon([self image], _item.key)) {
        TMIAlert(self, @"Couldn't save.");
        return;
    }
    [self.navigationController popViewControllerAnimated:YES];
}

- (BOOL)textField:(UITextField *)field shouldChangeCharactersInRange:(NSRange)range replacementString:(NSString *)text {
    if (!text.length) return YES;
    NSString *last = [text substringWithRange:[text rangeOfComposedCharacterSequenceAtIndex:text.length - 1]];
    if (last.length > 1 || [last characterAtIndex:0] > 0x238C) {
        _emoji = last;
        field.text = last;
        [self updatePreview];
        [field resignFirstResponder];
        dispatch_async(dispatch_get_main_queue(), ^{ [self.tableView reloadData]; });
    }
    return NO;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return [self sections].count; }

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    NSInteger kind = [self sections][s].integerValue;
    if (kind == MakerList) return [self list].count;
    return kind == MakerBackground || kind == MakerColor ? 2 : 1;
}

- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    NSInteger kind = [self sections][s].integerValue;
    if (kind == MakerBackground) return @"Background";
    if (kind == MakerColor) return @"Symbol Color";
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    NSInteger kind = [self sections][ip.section].integerValue;
    if (kind == MakerList) {
        NSArray *entry = [self list][ip.row];
        if ([self isEmoji]) {
            cell.textLabel.text = [NSString stringWithFormat:@"%@   %@", entry[1], entry[0]];
        } else {
            cell.imageView.image = [UIImage systemImageNamed:entry[1]];
            cell.textLabel.text = entry[0];
        }
        if ([entry[1] isEqualToString:[self isEmoji] ? _emoji : _symbol]) cell.accessoryType = UITableViewCellAccessoryCheckmark;
    } else if (kind == MakerTyped) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        _field.frame = CGRectInset(cell.contentView.bounds, 16, 0);
        _field.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [cell.contentView addSubview:_field];
    } else if (ip.row == 1) {
        UIColor *custom = kind == MakerBackground ? _customBg : _customFg;
        cell.textLabel.text = @"Custom Color";
        if (custom) {
            UIView *swatch = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 29, 29)];
            swatch.backgroundColor = custom;
            swatch.layer.cornerRadius = 14.5;
            swatch.layer.borderWidth = 1;
            swatch.layer.borderColor = UIColor.separatorColor.CGColor;
            cell.accessoryView = swatch;
        } else {
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    } else {
        UISegmentedControl *s = kind == MakerType ? _type : kind == MakerBackground ? _bg : _fg;
        UIColor *custom = kind == MakerBackground ? _customBg : kind == MakerColor ? _customFg : nil;
        if (custom) s.selectedSegmentIndex = UISegmentedControlNoSegment;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        s.frame = CGRectInset(cell.contentView.bounds, 12, 6);
        s.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [cell.contentView addSubview:s];
    }
    return cell;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    NSInteger kind = [self sections][ip.section].integerValue;
    if (kind == MakerList) {
        NSString *value = [self list][ip.row][1];
        if ([self isEmoji]) _emoji = value;
        else _symbol = value;
        _field.text = nil;
        [t reloadData];
        [self updatePreview];
        [t setContentOffset:CGPointMake(0, -t.adjustedContentInset.top) animated:YES];
    } else if ((kind == MakerBackground || kind == MakerColor) && ip.row == 1) {
        _pickingBg = kind == MakerBackground;
        UIColorPickerViewController *picker = [UIColorPickerViewController new];
        picker.supportsAlpha = NO;
        picker.selectedColor = (_pickingBg ? _customBg : _customFg)
            ?: [self presetColor:(_pickingBg ? _bg : _fg).selectedSegmentIndex];
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    }
}

- (void)colorPickerViewControllerDidSelectColor:(UIColorPickerViewController *)picker {
    if (_pickingBg) _customBg = picker.selectedColor;
    else _customFg = picker.selectedColor;
    [self.tableView reloadData];
    [self updatePreview];
}

@end

@implementation TMICopyController {
    TMIItem *_item;
    NSArray<TMIItem *> *_sources;
}

- (instancetype)initWithItem:(TMIItem *)item {
    if ((self = [super initWithStyle:UITableViewStyleGrouped])) {
        _item = item;
        self.title = @"Copy From";
        NSMutableArray *list = [NSMutableArray new];
        for (TMIItem *t in TMITweaks())
            if (![t.key isEqualToString:item.key] && TMIDisplayIcon(t, 29)) [list addObject:t];
        _sources = list;
    }
    return self;
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _sources.count; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.textLabel.text = _sources[ip.row].name;
    cell.imageView.image = TMIDisplayIcon(_sources[ip.row], 29);
    return cell;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    TMIItem *source = _sources[ip.row];
    NSString *path = TMIIconPath(source.key);
    UIImage *image = path ? [UIImage imageWithContentsOfFile:path] : source.original;
    if (!image || !TMISetIcon(image, _item.key)) {
        TMIAlert(self, @"Couldn't save.");
        return;
    }
    [self.navigationController popViewControllerAnimated:YES];
}

@end
