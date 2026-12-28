#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, QTPTool) {
	QTPToolRespring,
	QTPToolSafeMode,
	QTPToolUICache,
	QTPToolUserspaceReboot,
	QTPToolReboot,
	QTPToolPowerOff,
};

// Whether what the tool relies on is installed.
BOOL QTPToolIsAvailable(QTPTool tool);

// Runs it without asking. The completion comes on the main queue with nil or what went wrong, unless
// the tool ends the app first.
void QTPRunTool(QTPTool tool, void (^completion)(NSString *error));

// Runs the app's helper as root and waits for it, so not on the main queue. Returns why it could not
// run, or nil with its exit code. Its arguments are in QTPHelper.m.
NSString *QTPRunHelper(NSArray<NSString *> *arguments, int *code);
