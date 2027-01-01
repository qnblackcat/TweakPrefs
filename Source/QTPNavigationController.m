#import "QTPNavigationController.h"

@implementation QTPNavigationController

- (void)viewDidDisappear:(BOOL)animated {
	[super viewDidDisappear:animated];
	// Another tab is in front. A tweak's page left open here may have colored the whole window.
	self.tabBarController.view.window.tintColor = nil;
}

// Both are sent by every page as it loads on iOS 15 and 16, for Apple's logs and usage statistics.
// From iOS 17 on, Preferences checks for them first.
- (void)logSettingsPath {
}

- (NSString *)aggregateDictionaryPath {
	return nil;
}

// Sent by a PSSetupController, a page a tweak opens over its own, as it is closed. Which pair
// depends on how it was presented.
- (void)willDismissFormSheetView {
}

- (void)didDismissFormSheetView {
}

- (void)willDismissPopupView {
}

- (void)didDismissPopupView {
}

@end
