#import "QTPDiversion.h"
#import "QTPPackage.h"

static NSString *const kSuffix = @".disabled";

static BOOL IsTweakLibrary(NSString *path) {
	if (![path.pathExtension isEqualToString:@"dylib"]) return NO;
	NSString *directory = path.stringByDeletingLastPathComponent.lastPathComponent;
	return [directory isEqualToString:@"DynamicLibraries"] || [directory isEqualToString:@"TweakInject"];
}

NSArray<NSString *> *QTPTweakLibraries(QTPPackage *package) {
	NSMutableArray<NSString *> *libraries = [NSMutableArray array];
	for (NSString *file in [package files]) {
		if (IsTweakLibrary(file)) [libraries addObject:file];
	}
	return [libraries sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
}

NSString *QTPDisabledPath(NSString *library) {
	return [library stringByAppendingString:kSuffix];
}

NSSet<NSString *> *QTPDisabledLibraries(void) {
	// Three lines for each: the file, where it went, and the package it is for, or a colon for all.
	// There is no such file before the first one.
	NSString *path = [QTPPackageInfoDirectory().stringByDeletingLastPathComponent stringByAppendingPathComponent:@"diversions"];
	NSString *text = path ? [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] : nil;
	NSArray<NSString *> *lines = [text componentsSeparatedByString:@"\n"];
	NSMutableSet<NSString *> *libraries = [NSMutableSet set];
	for (NSUInteger i = 0; i + 2 < lines.count; i += 3) {
		if (![lines[i + 2] isEqualToString:@":"] || !IsTweakLibrary(lines[i])) continue;
		if ([lines[i + 1] isEqualToString:QTPDisabledPath(lines[i])]) [libraries addObject:lines[i]];
	}
	return libraries;
}

BOOL QTPTweakIsLocked(NSString *identifier) {
	return [@[@"ellekit", @"mobilesubstrate", @"preferenceloader"] containsObject:identifier];
}
