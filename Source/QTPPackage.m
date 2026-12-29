#import "QTPPackage.h"
#import <roothide.h>

NSString *const QTPExportDirectory = @"/var/mobile/Documents/TweakPrefs";

static NSString *DatabaseDirectory(void) {
	for (NSString *path in @[@"/var/lib/dpkg", @"/Library/dpkg"]) {
		NSString *directory = jbroot(path);
		if ([NSFileManager.defaultManager fileExistsAtPath:[directory stringByAppendingPathComponent:@"status"]]) return directory;
	}
	return nil;
}

NSString *QTPPackageInfoDirectory(void) {
	return [DatabaseDirectory() stringByAppendingPathComponent:@"info"];
}

static NSArray<NSString *> *ReadParagraphs(void) {
	NSData *data = [NSData dataWithContentsOfFile:[DatabaseDirectory() stringByAppendingPathComponent:@"status"]];
	if (!data) return @[];
	NSString *status = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding]
		?: [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
	return [status componentsSeparatedByString:@"\n\n"];
}

static BOOL Contains(NSData *data, NSString *text) {
	NSData *wanted = [text dataUsingEncoding:NSUTF8StringEncoding];
	return [data rangeOfData:wanted options:0 range:NSMakeRange(0, data.length)].location != NSNotFound;
}

// "a (>= 1), b | c" as a, b and c.
static NSArray<NSString *> *PackageNames(NSString *field) {
	NSMutableArray<NSString *> *names = [NSMutableArray array];
	for (NSString *part in [field componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@",|"]]) {
		NSString *name = [part componentsSeparatedByString:@"("].firstObject;
		name = [[name componentsSeparatedByString:@":"].firstObject stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
		if (name.length) [names addObject:name];
	}
	return names;
}

@implementation QTPPackage

// nil unless the paragraph is one of an installed package.
- (instancetype)initWithParagraph:(NSString *)paragraph {
	if (!(self = [super init])) return nil;
	NSMutableDictionary<NSString *, NSString *> *fields = [NSMutableDictionary dictionary];
	for (NSString *line in [paragraph componentsSeparatedByString:@"\n"]) {
		NSRange colon = [line rangeOfString:@":"];
		// The lines after the first one of a long field start with a space.
		if (colon.location == NSNotFound || [line hasPrefix:@" "] || [line hasPrefix:@"\t"]) continue;
		fields[[line substringToIndex:colon.location]] =
			[[line substringFromIndex:NSMaxRange(colon)] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
	}
	if (!fields[@"Package"].length || ![fields[@"Status"] hasSuffix:@" installed"]) return nil;

	_paragraph = [paragraph copy];
	_identifier = fields[@"Package"];
	_name = fields[@"Name"].length ? fields[@"Name"] : _identifier;
	_version = fields[@"Version"] ?: @"0";
	_architecture = fields[@"Architecture"] ?: @"unknown";
	NSString *author = [(fields[@"Author"] ?: fields[@"Maintainer"]) componentsSeparatedByString:@"<"].firstObject;
	author = [author stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
	_author = author.length ? author : nil;
	_section = fields[@"Section"].length ? fields[@"Section"] : nil;
	_summary = fields[@"Description"].length ? fields[@"Description"] : nil;
	// dpkg counts in kibibytes.
	_installedSize = fields[@"Installed-Size"].longLongValue * 1024;
	_dependencies = [PackageNames(fields[@"Depends"]) arrayByAddingObjectsFromArray:PackageNames(fields[@"Pre-Depends"])];
	_provides = PackageNames(fields[@"Provides"]);
	return self;
}

+ (NSArray<QTPPackage *> *)installedPackages {
	NSMutableArray<QTPPackage *> *packages = [NSMutableArray array];
	for (NSString *paragraph in ReadParagraphs()) {
		QTPPackage *package = [[self alloc] initWithParagraph:paragraph];
		if (package) [packages addObject:package];
	}
	[packages sortUsingComparator:^NSComparisonResult(QTPPackage *a, QTPPackage *b) {
		return [a.name localizedCaseInsensitiveCompare:b.name];
	}];
	return packages;
}

+ (instancetype)packageWithIdentifier:(NSString *)identifier {
	for (NSString *paragraph in ReadParagraphs()) {
		// Most are not the one, so this comes before taking them apart.
		if (![paragraph containsString:identifier]) continue;
		QTPPackage *package = [[self alloc] initWithParagraph:paragraph];
		if ([package.identifier isEqualToString:identifier]) return package;
	}
	return nil;
}

+ (instancetype)packageOfEntry:(NSString *)entryIdentifier {
	NSString *line = [NSString stringWithFormat:@"/Library/PreferenceLoader/Preferences/%@.plist\n", entryIdentifier];
	NSString *directory = QTPPackageInfoDirectory();
	if (!directory) return nil;
	for (NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:directory error:nil]) {
		if (![name.pathExtension isEqualToString:@"list"]) continue;
		NSData *files = [NSData dataWithContentsOfFile:[directory stringByAppendingPathComponent:name]];
		if (!files || !Contains(files, line)) continue;
		// Some are named package:architecture.
		return [self packageWithIdentifier:[name.stringByDeletingPathExtension componentsSeparatedByString:@":"].firstObject];
	}
	return nil;
}

+ (NSDictionary<NSString *, NSDate *> *)installDatesOfEntries {
	NSMutableDictionary<NSString *, NSDate *> *dates = [NSMutableDictionary dictionary];
	NSString *directory = QTPPackageInfoDirectory(), *part = @"/Library/PreferenceLoader/Preferences/";
	if (!directory) return dates;
	for (NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:directory error:nil]) {
		if (![name.pathExtension isEqualToString:@"list"]) continue;
		NSString *path = [directory stringByAppendingPathComponent:name];
		NSData *files = [NSData dataWithContentsOfFile:path];
		// Most have none, so this comes before taking them apart.
		if (!files || !Contains(files, part)) continue;
		NSDate *date = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil].fileModificationDate;
		for (NSString *line in [[[NSString alloc] initWithData:files encoding:NSUTF8StringEncoding] componentsSeparatedByString:@"\n"]) {
			NSRange found = [line rangeOfString:part];
			if (found.location == NSNotFound || ![line.pathExtension isEqualToString:@"plist"]) continue;
			dates[[line substringFromIndex:NSMaxRange(found)].stringByDeletingPathExtension] = date;
		}
	}
	return dates;
}

