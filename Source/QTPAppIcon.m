#import "QTPAppIcon.h"
#import "QTPText.h"

static NSString *const kDefaultIcon = @"AppIcon";

// Before a color's name in the icons of the wrench design.
static NSString *const kWrench = @"Wrench";

NSArray<NSArray<NSString *> *> *QTPAppIconGroups(void) {
	NSArray<NSString *> *gear = @[kDefaultIcon, @"Teal", @"Graphite", @"Green", @"Orange", @"Pink",
	                              @"Red", @"Gold", @"Sky", @"Coffee"];
	NSMutableArray<NSString *> *wrench = [NSMutableArray arrayWithObject:kWrench];
	for (NSString *color in gear) {
		if (![color isEqualToString:kDefaultIcon]) [wrench addObject:[kWrench stringByAppendingString:color]];
	}
	return @[gear, wrench, @[@"Classic"]];
}

NSString *QTPAppIconGroupTitle(NSInteger group) {
	return @[QTPText(@"Gear"), QTPText(@"Gear & Wrench"), QTPText(@"Classic")][group];
}

// The icon of the gear design with the same color.
static NSString *ColorOf(NSString *icon) {
	if (![icon hasPrefix:kWrench]) return icon;
	NSString *color = [icon substringFromIndex:kWrench.length];
	return color.length ? color : kDefaultIcon;
}

NSString *QTPCurrentAppIcon(void) {
	NSString *icon = UIApplication.sharedApplication.alternateIconName;
	// An icon from another version may be gone.
	for (NSArray<NSString *> *group in QTPAppIconGroups()) {
		if (icon && [group containsObject:icon]) return icon;
	}
	return kDefaultIcon;
}

NSString *QTPAppIconTitle(NSString *icon) {
	return @{
		kDefaultIcon: QTPText(@"Default"),
		@"Teal": QTPText(@"Teal"),
		@"Graphite": QTPText(@"Graphite"),
		@"Green": QTPText(@"Green"),
		@"Orange": QTPText(@"Orange"),
		@"Pink": QTPText(@"Pink"),
		@"Red": QTPText(@"Red"),
		@"Gold": QTPText(@"Gold"),
		@"Sky": QTPText(@"Sky"),
		@"Coffee": QTPText(@"Coffee"),
		@"Classic": QTPText(@"Classic"),
	}[ColorOf(icon)];
}

UIImage *QTPAppIconImage(NSString *icon) {
	return [UIImage imageNamed:[icon stringByAppendingString:@"60x60"]];
}

static UIColor *RGB(uint32_t value) {
	return [UIColor colorWithRed:(value >> 16 & 0xff) / 255.0 green:(value >> 8 & 0xff) / 255.0 blue:(value & 0xff) / 255.0 alpha:1];
}

UIColor *QTPAppIconColor(void) {
	// For light and dark mode, taken from the background of each icon.
	NSArray<NSNumber *> *values = @{
		kDefaultIcon: @[@0x6159F3, @0x857FFF],
		@"Teal": @[@0x1B94C9, @0x36BBDD],
		@"Graphite": @[@0x4B4D59, @0x9A9DAD],
		@"Green": @[@0x1F9A6E, @0x34C48F],
		@"Orange": @[@0xF76555, @0xFF8266],
		@"Pink": @[@0xC150CE, @0xDD78E8],
		@"Classic": @[@0x5666F9, @0x7F8CFF],
		@"Red": @[@0xD92D46, @0xFF6670],
		@"Gold": @[@0xD17F00, @0xFFB733],
		@"Sky": @[@0x2E8FE6, @0x62C4FF],
		@"Coffee": @[@0x8A5A3F, @0xC99A78],
	}[ColorOf(QTPCurrentAppIcon())];
	UIColor *light = RGB(values[0].unsignedIntValue), *dark = RGB(values[1].unsignedIntValue);
	return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
		return traits.userInterfaceStyle == UIUserInterfaceStyleDark ? dark : light;
	}];
}

void QTPSetAppIcon(NSString *icon, void (^completion)(NSError *error)) {
	NSString *name = [icon isEqualToString:kDefaultIcon] ? nil : icon;
	[UIApplication.sharedApplication setAlternateIconName:name completionHandler:^(NSError *error) {
		dispatch_async(dispatch_get_main_queue(), ^{ completion(error); });
	}];
}
