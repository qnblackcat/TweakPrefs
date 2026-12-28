// What the app needs root for. QTPTools.m starts it as root with an action, and for some the name
// of an installed package; its output goes to the app's log. It can do nothing beyond the list in main().

#import <Foundation/Foundation.h>
#import "QTPDiversion.h"
#import "QTPPackage.h"
#import "QTPRepack.h"
#import <errno.h>
#import <roothide.h>
#import <spawn.h>
#import <sys/wait.h>

extern char **environ;

static int Run(const char *path, char *const arguments[]) {
	pid_t pid;
	int error = posix_spawn(&pid, jbroot(path), NULL, NULL, arguments, environ);
	if (error) {
		fprintf(stderr, "[helper] cannot start %s: %s\n", path, strerror(error));
		return 1;
	}
	int status = 0;
	while (waitpid(pid, &status, 0) < 0) {
		if (errno != EINTR) return 1;
	}
	return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
}

#pragma mark - Turning tweaks off and on

static BOOL SetEnabled(NSString *library, BOOL enabled) {
	NSString *disabledPath = QTPDisabledPath(library);
	int result = Run("/usr/bin/dpkg-divert", (char *[]){"dpkg-divert", "--local", "--rename", "--divert", (char *)disabledPath.fileSystemRepresentation,
	                                                    enabled ? "--remove" : "--add", (char *)library.fileSystemRepresentation, NULL});
	fprintf(stderr, "[tweaks] %s %s: %d\n", enabled ? "on" : "off", library.UTF8String, result);
	return result == 0;
}

// Changes these libraries of the package, or without names all of them. All or nothing.
static int SetPackageEnabled(NSString *identifier, NSArray<NSString *> *chosen, BOOL enabled) {
	QTPPackage *package = [identifier containsString:@"/"] ? nil : [QTPPackage packageWithIdentifier:identifier];
	NSArray<NSString *> *libraries = package ? QTPTweakLibraries(package) : nil;
	if (!libraries.count || (!enabled && QTPTweakIsLocked(package.identifier))) {
		fprintf(stderr, "[tweaks] cannot change %s\n", identifier.UTF8String);
		return 1;
	}
	for (NSString *library in chosen) {
		if ([libraries containsObject:library]) continue;
		fprintf(stderr, "[tweaks] not in %s: %s\n", identifier.UTF8String, library.UTF8String);
		return 1;
	}
	NSSet<NSString *> *disabled = QTPDisabledLibraries();
	NSMutableArray<NSString *> *changed = [NSMutableArray array];
	for (NSString *library in chosen.count ? chosen : libraries) {
		if ([disabled containsObject:library] != enabled) continue;
		if (SetEnabled(library, enabled)) {
			[changed addObject:library];
			continue;
		}
		for (NSString *other in changed) SetEnabled(other, !enabled);
		return 1;
	}
	return 0;
}

// One that fails does not keep the others off.
static int EnableAll(void) {
	int result = 0;
	for (NSString *library in QTPDisabledLibraries()) {
		if (!SetEnabled(library, YES)) result = 1;
	}
	return result;
}

#pragma mark -

int main(int argc, char *argv[]) {
	if (argc < 2) return 64;
	const char *action = argv[1];
	fprintf(stderr, "[helper] %s, uid %d\n", action, getuid());
	if (getuid() != 0) return 77;

	if (strcmp(action, "export") == 0) {
		if (argc != 3) return 64;
		@autoreleasepool {
			return QTPRepack(@(argv[2]) ?: @"", ^(const char *path, char *const arguments[]) { return Run(path, arguments); });
		}
	}
	BOOL enable = strcmp(action, "enable") == 0;
	if (enable || strcmp(action, "disable") == 0) {
		if (argc < 3) return 64;
		@autoreleasepool {
			NSMutableArray<NSString *> *names = [NSMutableArray array];
			for (int i = 2; i < argc; i++) [names addObject:@(argv[i]) ?: @""];
			return SetPackageEnabled(names[0], [names subarrayWithRange:NSMakeRange(1, names.count - 1)], enable);
		}
	}
	if (argc != 2) return 64;
	// Also run by dpkg when the app is removed, since nothing else would turn them on again.
	if (strcmp(action, "enable-all") == 0) {
		@autoreleasepool { return EnableAll(); }
	}
	if (strcmp(action, "uicache") == 0) {
		return Run("/usr/bin/uicache", (char *[]){"uicache", "-a", NULL});
	}
	if (strcmp(action, "userspace-reboot") == 0) {
		return Run("/usr/bin/launchctl", (char *[]){"launchctl", "reboot", "userspace", NULL});
	}
	return 64;
}