// nil when there is none.
- (NSString *)listPath {
	NSString *directory = QTPPackageInfoDirectory();
	for (NSString *name in @[_identifier, [NSString stringWithFormat:@"%@:%@", _identifier, _architecture]]) {
		NSString *path = [directory stringByAppendingPathComponent:[name stringByAppendingString:@".list"]];
		if (path && [NSFileManager.defaultManager fileExistsAtPath:path]) return path;
	}
	return nil;
}

- (NSData *)listData {
	NSString *path = [self listPath];
	return path ? [NSData dataWithContentsOfFile:path] : nil;
}

- (NSDate *)installDate {
	// dpkg writes the list anew each time.
	NSString *path = [self listPath];
	return (path ? [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil].fileModificationDate : nil) ?: NSDate.distantPast;
}

- (NSArray<NSString *> *)files {
	NSData *data = [self listData];
	NSString *text = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
	if (!text) return nil;
	NSMutableArray<NSString *> *files = [NSMutableArray array];
	for (NSString *line in [text componentsSeparatedByString:@"\n"]) {
		// The first line is the root itself.
		if ([line hasPrefix:@"/"] && ![line isEqualToString:@"/."] && ![line isEqualToString:@"/"]) [files addObject:line];
	}
	return files;
}

- (BOOL)isTweakOrApp {
	NSData *data = [self listData];
	if (!data) return NO;
	for (NSString *part in @[@"/DynamicLibraries/", @"/TweakInject/", @"/PreferenceLoader/Preferences/", @"/Applications/"]) {
		if (Contains(data, part)) return YES;
	}
	return NO;
}

- (NSString *)debName {
	NSString *name = [NSString stringWithFormat:@"%@_%@_%@.deb", _identifier, _version, _architecture];
	name = [name stringByReplacingOccurrencesOfString:@":" withString:@"_"];
	return [name stringByReplacingOccurrencesOfString:@"/" withString:@"_"];
}

@end
