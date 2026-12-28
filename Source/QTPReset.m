#import "QTPReset.h"
#import "QTPEntry.h"
#import "QTPLog.h"
#import "QTPPackage.h"
#import "QTPPaneBuilder.h"
#import "QTPText.h"
#import <roothide.h>

// Every string under `key`, at any depth.
static void Collect(id object, NSString *key, NSMutableSet<NSString *> *found) {
	if ([object isKindOfClass:NSDictionary.class]) {
		id value = object[key];
		if ([value isKindOfClass:NSString.class] && [value length]) [found addObject:value];
		for (id child in [object allValues]) Collect(child, key, found);
	} else if ([object isKindOfClass:NSArray.class]) {
		for (id child in object) Collect(child, key, found);
	}
}

static NSSet<NSString *> *ValuesInPlists(QTPEntry *entry, NSString *key) {
	NSMutableSet<NSString *> *found = [NSMutableSet set];
	Collect(entry.properties, key, found);
	// A page of the system says nothing about the tweak.
	if (!entry.bundlePath || [entry.bundlePath hasPrefix:@"/System/"]) return found;
	for (NSString *item in [NSFileManager.defaultManager subpathsOfDirectoryAtPath:entry.bundlePath error:nil]) {
		if (![item.pathExtension isEqualToString:@"plist"]) continue;
		Collect([NSDictionary dictionaryWithContentsOfFile:[entry.bundlePath stringByAppendingPathComponent:item]], key, found);
	}
	return found;
}

BOOL QTPMayChangeDomain(NSString *domain) {
	if (![domain isKindOfClass:NSString.class] || !domain.length) return NO;
	if ([domain containsString:@"/"] || [domain hasPrefix:@"."]) return NO;
	NSString *name = domain.lowercaseString;
	if ([name hasPrefix:@"com.apple."] || [name isEqualToString:@"nsglobaldomain"]) return NO;
	return ![domain isEqualToString:NSBundle.mainBundle.bundleIdentifier];
}

static NSArray *SavedKeys(NSString *domain) {
	return CFBridgingRelease(CFPreferencesCopyKeyList((__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
}

NSString *QTPSystemFile(NSString *domain) {
	return [NSString stringWithFormat:@"/var/mobile/Library/Preferences/%@.plist", domain];
}

NSString *QTPOwnFile(NSString *domain) {
	return jbroot(QTPSystemFile(domain));
}

static BOOL HasOwnFile(NSString *domain) {
	return [NSDictionary dictionaryWithContentsOfFile:QTPOwnFile(domain)].count > 0;
}

// Empty when no package has the entry. Kept, since looking it up reads through dpkg's lists.
static NSString *PackageIdentifier(QTPEntry *entry) {
	static NSCache<NSString *, NSString *> *known;
	static dispatch_once_t once;
	dispatch_once(&once, ^{ known = [[NSCache alloc] init]; });
	NSString *identifier = [known objectForKey:entry.identifier];
	if (!identifier) {
		identifier = [QTPPackage packageOfEntry:entry.identifier].identifier ?: @"";
		[known setObject:identifier forKey:entry.identifier];
	}
	return identifier;
}

NSArray<NSString *> *QTPNamedDomains(QTPEntry *entry) {
	NSMutableArray<NSString *> *domains = [NSMutableArray array];
	NSSet<NSString *> *named = ValuesInPlists(entry, @"defaults");
	if (!named.count) named = [NSSet setWithObject:PackageIdentifier(entry)];
	for (NSString *domain in named) {
		if (QTPMayChangeDomain(domain)) [domains addObject:domain];
	}
	return [domains sortedArrayUsingSelector:@selector(compare:)];
}

// Whether the code of the entry's page has the name of the file of its package's domain.
static BOOL CodeNamesPackageFile(QTPEntry *entry) {
	NSString *path = entry.bundlePath ? [NSBundle bundleWithPath:entry.bundlePath].executablePath : nil;
	NSData *code = path ? [NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:nil] : nil;
	NSData *name = [[PackageIdentifier(entry) stringByAppendingString:@".plist"] dataUsingEncoding:NSUTF8StringEncoding];
	return code && [code rangeOfData:name options:0 range:NSMakeRange(0, code.length)].location != NSNotFound;
}

NSString *QTPWhyNoSettings(QTPEntry *entry) {
	// A domain that is only a guess says nothing by being empty.
	BOOL known = ValuesInPlists(entry, @"defaults").count || CodeNamesPackageFile(entry);
	if (known && QTPNamedDomains(entry).count) return QTPText(@"This tweak has not saved any settings yet. Change something on its page first.");
	for (NSString *domain in ValuesInPlists(entry, @"defaults")) {
		if (![domain.lowercaseString hasPrefix:@"com.apple."]) continue;
		return [NSString stringWithFormat:QTPText(@"This tweak keeps its settings together with those of iOS, in %@. TweakPrefs leaves that file alone so that no iOS settings are lost."), domain];
	}
	return QTPText(@"TweakPrefs cannot find where this tweak keeps its settings.");
}

NSArray<NSString *> *QTPSavedDomains(QTPEntry *entry) {
	NSMutableArray<NSString *> *domains = [NSMutableArray array];
	for (NSString *domain in QTPNamedDomains(entry)) {
		if (SavedKeys(domain).count || HasOwnFile(domain)) [domains addObject:domain];
	}
	return domains;
}

NSArray<NSString *> *QTPSavedFiles(NSArray<NSString *> *domains) {
	NSMutableArray<NSString *> *files = [NSMutableArray array];
	for (NSString *domain in domains) {
		NSString *systemFile = QTPSystemFile(domain);
		if ([NSFileManager.defaultManager fileExistsAtPath:systemFile]) [files addObject:systemFile];
		if (HasOwnFile(domain)) [files addObject:QTPOwnFile(domain)];
	}
	return files;
}

BOOL QTPResetEntry(QTPEntry *entry, NSArray<NSString *> *domains) {
	BOOL done = YES;
	for (NSString *domain in domains) {
		CFStringRef name = (__bridge CFStringRef)domain;
		NSArray *keys = SavedKeys(domain);
		if (keys.count) {
			CFPreferencesSetMultiple(NULL, (__bridge CFArrayRef)keys, name, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
			CFPreferencesSynchronize(name, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
		}
		NSError *error = nil;
		BOOL ownFile = HasOwnFile(domain);
		if (ownFile) [NSFileManager.defaultManager removeItemAtPath:QTPOwnFile(domain) error:&error];

		NSUInteger left = SavedKeys(domain).count;
		QTPLog(@"[reset] %@: %lu keys, %lu left; own file %@", domain, (unsigned long)keys.count, (unsigned long)left,
		       !ownFile ? @"none" : error ? error.description : @"removed");
		if (left || HasOwnFile(domain)) done = NO;
	}
	QTPSettingsChanged(entry);
	return done;
}

void QTPSettingsChanged(QTPEntry *entry) {
	// The page still shows the old values.
	QTPForgetPane(entry);
	for (NSString *notification in ValuesInPlists(entry, @"PostNotification")) {
		CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge CFStringRef)notification, NULL, NULL, YES);
	}
}
