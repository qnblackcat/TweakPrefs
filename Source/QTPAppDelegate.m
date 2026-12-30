#import "QTPAppDelegate.h"
#import "QTPText.h"
#import "QTPAdvancedViewController.h"
#import "QTPHunt.h"
#import "QTPTweakManager.h"
#import "QTPTweaksViewController.h"
#import "QTPLog.h"
#import "QTPNavigationController.h"
#import "QTPRootViewController.h"
#import "QTPListOptions.h"
#import "QTPSpotlight.h"
#import "QTPTabBarController.h"
#import "QTPToolPrompt.h"
#import "QTPToolsViewController.h"

@implementation QTPAppDelegate
@end

// The name in tweakprefs:root=<name>, the form prefs: links have. Anything after an & is ignored.
static NSString *EntryNameForURL(NSURL *url) {
	NSString *text = url.absoluteString;
	NSRange root = [text rangeOfString:@"root=" options:NSCaseInsensitiveSearch];
	if (root.location == NSNotFound) return nil;
	NSString *name = [[text substringFromIndex:NSMaxRange(root)] componentsSeparatedByString:@"&"].firstObject;
	name = name.stringByRemovingPercentEncoding ?: name;
	return name.length ? name : nil;
}

static UINavigationController *TabWithRoot(UIViewController *root, NSString *title, NSString *symbol) {
	UINavigationController *navigation = [[QTPNavigationController alloc] initWithRootViewController:root];
	navigation.tabBarItem = [[UITabBarItem alloc] initWithTitle:title image:[UIImage systemImageNamed:symbol] selectedImage:nil];
	return navigation;
}

static NSString *const kToolKey = @"tool";

// The menu of the icon on the Home Screen. Set from here and not in Info.plist, so that it only has
// what can run. The system keeps it, so it is there once the app has been opened.
static void SetIconMenu(void) {
	NSMutableArray<UIApplicationShortcutItem *> *items = [NSMutableArray array];
	for (NSNumber *tool in @[@(QTPToolRespring), @(QTPToolSafeMode), @(QTPToolUICache)]) {
		if (!QTPToolIsAvailable(tool.integerValue)) continue;
		[items addObject:[[UIApplicationShortcutItem alloc]
			initWithType:@"com.qn.tweakprefs.tool"
			localizedTitle:QTPToolTitle(tool.integerValue)
			localizedSubtitle:nil
			icon:[UIApplicationShortcutIcon iconWithSystemImageName:QTPToolSymbol(tool.integerValue)]
			userInfo:@{kToolKey: tool}]];
	}
	UIApplication.sharedApplication.shortcutItems = items;
}

@implementation QTPSceneDelegate {
	QTPRootViewController *_root;
	QTPToolsViewController *_tools;
}

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
	if (![scene isKindOfClass:UIWindowScene.class]) return;

	QTPRootViewController *root = [[QTPRootViewController alloc] init];
	_root = root;
	UINavigationController *home = TabWithRoot(root, QTPText(@"Home"), @"house.fill");
	home.delegate = root;
	_tools = [[QTPToolsViewController alloc] init];
	UITabBarController *tabs = [[QTPTabBarController alloc] init];
	tabs.viewControllers = @[
		home,
		TabWithRoot(_tools, QTPText(@"Tools"), @"wrench.and.screwdriver.fill"),
		TabWithRoot([[QTPAdvancedViewController alloc] init], QTPText(@"Advanced"), @"gearshape.2.fill"),
	];

	self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
	self.window.rootViewController = tabs;
	self.window.overrideUserInterfaceStyle = QTPTheme();
	((QTPAppDelegate *)UIApplication.sharedApplication.delegate).window = self.window;
	[self.window makeKeyAndVisible];
	SetIconMenu();

	// What started the app arrives here instead of in the methods below.
	if (options.URLContexts.count) [self scene:scene openURLContexts:options.URLContexts];
	for (NSUserActivity *activity in options.userActivities) [self scene:scene continueUserActivity:activity];
	if (options.shortcutItem) [self runShortcutItem:options.shortcutItem];

	// A respring ends the app, and the next thing while looking for a broken tweak is to answer.
	BOOL asked = options.URLContexts.count || options.userActivities.count || options.shortcutItem;
	if (!asked && QTPHuntIsOn() && QTPCanManageTweaks()) {
		UINavigationController *navigation = _tools.navigationController;
		tabs.selectedViewController = navigation;
		[navigation pushViewController:[[QTPTweaksViewController alloc] init] animated:NO];
	}
}

- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)contexts {
	NSURL *url = contexts.anyObject.URL;
	QTPLog(@"[link] %@", url);
	NSString *name = EntryNameForURL(url);
	if (name) [_root openEntryNamed:name];
}

- (void)scene:(UIScene *)scene continueUserActivity:(NSUserActivity *)activity {
	NSString *identifier = QTPEntryIdentifierForActivity(activity);
	QTPLog(@"[link] activity %@", activity.activityType);
	if (identifier) [_root openEntryNamed:identifier];
}

- (void)windowScene:(UIWindowScene *)scene
	performActionForShortcutItem:(UIApplicationShortcutItem *)item
	           completionHandler:(void (^)(BOOL))completion {
	[self runShortcutItem:item];
	completion(YES);
}

- (void)runShortcutItem:(UIApplicationShortcutItem *)item {
	NSNumber *tool = (NSNumber *)item.userInfo[kToolKey];
	QTPLog(@"[link] icon menu, tool %@", tool);
	if (![tool isKindOfClass:NSNumber.class]) return;

	UITabBarController *tabs = _tools.tabBarController;
	if (tabs.presentedViewController) [tabs dismissViewControllerAnimated:NO completion:nil];
	tabs.selectedViewController = _tools.navigationController;
	// Asked once the window is up, which it is not yet when the menu starts the app.
	dispatch_async(dispatch_get_main_queue(), ^{ [self->_tools askToRunTool:tool.integerValue]; });
}

@end
