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

void QTPSetAppIcon(NSString *icon, void (^completion)(NSError *error)) {
	NSString *name = [icon isEqualToString:kDefaultIcon] ? nil : icon;
	[UIApplication.sharedApplication setAlternateIconName:name completionHandler:^(NSError *error) {
		dispatch_async(dispatch_get_main_queue(), ^{ completion(error); });
	}];
}
