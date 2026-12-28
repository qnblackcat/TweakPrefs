#import "QTPReport.h"
#import "QTPCommon.h"
#import "QTPExport.h"
#import "QTPLog.h"
#import "QTPPackage.h"
#import "QTPText.h"
#import <sys/utsname.h>

static NSString *const kCrashDirectory = @"/var/mobile/Library/Logs/CrashReporter";
static NSString *const kReportPath = @"/var/mobile/tmp/TweakPrefs-report.txt";

NSArray<NSArray<NSString *> *> *QTPVersions(void) {
	NSString *(^version)(NSString *) = ^(NSString *package) {
		return [QTPPackage packageWithIdentifier:package].version ?: @"–";
	};
	return @[
		@[@"TweakPrefs", version(NSBundle.mainBundle.bundleIdentifier)],
		@[@"PreferenceLoader", version(@"preferenceloader")],
		@[@"ElleKit", version(@"ellekit")],
		@[UIDevice.currentDevice.systemName, UIDevice.currentDevice.systemVersion],
	];
}

// What iOS wrote about the last crash of this app, nil for none.
static NSString *LastCrash(void) {
	NSString *last = nil;
	NSDate *lastDate = NSDate.distantPast;
	NSFileManager *files = NSFileManager.defaultManager;
	NSError *error = nil;
	NSArray<NSString *> *names = [files contentsOfDirectoryAtPath:kCrashDirectory error:&error];
	if (!names) QTPLog(@"[report] cannot read crash reports: %@", error);
	for (NSString *name in names) {
		if (![name hasPrefix:@"TweakPrefs-"] || ![name.pathExtension isEqualToString:@"ips"]) continue;
		NSString *path = [kCrashDirectory stringByAppendingPathComponent:name];
		NSDate *date = [files attributesOfItemAtPath:path error:nil].fileModificationDate;
		if (!date || [date compare:lastDate] != NSOrderedDescending) continue;
		last = path;
		lastDate = date;
	}
	return last ? [NSString stringWithContentsOfFile:last encoding:NSUTF8StringEncoding error:nil] : nil;
}

// Not translated, since it is for the developer.
static NSURL *WriteReport(void) {
	NSMutableString *report = [NSMutableString string];
	for (NSArray<NSString *> *item in QTPVersions()) [report appendFormat:@"%@ %@\n", item[0], item[1]];
	struct utsname device;
	if (uname(&device) == 0) [report appendFormat:@"%s\n", device.machine];
#ifdef THEOS_PACKAGE_SCHEME_ROOTHIDE
	[report appendString:@"roothide\n"];
#else
	[report appendString:@"rootless\n"];
#endif
	NSString *crash = LastCrash();
	[report appendFormat:@"\n==== Last crash ====\n%@\n", crash ?: @"none"];
	NSString *log = [NSString stringWithContentsOfFile:QTPLogPath encoding:NSUTF8StringEncoding error:nil];
	[report appendFormat:@"\n==== Log ====\n%@\n", log ?: @"none"];

	NSError *error = nil;
	BOOL written = [report writeToFile:kReportPath atomically:YES encoding:NSUTF8StringEncoding error:&error];
	QTPLog(@"[report] %@, crash: %@", written ? @"written" : error, crash ? @"yes" : @"none");
	return written ? [NSURL fileURLWithPath:kReportPath] : nil;
}

void QTPReportProblem(UIViewController *presenter) {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:QTPText(@"Report a Problem")
		message:QTPText(@"This makes a file with your device model, the versions on this page, the app's log and its last crash. "
		                 "It includes names of tweaks and of settings you changed, but not their values.")
		preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[alert addAction:[UIAlertAction actionWithTitle:QTPText(@"Continue") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
		NSURL *report = WriteReport();
		if (report) {
			QTPShareFiles(@[report], presenter);
		} else {
			QTPShowMessage(QTPText(@"Report a Problem"), QTPText(@"The report could not be made."), presenter);
		}
	}]];
	[presenter presentViewController:alert animated:YES completion:nil];
}
