#import "QTPToolPrompt.h"
#import "QTPCommon.h"
#import "QTPText.h"

NSString *QTPToolTitle(QTPTool tool) {
	switch (tool) {
		case QTPToolRespring: return @"Respring";
		case QTPToolSafeMode: return @"Safe Mode";
		case QTPToolUICache: return @"UICache";
		case QTPToolUserspaceReboot: return @"Userspace Reboot";
		case QTPToolReboot: return QTPText(@"Reboot");
		case QTPToolPowerOff: return QTPText(@"Power Off");
	}
}

NSString *QTPToolSymbol(QTPTool tool) {
	switch (tool) {
		case QTPToolRespring: return @"arrow.clockwise";
		case QTPToolSafeMode: return @"exclamationmark.shield";
		case QTPToolUICache: return @"square.grid.2x2";
		case QTPToolUserspaceReboot: return @"arrow.2.circlepath";
		case QTPToolReboot: return @"restart";
		case QTPToolPowerOff: return @"power";
	}
}

static NSString *Message(QTPTool tool) {
	switch (tool) {
		case QTPToolRespring: return QTPText(@"Restarts SpringBoard.");
		case QTPToolSafeMode: return QTPText(@"Restarts SpringBoard without its tweaks.");
		case QTPToolUICache:
			return QTPText(@"Registers jailbreak apps again, for icons that are missing. This can take a while, and TweakPrefs may close.");
		case QTPToolUserspaceReboot: return QTPText(@"Restarts everything except the kernel. The device stays jailbroken.");
		case QTPToolReboot: return QTPText(@"Restarts the device. You may have to jailbreak again afterwards.");
		case QTPToolPowerOff: return QTPText(@"Turns the device off. You may have to jailbreak again afterwards.");
	}
}

void QTPAskToRunTool(QTPTool tool, UIViewController *presenter, void (^started)(void), void (^ended)(void)) {
	NSString *title = QTPToolTitle(tool);
	UIAlertController *question = [UIAlertController alertControllerWithTitle:[title stringByAppendingString:@"?"]
	                                                                  message:Message(tool)
	                                                           preferredStyle:UIAlertControllerStyleAlert];
	[question addAction:[UIAlertAction actionWithTitle:QTPText(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
	[question addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
		if (started) started();
		QTPRunTool(tool, ^(NSString *error) {
			if (ended) ended();
			if (error) QTPShowMessage([title stringByAppendingString:QTPText(@" Failed")], error, presenter);
		});
	}]];
	[presenter presentViewController:question animated:YES completion:nil];
}
