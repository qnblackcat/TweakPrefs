#import "QTPBackup.h"
#import "QTPEntry.h"
#import "QTPLog.h"
#import "QTPPackage.h"
#import "QTPReset.h"
#import "QTPText.h"
#import <UIKit/UIKit.h>
#import <roothide.h>

// A backup is a property list:
//   Format, Date, System, Environment, Automatic
//   Tweaks: an array of { Identifier, Title, Domains: { <domain>: <settings> } }
// where <settings> has, each only if there was something:
//   Values: what the system's preferences have
//   File: the file in the jailbreak's own directory, which some tweaks write themselves
//   SystemFile: on rootless, a file outside that directory that a tweak writes itself
// They are told apart by how they are written and not by where they are, since the place depends on the
// jailbreak: rootless ones make the system keep the preferences of tweaks in the jailbreak's directory,
// so Values and File are the same there, while roothide leaves them outside.
static const NSInteger kFormat = 1;

#ifdef THEOS_PACKAGE_SCHEME_ROOTHIDE
static NSString *const kEnvironment = @"roothide";
#else
static NSString *const kEnvironment = @"rootless";
#endif

static NSString *const kAutomaticName = @"Before Restore.plist";

typedef NSDictionary<NSString *, NSDictionary *> Settings;

static NSError *MakeError(NSString *message) {
	return [NSError errorWithDomain:@"com.qn.tweakprefs" code:2 userInfo:@{NSLocalizedDescriptionKey: message}];
}

#pragma mark - The settings on the device

