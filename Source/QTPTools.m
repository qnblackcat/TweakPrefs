#import "QTPTools.h"
#import "QTPText.h"
#import "QTPLog.h"
#import "QTPProcess.h"
#import <errno.h>
#import <fcntl.h>
#import <objc/runtime.h>
#import <roothide.h>
#import <signal.h>
#import <spawn.h>
#import <sys/wait.h>

static NSString *const kHelperPath = @"/usr/libexec/tweakprefs-helper";

extern char **environ;

// Private parts of <spawn.h>. Starting a process as another user needs com.apple.private.persona-mgmt.
#define POSIX_SPAWN_PERSONA_FLAGS_OVERRIDE 1
extern int posix_spawnattr_set_persona_np(const posix_spawnattr_t *attributes, uid_t persona, uint32_t flags);
extern int posix_spawnattr_set_persona_uid_np(const posix_spawnattr_t *attributes, uid_t uid);
extern int posix_spawnattr_set_persona_gid_np(const posix_spawnattr_t *attributes, gid_t gid);

typedef NS_OPTIONS(NSUInteger, SBSRelaunchActionOptions) {
	SBSRelaunchActionOptionsRestartRenderServer = 1 << 0,
	SBSRelaunchActionOptionsFadeToBlackTransition = 1 << 2,
};

@interface SBSRelaunchAction : NSObject
+ (instancetype)actionWithReason:(NSString *)reason options:(SBSRelaunchActionOptions)options targetURL:(NSURL *)url;
@end

@interface FBSSystemService : NSObject
+ (instancetype)sharedService;
- (void)sendActions:(NSSet *)actions withResult:(void (^)(NSError *error))result;
- (void)reboot;
- (void)shutdown;
@end

// The helper's argument, nil for what the app does by itself.
static NSString *HelperAction(QTPTool tool) {
	switch (tool) {
		case QTPToolUICache: return @"uicache";
		case QTPToolUserspaceReboot: return @"userspace-reboot";
		default: return nil;
	}
}

BOOL QTPToolIsAvailable(QTPTool tool) {
	NSString *path = nil;
	switch (tool) {
		// The part of ElleKit that catches a SpringBoard crash.
		case QTPToolSafeMode: path = @"/usr/lib/ellekit/MobileSafety.dylib"; break;
		case QTPToolUICache: path = @"/usr/bin/uicache"; break;
		case QTPToolUserspaceReboot: path = @"/usr/bin/launchctl"; break;
		default: return YES;
	}
	return [NSFileManager.defaultManager fileExistsAtPath:jbroot(path)];
}

NSString *QTPRunHelper(NSArray<NSString *> *arguments, int *code) {
	posix_spawnattr_t attributes;
	posix_spawnattr_init(&attributes);
	posix_spawnattr_set_persona_np(&attributes, 99, POSIX_SPAWN_PERSONA_FLAGS_OVERRIDE);
	posix_spawnattr_set_persona_uid_np(&attributes, 0);
	posix_spawnattr_set_persona_gid_np(&attributes, 0);

	// A file and not a pipe: some of these end the app, and a tool must not die writing to it.
	posix_spawn_file_actions_t files;
	posix_spawn_file_actions_init(&files);
	posix_spawn_file_actions_addopen(&files, STDOUT_FILENO, QTPLogPath.fileSystemRepresentation, O_WRONLY | O_CREAT | O_APPEND, 0644);
	posix_spawn_file_actions_adddup2(&files, STDOUT_FILENO, STDERR_FILENO);

	const char *path = jbroot(kHelperPath).fileSystemRepresentation;
	char *argv[arguments.count + 2];
	argv[0] = "tweakprefs-helper";
	for (NSUInteger i = 0; i < arguments.count; i++) argv[i + 1] = (char *)arguments[i].UTF8String;
	argv[arguments.count + 1] = NULL;
	pid_t pid;
	int error = posix_spawn(&pid, path, &files, &attributes, argv, environ);
	posix_spawn_file_actions_destroy(&files);
	posix_spawnattr_destroy(&attributes);
	if (error) return [NSString stringWithFormat:QTPText(@"The helper did not start: %s."), strerror(error)];

	int status = 0;
	while (waitpid(pid, &status, 0) < 0) {
		if (errno != EINTR) return QTPText(@"The helper was lost.");
	}
	if (WIFSIGNALED(status)) return [NSString stringWithFormat:QTPText(@"The helper was killed (signal %d)."), WTERMSIG(status)];
	if (WEXITSTATUS(status) == 77) return QTPText(@"The helper did not get root.");
	*code = WEXITSTATUS(status);
	return nil;
}

static NSString *RunAction(NSString *action) {
	int code = 0;
	NSString *error = QTPRunHelper(@[action], &code);
	if (error || code == 0) return error;
	return [NSString stringWithFormat:QTPText(@"It failed with code %d. Details are in %@."), code, QTPLogPath];
}

void QTPRunTool(QTPTool tool, void (^completion)(NSString *error)) {
	void (^finish)(NSString *) = ^(NSString *error) {
		QTPLog(@"[tools] %ld: %@", (long)tool, error ?: @"done");
		dispatch_async(dispatch_get_main_queue(), ^{ completion(error); });
	};
	QTPLog(@"[tools] %ld: start", (long)tool);

	NSString *action = HelperAction(tool);
	if (action) {
		dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ finish(RunAction(action)); });
		return;
	}

	if (tool == QTPToolSafeMode) {
		// ElleKit takes this for a crash and starts SpringBoard without tweaks. Same user, so no root.
		int count = QTPSignalProcesses("SpringBoard", SIGSEGV);
		if (count > 0) return finish(nil);
		return finish(count == 0 ? QTPText(@"SpringBoard was not found.") : @(strerror(errno)));
	}

	FBSSystemService *service = [objc_getClass("FBSSystemService") sharedService];
	if (!service) return finish(QTPText(@"FrontBoard is not available."));
	if (tool == QTPToolRespring) {
		SBSRelaunchAction *relaunch = [objc_getClass("SBSRelaunchAction")
			actionWithReason:@"TweakPrefs"
			         options:SBSRelaunchActionOptionsRestartRenderServer | SBSRelaunchActionOptionsFadeToBlackTransition
			       targetURL:nil];
		if (!relaunch) return finish(QTPText(@"SpringBoard cannot be restarted this way here."));
		[service sendActions:[NSSet setWithObject:relaunch] withResult:^(NSError *error) {
			finish(error.localizedDescription);
		}];
		return;
	}
	if (tool == QTPToolReboot) {
		[service reboot];
	} else {
		[service shutdown];
	}
	finish(nil);
}
