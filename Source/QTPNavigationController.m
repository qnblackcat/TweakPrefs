#import "QTPNavigationController.h"
#import "QTPTabBarController.h"
#import <objc/runtime.h>

// Set on a page that hides the tab bar by fading it out.
static char kFadesTabBarKey;

// Before iOS 26, UIKit slides the tab bar away with the page below, even with Reduce Motion on.
static BOOL ShouldFadeTabBar(void) {
	if (@available(iOS 26, *)) return NO;
	return UIAccessibilityIsReduceMotionEnabled();
}

@implementation QTPNavigationController

// The page is told not to hide the bar, and the bar is faded here instead.
- (void)chooseHiding:(UIViewController *)page {
	BOOL fades = objc_getAssociatedObject(page, &kFadesTabBarKey) != nil;
	if (ShouldFadeTabBar()) {
		if (!page.hidesBottomBarWhenPushed) return;
		page.hidesBottomBarWhenPushed = NO;
		objc_setAssociatedObject(page, &kFadesTabBarKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	} else if (fades) {
		page.hidesBottomBarWhenPushed = YES;
		objc_setAssociatedObject(page, &kFadesTabBarKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	}
}

// Hidden while a page that fades it is open.
- (void)showTabBarForStack {
	CGFloat alpha = 1;
	for (UIViewController *page in self.viewControllers) {
		if (objc_getAssociatedObject(page, &kFadesTabBarKey)) alpha = 0;
	}
	self.tabBarController.tabBar.alpha = alpha;
}

// A tap fades at once and quicker than the page moves, or the bar seems to go only after it. A swipe
// back is followed instead.
- (void)fadeTabBar {
	id<UIViewControllerTransitionCoordinator> transition = self.transitionCoordinator;
	UIView *view = self.tabBarController.view;
	if (!transition || !view) {
		[self showTabBarForStack];
		return;
	}
	BOOL swiped = transition.initiallyInteractive;
	if (!swiped) {
		[UIView animateWithDuration:0.2 delay:0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState
		                 animations:^{ [self showTabBarForStack]; } completion:nil];
	}
	[transition animateAlongsideTransitionInView:view animation:^(id<UIViewControllerTransitionCoordinatorContext> context) {
		if (swiped) [self showTabBarForStack];
	} completion:^(id<UIViewControllerTransitionCoordinatorContext> context) {
		// The stack is as before after a swipe that was given up.
		[self showTabBarForStack];
	}];
}

// The other tabs share the bar.
- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self showTabBarForStack];
}

static BOOL HidesTabBar(UIViewController *page) {
	return page.hidesBottomBarWhenPushed || objc_getAssociatedObject(page, &kFadesTabBarKey);
}

- (BOOL)stackHidesTabBar {
	for (UIViewController *page in self.viewControllers) {
		if (HidesTabBar(page)) return YES;
	}
	return NO;
}

// A shrunk tab bar comes back with another page.
- (void)expandTabBar {
	if ([self.tabBarController isKindOfClass:QTPTabBarController.class]) [(QTPTabBarController *)self.tabBarController expandCapsule];
}

// Going back from a page that hides the bar, it is made whole while it cannot be seen.
- (void)expandTabBarBeforePop {
	if ([self stackHidesTabBar]) {
		[UIView performWithoutAnimation:^{ [self expandTabBar]; }];
	} else {
		[self expandTabBar];
	}
}

- (void)pushViewController:(UIViewController *)controller animated:(BOOL)animated {
	// A shrunk bar that is about to be hidden leaves as it is.
	if (!HidesTabBar(controller) && ![self stackHidesTabBar]) [self expandTabBar];
	[self chooseHiding:controller];
	[super pushViewController:controller animated:animated];
	[self fadeTabBar];
}

- (UIViewController *)popViewControllerAnimated:(BOOL)animated {
	[self expandTabBarBeforePop];
	UIViewController *popped = [super popViewControllerAnimated:animated];
	[self fadeTabBar];
	return popped;
}

- (NSArray<UIViewController *> *)popToViewController:(UIViewController *)controller animated:(BOOL)animated {
	[self expandTabBarBeforePop];
	NSArray<UIViewController *> *popped = [super popToViewController:controller animated:animated];
	[self fadeTabBar];
	return popped;
}

- (NSArray<UIViewController *> *)popToRootViewControllerAnimated:(BOOL)animated {
	[self expandTabBarBeforePop];
	NSArray<UIViewController *> *popped = [super popToRootViewControllerAnimated:animated];
	[self fadeTabBar];
	return popped;
}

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
