// Hooks inside this app only. PreferenceLoader applies the first one in Settings, but its tweak is
// not injected here.
#import <Preferences/Preferences.h>
#import "QTPLog.h"
#import "QTPSliderCell.h"

// Plain runtime swizzling: the app does not link Substrate.
%config(generator=internal);

%hook PSListController

- (NSMutableArray *)loadSpecifiersFromPlistName:(NSString *)name target:(PSListController *)target bundle:(NSBundle *)bundle {
	NSMutableArray *specifiers = %orig;
	// A switch whose default is a string such as "1" shows a stray number on iOS 27.
	for (PSSpecifier *specifier in specifiers) {
		if (specifier.cellType != PSSwitchCell) continue;
		id value = [specifier propertyForKey:PSDefaultValueKey];
		if ([value isKindOfClass:[NSString class]]) {
			[specifier setProperty:@([value boolValue]) forKey:PSDefaultValueKey];
		}
	}
	QTPRestoreSliderCells(specifiers, bundle);
	return specifiers;
}

%end

%hook PSViewController

// Records whether a changed setting can be read back. The value itself is left out of the log,
// because it can be something the user typed.
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
	%orig;
	NSString *domain = [specifier propertyForKey:PSDefaultsKey];
	NSString *key = [specifier propertyForKey:PSKeyNameKey];
	if (![domain isKindOfClass:[NSString class]] || ![key isKindOfClass:[NSString class]]) return;

	id stored = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)domain));
	BOOL matches = stored == value || [stored isEqual:value];
	QTPLog(@"[save] %@ / %@: %@", domain, key, matches ? @"reads back" : @"DOES NOT read back");
}

%end
