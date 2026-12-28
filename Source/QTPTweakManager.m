#import "QTPTweakManager.h"
#import "QTPDiversion.h"
#import "QTPLog.h"
#import "QTPText.h"
#import "QTPTools.h"
#import <roothide.h>

static NSString *const kManagesKey = @"ManageTweaks";

static BOOL gChanged;

BOOL QTPManagesTweaks(void) {
	return [NSUserDefaults.standardUserDefaults boolForKey:kManagesKey];
}

void QTPSetManagesTweaks(BOOL manages) {
	[NSUserDefaults.standardUserDefaults setBool:manages forKey:kManagesKey];
}

BOOL QTPCanManageTweaks(void) {
	return [NSFileManager.defaultManager isExecutableFileAtPath:jbroot(@"/usr/bin/dpkg-divert")];
}

BOOL QTPTweaksWereChanged(void) {
	return gChanged;
}

@implementation QTPTweak

- (instancetype)initWithPackage:(QTPPackage *)package libraries:(NSArray<NSString *> *)libraries among:(NSArray<QTPPackage *> *)packages {
	if (!(self = [super init])) return nil;
	_package = package;
	_installDate = [package installDate];
	_libraries = [libraries copy];
	_locked = QTPTweakIsLocked(package.identifier);
	NSSet<NSString *> *names = [NSSet setWithArray:[package.provides arrayByAddingObject:package.identifier]];
	NSMutableArray<NSString *> *dependents = [NSMutableArray array];
	for (QTPPackage *other in packages) {
		if (other == package || [other.identifier isEqualToString:package.identifier]) continue;
		if ([names intersectsSet:[NSSet setWithArray:other.dependencies]]) [dependents addObject:other.name];
	}
	_dependents = dependents;
	return self;
}

+ (NSArray<QTPTweak *> *)installedTweaks {
	NSArray<QTPPackage *> *packages = [QTPPackage installedPackages];
	NSMutableArray<QTPTweak *> *tweaks = [NSMutableArray array];
	for (QTPPackage *package in packages) {
		NSArray<NSString *> *libraries = QTPTweakLibraries(package);
		if (libraries.count) [tweaks addObject:[[self alloc] initWithPackage:package libraries:libraries among:packages]];
	}
	return tweaks;
}

@end

static void RunHelper(NSArray<NSString *> *arguments, void (^completion)(NSString *)) {
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		int code = 0;
		NSString *error = QTPRunHelper(arguments, &code);
		if (!error && code != 0) error = [NSString stringWithFormat:QTPText(@"It failed with code %d. Details are in %@."), code, QTPLogPath];
		QTPLog(@"[tweaks] %@: %@", [arguments componentsJoinedByString:@" "], error ?: @"done");
		dispatch_async(dispatch_get_main_queue(), ^{
			// Turning all of them on can fail for some only.
			gChanged = YES;
			completion(error);
		});
	});
}

void QTPSetLibrariesEnabled(QTPTweak *tweak, NSArray<NSString *> *libraries, BOOL enabled, void (^completion)(NSString *)) {
	NSArray<NSString *> *arguments = @[enabled ? @"enable" : @"disable", tweak.package.identifier];
	RunHelper([arguments arrayByAddingObjectsFromArray:libraries], completion);
}

void QTPEnableAllTweaks(void (^completion)(NSString *)) {
	RunHelper(@[@"enable-all"], completion);
}

NSDictionary<NSString *, NSNumber *> *QTPDisabledEntries(void) {
	NSMutableDictionary<NSString *, NSNumber *> *entries = [NSMutableDictionary dictionary];
	NSSet<NSString *> *disabled = QTPDisabledLibraries();
	if (!disabled.count) return entries;
	NSString *directory = @"/PreferenceLoader/Preferences/";
	for (QTPPackage *package in [QTPPackage installedPackages]) {
		NSSet<NSString *> *libraries = [NSSet setWithArray:QTPTweakLibraries(package)];
		if (![libraries intersectsSet:disabled]) continue;
		for (NSString *file in [package files]) {
			NSRange found = [file rangeOfString:directory];
			if (found.location == NSNotFound || ![file.pathExtension isEqualToString:@"plist"]) continue;
			entries[[file substringFromIndex:NSMaxRange(found)].stringByDeletingPathExtension] = @([libraries isSubsetOfSet:disabled]);
		}
	}
	return entries;
}
