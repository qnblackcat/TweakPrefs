// Entry discovery and icon lookup follow PLRootList.m in PreferenceLoader (LGPL v3).
#import "QTPEntry.h"
#import "QTPLibPrefs.h"
#import "QTPLog.h"
#import <roothide.h>

static NSString *PreferencesDirectory(void) {
	return jbroot(@"/Library/PreferenceLoader/Preferences");
}

static NSString *StringValue(id value) {
	return [value isKindOfClass:NSString.class] && [value length] ? value : nil;
}

static BOOL PassesFilter(id filter) {
	if (![filter isKindOfClass:NSDictionary.class]) return YES;
	// Without libprefs no page can be opened anyway, so the list just shows everything.
	if (![PSSpecifier respondsToSelector:@selector(environmentPassesPreferenceLoaderFilter:)]) return YES;
	return [PSSpecifier environmentPassesPreferenceLoaderFilter:filter];
}

static NSString *FindBundle(NSString *name, NSString *explicitPath) {
	NSString *fileName = [name stringByAppendingPathExtension:@"bundle"];
	NSMutableArray<NSString *> *candidates = [NSMutableArray array];
	if (explicitPath) {
		[candidates addObject:explicitPath];
		[candidates addObject:jbroot(explicitPath)];
	}
	[candidates addObject:[jbroot(@"/Library/PreferenceBundles") stringByAppendingPathComponent:fileName]];
	[candidates addObject:[@"/System/Library/PreferenceBundles" stringByAppendingPathComponent:fileName]];

	for (NSString *path in candidates) {
		if ([NSFileManager.defaultManager fileExistsAtPath:path]) return path;
	}
	return nil;
}

static UIImage *FindIcon(NSString *name, NSArray<NSString *> *directories) {
	for (NSString *directory in directories) {
		NSString *path = [directory stringByAppendingPathComponent:name];
		UIImage *image = [UIImage imageWithContentsOfFile:path];
		if (image) return image;
		// Entries usually leave the scale suffix out.
		NSString *extension = path.pathExtension.length ? path.pathExtension : @"png";
		for (NSString *suffix in @[@"@3x", @"@2x"]) {
			NSString *scaled = [[path.stringByDeletingPathExtension stringByAppendingString:suffix]
			                    stringByAppendingPathExtension:extension];
			image = [UIImage imageWithContentsOfFile:scaled];
			if (image) return image;
		}
	}
	return nil;
}

@implementation QTPEntry

- (instancetype)initWithProperties:(NSDictionary *)properties path:(NSString *)path identifier:(NSString *)identifier {
	if ((self = [super init])) {
		_identifier = [identifier copy];
		_properties = [properties copy];
		_plistName = [path.lastPathComponent.stringByDeletingPathExtension copy];
		_sourceDirectory = [path.stringByDeletingLastPathComponent copy];

		_bundleName = [StringValue(properties[@"bundle"]) copy];
		if (_bundleName) _bundlePath = [FindBundle(_bundleName, StringValue(properties[@"bundlePath"])) copy];

		NSString *title = StringValue(properties[@"label"]) ?: _plistName;
		// An entry in a directory of its own carries its translations beside the plist.
		if (![_sourceDirectory.lastPathComponent isEqualToString:@"Preferences"]) {
			NSBundle *strings = [NSBundle bundleWithPath:_sourceDirectory];
			if (strings) title = [strings localizedStringForKey:title value:title table:nil];
		}
		_title = [title copy];

		NSString *iconName = StringValue(properties[@"icon"]);
		if (iconName) {
			NSMutableArray<NSString *> *directories = [NSMutableArray array];
			if (_bundlePath) [directories addObject:_bundlePath];
			[directories addObject:_sourceDirectory];
			[directories addObject:PreferencesDirectory()];
			_icon = FindIcon(iconName, directories);
		}
	}
	return self;
}

+ (NSArray<QTPEntry *> *)installedEntries {
	NSString *directory = PreferencesDirectory();
	NSError *error = nil;
	NSArray<NSString *> *items = [NSFileManager.defaultManager subpathsOfDirectoryAtPath:directory error:&error];
	if (!items) QTPLog(@"[list] cannot read %@: %@", directory, error);

	NSMutableArray<QTPEntry *> *entries = [NSMutableArray array];
	for (NSString *item in items) {
		if (![item.pathExtension isEqualToString:@"plist"]) continue;
		NSString *path = [directory stringByAppendingPathComponent:item];
		NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:path];
		NSDictionary *properties = plist[@"entry"];
		if (![properties isKindOfClass:NSDictionary.class]) continue;
		if (!PassesFilter(plist[@"filter"] ?: plist[@"pl_filter"])) continue;
		if (!PassesFilter(properties[@"pl_filter"])) continue;
		[entries addObject:[[QTPEntry alloc] initWithProperties:properties
		                                                   path:path
		                                             identifier:item.stringByDeletingPathExtension]];
	}
	[entries sortUsingComparator:^NSComparisonResult(QTPEntry *a, QTPEntry *b) {
		return [a.title localizedCaseInsensitiveCompare:b.title];
	}];
	return entries;
}

- (UIListContentConfiguration *)listContent {
	static const CGFloat kIconSize = 29;
	UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
	content.text = self.title;
	content.image = self.icon ?: [UIImage systemImageNamed:@"puzzlepiece.extension.fill"];
	content.imageProperties.maximumSize = CGSizeMake(kIconSize, kIconSize);
	content.imageProperties.reservedLayoutSize = CGSizeMake(kIconSize, kIconSize);
	content.imageProperties.cornerRadius = self.icon ? 6.5 : 0;
	return content;
}

@end
