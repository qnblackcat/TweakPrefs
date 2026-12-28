#import "QTPLog.h"

static NSString *const kLogDirectory = @"/var/mobile/tmp";
NSString *const QTPLogPath = @"/var/mobile/tmp/TweakPrefs.log";
static NSString *const kPendingPath = @"/var/mobile/tmp/TweakPrefs.opening";
static const unsigned long long kMaxLogSize = 256 * 1024;

static NSUncaughtExceptionHandler *previousHandler;

void QTPLog(NSString *format, ...) {
	va_list arguments;
	va_start(arguments, format);
	NSString *message = [[NSString alloc] initWithFormat:format arguments:arguments];
	va_end(arguments);

	static NSDateFormatter *formatter;
	static dispatch_once_t once;
	dispatch_once(&once, ^{
		formatter = [NSDateFormatter new];
		formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
		formatter.dateFormat = @"MM-dd HH:mm:ss.SSS";
	});

	NSString *line = [NSString stringWithFormat:@"%@ %@\n", [formatter stringFromDate:NSDate.date], message];
	// Opened for each line, so nothing is lost when a page crashes the app.
	FILE *file = fopen(QTPLogPath.fileSystemRepresentation, "a");
	if (!file) return;
	fputs(line.UTF8String, file);
	fclose(file);
}

static void HandleException(NSException *exception) {
	QTPLog(@"[crash] %@: %@\n%@", exception.name, exception.reason,
	       [exception.callStackSymbols componentsJoinedByString:@"\n"]);
	if (previousHandler) previousHandler(exception);
}

void QTPLogStart(void) {
	NSFileManager *files = NSFileManager.defaultManager;
	[files createDirectoryAtPath:kLogDirectory withIntermediateDirectories:YES attributes:nil error:NULL];
	if ([files attributesOfItemAtPath:QTPLogPath error:NULL].fileSize > kMaxLogSize) {
		[files removeItemAtPath:QTPLogPath error:NULL];
	}
	previousHandler = NSGetUncaughtExceptionHandler();
	NSSetUncaughtExceptionHandler(&HandleException);
}

void QTPSetPendingPage(NSString *title) {
	if (title) {
		[title writeToFile:kPendingPath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
	} else {
		[NSFileManager.defaultManager removeItemAtPath:kPendingPath error:NULL];
	}
}

NSString *QTPTakePendingPage(void) {
	NSString *title = [NSString stringWithContentsOfFile:kPendingPath encoding:NSUTF8StringEncoding error:NULL];
	QTPSetPendingPage(nil);
	return title.length ? title : nil;
}
