#import "QTPRepack.h"
#import "QTPDiversion.h"
#import "QTPPackage.h"
#import <copyfile.h>
#import <errno.h>
#import <roothide.h>
#import <sys/stat.h>
#import <unistd.h>

static const uid_t kMobile = 501;

static void Report(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
static void Report(NSString *format, ...) {
	va_list arguments;
	va_start(arguments, format);
	NSString *text = [[NSString alloc] initWithFormat:format arguments:arguments];
	va_end(arguments);
	fprintf(stderr, "[export] %s\n", text.UTF8String);
}

#pragma mark - Finding the files

#ifdef THEOS_PACKAGE_SCHEME_ROOTHIDE

static BOOL Exists(NSString *path) {
	struct stat info;
	return lstat(path.fileSystemRepresentation, &info) == 0;
}

// Where an absolute link inside the jailbreak leads. It can hold the real path or the one the
// jailbreak's tools see, which means something else to this process.
static NSString *RealTarget(NSString *target) {
	if ([target isEqualToString:@"/"] || [target containsString:@"/.jbroot-"]) return target;
	NSString *inside = jbroot(target);
	return Exists(inside) ? inside : target;
}

// The real path of a file dpkg lists, with the links on the way to it followed but not the file itself.
static NSString *RealPath(NSString *listed) {
	NSMutableArray<NSString *> *left = [[listed componentsSeparatedByString:@"/"] mutableCopy];
	NSString *path = jbroot(@"/");
	int links = 0;
	while (left.count) {
		NSString *part = left.firstObject;
		[left removeObjectAtIndex:0];
		if (!part.length || [part isEqualToString:@"."]) continue;
		if ([part isEqualToString:@".."]) {
			path = path.stringByDeletingLastPathComponent;
			continue;
		}
		NSString *next = [path stringByAppendingPathComponent:part];
		NSString *target = left.count ? [NSFileManager.defaultManager destinationOfSymbolicLinkAtPath:next error:nil] : nil;
		if (!target) {
			path = next;
			continue;
		}
		if (++links > 32) return next;
		if ([target hasPrefix:@"/"]) {
			path = RealTarget(target);
		} else {
			NSArray<NSString *> *parts = [target componentsSeparatedByString:@"/"];
			[left insertObjects:parts atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(0, parts.count)]];
		}
	}
	return path;
}

// What dpkg-deb has to be given.
static NSString *ToolPath(NSString *path) {
	return path;
}

// `value` of a property list with the real paths of the jailbreak as its tools see them.
static id WithoutRealPaths(id value) {
	if ([value isKindOfClass:NSString.class]) {
		NSString *plain = [value stringByReplacingOccurrencesOfString:@"(/private)?/var/containers/Bundle/Application/\\.jbroot-[0-9A-Fa-f]+"
		                                                   withString:@"" options:NSRegularExpressionSearch range:NSMakeRange(0, [value length])];
		return plain.length || ![value length] ? plain : @"/";
	}
	if ([value isKindOfClass:NSArray.class]) {
		NSMutableArray *plain = [NSMutableArray array];
		for (id item in value) [plain addObject:WithoutRealPaths(item)];
		return plain;
	}
	if ([value isKindOfClass:NSDictionary.class]) {
		NSMutableDictionary *plain = [NSMutableDictionary dictionary];
		for (NSString *key in value) plain[WithoutRealPaths(key)] = WithoutRealPaths(value[key]);
		return plain;
	}
	return value;
}

// Once a daemon is installed, RootHide puts real paths in its property list and marks it with __Patched.
// They hold the name of this device's jailbreak directory, so they lead nowhere on another one.
static BOOL RestoreDaemon(NSString *file, NSString *copy) {
	if (![file hasPrefix:@"/Library/LaunchDaemons/"] || ![file.pathExtension isEqualToString:@"plist"]) return YES;
	NSData *data = [NSData dataWithContentsOfFile:copy];
	NSPropertyListFormat format = NSPropertyListXMLFormat_v1_0;
	id daemon = data ? [NSPropertyListSerialization propertyListWithData:data options:0 format:&format error:nil] : nil;
	if (![daemon isKindOfClass:NSDictionary.class]) return YES; // not one RootHide could have changed
	NSMutableDictionary *plain = WithoutRealPaths(daemon);
	[plain removeObjectForKey:@"__Patched"];
	if ([plain isEqual:daemon]) return YES;
	return [[NSPropertyListSerialization dataWithPropertyList:plain format:format options:0 error:nil] writeToFile:copy atomically:NO];
}

#else

static BOOL RestoreDaemon(NSString *file, NSString *copy) {
	return YES;
}

static NSString *RealPath(NSString *listed) {
	return listed;
}

static NSString *ToolPath(NSString *path) {
	return jbroot(path);
}

#endif

#pragma mark - Copying

