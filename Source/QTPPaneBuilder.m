// Turning an entry into a page follows PLControllerForEntry in PreferenceLoader (LGPL v3).
#import "QTPPaneBuilder.h"
#import "QTPText.h"
#import "QTPEntry.h"
#import "QTPLibPrefs.h"
#import "QTPLog.h"
#import <objc/runtime.h>

// libprefs resolves an entry through a list controller. This one is that controller, and also the
// page itself for an entry that is a single control rather than a link.
@interface QTPEntryHostController : PSListController
- (void)setPaneSpecifiers:(NSArray *)specifiers;
@end

@implementation QTPEntryHostController

// Handed over before the page is shown, so there is no plist to load.
- (NSMutableArray *)specifiers {
	return _specifiers;
}

- (void)setPaneSpecifiers:(NSArray *)specifiers {
	_specifiers = [specifiers mutableCopy];
}

@end

static NSError *MakeError(NSString *message) {
	return [NSError errorWithDomain:@"com.qn.tweakprefs" code:1 userInfo:@{NSLocalizedDescriptionKey: message}];
}

static BOOL IsControl(PSSpecifier *specifier) {
	switch (specifier.cellType) {
		case PSSwitchCell:
		case PSSliderCell:
		case PSSegmentCell:
		case PSEditTextCell:
		case PSSecureEditTextCell:
		case PSEditTextViewCell:
		case PSButtonCell:
			return YES;
		default:
			return NO;
	}
}

// Loaded here rather than left to Preferences, which drops the reason when a bundle fails.
static BOOL LoadBundle(QTPEntry *entry, NSError **error) {
	if (!entry.bundleName) return YES;
	if (!entry.bundlePath) {
		*error = MakeError([NSString stringWithFormat:QTPText(@"%@.bundle is not installed."), entry.bundleName]);
		return NO;
	}
	NSBundle *bundle = [NSBundle bundleWithPath:entry.bundlePath];
	// A bundle can hold nothing but plists, and then there is no code to load.
	if (bundle && ![bundle objectForInfoDictionaryKey:@"CFBundleExecutable"]) return YES;
	NSError *loadError = nil;
	if (bundle.loaded || [bundle loadAndReturnError:&loadError]) return YES;

	QTPLog(@"[open] %@: bundle did not load: %@ %@", entry.title, loadError, loadError.userInfo);
	NSString *reason = loadError.userInfo[@"NSDebugDescription"] ?: loadError.localizedDescription;
	*error = MakeError(reason.length ? reason : QTPText(@"The preference bundle could not be loaded."));
	return NO;
}

static UIViewController *BuildPane(QTPEntry *entry, NSError **error) {
	if (![PSListController instancesRespondToSelector:
	        @selector(specifiersFromEntry:sourcePreferenceLoaderBundlePath:title:)]) {
		*error = MakeError(QTPText(@"PreferenceLoader could not be loaded."));
		return nil;
	}
	if (!LoadBundle(entry, error)) return nil;

	QTPEntryHostController *host = [[QTPEntryHostController alloc] init];
	NSArray *specifiers = [host specifiersFromEntry:entry.properties
	               sourcePreferenceLoaderBundlePath:entry.sourceDirectory
	                                          title:entry.plistName];
	PSSpecifier *specifier = specifiers.firstObject;
	if (!specifier) {
		*error = MakeError(QTPText(@"PreferenceLoader found nothing to show for this tweak."));
		return nil;
	}

	if (IsControl(specifier)) {
		// A control needs a group in front of it to belong to a section.
		[host setPaneSpecifiers:[@[[PSSpecifier emptyGroupSpecifier]] arrayByAddingObjectsFromArray:specifiers]];
		host.title = entry.title;
		return host;
	}

	PSViewController *pane = [host controllerForSpecifier:specifier];
	if (![pane isKindOfClass:UIViewController.class]) {
		*error = MakeError([NSString stringWithFormat:QTPText(@"The class %@ was not found."),
		                    entry.properties[@"detail"] ?: QTPText(@"for this page")]);
		return nil;
	}
	// The host is never on screen, so the page must not be left pointing at it. Its rootController
	// is set when it is pushed.
	if ([pane respondsToSelector:@selector(setParentController:)]) [pane setParentController:nil];

	// The specifiers have the host as their target without owning it.
	static char hostKey;
	objc_setAssociatedObject(pane, &hostKey, host, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	return pane;
}

// Pages are kept for the life of the process, as PreferenceLoader does in Settings. Releasing one
// after it is closed crashes the app: the layout engine goes on touching its views.
static NSMutableDictionary<NSString *, UIViewController *> *panes;

void QTPForgetPane(QTPEntry *entry) {
	static NSMutableArray<UIViewController *> *forgotten;
	if (!forgotten) forgotten = [NSMutableArray array];
	UIViewController *pane = panes[entry.identifier];
	if (!pane) return;
	[forgotten addObject:pane];
	[panes removeObjectForKey:entry.identifier];
}

UIViewController *QTPBuildPane(QTPEntry *entry, NSError **error) {
	static dispatch_once_t once;
	dispatch_once(&once, ^{ panes = [NSMutableDictionary dictionary]; });

	NSString *key = entry.identifier;
	if (panes[key]) {
		QTPLog(@"[open] %@: reused", entry.title);
		return panes[key];
	}

	NSError *failure = nil;
	UIViewController *pane = nil;
	@try {
		pane = BuildPane(entry, &failure);
	} @catch (NSException *exception) {
		QTPLog(@"[open] %@ threw %@: %@\n%@", entry.title, exception.name, exception.reason,
		       [exception.callStackSymbols componentsJoinedByString:@"\n"]);
		pane = nil;
		failure = MakeError(exception.reason ?: exception.name);
	}
	if (pane) {
		panes[key] = pane;
		QTPLog(@"[open] %@: built %@", entry.title, NSStringFromClass(pane.class));
	} else {
		QTPLog(@"[open] %@: failed: %@", entry.title, failure.localizedDescription);
		if (error) *error = failure;
	}
	return pane;
}
