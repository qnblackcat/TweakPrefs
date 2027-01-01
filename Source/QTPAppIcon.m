#import "QTPAppIcon.h"
#import "QTPText.h"

static NSString *const kDefaultIcon = @"AppIcon";

NSArray<NSString *> *QTPAppIcons(void) {
	return @[kDefaultIcon, @"Teal", @"Navy", @"Graphite", @"Green", @"Orange", @"Pink", @"Classic"];
}

NSString *QTPCurrentAppIcon(void) {
	NSString *icon = UIApplication.sharedApplication.alternateIconName;
	// An icon from another version may be gone.
	return icon && [QTPAppIcons() containsObject:icon] ? icon : kDefaultIcon;
}

NSString *QTPAppIconTitle(NSString *icon) {
	return @{
		kDefaultIcon: QTPText(@"Default"),
		@"Teal": QTPText(@"Teal"),
		@"Navy": QTPText(@"Navy"),
		@"Graphite": QTPText(@"Graphite"),
		@"Green": QTPText(@"Green"),
		@"Orange": QTPText(@"Orange"),
		@"Pink": QTPText(@"Pink"),
		@"Classic": QTPText(@"Classic"),
	}[icon];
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
		@"Navy": @[@0x2C4689, @0x7391E6],
		@"Graphite": @[@0x4B4D59, @0x9A9DAD],
		@"Green": @[@0x1F9A6E, @0x34C48F],
		@"Orange": @[@0xF76555, @0xFF8266],
		@"Pink": @[@0xC150CE, @0xDD78E8],
		@"Classic": @[@0x5666F9, @0x7F8CFF],
	}[QTPCurrentAppIcon()];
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