static BOOL MakeDirectory(NSString *path) {
	NSError *error = nil;
	if ([NSFileManager.defaultManager createDirectoryAtPath:path withIntermediateDirectories:YES
	                                             attributes:@{NSFilePosixPermissions: @0755} error:&error]) return YES;
	Report(@"cannot create %@: %@", path, error.localizedDescription);
	return NO;
}

static BOOL TakeOver(NSString *path, const struct stat *info) {
	const char *file = path.fileSystemRepresentation;
	// The owner first, because changing it clears the setuid bit.
	if (lchown(file, info->st_uid, info->st_gid) != 0) return NO;
	return S_ISLNK(info->st_mode) || chmod(file, info->st_mode & 07777) == 0;
}

// NO when something could not be copied. Files that are gone only raise `missing`.
static BOOL CopyFiles(NSArray<NSString *> *files, NSString *stage, NSUInteger *missing) {
	NSMutableSet<NSString *> *parents = [NSMutableSet set];
	for (NSString *file in files) [parents addObject:file.stringByDeletingLastPathComponent];

	NSSet<NSString *> *disabled = QTPDisabledLibraries();
	for (NSString *file in files) {
		// A tweak that is turned off goes into the .deb like any other.
		NSString *source = RealPath([disabled containsObject:file] ? QTPDisabledPath(file) : file);
		NSString *copy = [stage stringByAppendingPathComponent:file];
		struct stat info;
		int found = lstat(source.fileSystemRepresentation, &info);
		// A directory of the package can be a link on the device: ElleKit does that to DynamicLibraries.
		if (found == 0 && S_ISLNK(info.st_mode) && [parents containsObject:file]) {
			info.st_mode = S_IFDIR | 0755;
		}
		if (found != 0) {
			if (errno != ENOENT && errno != ENOTDIR) {
				Report(@"cannot read %@: %s", file, strerror(errno));
				return NO;
			}
			Report(@"missing: %@", file);
			(*missing)++;
			continue;
		}

		if (!MakeDirectory(S_ISDIR(info.st_mode) ? copy : copy.stringByDeletingLastPathComponent)) return NO;
		if (S_ISLNK(info.st_mode)) {
			// As it is: dpkg-deb reads the copy the way the jailbreak's tools read the original.
			char target[PATH_MAX];
			ssize_t length = readlink(source.fileSystemRepresentation, target, sizeof(target) - 1);
			if (length < 0) length = 0;
			target[length] = 0;
			if (symlink(target, copy.fileSystemRepresentation) != 0) {
				Report(@"cannot link %@: %s", file, strerror(errno));
				return NO;
			}
		} else if (S_ISREG(info.st_mode)) {
			if (copyfile(source.fileSystemRepresentation, copy.fileSystemRepresentation, NULL, COPYFILE_ALL | COPYFILE_NOFOLLOW) != 0) {
				Report(@"cannot copy %@: %s", file, strerror(errno));
				return NO;
			}
			if (!RestoreDaemon(file, copy)) {
				Report(@"cannot take the real paths out of %@", file);
				return NO;
			}
		} else if (!S_ISDIR(info.st_mode)) {
			Report(@"skipped, not a file: %@", file);
			continue;
		}
		if (!TakeOver(copy, &info)) {
			Report(@"cannot set the owner of %@: %s", file, strerror(errno));
			return NO;
		}
	}
	return YES;
}

#pragma mark - DEBIAN

// dpkg's paragraph without what dpkg itself added when it installed the package.
static NSString *ControlText(QTPPackage *package) {
	NSSet<NSString *> *added = [NSSet setWithArray:@[@"Status", @"Installed-Size", @"Conffiles", @"Config-Version",
	                                                 @"Triggers-Pending", @"Triggers-Awaited"]];
	NSMutableArray<NSString *> *lines = [NSMutableArray array];
	BOOL skipping = NO;
	for (NSString *line in [package.paragraph componentsSeparatedByString:@"\n"]) {
		if (!line.length) continue;
		// A line that starts with a space goes on with the field before it.
		if (![line hasPrefix:@" "] && ![line hasPrefix:@"\t"]) {
			skipping = [added containsObject:[line componentsSeparatedByString:@":"].firstObject];
		}
		if (!skipping) [lines addObject:line];
	}
	return [[lines componentsJoinedByString:@"\n"] stringByAppendingString:@"\n"];
}

