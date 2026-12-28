#import "QTPSettingsApp.h"
#import "QTPLog.h"
#import "QTPProcess.h"
#import <dlfcn.h>
#import <errno.h>
#import <signal.h>

// Both names are read by PreferenceLoader's Tweak.xm.
#define kDomain CFSTR("com.qn.tweakprefs")
#define kHideKey CFSTR("HideFromSettings")

BOOL QTPCanHideFromSettings(void) {
	// Exported by libprefs, which main.m has loaded.
	return dlsym(RTLD_DEFAULT, "PLSupportsHidingFromSettings") != NULL;
}

BOOL QTPShowsInSettings(void) {
	if (!QTPCanHideFromSettings()) return YES;
	return !CFPreferencesGetAppBooleanValue(kHideKey, kDomain, NULL);
}

// Settings runs as the same user, so no helper is needed to end it.
static void CloseSettings(void) {
	int count = QTPSignalProcesses("Preferences", SIGKILL);
	QTPLog(@"[settings] closed: %s", count > 0 ? "yes" : count == 0 ? "was not running" : strerror(errno));
}

void QTPSetShowsInSettings(BOOL shows) {
	CFPreferencesSetAppValue(kHideKey, shows ? kCFBooleanFalse : kCFBooleanTrue, kDomain);
	BOOL saved = CFPreferencesAppSynchronize(kDomain);
	QTPLog(@"[settings] show in Settings: %@, saved: %@", shows ? @"on" : @"off", saved ? @"yes" : @"NO");
	CloseSettings();
}