static NSDictionary *SystemValues(NSString *domain) {
	return CFBridgingRelease(CFPreferencesCopyMultiple(NULL, (__bridge CFStringRef)domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
}

static BOOL ReplaceSystemValues(NSString *domain, NSDictionary *values) {
	CFStringRef name = (__bridge CFStringRef)domain;
	NSMutableArray *gone = [[SystemValues(domain) allKeys] mutableCopy] ?: [NSMutableArray array];
	[gone removeObjectsInArray:values.allKeys];
	if (!gone.count && !values.count) return YES;
	CFPreferencesSetMultiple((__bridge CFDictionaryRef)values, (__bridge CFArrayRef)gone, name, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	return CFPreferencesSynchronize(name, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}

// Leaves a file alone that already has these.
static BOOL WriteFile(NSDictionary *values, NSString *path) {
	if ([[NSDictionary dictionaryWithContentsOfFile:path] isEqualToDictionary:values]) return YES;
	[NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
	NSError *error = nil;
	NSData *data = [NSPropertyListSerialization dataWithPropertyList:values format:NSPropertyListBinaryFormat_v1_0 options:0 error:&error];
	if ([data writeToFile:path options:NSDataWritingAtomic error:&error]) return YES;
	QTPLog(@"[backup] cannot write %@: %@", path, error);
	return NO;
}

static NSDictionary *ReadSettings(NSString *domain) {
	NSMutableDictionary *settings = [NSMutableDictionary dictionary];
	NSDictionary *values = SystemValues(domain);
	if (values.count) settings[@"Values"] = values;
	NSDictionary *file = [NSDictionary dictionaryWithContentsOfFile:QTPOwnFile(domain)];
	if (file.count) settings[@"File"] = file;
#ifndef THEOS_PACKAGE_SCHEME_ROOTHIDE
	NSDictionary *outside = [NSDictionary dictionaryWithContentsOfFile:QTPSystemFile(domain)];
	if (outside.count && ![outside isEqualToDictionary:values ?: @{}]) settings[@"SystemFile"] = outside;
#endif
	return settings;
}

static BOOL WriteSettings(NSString *domain, NSDictionary *settings) {
	NSDictionary *values = settings[@"Values"], *file = settings[@"File"], *outside = settings[@"SystemFile"];
#ifdef THEOS_PACKAGE_SCHEME_ROOTHIDE
	// Outside is where the system keeps preferences here.
	BOOL done = ReplaceSystemValues(domain, values ?: outside ?: @{});
	if (file) return WriteFile(file, QTPOwnFile(domain)) && done;
	NSString *path = QTPOwnFile(domain);
	if (![NSFileManager.defaultManager fileExistsAtPath:path]) return done;
	return [NSFileManager.defaultManager removeItemAtPath:path error:nil] && done;
#else
	// The system may have this very file in memory, so it has to hear of the change.
	BOOL done = ReplaceSystemValues(domain, values ?: file ?: @{});
	if (file) done = WriteFile(file, QTPOwnFile(domain)) && done;
	if (outside) done = WriteFile(outside, QTPSystemFile(domain)) && done;
	return done;
#endif
}

static Settings *ReadDomains(NSArray<NSString *> *domains) {
	NSMutableDictionary<NSString *, NSDictionary *> *found = [NSMutableDictionary dictionary];
	for (NSString *domain in domains) found[domain] = ReadSettings(domain);
	return found;
}

static Settings *SettingsOfEntry(QTPEntry *entry) {
	Settings *settings = ReadDomains(QTPNamedDomains(entry));
	NSSet<NSString *> *used = [settings keysOfEntriesPassingTest:^BOOL(NSString *domain, NSDictionary *saved, BOOL *stop) {
		return saved.count > 0;
	}];
	return [settings dictionaryWithValuesForKeys:used.allObjects];
}

BOOL QTPHasSettings(QTPEntry *entry) {
	return SettingsOfEntry(entry).count > 0;
}

// Paths into the jailbreak's directory changed to those of this device.
static id WithLocalPaths(id object) {
	if ([object isKindOfClass:NSString.class]) {
		static NSRegularExpression *roots;
		static NSString *root;
		static dispatch_once_t once;
		dispatch_once(&once, ^{
			roots = [NSRegularExpression regularExpressionWithPattern:
				@"(/private)?/var/(jb|containers/Bundle/Application/\\.jbroot-[0-9A-Za-z]+)(?=/|$)" options:0 error:nil];
			root = jbroot(@"/");
			while ([root hasSuffix:@"/"]) root = [root substringToIndex:root.length - 1];
			root = [NSRegularExpression escapedTemplateForString:root];
		});
		return [roots stringByReplacingMatchesInString:object options:0 range:NSMakeRange(0, [object length]) withTemplate:root];
	}
	if ([object isKindOfClass:NSArray.class]) {
		NSMutableArray *changed = [NSMutableArray array];
		for (id child in object) [changed addObject:WithLocalPaths(child)];
		return changed;
	}
	if ([object isKindOfClass:NSDictionary.class]) {
		NSMutableDictionary *changed = [NSMutableDictionary dictionary];
		for (id key in object) changed[WithLocalPaths(key)] = WithLocalPaths(object[key]);
		return changed;
	}
	return object;
}

#pragma mark -

@implementation QTPBackupItem {
	@package
	Settings *_settings;
}

- (instancetype)initWithIdentifier:(NSString *)identifier title:(NSString *)title settings:(Settings *)settings {
	if ((self = [super init])) {
		_identifier = [identifier copy];
		_title = [title copy];
		_settings = [settings copy];
	}
	return self;
}

// nil when anything is not as it should be, since the file may come from anywhere.
- (instancetype)initWithPlist:(NSDictionary *)plist {
	if (![plist isKindOfClass:NSDictionary.class]) return nil;
	NSString *identifier = plist[@"Identifier"], *title = plist[@"Title"];
	Settings *settings = plist[@"Domains"];
	if (![identifier isKindOfClass:NSString.class] || ![title isKindOfClass:NSString.class]) return nil;
	if (![settings isKindOfClass:NSDictionary.class]) return nil;
	for (NSString *domain in settings) {
		// Never settings of the system, whatever the file says.
		if (!QTPMayChangeDomain(domain)) return nil;
		NSDictionary *saved = settings[domain];
		if (![saved isKindOfClass:NSDictionary.class]) return nil;
		for (NSString *kind in saved) {
			if (![saved[kind] isKindOfClass:NSDictionary.class]) return nil;
		}
	}
	return [self initWithIdentifier:identifier title:title settings:settings];
}

- (NSDictionary *)plist {
	return @{@"Identifier": _identifier, @"Title": _title, @"Domains": _settings};
}

@end

@implementation QTPBackup

+ (NSString *)directory {
	NSString *directory = [jbroot(QTPExportDirectory) stringByAppendingPathComponent:@"Backups"];
	NSError *error = nil;
	if (![NSFileManager.defaultManager createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:&error]) {
		QTPLog(@"[backup] cannot create %@: %@", directory, error);
	}
	return directory;
}

- (instancetype)initWithFile:(NSString *)path {
	if (!(self = [super init])) return nil;
	NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:path];
	NSNumber *format = plist[@"Format"];
	if (![format isKindOfClass:NSNumber.class] || format.integerValue != kFormat) return nil;
	NSArray *tweaks = plist[@"Tweaks"];
	if (![tweaks isKindOfClass:NSArray.class] || !tweaks.count) return nil;
	if (![plist[@"Date"] isKindOfClass:NSDate.class] || ![plist[@"System"] isKindOfClass:NSString.class]) return nil;
	if (![plist[@"Environment"] isKindOfClass:NSString.class]) return nil;

	NSMutableArray<QTPBackupItem *> *items = [NSMutableArray array];
	for (NSDictionary *tweak in tweaks) {
		QTPBackupItem *item = [[QTPBackupItem alloc] initWithPlist:tweak];
		if (!item) return nil;
		[items addObject:item];
	}
	_items = items;
	_path = [path copy];
	_date = plist[@"Date"];
	_system = plist[@"System"];
	_environment = plist[@"Environment"];
	_automatic = [path.lastPathComponent isEqualToString:kAutomaticName];
	return self;
}

- (BOOL)fitsEnvironment {
	return [_environment isEqualToString:kEnvironment];
}

+ (NSArray<QTPBackup *> *)savedBackups {
	NSString *directory = [self directory];
	NSMutableArray<QTPBackup *> *backups = [NSMutableArray array];
	for (NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:directory error:nil]) {
		if (![name.pathExtension isEqualToString:@"plist"]) continue;
		QTPBackup *backup = [[self alloc] initWithFile:[directory stringByAppendingPathComponent:name]];
		if (backup) {
			[backups addObject:backup];
		} else {
			QTPLog(@"[backup] not a backup: %@", name);
		}
	}
	[backups sortUsingComparator:^NSComparisonResult(QTPBackup *a, QTPBackup *b) {
		return [b.date compare:a.date];
	}];
	return backups;
}

// A path in the directory that is not taken.
+ (NSString *)freePathForName:(NSString *)name {
	name = [[name stringByReplacingOccurrencesOfString:@"/" withString:@"-"] stringByReplacingOccurrencesOfString:@":" withString:@"-"];
	// A dot in front would hide the file.
	if ([name hasPrefix:@"."]) name = [@"_" stringByAppendingString:name];
	NSString *base = [[self directory] stringByAppendingPathComponent:name];
	NSString *path = [base stringByAppendingString:@".plist"];
	for (NSUInteger i = 2; [NSFileManager.defaultManager fileExistsAtPath:path]; i++) {
		path = [base stringByAppendingFormat:@" %lu.plist", (unsigned long)i];
	}
	return path;
}

+ (instancetype)writeItems:(NSArray<QTPBackupItem *> *)items toFile:(NSString *)path error:(NSError **)error {
	UIDevice *device = UIDevice.currentDevice;
	NSDictionary *plist = @{
		@"Format": @(kFormat),
		@"Date": NSDate.date,
		@"System": [NSString stringWithFormat:@"%@ %@", device.systemName, device.systemVersion],
		@"Environment": kEnvironment,
		@"Tweaks": [items valueForKey:@"plist"],
	};
	NSError *reason = nil;
	NSData *data = [NSPropertyListSerialization dataWithPropertyList:plist format:NSPropertyListBinaryFormat_v1_0 options:0 error:&reason];
	if (![data writeToFile:path options:NSDataWritingAtomic error:&reason]) {
		QTPLog(@"[backup] cannot write %@: %@", path, reason);
		if (error) *error = reason;
		return nil;
	}
	QTPLog(@"[backup] %@: %lu tweaks", path.lastPathComponent, (unsigned long)items.count);
	return [[self alloc] initWithFile:path];
}

+ (instancetype)backUpEntries:(NSArray<QTPEntry *> *)entries error:(NSError **)error {
	NSMutableArray<QTPBackupItem *> *items = [NSMutableArray array];
	for (QTPEntry *entry in entries) {
		Settings *settings = SettingsOfEntry(entry);
		if (!settings.count) continue;
		[items addObject:[[QTPBackupItem alloc] initWithIdentifier:entry.identifier title:entry.title settings:settings]];
	}
	if (!items.count) {
		if (error) *error = MakeError(QTPText(@"No saved settings were found."));
		return nil;
	}
	NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
	formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
	formatter.dateFormat = @"yyyy-MM-dd HH.mm.ss";
	NSString *name = [NSString stringWithFormat:@"%@ %@", items.count == 1 ? items.firstObject.title : @"TweakPrefs", [formatter stringFromDate:NSDate.date]];
	return [self writeItems:items toFile:[self freePathForName:name] error:error];
}

+ (instancetype)importFile:(NSURL *)file error:(NSError **)error {
	BOOL opened = [file startAccessingSecurityScopedResource];
	QTPBackup *backup = [[self alloc] initWithFile:file.path];
	NSString *name = file.lastPathComponent.stringByDeletingPathExtension;
	// Under that name the next restore would overwrite it.
	if ([name caseInsensitiveCompare:kAutomaticName.stringByDeletingPathExtension] == NSOrderedSame) name = [name stringByAppendingString:@" (imported)"];
	NSString *path = [self freePathForName:name];
	NSError *reason = nil;
	BOOL copied = backup && [NSFileManager.defaultManager copyItemAtPath:file.path toPath:path error:&reason];
	if (opened) [file stopAccessingSecurityScopedResource];
	QTPLog(@"[backup] import %@: %@", file.lastPathComponent, copied ? path.lastPathComponent : reason ?: @"not a backup");
	if (copied) return [[self alloc] initWithFile:path];
	if (error) *error = reason ?: MakeError(QTPText(@"This file is not a TweakPrefs backup."));
	return nil;
}

- (BOOL)restoreItems:(NSArray<QTPBackupItem *> *)items entries:(NSArray<QTPEntry *> *)entries failed:(NSArray<NSString *> **)failed {
	// Domains that have nothing now are kept as well, so that going back empties them again.
	NSMutableArray<QTPBackupItem *> *current = [NSMutableArray array];
	for (QTPBackupItem *item in items) {
		[current addObject:[[QTPBackupItem alloc] initWithIdentifier:item.identifier title:item.title
		                                                    settings:ReadDomains(item->_settings.allKeys)]];
	}
	// This may be the automatic one itself, which is in memory by now.
	NSString *path = [[QTPBackup directory] stringByAppendingPathComponent:kAutomaticName];
	if (![QTPBackup writeItems:current toFile:path error:nil]) return NO;

	NSMutableArray<NSString *> *notRestored = [NSMutableArray array];
	for (QTPBackupItem *item in items) {
		BOOL done = YES;
		for (NSString *domain in item->_settings) {
			BOOL written = WriteSettings(domain, WithLocalPaths(item->_settings[domain]));
			QTPLog(@"[restore] %@, %@: %@", item.title, domain, written ? @"done" : @"failed");
			done = done && written;
		}
		if (!done) [notRestored addObject:item.title];
		for (QTPEntry *entry in entries) {
			if ([entry.identifier isEqualToString:item.identifier]) QTPSettingsChanged(entry);
		}
	}
	if (failed) *failed = notRestored;
	return YES;
}

- (BOOL)remove {
	NSError *error = nil;
	BOOL removed = [NSFileManager.defaultManager removeItemAtPath:_path error:&error];
	QTPLog(@"[backup] remove %@: %@", _path.lastPathComponent, error ?: @"done");
	return removed;
}

@end