static BOOL WriteControlFiles(QTPPackage *package, NSString *stage) {
	NSString *directory = [stage stringByAppendingPathComponent:@"DEBIAN"];
	if (!MakeDirectory(directory)) return NO;
	NSError *error = nil;
	NSString *control = [directory stringByAppendingPathComponent:@"control"];
	if (![ControlText(package) writeToFile:control atomically:NO encoding:NSUTF8StringEncoding error:&error]) {
		Report(@"cannot write control: %@", error.localizedDescription);
		return NO;
	}
	chmod(control.fileSystemRepresentation, 0644);

	NSSet<NSString *> *scripts = [NSSet setWithArray:@[@"preinst", @"postinst", @"prerm", @"postrm", @"extrainst_", @"config"]];
	NSString *info = QTPPackageInfoDirectory();
	for (NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:info error:nil]) {
		// Exactly this package's: com.a.b also starts with com.a.
		NSString *owner = [name.stringByDeletingPathExtension componentsSeparatedByString:@":"].firstObject;
		NSString *kind = name.pathExtension;
		if (![owner isEqualToString:package.identifier]) continue;
		// The list is made by dpkg, and the sums may not match the files any more.
		if ([kind isEqualToString:@"list"] || [kind isEqualToString:@"md5sums"]) continue;

		NSString *copy = [directory stringByAppendingPathComponent:kind];
		NSString *source = [info stringByAppendingPathComponent:name];
		BOOL copied;
		if ([kind isEqualToString:@"conffiles"]) {
			// dpkg-deb refuses one that names a file the package does not have.
			NSMutableString *kept = [NSMutableString string];
			NSString *text = [NSString stringWithContentsOfFile:source encoding:NSUTF8StringEncoding error:nil];
			for (NSString *line in [text componentsSeparatedByString:@"\n"]) {
				struct stat found;
				if (line.length && lstat([stage stringByAppendingPathComponent:line].fileSystemRepresentation, &found) == 0) {
					[kept appendFormat:@"%@\n", line];
				}
			}
			if (!kept.length) continue;
			copied = [kept writeToFile:copy atomically:NO encoding:NSUTF8StringEncoding error:&error];
		} else {
			copied = [NSFileManager.defaultManager copyItemAtPath:source toPath:copy error:&error];
		}
		if (!copied) {
			Report(@"cannot copy %@: %@", name, error.localizedDescription);
			return NO;
		}
		lchown(copy.fileSystemRepresentation, 0, 0);
		chmod(copy.fileSystemRepresentation, [scripts containsObject:kind] ? 0755 : 0644);
	}
	return YES;
}

#pragma mark -

int QTPRepack(NSString *identifier, int (^run)(const char *path, char *const arguments[])) {
	// From dpkg's own list, so a name made up to lead somewhere else is turned down here.
	QTPPackage *package = [identifier containsString:@"/"] ? nil : [QTPPackage packageWithIdentifier:identifier];
	NSArray<NSString *> *files = [package files];
	if (!files) {
		Report(@"%@ is not installed", identifier);
		return 1;
	}
	NSString *directory = jbroot(QTPExportDirectory);
	if (!MakeDirectory(directory)) return 1;
	lchown(directory.fileSystemRepresentation, kMobile, kMobile);

	NSFileManager *manager = NSFileManager.defaultManager;
	NSString *stageName = [@".export-" stringByAppendingString:package.identifier];
	NSString *debName = [stageName stringByAppendingString:@".deb"];
	NSString *stage = [directory stringByAppendingPathComponent:stageName];
	NSString *unfinished = [directory stringByAppendingPathComponent:debName];
	// Left over when an export was cut off.
	[manager removeItemAtPath:stage error:nil];
	[manager removeItemAtPath:unfinished error:nil];

	NSUInteger missing = 0;
	int result = 1;
	if (MakeDirectory(stage) && CopyFiles(files, stage, &missing) && WriteControlFiles(package, stage)) {
		// dpkg-deb starts tar by name.
		setenv("PATH", "/var/jb/usr/bin:/var/jb/bin:/usr/bin:/bin:/usr/sbin:/sbin", 1);
		// The app's own TMPDIR is passed on to here, and dpkg-deb does not find it inside the jailbreak.
		setenv("TMPDIR", ToolPath(QTPExportDirectory).fileSystemRepresentation, 1);
		NSString *from = ToolPath([QTPExportDirectory stringByAppendingPathComponent:stageName]);
		NSString *to = ToolPath([QTPExportDirectory stringByAppendingPathComponent:debName]);
		// Unchecked, since the package was accepted once, and xz, since every dpkg reads that.
		result = run("/usr/bin/dpkg-deb", (char *[]){"dpkg-deb", "--nocheck", "-Zxz", "-b",
		                                             (char *)from.fileSystemRepresentation, (char *)to.fileSystemRepresentation, NULL});
		if (result != 0) Report(@"dpkg-deb failed with code %d", result);
	}
	[manager removeItemAtPath:stage error:nil];

	NSString *finished = [directory stringByAppendingPathComponent:package.debName];
	if (result == 0 && rename(unfinished.fileSystemRepresentation, finished.fileSystemRepresentation) != 0) {
		Report(@"cannot name the .deb: %s", strerror(errno));
		result = 1;
	}
	if (result != 0) {
		[manager removeItemAtPath:unfinished error:nil];
		return 1;
	}
	lchown(finished.fileSystemRepresentation, kMobile, kMobile);
	Report(@"%@, %lu files, %lu missing", package.debName, (unsigned long)files.count, (unsigned long)missing);
	return missing ? QTPExportIncomplete : 0;
}
