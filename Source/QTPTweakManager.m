#import "QTPTweakManager.h"
#import "QTPDiversion.h"
#import "QTPHunt.h"
#import "QTPLog.h"
#import "QTPText.h"
#import "QTPTools.h"
#import <roothide.h>

static NSString *const kManagesKey = @"ManageTweaks";

static BOOL gChanged;
void (^QTPTweaksProgress)(NSUInteger done, NSUInteger total);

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

// Returns why it failed, or nil.
static NSString *Helper(NSArray<NSString *> *arguments) {
	int code = 0;
	NSString *error = QTPRunHelper(arguments, &code);
	if (!error && code != 0) error = [NSString stringWithFormat:QTPText(@"It failed with code %d. Details are in %@."), code, QTPLogPath];
	QTPLog(@"[tweaks] %@: %@", [arguments componentsJoinedByString:@" "], error ?: @"done");
	return error;
}

static void RunHelper(NSArray<NSString *> *arguments, void (^completion)(NSString *)) {
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSString *error = Helper(arguments);
		dispatch_async(dispatch_get_main_queue(), ^{
			// Turning all of them on can fail for some only.
			gChanged = YES;
			completion(error);
		});
	});
}

void QTPEnableAllTweaks(void (^completion)(NSString *)) {
	RunHelper(@[@"enable-all"], ^(NSString *error) {
		if (!error) QTPHuntForget();
		completion(error);
	});
}

void QTPSetTweaksEnabled(NSDictionary<NSString *, NSArray<NSString *> *> *tweaks, NSSet<NSString *> *off,
                         void (^completion)(NSString *)) {
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSSet<NSString *> *disabled = QTPDisabledLibraries();
		// The arguments of the helper, for what is not yet as wanted.
		NSMutableArray<NSArray<NSString *> *> *changes = [NSMutableArray array];
		for (NSString *identifier in tweaks) {
			NSMutableArray<NSString *> *enable = [NSMutableArray arrayWithObjects:@"enable", identifier, nil];
			NSMutableArray<NSString *> *disable = [NSMutableArray arrayWithObjects:@"disable", identifier, nil];
			for (NSString *library in tweaks[identifier]) {
				BOOL wanted = ![off containsObject:library];
				if ([disabled containsObject:library] == wanted) [wanted ? enable : disable addObject:library];
			}
			// Without names the helper would change every library of the package.
			if (enable.count > 2) [changes addObject:enable];
			if (disable.count > 2) [changes addObject:disable];
		}
		NSString *failure = nil;
		NSUInteger done = 0;
		for (NSArray<NSString *> *change in changes) {
			NSUInteger now = ++done;
			dispatch_async(dispatch_get_main_queue(), ^{
				if (QTPTweaksProgress) QTPTweaksProgress(now, changes.count);
			});
			NSString *error = Helper(change);
			// A package removed since then has nothing to change.
			if (error && [QTPPackage packageWithIdentifier:change[1]]) failure = error;
		}
		dispatch_async(dispatch_get_main_queue(), ^{
			gChanged = YES;
			completion(failure);
		});
	});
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
