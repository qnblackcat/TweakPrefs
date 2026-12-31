#import "QTPFilza.h"
#import "QTPCommon.h"
#import "QTPText.h"
#import "QTPLog.h"

void QTPOpenInFilza(NSString *path, UIViewController *presenter) {
	NSString *escaped = [path stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLPathAllowedCharacterSet];
	NSURL *url = [NSURL URLWithString:[@"filza://view" stringByAppendingString:escaped]];
	[UIApplication.sharedApplication openURL:url options:@{} completionHandler:^(BOOL opened) {
		QTPLog(@"[filza] %@: %@", path, opened ? @"opened" : @"not opened");
		if (!opened) QTPShowMessage(QTPText(@"Open in Filza"), QTPText(@"Filza is not installed."), presenter);
	}];
}

NSString *QTPShortPath(NSString *path) {
	// On rootless /var/jb is a link to a directory with a long name in preboot.
	NSRange preboot = [path rangeOfString:@"^(/private)?/preboot/.+?/procursus(?=/|$)" options:NSRegularExpressionSearch];
	if (preboot.location != NSNotFound) return [path stringByReplacingCharactersInRange:preboot withString:@"/var/jb"];
	NSRange root = [path rangeOfString:@"/\\.jbroot-[^/]+/" options:NSRegularExpressionSearch];
	return root.location == NSNotFound ? path : [@".jbroot/" stringByAppendingString:[path substringFromIndex:NSMaxRange(root)]];
}
